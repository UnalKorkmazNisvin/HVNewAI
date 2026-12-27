/* ============================================================================
   HappyVerse - Otel kontratları, 4. aşama: aksiyonlar (form 10244 Actions, 10245 Special Offers; 25.12.2026)
   Tekrar çalıştırılabilir. Önce 093 (bu aşamayla değişen hali), 096 ve R001 çalışmış olmalıdır.

   Tablolar: [contract].[ContractActions]          aksiyon kartı (EB, SPO, zorunlu ücret, uzun konaklama ...)
             [contract].[ContractActionRooms]      geçerli olduğu odalar; satır varsa oda dahildir
             [contract].[ContractActionOperators]  geçerli olduğu operatörler: alış / satış ve operatöre özel değerler
             [contract].[ContractActionPayments]   EB ödemesi: operatör ve tarafa göre, yalnızca karttan farklı olan
             [contract].[ContractActionCombos]     birlikte kullanılamayan aksiyon çiftleri; satır yoksa birleşir
   Giriş   : aksiyon penceresi kartı, odaları, operatörleri, ödemeleri ve birleşmeyen aksiyonları tek kayıtta yazar
             (CrudContractActions @Rooms, @Operators, @Payments, @Combos; iç yordam SetContractActionParts).
   Kurallar: - Aksiyon kontrata bağlıdır, revizyona değil: yeni revizyonda kopyalanmaz, hepsinde geçerlidir.
             - Operatör ve ödeme satırında NULL değer "karttaki değer" demektir. Operatöre özel tutar, tarih ve hesap
               sırası, eskisi gibi yalnızca satış fiyatında geçerlidir (Sql\104).
             - Çakışma (eski CheckPromo): aynı kontratta EB Turbo / EB Normal / SPO'dan ikisi ya da aynı türden iki
               aksiyon; konaklama ve satış tarihleri kesişir, satışı bitmemiştir, ortak odası ve aynı tarafta (alış
               ya da satış) ortak operatörü vardır. Çakışan aksiyon, "Overlapping" işaretli değilse onaylanamaz ve
               onaylıyken çakışacak biçimde değiştirilemez. Taslakta engellemez, listede gösterilir.
   Numaralar: eski sistemden gelen satır eski numarasını korur; yeni aksiyon 1.000.001'den, alt satır 10.000.001'den
             başlar.
   Kayıt   : 'ContractEntryOpen' = 0 iken Crud yordamları 422 döner (093).
   Yetki   : [contract].[RequireActionGrant]; yazma 10244, Special Offer için 10245 de yeter; okuma kontrat formlarından
             biri.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ActionID]'))
    CREATE SEQUENCE [contract].[ActionID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ActionRoomID]'))
    CREATE SEQUENCE [contract].[ActionRoomID] AS int START WITH 10000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ActionOperatorID]'))
    CREATE SEQUENCE [contract].[ActionOperatorID] AS int START WITH 10000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ActionPaymentID]'))
    CREATE SEQUENCE [contract].[ActionPaymentID] AS int START WITH 10000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ActionComboID]'))
    CREATE SEQUENCE [contract].[ActionComboID] AS int START WITH 10000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[contract].[ContractActions]', N'U') IS NULL
    CREATE TABLE [contract].[ContractActions]
    (
        [ActionID]         int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ActionID]),
        [ContractID]       int            NOT NULL,
        [Order]            smallint       NOT NULL DEFAULT ((1)),
        [CategoryID]       int            NOT NULL,
        [ApplicationID]    int            NOT NULL DEFAULT ((14129)),   -- giriş gününe mi, konaklamaya mı göre
        [AmountTypeID]     int            NOT NULL DEFAULT ((14041)),   -- tutar ya da yüzde
        [AffectingID]      int            NOT NULL DEFAULT ((13975)),   -- neyi, hangi yönde etkiler
        [TakenID]          int            NOT NULL DEFAULT ((14309)),   -- ne zaman alındı
        [RelationID]       int            NULL,      -- uzun konaklamanın kuralı ya da zorunlu ücretin türü
        [BoardID]          int            NULL,
        [OptionID]         int            NULL,      -- EB Turbo: her gün ayrı mı, günden fazlası mı
        [NoteID]           int            NULL,      -- birleşme notu; bilgi içindir, kural ActionCombos'tadır
        [Calculation]      tinyint        NOT NULL DEFAULT ((5)),       -- hesap sırası
        [CalculationEx]    tinyint        NOT NULL DEFAULT ((5)),
        [DateFrom]         date           NOT NULL,
        [DateTo]           date           NOT NULL,
        [SalesFrom]        date           NOT NULL,
        [SalesTo]          date           NOT NULL,
        [Signed]           date           NULL,
        [Released]         date           NULL,
        [Confirmed]        date           NULL,      -- onay günü
        [PaymentDate]      date           NULL,
        [PaymentRate]      numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Amount]           numeric(15, 2) NOT NULL DEFAULT ((0)),
        [ChildAmount]      numeric(15, 2) NOT NULL DEFAULT ((0)),
        [ChildAgeFrom]     numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [ChildAgeTo]       numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [DayAgeMin]        smallint       NOT NULL DEFAULT ((0)),       -- gün; Senior'da yaş
        [DayAgeMax]        smallint       NOT NULL DEFAULT ((0)),
        [ChildPlaceID]     int            NULL,      -- gala: çocuklar aynı salonda mı
        [IsObligatory]     tinyint        NOT NULL DEFAULT ((0)),
        [StayPay]          varchar(400)   NOT NULL DEFAULT (''),        -- [{"Stay":7,"Pay":6}]
        [IsExporting]      tinyint        NOT NULL DEFAULT ((1)),
        [AllowOverlap]     tinyint        NOT NULL DEFAULT ((0)),
        [Status]           tinyint        NOT NULL DEFAULT ((3)),       -- 1 onaylı, 3 taslak
        [DocumentNo]       int            NOT NULL DEFAULT ((0)),
        [Notes]            nvarchar(400)  NOT NULL DEFAULT (N''),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractActions] PRIMARY KEY CLUSTERED ([ActionID]),
        CONSTRAINT [FK_contract_ContractActions_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        CONSTRAINT [FK_contract_ContractActions_Board] FOREIGN KEY ([BoardID])
            REFERENCES [system].[Commons] ([CommonID]),
        CONSTRAINT [CK_contract_ContractActions_Dates]
            CHECK ([DateFrom] <= [DateTo] AND [SalesFrom] <= [SalesTo]),
        CONSTRAINT [CK_contract_ContractActions_Numbers]
            CHECK ([PaymentRate] BETWEEN 0 AND 100 AND [Amount] >= 0 AND [ChildAmount] >= 0 AND [DayAgeMin] >= 0
                   AND [DayAgeMax] >= 0 AND [ChildAgeFrom] >= 0 AND [ChildAgeTo] >= 0),
        CONSTRAINT [CK_contract_ContractActions_Flags]
            CHECK ([IsObligatory] <= 1 AND [IsExporting] <= 1 AND [AllowOverlap] <= 1 AND [Status] IN (1, 3)),
        CONSTRAINT [CK_contract_ContractActions_StayPay] CHECK ([StayPay] = '' OR ISJSON([StayPay]) = 1),
        INDEX [IX_contract_ContractActions_Contract] ([ContractID], [DateFrom], [DateTo])
            INCLUDE ([CategoryID], [Status], [SalesFrom], [SalesTo]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractActionsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractActionRooms]', N'U') IS NULL
    CREATE TABLE [contract].[ContractActionRooms]
    (
        [ActionRoomID]     int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ActionRoomID]),
        [ActionID]         int            NOT NULL,
        [RoomID]           int            NOT NULL,
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractActionRooms] PRIMARY KEY CLUSTERED ([ActionRoomID]),
        CONSTRAINT [FK_contract_ContractActionRooms_Actions] FOREIGN KEY ([ActionID])
            REFERENCES [contract].[ContractActions] ([ActionID]),
        CONSTRAINT [FK_contract_ContractActionRooms_Rooms] FOREIGN KEY ([RoomID])
            REFERENCES [common].[Rooms] ([RoomID]),
        INDEX [UX_contract_ContractActionRooms_Room] UNIQUE ([ActionID], [RoomID]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractActionRooms_Room] ([RoomID], [ActionID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractActionRoomsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractActionOperators]', N'U') IS NULL
    CREATE TABLE [contract].[ContractActionOperators]
    (
        [ActionOperatorID] int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ActionOperatorID]),
        [ActionID]         int            NOT NULL,
        [OperatorID]       int            NOT NULL,
        [IsBuying]         tinyint        NOT NULL DEFAULT ((1)),
        [IsSelling]        tinyint        NOT NULL DEFAULT ((1)),
        [IsExporting]      tinyint        NOT NULL DEFAULT ((1)),
        [Amount]           numeric(15, 2) NULL,      -- NULL: karttaki değer (aşağıdakiler de)
        [Calculation]      tinyint        NULL,
        [CalculationEx]    tinyint        NULL,
        [DateFrom]         date           NULL,
        [DateTo]           date           NULL,
        [SalesFrom]        date           NULL,
        [SalesTo]          date           NULL,
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractActionOperators] PRIMARY KEY CLUSTERED ([ActionOperatorID]),
        CONSTRAINT [FK_contract_ContractActionOperators_Actions] FOREIGN KEY ([ActionID])
            REFERENCES [contract].[ContractActions] ([ActionID]),
        CONSTRAINT [FK_contract_ContractActionOperators_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [CK_contract_ContractActionOperators_Values]
            CHECK ([IsBuying] <= 1 AND [IsSelling] <= 1 AND [IsBuying] + [IsSelling] > 0 AND [IsExporting] <= 1
                   AND [Amount] >= 0 AND [DateFrom] <= [DateTo] AND [SalesFrom] <= [SalesTo]),
        INDEX [UX_contract_ContractActionOperators_Operator] UNIQUE ([ActionID], [OperatorID])
            INCLUDE ([IsBuying], [IsSelling], [DateFrom], [DateTo], [SalesFrom], [SalesTo]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractActionOperators_Operator] ([OperatorID], [ActionID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractActionOperatorsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractActionPayments]', N'U') IS NULL
    CREATE TABLE [contract].[ContractActionPayments]
    (
        [ActionPaymentID]  int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ActionPaymentID]),
        [ActionID]         int            NOT NULL,
        [OperatorID]       int            NOT NULL,
        [IsBuying]         tinyint        NOT NULL,  -- 1 alış (otele ödeme), 0 satış
        [PaymentRate]      numeric(6, 2)  NULL,      -- NULL: karttaki oran
        [PaymentDate]      date           NULL,      -- NULL: karttaki tarih
        [ReportDate]       date           NULL,      -- NULL: operatörün satış başlangıcı
        [StopDate]         date           NULL,      -- NULL: operatörün konaklama başlangıcı
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractActionPayments] PRIMARY KEY CLUSTERED ([ActionPaymentID]),
        CONSTRAINT [FK_contract_ContractActionPayments_Actions] FOREIGN KEY ([ActionID])
            REFERENCES [contract].[ContractActions] ([ActionID]),
        CONSTRAINT [FK_contract_ContractActionPayments_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [CK_contract_ContractActionPayments_Values]
            CHECK ([IsBuying] <= 1 AND [PaymentRate] BETWEEN 0 AND 100
                   AND ([Active] <> 1 OR [PaymentRate] IS NOT NULL
                        OR COALESCE([PaymentDate], [ReportDate], [StopDate]) IS NOT NULL)),
        INDEX [UX_contract_ContractActionPayments_Side] UNIQUE ([ActionID], [OperatorID], [IsBuying])
            WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractActionPaymentsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractActionCombos]', N'U') IS NULL
    CREATE TABLE [contract].[ContractActionCombos]
    (
        [ActionComboID]    int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ActionComboID]),
        [ActionID]         int            NOT NULL,  -- çiftin küçük numarası
        [OtherActionID]    int            NOT NULL,
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractActionCombos] PRIMARY KEY CLUSTERED ([ActionComboID]),
        CONSTRAINT [FK_contract_ContractActionCombos_Actions] FOREIGN KEY ([ActionID])
            REFERENCES [contract].[ContractActions] ([ActionID]),
        CONSTRAINT [FK_contract_ContractActionCombos_Others] FOREIGN KEY ([OtherActionID])
            REFERENCES [contract].[ContractActions] ([ActionID]),
        CONSTRAINT [CK_contract_ContractActionCombos_Pair] CHECK ([ActionID] < [OtherActionID]),
        INDEX [UX_contract_ContractActionCombos_Pair] UNIQUE ([ActionID], [OtherActionID]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractActionCombos_Other] ([OtherActionID], [ActionID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractActionCombosHistory]));
GO

/* Aksiyon yetkisi. Okumada (10444) kontrat formlarından birinin yetkisi yeter. Yazmada Actions (10244); Special Offer
   (14116) için Special Offers (10245) de yeter. */
CREATE OR ALTER PROCEDURE [contract].[RequireActionGrant]
(
    @UserId     int,
    @Level      int,
    @CategoryID int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('ContractActions', 0);   -- 10244

    IF @Level = 10444
    BEGIN
        EXECUTE [contract].[RequireContractsGrant] @UserId, @Level;
        RETURN;
    END;

    IF @CategoryID = 14116
        SELECT TOP (1) @FormID = G.[Form]
        FROM   [system].[UserGrantRows](@UserId) AS G
               INNER JOIN (VALUES (0), (1)) AS T ([EntityType])
                       ON [system].[EntityFormID]('ContractActions', T.[EntityType]) = G.[Form]
        WHERE  G.[Grants] BETWEEN 10439 AND @Level
        ORDER BY T.[EntityType];

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;
END
GO

/* Kontratın çakışan aksiyon çiftleri. @ActionID verilirse yalnızca o aksiyonun çiftleri ([ActionID] = @ActionID);
   verilmezse her çift bir kez gelir. Kural script'in başındadır; operatöre özel tarihler hesaba katılır. @Today
   satışı bitmiş aksiyonu ayırmak içindir. */
CREATE OR ALTER FUNCTION [contract].[ActionConflicts]
(
    @ContractID int,
    @ActionID   int,
    @Today      date
)
RETURNS TABLE
AS
RETURN
    SELECT A.[ActionID], B.[ActionID] AS [OtherActionID], O.[Operators], O.[OnBuying], O.[OnSelling]
    FROM   [contract].[ContractActions] AS A
           INNER JOIN [contract].[ContractActions] AS B
                   ON  B.[ContractID] = A.[ContractID]
                   AND B.[Active] = 1
                   AND ((ISNULL(@ActionID, 0) > 0 AND B.[ActionID] <> A.[ActionID])
                        OR (ISNULL(@ActionID, 0) <= 0 AND B.[ActionID] > A.[ActionID]))
                   AND ((A.[CategoryID] IN (14107, 14108, 14116) AND B.[CategoryID] IN (14107, 14108, 14116))
                        OR (A.[CategoryID] NOT IN (14107, 14108, 14116)
                            AND B.[CategoryID] = A.[CategoryID]
                            AND B.[ApplicationID] = A.[ApplicationID]
                            AND ISNULL(B.[RelationID], 0) = ISNULL(A.[RelationID], 0)
                            AND ISNULL(B.[BoardID], 0) = ISNULL(A.[BoardID], 0)
                            AND ISNULL(B.[OptionID], 0) = ISNULL(A.[OptionID], 0)))
           CROSS APPLY (SELECT COUNT(*) AS [Operators],
                               MAX(IIF(X.[IsBuying] = 1 AND Y.[IsBuying] = 1, 1, 0)) AS [OnBuying],
                               MAX(IIF(X.[IsSelling] = 1 AND Y.[IsSelling] = 1, 1, 0)) AS [OnSelling]
                        FROM   [contract].[ContractActionOperators] AS X
                               INNER JOIN [contract].[ContractActionOperators] AS Y
                                       ON  Y.[ActionID] = B.[ActionID]
                                       AND Y.[OperatorID] = X.[OperatorID]
                                       AND Y.[Active] = 1
                        WHERE  X.[ActionID] = A.[ActionID]
                        AND    X.[Active] = 1
                        AND    ((X.[IsBuying] = 1 AND Y.[IsBuying] = 1) OR (X.[IsSelling] = 1 AND Y.[IsSelling] = 1))
                        AND    ISNULL(X.[DateFrom], A.[DateFrom]) <= ISNULL(Y.[DateTo], B.[DateTo])
                        AND    ISNULL(X.[DateTo], A.[DateTo]) >= ISNULL(Y.[DateFrom], B.[DateFrom])
                        AND    ISNULL(X.[SalesFrom], A.[SalesFrom]) <= ISNULL(Y.[SalesTo], B.[SalesTo])
                        AND    ISNULL(X.[SalesTo], A.[SalesTo]) >= ISNULL(Y.[SalesFrom], B.[SalesFrom])
                        AND    ISNULL(X.[SalesTo], A.[SalesTo]) >= @Today
                        AND    ISNULL(Y.[SalesTo], B.[SalesTo]) >= @Today) AS O
    WHERE  A.[ContractID] = @ContractID
    AND    A.[Active] = 1
    AND    (ISNULL(@ActionID, 0) <= 0 OR A.[ActionID] = @ActionID)
    AND    O.[Operators] > 0
    AND    EXISTS (SELECT 1
                   FROM   [contract].[ContractActionRooms] AS X
                          INNER JOIN [contract].[ContractActionRooms] AS Y
                                  ON  Y.[ActionID] = B.[ActionID]
                                  AND Y.[RoomID] = X.[RoomID]
                                  AND Y.[Active] = 1
                   WHERE  X.[ActionID] = A.[ActionID]
                   AND    X.[Active] = 1);
GO

/* İç yordam: onaylı aksiyon, onaylı başka bir aksiyonla çakışamaz (ikisinden biri "Overlapping" işaretliyse bakılmaz).
   Çağıran, kontratın otelini kilitlemiş olmalıdır ([contract].[LockContractHotel]). */
CREATE OR ALTER PROCEDURE [contract].[RequireNoActionConflict]
(
    @ActionID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ContractID int = NULL;
    DECLARE @Other      int = NULL;
    DECLARE @Today      date = CONVERT(date, SYSDATETIME());
    DECLARE @Message    nvarchar(200);

    SELECT @ContractID = A.[ContractID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @ActionID
    AND    A.[Active] = 1
    AND    A.[Status] = 1
    AND    A.[AllowOverlap] = 0;

    IF @ContractID IS NULL
        RETURN;

    SELECT @Other = MIN(X.[OtherActionID])
    FROM   [contract].[ActionConflicts](@ContractID, @ActionID, @Today) AS X
           INNER JOIN [contract].[ContractActions] AS B
                   ON  B.[ActionID] = X.[OtherActionID]
                   AND B.[Status] = 1
                   AND B.[AllowOverlap] = 0;

    IF @Other IS NOT NULL
    BEGIN
        SET @Message = CONCAT(N'The action overlaps with approved action ', @Other,
                              N'. Change the dates, rooms or operators, or mark it as overlapping.');
        EXECUTE [system].[RaiseError] 409, 0, @Message;
    END;
END
GO

/* Kontratın aksiyonları. @CategoryID verilirse yalnızca o tür (Special Offers formu 14116). Seçeneklerin adları
   GetContractsList @View 1'de (Kind: Action...). RoomCount kontratın dahil olan oda, OperatorCount operatör,
   ConflictCount çakışan aksiyon sayısıdır. */
CREATE OR ALTER PROCEDURE [contract].[GetContractActionsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @CategoryID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Today date = CONVERT(date, SYSDATETIME());

    EXECUTE [contract].[RequireActionGrant] @UserId, 10444;

    CREATE TABLE #Conflicts ([ActionID] int NOT NULL PRIMARY KEY, [Conflicts] int NOT NULL);

    INSERT INTO #Conflicts ([ActionID], [Conflicts])
    SELECT V.[ActionID], COUNT(*)
    FROM   [contract].[ActionConflicts](@ContractID, 0, @Today) AS X
           CROSS APPLY (VALUES (X.[ActionID]), (X.[OtherActionID])) AS V ([ActionID])
    GROUP BY V.[ActionID];

    SELECT A.[ActionID], A.[ContractID], A.[Order], A.[CategoryID], A.[ApplicationID], A.[AmountTypeID],
           A.[AffectingID], A.[TakenID], ISNULL(A.[RelationID], 0) AS [RelationID],
           ISNULL(A.[BoardID], 0) AS [BoardID], ISNULL(A.[OptionID], 0) AS [OptionID],
           ISNULL(A.[NoteID], 0) AS [NoteID], A.[Calculation], A.[CalculationEx], A.[DateFrom], A.[DateTo],
           A.[SalesFrom], A.[SalesTo], ISNULL(CONVERT(varchar(10), A.[Signed], 23), '') AS [Signed],
           ISNULL(CONVERT(varchar(10), A.[Released], 23), '') AS [Released],
           ISNULL(CONVERT(varchar(10), A.[Confirmed], 23), '') AS [Confirmed],
           ISNULL(CONVERT(varchar(10), A.[PaymentDate], 23), '') AS [PaymentDate], A.[PaymentRate], A.[Amount],
           A.[ChildAmount], A.[ChildAgeFrom], A.[ChildAgeTo], A.[DayAgeMin], A.[DayAgeMax],
           ISNULL(A.[ChildPlaceID], 0) AS [ChildPlaceID], A.[IsObligatory], A.[StayPay], A.[IsExporting],
           A.[AllowOverlap], A.[Status], A.[DocumentNo], A.[Notes],
           (SELECT COUNT(*) FROM [contract].[ContractActionRooms] AS X
            WHERE X.[ActionID] = A.[ActionID] AND X.[Active] = 1) AS [RoomCount],
           (SELECT COUNT(*) FROM [contract].[ContractActionOperators] AS X
            WHERE X.[ActionID] = A.[ActionID] AND X.[Active] = 1) AS [OperatorCount],
           ISNULL(C.[Conflicts], 0) AS [ConflictCount], CONVERT(bigint, A.[Version]) AS [RowVersion]
    FROM   [contract].[ContractActions] AS A
           LEFT JOIN #Conflicts AS C
                  ON C.[ActionID] = A.[ActionID]
    WHERE  A.[ContractID] = @ContractID
    AND    A.[Active] = 1
    AND    (ISNULL(@CategoryID, 0) <= 0 OR A.[CategoryID] = @CategoryID)
    ORDER BY A.[Order], A.[ActionID];
END
GO

/* Aksiyonun odaları: kontratın bütün odaları; aksiyona dahil olmayanda [ActionRoomID] 0'dır. @ActionID 0 iken
   @ContractID kontratında açılacak yeni aksiyonun önerisidir: bütün odalar dahildir. */
CREATE OR ALTER PROCEDURE [contract].[GetContractActionRoomsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ActionID   int        = 0,
    @ContractID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireActionGrant] @UserId, 10444;

    SELECT ISNULL(X.[ActionRoomID], 0) AS [ActionRoomID], A.[ActionID], R.[RoomID], R.[ContractCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName],
           IIF(X.[ActionRoomID] IS NULL AND A.[ActionID] > 0, 0, 1) AS [IsApplied],
           ISNULL(CONVERT(bigint, X.[Version]), 0) AS [RowVersion]
    FROM  (SELECT Y.[ActionID], Y.[ContractID]
           FROM   [contract].[ContractActions] AS Y
           WHERE  Y.[ActionID] = @ActionID
           AND    Y.[Active] = 1
           UNION ALL
           SELECT 0, C.[ContractID]
           FROM   [contract].[Contracts] AS C
           WHERE  C.[ContractID] = @ContractID
           AND    C.[Active] = 1
           AND    ISNULL(@ActionID, 0) <= 0) AS A
           CROSS APPLY (SELECT Y.[RoomID], Y.[ContractCode], Y.[Order],
                               ROW_NUMBER() OVER (PARTITION BY Y.[RoomID] ORDER BY V.[RevisionNo]) AS [No]
                        FROM   [contract].[ContractRevisions] AS V
                               INNER JOIN [contract].[ContractRooms] AS Y
                                       ON  Y.[RevisionID] = V.[RevisionID]
                                       AND Y.[Active] = 1
                        WHERE  V.[ContractID] = A.[ContractID]
                        AND    V.[Active] = 1) AS R
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = R.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS N
           LEFT JOIN [contract].[ContractActionRooms] AS X
                  ON  X.[ActionID] = A.[ActionID]
                  AND X.[RoomID] = R.[RoomID]
                  AND X.[Active] = 1
    WHERE  R.[No] = 1
    ORDER BY R.[Order], R.[RoomID];
END
GO

/* Aksiyonun operatörleri: kontratın bütün operatörleri; aksiyona dahil olmayanda [ActionOperatorID] 0'dır. Değerler
   geçerli olanlardır; [IsOwn] 1 ise en az biri karttan farklıdır. @ActionID 0 iken @ContractID kontratında açılacak
   yeni aksiyonun önerisidir: bütün operatörler alış ve satışta dahildir, değerleri boştur. */
CREATE OR ALTER PROCEDURE [contract].[GetContractActionOperatorsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ActionID   int        = 0,
    @ContractID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireActionGrant] @UserId, 10444;

    SELECT ISNULL(X.[ActionOperatorID], 0) AS [ActionOperatorID], A.[ActionID], O.[OperatorID],
           ISNULL(O.[OperatorCode], N'') AS [OperatorCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [OperatorName],
           ISNULL(X.[IsBuying], A.[IsNew]) AS [IsBuying], ISNULL(X.[IsSelling], A.[IsNew]) AS [IsSelling],
           ISNULL(X.[IsExporting], A.[IsNew]) AS [IsExporting], ISNULL(X.[Amount], A.[Amount]) AS [Amount],
           ISNULL(X.[Calculation], A.[Calculation]) AS [Calculation],
           ISNULL(X.[CalculationEx], A.[CalculationEx]) AS [CalculationEx],
           ISNULL(X.[DateFrom], A.[DateFrom]) AS [DateFrom], ISNULL(X.[DateTo], A.[DateTo]) AS [DateTo],
           ISNULL(X.[SalesFrom], A.[SalesFrom]) AS [SalesFrom], ISNULL(X.[SalesTo], A.[SalesTo]) AS [SalesTo],
           IIF(X.[Amount] IS NOT NULL OR X.[Calculation] IS NOT NULL OR X.[CalculationEx] IS NOT NULL
               OR COALESCE(X.[DateFrom], X.[DateTo], X.[SalesFrom], X.[SalesTo]) IS NOT NULL, 1, 0) AS [IsOwn],
           ISNULL(CONVERT(bigint, X.[Version]), 0) AS [RowVersion]
    FROM  (SELECT Y.[ActionID], Y.[ContractID], 0 AS [IsNew], Y.[Amount], Y.[Calculation], Y.[CalculationEx],
                  Y.[DateFrom], Y.[DateTo], Y.[SalesFrom], Y.[SalesTo]
           FROM   [contract].[ContractActions] AS Y
           WHERE  Y.[ActionID] = @ActionID
           AND    Y.[Active] = 1
           UNION ALL
           SELECT 0, K.[ContractID], 1, NULL, NULL, NULL, NULL, NULL, NULL, NULL
           FROM   [contract].[Contracts] AS K
           WHERE  K.[ContractID] = @ContractID
           AND    K.[Active] = 1
           AND    ISNULL(@ActionID, 0) <= 0) AS A
           INNER JOIN [contract].[ContractOperators]() AS C
                   ON C.[ContractID] = A.[ContractID]
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
           LEFT JOIN [contract].[ContractActionOperators] AS X
                  ON  X.[ActionID] = A.[ActionID]
                  AND X.[OperatorID] = O.[OperatorID]
                  AND X.[Active] = 1
    ORDER BY O.[OperatorCode], O.[OperatorID];
END
GO

/* EB aksiyonunun ödemeleri: dahil olan her operatörün alış ve satış tarafı, geçerli değerlerle. Karttan farklı
   olmayanda [ActionPaymentID] 0'dır. EB olmayan aksiyonda satır yoktur. */
CREATE OR ALTER PROCEDURE [contract].[GetContractActionPaymentsList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @ActionID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireActionGrant] @UserId, 10444;

    SELECT ISNULL(P.[ActionPaymentID], 0) AS [ActionPaymentID], A.[ActionID], O.[OperatorID],
           ISNULL(O.[OperatorCode], N'') AS [OperatorCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [OperatorName], S.[IsBuying],
           ISNULL(P.[PaymentRate], A.[PaymentRate]) AS [PaymentRate],
           ISNULL(CONVERT(varchar(10), ISNULL(P.[PaymentDate], A.[PaymentDate]), 23), '') AS [PaymentDate],
           COALESCE(P.[ReportDate], X.[SalesFrom], A.[SalesFrom]) AS [ReportDate],
           COALESCE(P.[StopDate], X.[DateFrom], A.[DateFrom]) AS [StopDate],
           ISNULL(CONVERT(bigint, P.[Version]), 0) AS [RowVersion]
    FROM   [contract].[ContractActions] AS A
           INNER JOIN [contract].[ContractActionOperators] AS X
                   ON  X.[ActionID] = A.[ActionID]
                   AND X.[Active] = 1
           CROSS APPLY (VALUES (1, X.[IsBuying]), (0, X.[IsSelling])) AS S ([IsBuying], [IsOpen])
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = X.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
           LEFT JOIN [contract].[ContractActionPayments] AS P
                  ON  P.[ActionID] = A.[ActionID]
                  AND P.[OperatorID] = X.[OperatorID]
                  AND P.[IsBuying] = S.[IsBuying]
                  AND P.[Active] = 1
    WHERE  A.[ActionID] = @ActionID
    AND    A.[Active] = 1
    AND    A.[CategoryID] IN (14107, 14108)
    AND    S.[IsOpen] = 1
    ORDER BY O.[OperatorCode], O.[OperatorID], S.[IsBuying] DESC;
END
GO

/* Aksiyonla birlikte kullanılamayan aksiyonlar ([ActionComboID] > 0) ve aksiyonla çakışanlar ([IsConflict] 1). */
CREATE OR ALTER PROCEDURE [contract].[GetContractActionCombosList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @ActionID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Today      date = CONVERT(date, SYSDATETIME());
    DECLARE @ContractID int  = 0;

    EXECUTE [contract].[RequireActionGrant] @UserId, 10444;

    SELECT @ContractID = A.[ContractID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @ActionID
    AND    A.[Active] = 1;

    WITH Pairs AS
    (
        SELECT X.[OtherActionID], X.[ActionComboID], CONVERT(bigint, X.[Version]) AS [RowVersion]
        FROM   [contract].[ContractActionCombos] AS X
        WHERE  X.[ActionID] = @ActionID
        AND    X.[Active] = 1
        UNION ALL
        SELECT X.[ActionID], X.[ActionComboID], CONVERT(bigint, X.[Version])
        FROM   [contract].[ContractActionCombos] AS X
        WHERE  X.[OtherActionID] = @ActionID
        AND    X.[Active] = 1
    )
    SELECT ISNULL(P.[ActionComboID], 0) AS [ActionComboID], @ActionID AS [ActionID], B.[ActionID] AS [OtherActionID],
           B.[Order], B.[CategoryID], B.[Amount], B.[AmountTypeID], B.[AffectingID], B.[DateFrom], B.[DateTo],
           B.[SalesFrom], B.[SalesTo], B.[Status], IIF(X.[OtherActionID] IS NULL, 0, 1) AS [IsConflict],
           ISNULL(P.[RowVersion], 0) AS [RowVersion]
    FROM   [contract].[ContractActions] AS B
           LEFT JOIN Pairs AS P
                  ON P.[OtherActionID] = B.[ActionID]
           LEFT JOIN [contract].[ActionConflicts](@ContractID, @ActionID, @Today) AS X
                  ON X.[OtherActionID] = B.[ActionID]
    WHERE  B.[ContractID] = @ContractID
    AND    B.[Active] = 1
    AND    @ActionID > 0
    AND    (P.[OtherActionID] IS NOT NULL OR X.[OtherActionID] IS NOT NULL)
    ORDER BY B.[Order], B.[ActionID];
END
GO

/* Aksiyonla birlikte kaydedilen parçalar (CrudContractActions). NULL gelen parça değişmez.
     @Rooms    : aksiyonun geçerli olduğu odaların tamamı            [1041,1042]
     @Operators: değişen operatörler                                 [{"OperatorID":10,"IsBuying":1,"IsSelling":0,
                 "IsExporting":1,"Amount":12.5,"Calculation":5,"CalculationEx":5,"DateFrom":"2027-05-01", ...}]
                 Alışa da satışa da kapalı operatör aksiyondan çıkar. Satır bütün değerleriyle gelir: olmayan, boş ya
                 da karttakiyle aynı olan değer karta bağlıdır.
     @Payments : değişen EB ödemeleri                                [{"OperatorID":10,"IsBuying":1,"PaymentRate":50,
                 "PaymentDate":"2027-02-01","ReportDate":null,"StopDate":null}]
                 Değerlerinin hepsi karttakiyle aynı olan satır kalkar.
     @Combos   : aksiyonla birlikte kullanılamayan aksiyonların tamamı  [1000004,1000009]
   İç yordam: transaction'ı, kilidi ve yetkiyi çağıran yönetir; kart önce yazılmış olmalıdır. */
CREATE OR ALTER PROCEDURE [contract].[SetContractActionParts]
(
    @ActionID     int,
    @Rooms        nvarchar(max),
    @Operators    nvarchar(max),
    @Payments     nvarchar(max),
    @Combos       nvarchar(max),
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ContractID int;
    DECLARE @CategoryID int;
    DECLARE @Now        datetime2(0) = SYSUTCDATETIME();

    SELECT @ContractID = A.[ContractID],
           @CategoryID = A.[CategoryID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @ActionID;

    IF ISJSON(ISNULL(@Rooms, '[]')) = 0 OR ISJSON(ISNULL(@Operators, '[]')) = 0
       OR ISJSON(ISNULL(@Payments, '[]')) = 0 OR ISJSON(ISNULL(@Combos, '[]')) = 0
        EXECUTE [system].[RaiseError] 400, 0, N'The parts of the action are not valid JSON.';

    /* ---------- Odalar ---------- */
    IF @Rooms IS NOT NULL
    BEGIN
        CREATE TABLE #Rooms ([RoomID] int NOT NULL PRIMARY KEY);

        INSERT INTO #Rooms ([RoomID])
        SELECT DISTINCT ISNULL(TRY_CONVERT(int, J.[value]), 0)
        FROM   OPENJSON(@Rooms) AS J;

        IF EXISTS (SELECT 1
                   FROM   #Rooms AS S
                   WHERE  NOT EXISTS (SELECT 1
                                      FROM   [contract].[ContractRevisions] AS R
                                             INNER JOIN [contract].[ContractRooms] AS X
                                                     ON  X.[RevisionID] = R.[RevisionID]
                                                     AND X.[RoomID] = S.[RoomID]
                                                     AND X.[Active] = 1
                                      WHERE  R.[ContractID] = @ContractID
                                      AND    R.[Active] = 1))
            EXECUTE [system].[RaiseError] 400, 0, N'The room is not in this contract.';

        UPDATE X
        SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   [contract].[ContractActionRooms] AS X
        WHERE  X.[ActionID] = @ActionID
        AND    X.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Rooms AS S WHERE S.[RoomID] = X.[RoomID]);

        INSERT INTO [contract].[ContractActionRooms] ([ActionID], [RoomID], [CreatedBy], [CreatedTerminal])
        SELECT @ActionID, S.[RoomID], @UserId, @UserTerminal
        FROM   #Rooms AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractActionRooms] AS X
                           WHERE X.[ActionID] = @ActionID AND X.[RoomID] = S.[RoomID] AND X.[Active] = 1);
    END;

    /* ---------- Operatörler ---------- */
    IF @Operators IS NOT NULL
    BEGIN
        CREATE TABLE #Operators
        (
            [OperatorID]    int            NOT NULL,
            [IsBuying]      tinyint        NOT NULL,
            [IsSelling]     tinyint        NOT NULL,
            [IsExporting]   tinyint        NOT NULL,
            [Amount]        numeric(15, 2) NULL,
            [Calculation]   tinyint        NULL,
            [CalculationEx] tinyint        NULL,
            [DateFrom]      date           NULL,
            [DateTo]        date           NULL,
            [SalesFrom]     date           NULL,
            [SalesTo]       date           NULL
        );

        INSERT INTO #Operators
        SELECT ISNULL(J.[OperatorID], 0), ISNULL(J.[IsBuying], 0), ISNULL(J.[IsSelling], 0), ISNULL(J.[IsExporting], 1),
               NULLIF(J.[Amount], A.[Amount]), NULLIF(J.[Calculation], A.[Calculation]),
               NULLIF(J.[CalculationEx], A.[CalculationEx]),
               NULLIF(CONVERT(date, NULLIF(J.[DateFrom], ''), 23), A.[DateFrom]),
               NULLIF(CONVERT(date, NULLIF(J.[DateTo], ''), 23), A.[DateTo]),
               NULLIF(CONVERT(date, NULLIF(J.[SalesFrom], ''), 23), A.[SalesFrom]),
               NULLIF(CONVERT(date, NULLIF(J.[SalesTo], ''), 23), A.[SalesTo])
        FROM   OPENJSON(@Operators)
               WITH ([OperatorID] int, [IsBuying] tinyint, [IsSelling] tinyint, [IsExporting] tinyint,
                     [Amount] numeric(15, 2), [Calculation] tinyint, [CalculationEx] tinyint, [DateFrom] varchar(10),
                     [DateTo] varchar(10), [SalesFrom] varchar(10), [SalesTo] varchar(10)) AS J
               INNER JOIN [contract].[ContractActions] AS A
                       ON A.[ActionID] = @ActionID;

        IF EXISTS (SELECT 1 FROM #Operators AS S GROUP BY S.[OperatorID] HAVING COUNT(*) > 1)
           OR EXISTS (SELECT 1 FROM #Operators AS S
                      WHERE  S.[IsBuying] > 1 OR S.[IsSelling] > 1 OR S.[IsExporting] > 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The operator list is not valid.';

        IF EXISTS (SELECT 1
                   FROM   #Operators AS S
                   WHERE  S.[IsBuying] + S.[IsSelling] > 0
                   AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractOperators]() AS O
                                      WHERE O.[ContractID] = @ContractID AND O.[OperatorID] = S.[OperatorID]))
            EXECUTE [system].[RaiseError] 400, 0, N'The operator does not use this contract.';

        UPDATE X
        SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   [contract].[ContractActionOperators] AS X
               INNER JOIN #Operators AS S
                       ON  S.[OperatorID] = X.[OperatorID]
                       AND S.[IsBuying] = 0
                       AND S.[IsSelling] = 0
        WHERE  X.[ActionID] = @ActionID
        AND    X.[Active] = 1;

        UPDATE X
        SET    [IsBuying]        = S.[IsBuying],
               [IsSelling]       = S.[IsSelling],
               [IsExporting]     = S.[IsExporting],
               [Amount]          = S.[Amount],
               [Calculation]     = S.[Calculation],
               [CalculationEx]   = S.[CalculationEx],
               [DateFrom]        = S.[DateFrom],
               [DateTo]          = S.[DateTo],
               [SalesFrom]       = S.[SalesFrom],
               [SalesTo]         = S.[SalesTo],
               [UpdatedBy]       = @UserId,
               [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt]       = @Now
        FROM   [contract].[ContractActionOperators] AS X
               INNER JOIN #Operators AS S
                       ON  S.[OperatorID] = X.[OperatorID]
                       AND S.[IsBuying] + S.[IsSelling] > 0
        WHERE  X.[ActionID] = @ActionID
        AND    X.[Active] = 1;

        INSERT INTO [contract].[ContractActionOperators]
               ([ActionID], [OperatorID], [IsBuying], [IsSelling], [IsExporting], [Amount], [Calculation],
                [CalculationEx], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [CreatedBy], [CreatedTerminal])
        SELECT @ActionID, S.[OperatorID], S.[IsBuying], S.[IsSelling], S.[IsExporting], S.[Amount], S.[Calculation],
               S.[CalculationEx], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo], @UserId, @UserTerminal
        FROM   #Operators AS S
        WHERE  S.[IsBuying] + S.[IsSelling] > 0
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractActionOperators] AS X
                           WHERE  X.[ActionID] = @ActionID AND X.[OperatorID] = S.[OperatorID] AND X.[Active] = 1);
    END;

    /* ---------- Ödemeler ---------- */
    IF @Payments IS NOT NULL
    BEGIN
        CREATE TABLE #Payments
        (
            [OperatorID]  int           NOT NULL,
            [IsBuying]    tinyint       NOT NULL,
            [PaymentRate] numeric(6, 2) NULL,
            [PaymentDate] date          NULL,
            [ReportDate]  date          NULL,
            [StopDate]    date          NULL,
            [IsOwn]       bit           NOT NULL
        );

        INSERT INTO #Payments
        SELECT ISNULL(J.[OperatorID], 0), ISNULL(J.[IsBuying], 0), V.[PaymentRate], V.[PaymentDate], V.[ReportDate],
               V.[StopDate],
               IIF(V.[PaymentRate] IS NULL AND COALESCE(V.[PaymentDate], V.[ReportDate], V.[StopDate]) IS NULL, 0, 1)
        FROM   OPENJSON(@Payments)
               WITH ([OperatorID] int, [IsBuying] tinyint, [PaymentRate] numeric(6, 2), [PaymentDate] varchar(10),
                     [ReportDate] varchar(10), [StopDate] varchar(10)) AS J
               INNER JOIN [contract].[ContractActions] AS A
                       ON A.[ActionID] = @ActionID
               LEFT JOIN [contract].[ContractActionOperators] AS X
                      ON  X.[ActionID] = @ActionID
                      AND X.[OperatorID] = J.[OperatorID]
                      AND X.[Active] = 1
               CROSS APPLY (SELECT NULLIF(J.[PaymentRate], A.[PaymentRate]) AS [PaymentRate],
                                   NULLIF(CONVERT(date, NULLIF(J.[PaymentDate], ''), 23), A.[PaymentDate])
                                       AS [PaymentDate],
                                   NULLIF(CONVERT(date, NULLIF(J.[ReportDate], ''), 23),
                                          ISNULL(X.[SalesFrom], A.[SalesFrom])) AS [ReportDate],
                                   NULLIF(CONVERT(date, NULLIF(J.[StopDate], ''), 23),
                                          ISNULL(X.[DateFrom], A.[DateFrom])) AS [StopDate]) AS V;

        IF @CategoryID NOT IN (14107, 14108) AND EXISTS (SELECT 1 FROM #Payments AS S WHERE S.[IsOwn] = 1)
            EXECUTE [system].[RaiseError] 422, 0, N'Payments are used only in early booking actions.';

        IF EXISTS (SELECT 1 FROM #Payments AS S GROUP BY S.[OperatorID], S.[IsBuying] HAVING COUNT(*) > 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The payment list is not valid.';

        IF EXISTS (SELECT 1
                   FROM   #Payments AS S
                   WHERE  S.[IsOwn] = 1
                   AND    NOT EXISTS (SELECT 1
                                      FROM   [contract].[ContractActionOperators] AS X
                                      WHERE  X.[ActionID] = @ActionID
                                      AND    X.[OperatorID] = S.[OperatorID]
                                      AND    X.[Active] = 1
                                      AND    IIF(S.[IsBuying] = 1, X.[IsBuying], X.[IsSelling]) = 1))
            EXECUTE [system].[RaiseError] 400, 0, N'The action does not apply to this operator.';

        UPDATE P
        SET    [Active]          = IIF(S.[IsOwn] = 1, 1, 9),
               [PaymentRate]     = IIF(S.[IsOwn] = 1, S.[PaymentRate], P.[PaymentRate]),
               [PaymentDate]     = IIF(S.[IsOwn] = 1, S.[PaymentDate], P.[PaymentDate]),
               [ReportDate]      = IIF(S.[IsOwn] = 1, S.[ReportDate], P.[ReportDate]),
               [StopDate]        = IIF(S.[IsOwn] = 1, S.[StopDate], P.[StopDate]),
               [UpdatedBy]       = @UserId,
               [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt]       = @Now
        FROM   [contract].[ContractActionPayments] AS P
               INNER JOIN #Payments AS S
                       ON  S.[OperatorID] = P.[OperatorID]
                       AND S.[IsBuying] = P.[IsBuying]
        WHERE  P.[ActionID] = @ActionID
        AND    P.[Active] = 1;

        INSERT INTO [contract].[ContractActionPayments]
               ([ActionID], [OperatorID], [IsBuying], [PaymentRate], [PaymentDate], [ReportDate], [StopDate],
                [CreatedBy], [CreatedTerminal])
        SELECT @ActionID, S.[OperatorID], S.[IsBuying], S.[PaymentRate], S.[PaymentDate], S.[ReportDate], S.[StopDate],
               @UserId, @UserTerminal
        FROM   #Payments AS S
        WHERE  S.[IsOwn] = 1
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractActionPayments] AS P
                           WHERE  P.[ActionID] = @ActionID AND P.[OperatorID] = S.[OperatorID]
                           AND    P.[IsBuying] = S.[IsBuying] AND P.[Active] = 1);
    END;

    -- Aksiyondan çıkan operatörün ya da kapanan tarafın ödemesi de kalkar.
    UPDATE P
    SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
    FROM   [contract].[ContractActionPayments] AS P
    WHERE  P.[ActionID] = @ActionID
    AND    P.[Active] = 1
    AND    @Operators IS NOT NULL
    AND    NOT EXISTS (SELECT 1
                       FROM   [contract].[ContractActionOperators] AS X
                       WHERE  X.[ActionID] = @ActionID
                       AND    X.[OperatorID] = P.[OperatorID]
                       AND    X.[Active] = 1
                       AND    IIF(P.[IsBuying] = 1, X.[IsBuying], X.[IsSelling]) = 1);

    /* ---------- Birleşme ---------- */
    IF @Combos IS NOT NULL
    BEGIN
        CREATE TABLE #Combos ([ActionID] int NOT NULL, [OtherActionID] int NOT NULL,
                              PRIMARY KEY ([ActionID], [OtherActionID]));

        INSERT INTO #Combos ([ActionID], [OtherActionID])
        SELECT DISTINCT IIF(V.[ID] < @ActionID, V.[ID], @ActionID), IIF(V.[ID] < @ActionID, @ActionID, V.[ID])
        FROM   OPENJSON(@Combos) AS J
               CROSS APPLY (SELECT ISNULL(TRY_CONVERT(int, J.[value]), 0) AS [ID]) AS V;

        IF EXISTS (SELECT 1
                   FROM   #Combos AS S
                          CROSS APPLY (SELECT IIF(S.[ActionID] = @ActionID, S.[OtherActionID], S.[ActionID]) AS [ID])
                              AS V
                   WHERE  V.[ID] = @ActionID
                   OR     NOT EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                                      WHERE A.[ActionID] = V.[ID] AND A.[ContractID] = @ContractID AND A.[Active] = 1))
            EXECUTE [system].[RaiseError] 400, 0, N'The other action must be in the same contract.';

        UPDATE X
        SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   [contract].[ContractActionCombos] AS X
        WHERE  @ActionID IN (X.[ActionID], X.[OtherActionID])
        AND    X.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Combos AS S
                           WHERE S.[ActionID] = X.[ActionID] AND S.[OtherActionID] = X.[OtherActionID]);

        INSERT INTO [contract].[ContractActionCombos] ([ActionID], [OtherActionID], [CreatedBy], [CreatedTerminal])
        SELECT S.[ActionID], S.[OtherActionID], @UserId, @UserTerminal
        FROM   #Combos AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractActionCombos] AS X
                           WHERE  X.[ActionID] = S.[ActionID] AND X.[OtherActionID] = S.[OtherActionID]
                           AND    X.[Active] = 1);
    END;
END
GO

/* @Request: CREATE | UPDATE | DELETE. NULL gelen alan değişmez. Numara alanlarında 0, tarihlerde (Signed, Released,
   PaymentDate) 1900-01-01 değeri temizler.
   CREATE: kontratın bütün odaları ve operatörleri dahil edilir (rehber ve katalog ücreti, Honeymooner, Company Card,
     Expedient ve Group Reduction yalnızca alış tarafında). Hesap sırası verilmezse türün varsayılanıdır. @Rooms ya
     da @Operators verilirse yalnızca verilenler dahil edilir.
   @Rooms, @Operators, @Payments, @Combos: SetContractActionParts.
   UPDATE: tür ve kontrat değişmez. @Status 1 onaylar ve onay gününü yazar; çakışma varsa 409.
   DELETE: odaları, operatörleri, ödemeleri ve birleşme satırları da silinir. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractActions]
(
    @ActionID      int,
    @ContractID    int            = NULL,
    @Order         smallint       = NULL,
    @CategoryID    int            = NULL,
    @ApplicationID int            = NULL,
    @AmountTypeID  int            = NULL,
    @AffectingID   int            = NULL,
    @TakenID       int            = NULL,
    @RelationID    int            = NULL,
    @BoardID       int            = NULL,
    @OptionID      int            = NULL,
    @NoteID        int            = NULL,
    @Calculation   tinyint        = NULL,
    @CalculationEx tinyint        = NULL,
    @DateFrom      date           = NULL,
    @DateTo        date           = NULL,
    @SalesFrom     date           = NULL,
    @SalesTo       date           = NULL,
    @Signed        date           = NULL,
    @Released      date           = NULL,
    @PaymentDate   date           = NULL,
    @PaymentRate   numeric(6, 2)  = NULL,
    @Amount        numeric(15, 2) = NULL,
    @ChildAmount   numeric(15, 2) = NULL,
    @ChildAgeFrom  numeric(6, 2)  = NULL,
    @ChildAgeTo    numeric(6, 2)  = NULL,
    @DayAgeMin     smallint       = NULL,
    @DayAgeMax     smallint       = NULL,
    @ChildPlaceID  int            = NULL,
    @IsObligatory  tinyint        = NULL,
    @StayPay       varchar(400)   = NULL,
    @IsExporting   tinyint        = NULL,
    @AllowOverlap  tinyint        = NULL,
    @Status        tinyint        = NULL,
    @DocumentNo    int            = NULL,
    @Notes         nvarchar(400)  = NULL,
    @Rooms         nvarchar(max)  = NULL,
    @Operators     nvarchar(max)  = NULL,
    @Payments      nvarchar(max)  = NULL,
    @Combos        nvarchar(max)  = NULL,
    @RowVersion    bigint         = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel  int;
    DECLARE @RowCategory int = NULL;
    DECLARE @RowVer      bigint;
    DECLARE @None        date = '19000101';
    DECLARE @Today       date = CONVERT(date, SYSDATETIME());

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    IF @Request <> 'CREATE'
    BEGIN
        SELECT @ContractID  = A.[ContractID],
               @RowCategory = A.[CategoryID]
        FROM   [contract].[ContractActions] AS A
        WHERE  A.[ActionID] = @ActionID
        AND    A.[Active] = 1;
    END
    ELSE
        SET @RowCategory = @CategoryID;

    EXECUTE [contract].[RequireActionGrant] @UserId, @GrantLevel, @RowCategory;
    EXECUTE [contract].[RequireEntryOpen];

    IF @RowCategory IS NULL AND @Request <> 'CREATE'
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    IF @Request <> 'DELETE'
    BEGIN
        IF ISNULL(NULLIF(@CategoryID, 0), @RowCategory) <> @RowCategory
            EXECUTE [system].[RaiseError] 422, 0, N'The category of an action cannot be changed.';

        IF EXISTS (SELECT 1
                   FROM  (VALUES ('ActionCategory', ISNULL(@RowCategory, 0)), ('ActionApplication', @ApplicationID),
                                 ('ActionAmount', @AmountTypeID), ('ActionAffecting', @AffectingID),
                                 ('ActionTaken', @TakenID), ('ActionRelation', NULLIF(@RelationID, 0)),
                                 ('ActionOption', NULLIF(@OptionID, 0)), ('ActionNote', NULLIF(@NoteID, 0)),
                                 ('ActionPlace', NULLIF(@ChildPlaceID, 0)),
                                 ('ActionStatus', @Status)) AS V ([Kind], [ID])
                   WHERE  V.[ID] IS NOT NULL
                   AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractOptions]() AS P
                                      WHERE P.[Kind] = V.[Kind] AND P.[ID] = V.[ID]))
            EXECUTE [system].[RaiseError] 400, 0, N'One of the action options is not valid.';

        IF @BoardID > 0 AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS B
                                        WHERE B.[CommonID] = @BoardID AND B.[CommonType] = 1151 AND B.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The board is not valid.';

        IF @StayPay <> '' AND ISJSON(@StayPay) = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The stay / pay rows are not valid JSON.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF @Request = 'CREATE'
        BEGIN
            IF @DateFrom IS NULL OR @DateTo IS NULL OR @SalesFrom IS NULL OR @SalesTo IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The stay and sales dates are required.';

            SET @ActionID = NEXT VALUE FOR [contract].[ActionID];
            SET @Calculation = ISNULL(@Calculation, CASE @CategoryID WHEN 14106 THEN 7
                                                                     WHEN 14117 THEN 99
                                                                     WHEN 14109 THEN 2
                                                                     WHEN 14107 THEN 5
                                                                     WHEN 14108 THEN 5
                                                                     WHEN 14116 THEN 5
                                                                     ELSE 9 END);

            INSERT INTO [contract].[ContractActions]
                   ([ActionID], [ContractID], [Order], [CategoryID], [ApplicationID], [AmountTypeID], [AffectingID],
                    [TakenID], [RelationID], [BoardID], [OptionID], [NoteID], [Calculation], [CalculationEx],
                    [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed], [Released], [Confirmed], [PaymentDate],
                    [PaymentRate], [Amount], [ChildAmount], [ChildAgeFrom], [ChildAgeTo], [DayAgeMin], [DayAgeMax],
                    [ChildPlaceID], [IsObligatory], [StayPay], [IsExporting], [AllowOverlap], [Status], [DocumentNo],
                    [Notes], [CreatedBy], [CreatedTerminal])
            VALUES (@ActionID, @ContractID,
                    ISNULL(@Order, (SELECT ISNULL(MAX(A.[Order]), 0) + 1 FROM [contract].[ContractActions] AS A
                                    WHERE A.[ContractID] = @ContractID AND A.[Active] = 1)),
                    @CategoryID, ISNULL(@ApplicationID, 14129), ISNULL(@AmountTypeID, 14041),
                    ISNULL(@AffectingID, 13975), ISNULL(@TakenID, 14309), NULLIF(@RelationID, 0),
                    NULLIF(@BoardID, 0), NULLIF(@OptionID, 0), NULLIF(@NoteID, 0), @Calculation,
                    ISNULL(@CalculationEx, @Calculation), @DateFrom, @DateTo, @SalesFrom, @SalesTo,
                    NULLIF(@Signed, @None), NULLIF(@Released, @None), IIF(@Status = 1, @Today, NULL),
                    NULLIF(@PaymentDate, @None), ISNULL(@PaymentRate, 0), ISNULL(@Amount, 0), ISNULL(@ChildAmount, 0),
                    ISNULL(@ChildAgeFrom, 0), ISNULL(@ChildAgeTo, 0), ISNULL(@DayAgeMin, 0), ISNULL(@DayAgeMax, 0),
                    NULLIF(@ChildPlaceID, 0), ISNULL(@IsObligatory, 0), ISNULL(@StayPay, ''), ISNULL(@IsExporting, 1),
                    ISNULL(@AllowOverlap, 0), ISNULL(@Status, 3), ISNULL(@DocumentNo, 0), ISNULL(@Notes, N''), @UserId,
                    @UserTerminal);

            INSERT INTO [contract].[ContractActionRooms] ([ActionID], [RoomID], [CreatedBy], [CreatedTerminal])
            SELECT @ActionID, X.[RoomID], @UserId, @UserTerminal
            FROM   [contract].[ContractRevisions] AS R
                   INNER JOIN [contract].[ContractRooms] AS X
                           ON  X.[RevisionID] = R.[RevisionID]
                           AND X.[Active] = 1
            WHERE  R.[ContractID] = @ContractID
            AND    R.[Active] = 1
            AND    @Rooms IS NULL
            GROUP BY X.[RoomID];

            INSERT INTO [contract].[ContractActionOperators]
                   ([ActionID], [OperatorID], [IsBuying], [IsSelling], [CreatedBy], [CreatedTerminal])
            SELECT @ActionID, X.[OperatorID], 1,
                   IIF(@CategoryID IN (14114, 14115, 14123, 22317) OR @RelationID IN (14050, 14051), 0, 1), @UserId,
                   @UserTerminal
            FROM   [contract].[ContractOperators]() AS X
            WHERE  X.[ContractID] = @ContractID
            AND    @Operators IS NULL;
        END
        ELSE
        BEGIN
            SET @RowVer = NULL;
            SELECT @RowVer = CONVERT(bigint, A.[Version])
            FROM   [contract].[ContractActions] AS A WITH (UPDLOCK, HOLDLOCK)
            WHERE  A.[ActionID] = @ActionID
            AND    A.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'UPDATE'
            UPDATE [contract].[ContractActions]
            SET    [Order]           = ISNULL(@Order, [Order]),
                   [ApplicationID]   = ISNULL(@ApplicationID, [ApplicationID]),
                   [AmountTypeID]    = ISNULL(@AmountTypeID, [AmountTypeID]),
                   [AffectingID]     = ISNULL(@AffectingID, [AffectingID]),
                   [TakenID]         = ISNULL(@TakenID, [TakenID]),
                   [RelationID]      = NULLIF(ISNULL(@RelationID, [RelationID]), 0),
                   [BoardID]         = NULLIF(ISNULL(@BoardID, [BoardID]), 0),
                   [OptionID]        = NULLIF(ISNULL(@OptionID, [OptionID]), 0),
                   [NoteID]          = NULLIF(ISNULL(@NoteID, [NoteID]), 0),
                   [Calculation]     = ISNULL(@Calculation, [Calculation]),
                   [CalculationEx]   = ISNULL(@CalculationEx, [CalculationEx]),
                   [DateFrom]        = ISNULL(@DateFrom, [DateFrom]),
                   [DateTo]          = ISNULL(@DateTo, [DateTo]),
                   [SalesFrom]       = ISNULL(@SalesFrom, [SalesFrom]),
                   [SalesTo]         = ISNULL(@SalesTo, [SalesTo]),
                   [Signed]          = NULLIF(ISNULL(@Signed, [Signed]), @None),
                   [Released]        = NULLIF(ISNULL(@Released, [Released]), @None),
                   [Confirmed]       = CASE WHEN @Status = 3 THEN NULL
                                            WHEN @Status = 1 AND [Status] <> 1 THEN @Today
                                            ELSE [Confirmed] END,
                   [PaymentDate]     = NULLIF(ISNULL(@PaymentDate, [PaymentDate]), @None),
                   [PaymentRate]     = ISNULL(@PaymentRate, [PaymentRate]),
                   [Amount]          = ISNULL(@Amount, [Amount]),
                   [ChildAmount]     = ISNULL(@ChildAmount, [ChildAmount]),
                   [ChildAgeFrom]    = ISNULL(@ChildAgeFrom, [ChildAgeFrom]),
                   [ChildAgeTo]      = ISNULL(@ChildAgeTo, [ChildAgeTo]),
                   [DayAgeMin]       = ISNULL(@DayAgeMin, [DayAgeMin]),
                   [DayAgeMax]       = ISNULL(@DayAgeMax, [DayAgeMax]),
                   [ChildPlaceID]    = NULLIF(ISNULL(@ChildPlaceID, [ChildPlaceID]), 0),
                   [IsObligatory]    = ISNULL(@IsObligatory, [IsObligatory]),
                   [StayPay]         = ISNULL(@StayPay, [StayPay]),
                   [IsExporting]     = ISNULL(@IsExporting, [IsExporting]),
                   [AllowOverlap]    = ISNULL(@AllowOverlap, [AllowOverlap]),
                   [Status]          = ISNULL(@Status, [Status]),
                   [DocumentNo]      = ISNULL(@DocumentNo, [DocumentNo]),
                   [Notes]           = ISNULL(@Notes, [Notes]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ActionID] = @ActionID;
        ELSE IF @Request = 'DELETE'
        BEGIN
            UPDATE [contract].[ContractActionRooms]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ActionID] = @ActionID
            AND    [Active] = 1;

            UPDATE [contract].[ContractActionOperators]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ActionID] = @ActionID
            AND    [Active] = 1;

            UPDATE [contract].[ContractActionPayments]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ActionID] = @ActionID
            AND    [Active] = 1;

            UPDATE [contract].[ContractActionCombos]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  (@ActionID IN ([ActionID], [OtherActionID]))
            AND    [Active] = 1;

            UPDATE [contract].[ContractActions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ActionID] = @ActionID
            AND    [Active] = 1;
        END;

        -- Uzun konaklama ve zorunlu ücret kuralsız olmaz; diğer türlerde kural yoktur.
        IF @Request <> 'DELETE'
           AND EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                       WHERE  A.[ActionID] = @ActionID
                       AND    CASE A.[CategoryID] WHEN 14106 THEN IIF(A.[RelationID] BETWEEN 13978 AND 13982, 1, 0)
                                                  WHEN 14117 THEN IIF(A.[RelationID] BETWEEN 14050 AND 14055, 1, 0)
                                                  ELSE IIF(A.[RelationID] IS NULL, 1, 0) END = 0)
            EXECUTE [system].[RaiseError] 400, 0, N'The relation does not fit the category of the action.';

        IF @Request <> 'DELETE' AND COALESCE(@Rooms, @Operators, @Payments, @Combos) IS NOT NULL
            EXECUTE [contract].[SetContractActionParts] @ActionID, @Rooms, @Operators, @Payments, @Combos, @UserId,
                                                        @UserTerminal;

        -- Kartın tarihi değişince operatörün kendi tarihiyle de ters düşebilir.
        IF @Request <> 'DELETE'
           AND EXISTS (SELECT 1
                       FROM   [contract].[ContractActions] AS A
                              INNER JOIN [contract].[ContractActionOperators] AS X
                                      ON  X.[ActionID] = A.[ActionID]
                                      AND X.[Active] = 1
                       WHERE  A.[ActionID] = @ActionID
                       AND    COALESCE(X.[DateFrom], X.[DateTo], X.[SalesFrom], X.[SalesTo]) IS NOT NULL
                       AND    (ISNULL(X.[DateFrom], A.[DateFrom]) > ISNULL(X.[DateTo], A.[DateTo])
                               OR ISNULL(X.[SalesFrom], A.[SalesFrom]) > ISNULL(X.[SalesTo], A.[SalesTo])))
           AND COALESCE(CONVERT(nvarchar(max), @DateFrom), CONVERT(nvarchar(max), @DateTo),
                        CONVERT(nvarchar(max), @SalesFrom), CONVERT(nvarchar(max), @SalesTo), @Operators) IS NOT NULL
            EXECUTE [system].[RaiseError] 400, 0, N'The start date cannot be after the end date.';

        -- Çakışmayı doğurabilecek bir alan değişmediyse bakılmaz: eskiden çakışarak gelen aksiyonun notu yazılabilir.
        IF @Request <> 'DELETE'
           AND (@Status IS NOT NULL OR @AllowOverlap IS NOT NULL OR @ApplicationID IS NOT NULL
                OR @RelationID IS NOT NULL OR @BoardID IS NOT NULL OR @OptionID IS NOT NULL
                OR COALESCE(@DateFrom, @DateTo, @SalesFrom, @SalesTo) IS NOT NULL
                OR COALESCE(@Rooms, @Operators) IS NOT NULL)
            EXECUTE [contract].[RequireNoActionConflict] @ActionID;

        COMMIT TRANSACTION;

        SELECT @ActionID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() = 547
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the action is not valid.';

        -- 241, 245, 8114: @Operators ya da @Payments içinde çözülemeyen tarih veya sayı.
        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115, 241, 245, 8114)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* @Request: CREATE (@ActionID + @RoomID: oda aksiyona dahil olur) | DELETE (oda çıkar). */
CREATE OR ALTER PROCEDURE [contract].[CrudContractActionRooms]
(
    @ActionRoomID int,
    @ActionID     int         = NULL,
    @RoomID       int         = NULL,
    @RowVersion   bigint      = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @ContractID int = NULL;
    DECLARE @CategoryID int = NULL;
    DECLARE @RowAction  int = NULL;
    DECLARE @RowVer     bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    IF @Request <> 'CREATE'
        SELECT @RowAction = X.[ActionID]
        FROM   [contract].[ContractActionRooms] AS X
        WHERE  X.[ActionRoomID] = @ActionRoomID
        AND    X.[Active] = 1;
    ELSE
        SET @RowAction = @ActionID;

    SELECT @ContractID = A.[ContractID],
           @CategoryID = A.[CategoryID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @RowAction
    AND    A.[Active] = 1;

    EXECUTE [contract].[RequireActionGrant] @UserId, @GrantLevel, @CategoryID;
    EXECUTE [contract].[RequireEntryOpen];

    IF @ContractID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF NOT EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                       WHERE A.[ActionID] = @RowAction AND A.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer = CONVERT(bigint, X.[Version])
            FROM   [contract].[ContractActionRooms] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[ActionRoomID] = @ActionRoomID
            AND    X.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1
                           FROM   [contract].[ContractRevisions] AS R
                                  INNER JOIN [contract].[ContractRooms] AS X
                                          ON  X.[RevisionID] = R.[RevisionID]
                                          AND X.[Active] = 1
                           WHERE  R.[ContractID] = @ContractID
                           AND    R.[Active] = 1
                           AND    X.[RoomID] = @RoomID)
                EXECUTE [system].[RaiseError] 400, 0, N'The room is not in this contract.';

            IF EXISTS (SELECT 1 FROM [contract].[ContractActionRooms] AS X
                       WHERE X.[ActionID] = @RowAction AND X.[RoomID] = @RoomID AND X.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The action already applies to this room.';

            SET @ActionRoomID = NEXT VALUE FOR [contract].[ActionRoomID];

            INSERT INTO [contract].[ContractActionRooms]
                   ([ActionRoomID], [ActionID], [RoomID], [CreatedBy], [CreatedTerminal])
            VALUES (@ActionRoomID, @RowAction, @RoomID, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            EXECUTE [system].[RaiseError] 422, 0, N'The room of an action cannot be changed.';
        ELSE
            UPDATE [contract].[ContractActionRooms]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ActionRoomID] = @ActionRoomID;

        IF @Request = 'CREATE'
            EXECUTE [contract].[RequireNoActionConflict] @RowAction;

        COMMIT TRANSACTION;

        SELECT @ActionRoomID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() = 547
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the action is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* @Request: CREATE (@ActionID + @OperatorID) | UPDATE | DELETE (operatör çıkar; ödeme satırları da silinir).
   UPDATE operatöre özel değerlerin (Amount, Calculation, CalculationEx, tarihler) hepsini yazar: NULL gelen ya da
   karttakiyle aynı olan değer karta bağlı kalır. IsBuying, IsSelling ve IsExporting'de NULL değişmez demektir. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractActionOperators]
(
    @ActionOperatorID int,
    @ActionID         int            = NULL,
    @OperatorID       int            = NULL,
    @IsBuying         tinyint        = NULL,
    @IsSelling        tinyint        = NULL,
    @IsExporting      tinyint        = NULL,
    @Amount           numeric(15, 2) = NULL,
    @Calculation      tinyint        = NULL,
    @CalculationEx    tinyint        = NULL,
    @DateFrom         date           = NULL,
    @DateTo           date           = NULL,
    @SalesFrom        date           = NULL,
    @SalesTo          date           = NULL,
    @RowVersion       bigint         = NULL,
    @UserId           int,
    @UserTerminal     varchar(60),
    @Request          varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @ContractID int = NULL;
    DECLARE @CategoryID int = NULL;
    DECLARE @RowAction  int = NULL;
    DECLARE @RowVer     bigint;
    DECLARE @Reversed   bit = 0;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    IF @Request <> 'CREATE'
        SELECT @RowAction = X.[ActionID]
        FROM   [contract].[ContractActionOperators] AS X
        WHERE  X.[ActionOperatorID] = @ActionOperatorID
        AND    X.[Active] = 1;
    ELSE
        SET @RowAction = @ActionID;

    SELECT @ContractID = A.[ContractID],
           @CategoryID = A.[CategoryID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @RowAction
    AND    A.[Active] = 1;

    EXECUTE [contract].[RequireActionGrant] @UserId, @GrantLevel, @CategoryID;
    EXECUTE [contract].[RequireEntryOpen];

    IF @ContractID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF NOT EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                       WHERE A.[ActionID] = @RowAction AND A.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer = CONVERT(bigint, X.[Version])
            FROM   [contract].[ContractActionOperators] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[ActionOperatorID] = @ActionOperatorID
            AND    X.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        -- Karttakiyle aynı değer yazılmaz: kart değişince operatör de değişir.
        SELECT @Amount        = NULLIF(@Amount, A.[Amount]),
               @Calculation   = NULLIF(@Calculation, A.[Calculation]),
               @CalculationEx = NULLIF(@CalculationEx, A.[CalculationEx]),
               @DateFrom      = NULLIF(@DateFrom, A.[DateFrom]),
               @DateTo        = NULLIF(@DateTo, A.[DateTo]),
               @SalesFrom     = NULLIF(@SalesFrom, A.[SalesFrom]),
               @SalesTo       = NULLIF(@SalesTo, A.[SalesTo]),
               @Reversed      = IIF(ISNULL(@DateFrom, A.[DateFrom]) > ISNULL(@DateTo, A.[DateTo])
                                    OR ISNULL(@SalesFrom, A.[SalesFrom]) > ISNULL(@SalesTo, A.[SalesTo]), 1, 0)
        FROM   [contract].[ContractActions] AS A
        WHERE  A.[ActionID] = @RowAction;

        IF @Reversed = 1 AND @Request <> 'DELETE'
            EXECUTE [system].[RaiseError] 400, 0, N'The start date cannot be after the end date.';

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [contract].[ContractOperators]() AS X
                           WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = @OperatorID)
                EXECUTE [system].[RaiseError] 400, 0, N'The operator does not use this contract.';

            IF EXISTS (SELECT 1 FROM [contract].[ContractActionOperators] AS X
                       WHERE X.[ActionID] = @RowAction AND X.[OperatorID] = @OperatorID AND X.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The action already applies to this operator.';

            SET @ActionOperatorID = NEXT VALUE FOR [contract].[ActionOperatorID];

            INSERT INTO [contract].[ContractActionOperators]
                   ([ActionOperatorID], [ActionID], [OperatorID], [IsBuying], [IsSelling], [IsExporting], [Amount],
                    [Calculation], [CalculationEx], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [CreatedBy],
                    [CreatedTerminal])
            VALUES (@ActionOperatorID, @RowAction, @OperatorID, ISNULL(@IsBuying, 1), ISNULL(@IsSelling, 1),
                    ISNULL(@IsExporting, 1), @Amount, @Calculation, @CalculationEx, @DateFrom, @DateTo, @SalesFrom,
                    @SalesTo, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [contract].[ContractActionOperators]
            SET    [IsBuying]        = ISNULL(@IsBuying, [IsBuying]),
                   [IsSelling]       = ISNULL(@IsSelling, [IsSelling]),
                   [IsExporting]     = ISNULL(@IsExporting, [IsExporting]),
                   [Amount]          = @Amount,
                   [Calculation]     = @Calculation,
                   [CalculationEx]   = @CalculationEx,
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [SalesFrom]       = @SalesFrom,
                   [SalesTo]         = @SalesTo,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ActionOperatorID] = @ActionOperatorID;
        ELSE
            UPDATE [contract].[ContractActionOperators]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ActionOperatorID] = @ActionOperatorID;

        IF @Request = 'DELETE'
            UPDATE P
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[ContractActionPayments] AS P
                   INNER JOIN [contract].[ContractActionOperators] AS X
                           ON  X.[ActionOperatorID] = @ActionOperatorID
                           AND X.[ActionID] = P.[ActionID]
                           AND X.[OperatorID] = P.[OperatorID]
            WHERE  P.[Active] = 1;

        IF @Request <> 'DELETE'
            EXECUTE [contract].[RequireNoActionConflict] @RowAction;

        COMMIT TRANSACTION;

        SELECT @ActionOperatorID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() = 547
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the action is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* @Request: CREATE (@ActionID + @OperatorID + @IsBuying: karttan farklı ödeme) | UPDATE | DELETE (karttaki değerlere
   döner). UPDATE dört değeri de yazar; NULL "karttaki değer" demektir. Yalnızca EB aksiyonlarında kullanılır. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractActionPayments]
(
    @ActionPaymentID int,
    @ActionID        int           = NULL,
    @OperatorID      int           = NULL,
    @IsBuying        tinyint       = NULL,
    @PaymentRate     numeric(6, 2) = NULL,
    @PaymentDate     date          = NULL,
    @ReportDate      date          = NULL,
    @StopDate        date          = NULL,
    @RowVersion      bigint        = NULL,
    @UserId          int,
    @UserTerminal    varchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @ContractID int = NULL;
    DECLARE @CategoryID int = NULL;
    DECLARE @RowAction  int = NULL;
    DECLARE @RowVer     bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    IF @Request <> 'CREATE'
        SELECT @RowAction = X.[ActionID]
        FROM   [contract].[ContractActionPayments] AS X
        WHERE  X.[ActionPaymentID] = @ActionPaymentID
        AND    X.[Active] = 1;
    ELSE
        SET @RowAction = @ActionID;

    SELECT @ContractID = A.[ContractID],
           @CategoryID = A.[CategoryID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @RowAction
    AND    A.[Active] = 1;

    EXECUTE [contract].[RequireActionGrant] @UserId, @GrantLevel, @CategoryID;
    EXECUTE [contract].[RequireEntryOpen];

    IF @ContractID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF NOT EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                       WHERE A.[ActionID] = @RowAction AND A.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer = CONVERT(bigint, X.[Version])
            FROM   [contract].[ContractActionPayments] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[ActionPaymentID] = @ActionPaymentID
            AND    X.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF @CategoryID NOT IN (14107, 14108)
                EXECUTE [system].[RaiseError] 422, 0, N'Payments are used only in early booking actions.';

            IF NOT EXISTS (SELECT 1 FROM [contract].[ContractActionOperators] AS X
                           WHERE X.[ActionID] = @RowAction AND X.[OperatorID] = @OperatorID AND X.[Active] = 1
                           AND   IIF(@IsBuying = 1, X.[IsBuying], X.[IsSelling]) = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The action does not apply to this operator.';

            IF EXISTS (SELECT 1 FROM [contract].[ContractActionPayments] AS X
                       WHERE X.[ActionID] = @RowAction AND X.[OperatorID] = @OperatorID
                       AND   X.[IsBuying] = ISNULL(@IsBuying, 0) AND X.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The operator already has its own payment.';

            SET @ActionPaymentID = NEXT VALUE FOR [contract].[ActionPaymentID];

            INSERT INTO [contract].[ContractActionPayments]
                   ([ActionPaymentID], [ActionID], [OperatorID], [IsBuying], [PaymentRate], [PaymentDate],
                    [ReportDate], [StopDate], [CreatedBy], [CreatedTerminal])
            VALUES (@ActionPaymentID, @RowAction, @OperatorID, ISNULL(@IsBuying, 0), @PaymentRate, @PaymentDate,
                    @ReportDate, @StopDate, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [contract].[ContractActionPayments]
            SET    [PaymentRate]     = @PaymentRate,
                   [PaymentDate]     = @PaymentDate,
                   [ReportDate]      = @ReportDate,
                   [StopDate]        = @StopDate,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ActionPaymentID] = @ActionPaymentID;
        ELSE
            UPDATE [contract].[ContractActionPayments]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ActionPaymentID] = @ActionPaymentID;

        COMMIT TRANSACTION;

        SELECT @ActionPaymentID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() = 547
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the action is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* @Request: CREATE (@ActionID ile @OtherActionID birlikte kullanılamaz; sırası önemsizdir) | DELETE (birleşir). */
CREATE OR ALTER PROCEDURE [contract].[CrudContractActionCombos]
(
    @ActionComboID int,
    @ActionID      int         = NULL,
    @OtherActionID int         = NULL,
    @RowVersion    bigint      = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @ContractID int = NULL;
    DECLARE @CategoryID int = NULL;
    DECLARE @RowAction  int = NULL;
    DECLARE @RowVer     bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    IF @Request <> 'CREATE'
        SELECT @RowAction = X.[ActionID]
        FROM   [contract].[ContractActionCombos] AS X
        WHERE  X.[ActionComboID] = @ActionComboID
        AND    X.[Active] = 1;
    ELSE
        SET @RowAction = @ActionID;

    SELECT @ContractID = A.[ContractID],
           @CategoryID = A.[CategoryID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @RowAction
    AND    A.[Active] = 1;

    EXECUTE [contract].[RequireActionGrant] @UserId, @GrantLevel, @CategoryID;
    EXECUTE [contract].[RequireEntryOpen];

    IF @ContractID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF NOT EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                       WHERE A.[ActionID] = @RowAction AND A.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer = CONVERT(bigint, X.[Version])
            FROM   [contract].[ContractActionCombos] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[ActionComboID] = @ActionComboID
            AND    X.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF @OtherActionID = @RowAction
               OR NOT EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                              WHERE A.[ActionID] = @OtherActionID AND A.[ContractID] = @ContractID AND A.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The other action must be in the same contract.';

            IF EXISTS (SELECT 1 FROM [contract].[ContractActionCombos] AS X
                       WHERE X.[ActionID] = IIF(@RowAction < @OtherActionID, @RowAction, @OtherActionID)
                       AND   X.[OtherActionID] = IIF(@RowAction < @OtherActionID, @OtherActionID, @RowAction)
                       AND   X.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'These actions are already marked as not combinable.';

            SET @ActionComboID = NEXT VALUE FOR [contract].[ActionComboID];

            INSERT INTO [contract].[ContractActionCombos]
                   ([ActionComboID], [ActionID], [OtherActionID], [CreatedBy], [CreatedTerminal])
            VALUES (@ActionComboID, IIF(@RowAction < @OtherActionID, @RowAction, @OtherActionID),
                    IIF(@RowAction < @OtherActionID, @OtherActionID, @RowAction), @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            EXECUTE [system].[RaiseError] 422, 0, N'The actions of a pair cannot be changed.';
        ELSE
            UPDATE [contract].[ContractActionCombos]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ActionComboID] = @ActionComboID;

        COMMIT TRANSACTION;

        SELECT @ActionComboID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() = 547
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the action is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO
