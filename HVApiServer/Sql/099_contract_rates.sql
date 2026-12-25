/* ============================================================================
   HappyVerse - Otel kontratları, 3. aşama: fiyatlar ve fiyat hesabı (form 10243 Contract Rates; 25.12.2026)
   Tekrar çalıştırılabilir. Önce 096 (bu aşamayla değişen hali) çalışmış olmalıdır; ardından R001 çalışır.

   Tablolar: [contract].[ContractRates]      oda x dönem fiyatı
             [contract].[ContractRatePaxes]  kombinasyon x dönem: yalnızca hesaptan ayrılan çarpan ve fiyat
   Hesap   : eski sistemle (tspServiceOfRates, tspBaseValues) aynı sonucu verir.
             - [UnitRate] = formül([BaseRate]). Formül: dönemin [BaseFormula]'sı, NULL ise odanınki. Her işlemden sonra
               iki ondalığa yuvarlanır. [BaseRate] <= 0 ise [UnitRate] 0'dır; 0 fiyat yok demektir.
             - Bazı bu oda olan odalarda [BaseRate] = bu odanın [UnitRate]'i; zincir sonuna kadar yeniden hesaplanır.
             - Yetişkin fiyatı = [UnitRate] x yetişkin çarpanı, çocuk fiyatı = [UnitRate] x çocuk çarpanı (üç ondalık).
               Saklanmaz, [contract].[RoomPrices] hesaplar. Çarpan kombinasyondan (096) gelir; [ContractRatePaxes]
               dönemde farklı olan çarpanı ve elle yazılan fiyatı tutar.
             - Birim fiyat değişince o hücrelerdeki elle yazılmış fiyatlar kalkar, çarpanlar kalır.
             - Başka dönemin fiyatını kullanan dönemin (MainPeriodID) kendi satırı kullanılmaz.
   Numaralar: eski sistemden gelen satır eski numarasını (RatesID) korur; yenisi 10.000.001'den başlar.
   Kayıt   : 'ContractEntryOpen' = 0 iken Crud yordamları 422 döner (093).
   Yetki   : [contract].[RequireContractRowGrant]; yazma 10243, okuma kontrat formlarından biri.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[RateID]'))
    CREATE SEQUENCE [contract].[RateID] AS int START WITH 10000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[RatePaxID]'))
    CREATE SEQUENCE [contract].[RatePaxID] AS int START WITH 10000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[contract].[ContractRates]', N'U') IS NULL
    CREATE TABLE [contract].[ContractRates]
    (
        [RateID]           int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[RateID]),
        [ContractRoomID]   int            NOT NULL,
        [PeriodID]         int            NOT NULL,
        [BaseRate]         numeric(15, 2) NOT NULL DEFAULT ((0)),   -- yazılan fiyat ya da baz odanın birim fiyatı
        [BaseFormula]      varchar(20)    NULL,      -- NULL: odanın formülü; '': bu dönemde formül yok
        [UnitRate]         numeric(15, 2) NOT NULL DEFAULT ((0)),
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
        CONSTRAINT [PK_contract_ContractRates] PRIMARY KEY CLUSTERED ([RateID]),
        CONSTRAINT [FK_contract_ContractRates_Rooms] FOREIGN KEY ([ContractRoomID])
            REFERENCES [contract].[ContractRooms] ([ContractRoomID]),
        CONSTRAINT [FK_contract_ContractRates_Periods] FOREIGN KEY ([PeriodID])
            REFERENCES [contract].[ContractPeriods] ([PeriodID]),
        CONSTRAINT [CK_contract_ContractRates_Values] CHECK ([BaseRate] >= 0 AND [UnitRate] >= 0),
        INDEX [UX_contract_ContractRates_Cell] UNIQUE ([ContractRoomID], [PeriodID])
            INCLUDE ([BaseRate], [BaseFormula], [UnitRate]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractRates_Period] ([PeriodID], [ContractRoomID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractRatesHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractRatePaxes]', N'U') IS NULL
    CREATE TABLE [contract].[ContractRatePaxes]
    (
        [RatePaxID]        int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[RatePaxID]),
        [ContractPaxID]    int            NOT NULL,
        [PeriodID]         int            NOT NULL,
        [AdultMultiply]    numeric(8, 3)  NULL,      -- NULL: kombinasyonun çarpanı
        [ChildMultiply]    numeric(7, 3)  NULL,
        [AdultRate]        numeric(15, 3) NULL,      -- NULL: hesaplanan fiyat
        [ChildRate]        numeric(15, 3) NULL,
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
        CONSTRAINT [PK_contract_ContractRatePaxes] PRIMARY KEY CLUSTERED ([RatePaxID]),
        CONSTRAINT [FK_contract_ContractRatePaxes_Paxes] FOREIGN KEY ([ContractPaxID])
            REFERENCES [contract].[ContractRoomPaxes] ([ContractPaxID]),
        CONSTRAINT [FK_contract_ContractRatePaxes_Periods] FOREIGN KEY ([PeriodID])
            REFERENCES [contract].[ContractPeriods] ([PeriodID]),
        CONSTRAINT [CK_contract_ContractRatePaxes_Values]
            CHECK ([AdultMultiply] >= 0 AND [ChildMultiply] >= 0 AND [AdultRate] >= 0 AND [ChildRate] >= 0),
        CONSTRAINT [CK_contract_ContractRatePaxes_NotEmpty]
            CHECK ([Active] <> 1 OR COALESCE([AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate]) IS NOT NULL),
        INDEX [UX_contract_ContractRatePaxes_Cell] UNIQUE ([ContractPaxID], [PeriodID])
            INCLUDE ([AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractRatePaxes_Period] ([PeriodID], [ContractPaxID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractRatePaxesHistory]));
GO

/* Formülün fiyata uygulanması. Her işlemden sonra iki ondalığa yuvarlanır; *0 ve geçersiz formül yok sayılır. */
CREATE OR ALTER FUNCTION [contract].[ApplyFormula]
(
    @BaseRate numeric(15, 2),
    @Formula  varchar(20)
)
RETURNS numeric(15, 2)
AS
BEGIN
    DECLARE @Rate numeric(15, 2) = @BaseRate;

    IF ISNULL(@BaseRate, 0) <= 0
        RETURN 0;

    IF ISNULL(@Formula, '') = ''
        RETURN @BaseRate;

    SELECT @Rate = CONVERT(numeric(15, 2),
                       CASE F.[Sign2] WHEN '+' THEN S.[Rate] + F.[Number2]
                                      WHEN '-' THEN S.[Rate] - F.[Number2]
                                      WHEN '*' THEN S.[Rate] * ISNULL(NULLIF(F.[Number2], 0), 1)
                                      ELSE S.[Rate] END)
    FROM   [contract].[FormulaParts](@Formula) AS F
           CROSS APPLY (SELECT CONVERT(numeric(15, 2),
                                   CASE F.[Sign1] WHEN '+' THEN @BaseRate + F.[Number1]
                                                  WHEN '-' THEN @BaseRate - F.[Number1]
                                                  WHEN '*' THEN @BaseRate * ISNULL(NULLIF(F.[Number1], 0), 1)
                                                  ELSE @BaseRate END) AS [Rate]) AS S
    WHERE  F.[IsValid] = 1
    AND    F.[Clean] <> '';

    RETURN @Rate;
END
GO

/* Revizyonun bütün fiyatları: oda x dönem x kombinasyon. Satışa kapalı kombinasyon da gelir ([IsOpen]).
   [PricePeriodID] fiyatın alındığı dönemdir. Fiyatı girilmemiş hücrede [UnitRate] 0'dır. */
CREATE OR ALTER FUNCTION [contract].[RoomPrices]
(
    @RevisionID int
)
RETURNS TABLE
AS
RETURN
    SELECT X.[ContractRoomID], X.[RoomID], P.[PeriodID], P.[DateFrom], P.[DateTo], N.[PricePeriodID],
           K.[ContractPaxID], K.[PaxOrder], K.[Adult], K.[Child], K.[IsOpen], K.[IsVisible], M.[UnitRate],
           M.[AdultMultiply], M.[ChildMultiply], V.[AdultRate], V.[ChildRate],
           CONVERT(numeric(15, 3), V.[AdultRate] + V.[ChildRate]) AS [TotalRate],
           ISNULL(E.[RatePaxID], 0) AS [RatePaxID],
           CONVERT(tinyint, IIF(E.[AdultMultiply] IS NULL AND E.[ChildMultiply] IS NULL, 0, 1)) AS [IsOwnMultiply],
           CONVERT(tinyint, IIF(E.[AdultRate] IS NULL AND E.[ChildRate] IS NULL, 0, 1)) AS [IsManual],
           ISNULL(CONVERT(bigint, E.[Version]), 0) AS [RowVersion]
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON  P.[RevisionID] = X.[RevisionID]
                   AND P.[Active] = 1
           CROSS APPLY (SELECT ISNULL(P.[MainPeriodID], P.[PeriodID]) AS [PricePeriodID]) AS N
           INNER JOIN [contract].[ContractRoomPaxes] AS K
                   ON  K.[ContractRoomID] = X.[ContractRoomID]
                   AND K.[Active] = 1
           LEFT JOIN [contract].[ContractRates] AS T
                  ON  T.[ContractRoomID] = X.[ContractRoomID]
                  AND T.[PeriodID] = N.[PricePeriodID]
                  AND T.[Active] = 1
           LEFT JOIN [contract].[ContractRatePaxes] AS E
                  ON  E.[ContractPaxID] = K.[ContractPaxID]
                  AND E.[PeriodID] = N.[PricePeriodID]
                  AND E.[Active] = 1
           CROSS APPLY (SELECT ISNULL(T.[UnitRate], 0) AS [UnitRate],
                               ISNULL(E.[AdultMultiply], K.[AdultMultiply]) AS [AdultMultiply],
                               ISNULL(E.[ChildMultiply], K.[ChildMultiply]) AS [ChildMultiply]) AS M
           CROSS APPLY (SELECT ISNULL(E.[AdultRate], CONVERT(numeric(15, 3), M.[UnitRate] * M.[AdultMultiply]))
                                   AS [AdultRate],
                               ISNULL(E.[ChildRate], CONVERT(numeric(15, 3), M.[UnitRate] * M.[ChildMultiply]))
                                   AS [ChildRate]) AS V
    WHERE  X.[RevisionID] = @RevisionID
    AND    X.[Active] = 1;
GO

/* Odanın birim fiyatını ve bazı bu oda olan odaların fiyatlarını yeniden hesaplar. İç yordam.
   @PeriodID NULL ise kendi fiyatı olan bütün dönemler: yalnızca birim fiyatı değişen dönemde diğer odalara geçilir.
   @FromBase = 1 ise odanın [BaseRate]'i baz odasının fiyatından alınır. */
CREATE OR ALTER PROCEDURE [contract].[RecalcContractRates]
(
    @ContractRoomID int,
    @PeriodID       int,
    @FromBase       bit,
    @UserId         int,
    @UserTerminal   varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RevisionID int = (SELECT X.[RevisionID] FROM [contract].[ContractRooms] AS X
                               WHERE X.[ContractRoomID] = @ContractRoomID);

    CREATE TABLE #Cells
    (
        [PeriodID]       int            NOT NULL,
        [RoomID]         int            NOT NULL,
        [ContractRoomID] int            NOT NULL,
        [BaseRoomID]     int            NULL,
        [Formula]        varchar(20)    NOT NULL,
        [BaseRate]       numeric(15, 2) NOT NULL,
        [UnitRate]       numeric(15, 2) NOT NULL,
        PRIMARY KEY ([PeriodID], [RoomID]),
        INDEX [IX_Cells_Base] ([PeriodID], [BaseRoomID])
    );

    INSERT INTO #Cells ([PeriodID], [RoomID], [ContractRoomID], [BaseRoomID], [Formula], [BaseRate], [UnitRate])
    SELECT P.[PeriodID], X.[RoomID], X.[ContractRoomID], X.[BaseRoomID], ISNULL(T.[BaseFormula], X.[BaseFormula]),
           ISNULL(T.[BaseRate], 0), ISNULL(T.[UnitRate], 0)
    FROM   [contract].[ContractPeriods] AS P
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[RevisionID] = P.[RevisionID]
                   AND X.[Active] = 1
           LEFT JOIN [contract].[ContractRates] AS T
                  ON  T.[ContractRoomID] = X.[ContractRoomID]
                  AND T.[PeriodID] = P.[PeriodID]
                  AND T.[Active] = 1
    WHERE  P.[RevisionID] = @RevisionID
    AND    P.[Active] = 1
    AND    P.[MainPeriodID] IS NULL
    AND    (@PeriodID IS NULL OR P.[PeriodID] = @PeriodID);

    CREATE TABLE #Rates
    (
        [ContractRoomID] int            NOT NULL,
        [PeriodID]       int            NOT NULL,
        [BaseRate]       numeric(15, 2) NOT NULL,
        [UnitRate]       numeric(15, 2) NOT NULL,
        PRIMARY KEY ([ContractRoomID], [PeriodID])
    );

    WITH Chain AS
    (
        SELECT C.[PeriodID], C.[RoomID], C.[ContractRoomID], B.[BaseRate], U.[UnitRate],
               CONVERT(bit, IIF(@PeriodID IS NOT NULL OR U.[UnitRate] <> C.[UnitRate], 1, 0)) AS [Next],
               CONVERT(varchar(900), CONCAT('/', C.[RoomID], '/')) AS [Path]
        FROM   #Cells AS C
               LEFT JOIN #Cells AS M
                      ON  M.[PeriodID] = C.[PeriodID]
                      AND M.[RoomID] = C.[BaseRoomID]
               CROSS APPLY (SELECT IIF(@FromBase = 1 AND M.[RoomID] IS NOT NULL, M.[UnitRate], C.[BaseRate])
                                       AS [BaseRate]) AS B
               CROSS APPLY (SELECT [contract].[ApplyFormula](B.[BaseRate], C.[Formula]) AS [UnitRate]) AS U
        WHERE  C.[ContractRoomID] = @ContractRoomID
        UNION ALL
        SELECT C.[PeriodID], C.[RoomID], C.[ContractRoomID], H.[UnitRate],
               [contract].[ApplyFormula](H.[UnitRate], C.[Formula]), H.[Next],
               CONVERT(varchar(900), CONCAT(H.[Path], C.[RoomID], '/'))
        FROM   Chain AS H
               INNER JOIN #Cells AS C
                       ON  C.[PeriodID] = H.[PeriodID]
                       AND C.[BaseRoomID] = H.[RoomID]
        WHERE  H.[Next] = 1
        AND    H.[Path] NOT LIKE CONCAT('%/', C.[RoomID], '/%')
    )
    INSERT INTO #Rates ([ContractRoomID], [PeriodID], [BaseRate], [UnitRate])
    SELECT H.[ContractRoomID], H.[PeriodID], H.[BaseRate], H.[UnitRate]
    FROM   Chain AS H;

    IF EXISTS (SELECT 1 FROM #Rates AS S WHERE S.[UnitRate] < 0)
        EXECUTE [system].[RaiseError] 422, 0, N'The formula gives a negative price for one of the rooms.';

    -- Birim fiyatı değişen hücrede elle yazılmış fiyat kalmaz.
    SELECT E.[RatePaxID], CONVERT(bit, IIF(E.[AdultMultiply] IS NULL AND E.[ChildMultiply] IS NULL, 1, 0)) AS [Closing]
    INTO   #Manual
    FROM   #Rates AS S
           INNER JOIN #Cells AS C
                   ON  C.[PeriodID] = S.[PeriodID]
                   AND C.[ContractRoomID] = S.[ContractRoomID]
           INNER JOIN [contract].[ContractRoomPaxes] AS K
                   ON K.[ContractRoomID] = S.[ContractRoomID]
           INNER JOIN [contract].[ContractRatePaxes] AS E
                   ON  E.[ContractPaxID] = K.[ContractPaxID]
                   AND E.[PeriodID] = S.[PeriodID]
                   AND E.[Active] = 1
    WHERE  C.[UnitRate] <> S.[UnitRate]
    AND    (E.[AdultRate] IS NOT NULL OR E.[ChildRate] IS NOT NULL);

    UPDATE E
    SET    [AdultRate]       = NULL,
           [ChildRate]       = NULL,
           [Active]          = IIF(M.[Closing] = 1, 9, 1),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRatePaxes] AS E
           INNER JOIN #Manual AS M
                   ON M.[RatePaxID] = E.[RatePaxID];

    UPDATE T
    SET    [BaseRate]        = S.[BaseRate],
           [UnitRate]        = S.[UnitRate],
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRates] AS T
           INNER JOIN #Rates AS S
                   ON  S.[ContractRoomID] = T.[ContractRoomID]
                   AND S.[PeriodID] = T.[PeriodID]
    WHERE  T.[Active] = 1
    AND    (T.[BaseRate] <> S.[BaseRate] OR T.[UnitRate] <> S.[UnitRate]);

    INSERT INTO [contract].[ContractRates]
           ([ContractRoomID], [PeriodID], [BaseRate], [UnitRate], [CreatedBy], [CreatedTerminal])
    SELECT S.[ContractRoomID], S.[PeriodID], S.[BaseRate], S.[UnitRate], @UserId, @UserTerminal
    FROM   #Rates AS S
    WHERE  S.[BaseRate] > 0
    AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRates] AS T
                       WHERE T.[ContractRoomID] = S.[ContractRoomID] AND T.[PeriodID] = S.[PeriodID]
                       AND   T.[Active] = 1);
END
GO

/* Odanın formülü ya da baz odası değişince fiyatları (096 CrudContractRooms çağırır). Yeni formül bütün dönemlerde
   geçerli olur: dönemlerin kendi formülleri kalkar. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[SetRoomFormula]
(
    @ContractRoomID int,
    @NewFormula     bit,
    @NewBase        bit,
    @UserId         int,
    @UserTerminal   varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @NewFormula = 1
        UPDATE [contract].[ContractRates]
        SET    [BaseFormula]     = NULL,
               [UpdatedBy]       = @UserId,
               [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt]       = SYSUTCDATETIME()
        WHERE  [ContractRoomID] = @ContractRoomID
        AND    [Active] = 1
        AND    [BaseFormula] IS NOT NULL;

    EXECUTE [contract].[RecalcContractRates] @ContractRoomID, NULL, @NewBase, @UserId, @UserTerminal;
END
GO

/* Bir dönemin fiyatlarını aynı revizyonun başka dönemine kopyalar; hedefin eski satırları kapanır. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[CopyPeriodRates]
(
    @SourceID     int,
    @PeriodID     int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [contract].[ContractRates]
    SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    WHERE  [PeriodID] = @PeriodID
    AND    [Active] = 1;

    UPDATE [contract].[ContractRatePaxes]
    SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    WHERE  [PeriodID] = @PeriodID
    AND    [Active] = 1;

    INSERT INTO [contract].[ContractRates]
           ([ContractRoomID], [PeriodID], [BaseRate], [BaseFormula], [UnitRate], [CreatedBy], [CreatedTerminal])
    SELECT T.[ContractRoomID], @PeriodID, T.[BaseRate], T.[BaseFormula], T.[UnitRate], @UserId, @UserTerminal
    FROM   [contract].[ContractRates] AS T
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[ContractRoomID] = T.[ContractRoomID]
                   AND X.[Active] = 1
    WHERE  T.[PeriodID] = @SourceID
    AND    T.[Active] = 1;

    INSERT INTO [contract].[ContractRatePaxes]
           ([ContractPaxID], [PeriodID], [AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate], [CreatedBy],
            [CreatedTerminal])
    SELECT E.[ContractPaxID], @PeriodID, E.[AdultMultiply], E.[ChildMultiply], E.[AdultRate], E.[ChildRate], @UserId,
           @UserTerminal
    FROM   [contract].[ContractRatePaxes] AS E
           INNER JOIN [contract].[ContractRoomPaxes] AS K
                   ON  K.[ContractPaxID] = E.[ContractPaxID]
                   AND K.[Active] = 1
    WHERE  E.[PeriodID] = @SourceID
    AND    E.[Active] = 1;
END
GO

/* Yeni revizyona önceki revizyonun fiyatları. İç yordam: yalnızca [contract].[CopyRevisionRows] (096) çağırır ve
   onun #Periods tablosunu (yeni dönem, eski dönem, fiyatın alındığı eski dönem) okur. */
CREATE OR ALTER PROCEDURE [contract].[CopyRevisionRates]
(
    @SourceID     int,
    @RevisionID   int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [contract].[ContractRates]
           ([ContractRoomID], [PeriodID], [BaseRate], [BaseFormula], [UnitRate], [CreatedBy], [CreatedTerminal])
    SELECT N.[ContractRoomID], P.[PeriodID], T.[BaseRate], T.[BaseFormula], T.[UnitRate], @UserId, @UserTerminal
    FROM   #Periods AS M
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON  P.[PeriodID] = M.[NewID]
                   AND P.[MainPeriodID] IS NULL
                   AND P.[Active] = 1
           INNER JOIN [contract].[ContractRates] AS T
                   ON  T.[PeriodID] = M.[GroupID]
                   AND T.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[ContractRoomID] = T.[ContractRoomID]
                   AND X.[RevisionID] = @SourceID
                   AND X.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS N
                   ON  N.[RevisionID] = @RevisionID
                   AND N.[RoomID] = X.[RoomID]
                   AND N.[Active] = 1;

    INSERT INTO [contract].[ContractRatePaxes]
           ([ContractPaxID], [PeriodID], [AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate], [CreatedBy],
            [CreatedTerminal])
    SELECT L.[ContractPaxID], P.[PeriodID], E.[AdultMultiply], E.[ChildMultiply], E.[AdultRate], E.[ChildRate],
           @UserId, @UserTerminal
    FROM   #Periods AS M
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON  P.[PeriodID] = M.[NewID]
                   AND P.[MainPeriodID] IS NULL
                   AND P.[Active] = 1
           INNER JOIN [contract].[ContractRatePaxes] AS E
                   ON  E.[PeriodID] = M.[GroupID]
                   AND E.[Active] = 1
           INNER JOIN [contract].[ContractRoomPaxes] AS K
                   ON  K.[ContractPaxID] = E.[ContractPaxID]
                   AND K.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[ContractRoomID] = K.[ContractRoomID]
                   AND X.[RevisionID] = @SourceID
                   AND X.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS N
                   ON  N.[RevisionID] = @RevisionID
                   AND N.[RoomID] = X.[RoomID]
                   AND N.[Active] = 1
           INNER JOIN [contract].[ContractRoomPaxes] AS L
                   ON  L.[ContractRoomID] = N.[ContractRoomID]
                   AND L.[PaxOrder] = K.[PaxOrder]
                   AND L.[Active] = 1;
END
GO

/* Fiyat tablosu: revizyonun odaları x kendi fiyatı olan dönemleri. Fiyatı girilmemiş hücre de gelir (RateID 0);
   o hücre CREATE ile yazılır. BaseFormula geçerli formüldür; IsOwnFormula 1 ise yalnızca o dönemindir. */
CREATE OR ALTER PROCEDURE [contract].[GetContractRatesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @RevisionID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractRates';

    SELECT ISNULL(T.[RateID], 0) AS [RateID], R.[RevisionID], R.[RevisionNo], X.[ContractRoomID], X.[RoomID],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName], X.[Order], X.[ContractCode],
           ISNULL(X.[BaseRoomID], 0) AS [BaseRoomID], ISNULL(B.[ContractCode], '') AS [BaseCode],
           X.[BaseFormula] AS [RoomFormula], P.[PeriodID], C.[Code], P.[DateFrom], P.[DateTo],
           ISNULL(T.[BaseRate], 0) AS [BaseRate], ISNULL(T.[BaseFormula], X.[BaseFormula]) AS [BaseFormula],
           CONVERT(tinyint, IIF(T.[BaseFormula] IS NULL, 0, 1)) AS [IsOwnFormula],
           ISNULL(T.[UnitRate], 0) AS [UnitRate], ISNULL(CONVERT(bigint, T.[Version]), 0) AS [RowVersion]
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[RevisionID] = R.[RevisionID]
                   AND X.[Active] = 1
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON  P.[RevisionID] = R.[RevisionID]
                   AND P.[Active] = 1
                   AND P.[MainPeriodID] IS NULL
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = X.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS N
           LEFT JOIN [contract].[PeriodCodes](@ContractID) AS C
                  ON C.[PeriodID] = P.[PeriodID]
           LEFT JOIN [contract].[ContractRooms] AS B
                  ON  B.[RevisionID] = X.[RevisionID]
                  AND B.[RoomID] = X.[BaseRoomID]
                  AND B.[Active] = 1
           LEFT JOIN [contract].[ContractRates] AS T
                  ON  T.[ContractRoomID] = X.[ContractRoomID]
                  AND T.[PeriodID] = P.[PeriodID]
                  AND T.[Active] = 1
    WHERE  R.[ContractID] = @ContractID
    AND    R.[Active] = 1
    AND    (ISNULL(@RevisionID, 0) <= 0 OR R.[RevisionID] = @RevisionID)
    ORDER BY R.[RevisionNo], X.[Order], X.[ContractRoomID], P.[DateFrom], P.[PeriodID];
END
GO

/* @Request: CREATE | UPDATE. Hücre @ContractRoomID + @PeriodID'dir; fiyatı olmayan hücre CREATE ile açılır. Fiyatı
   kaldırmak için @BaseRate 0 yazılır, satır silinmez (422). NULL gelen alan değişmez. Birim fiyat ve bazı bu oda olan
   odaların aynı dönemdeki fiyatları yeniden hesaplanır.
   @BaseFormula yalnızca bu dönem içindir; odanın formülüyle aynıysa dönem odanın formülüne döner. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractRates]
(
    @RateID         int,
    @ContractRoomID int            = NULL,
    @PeriodID       int            = NULL,
    @BaseRate       numeric(15, 2) = NULL,
    @BaseFormula    varchar(20)    = NULL,
    @RowVersion     bigint         = NULL,
    @UserId         int,
    @UserTerminal   varchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel  int;
    DECLARE @ContractID  int = NULL;
    DECLARE @RevisionID  int = NULL;
    DECLARE @RoomFormula varchar(20);
    DECLARE @RowVer      bigint = NULL;
    DECLARE @FromBase    bit = 0;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 422, 0, N'A price is not deleted; enter 0 instead.';

    EXECUTE [contract].[RequireContractRowGrant] @UserId, @GrantLevel, 'ContractRates';
    EXECUTE [contract].[RequireEntryOpen];

    IF @BaseRate < 0
        EXECUTE [system].[RaiseError] 400, 0, N'The price cannot be negative.';

    IF EXISTS (SELECT 1 FROM [contract].[FormulaParts](@BaseFormula) AS F WHERE F.[IsValid] = 0 OR F.[IsLong] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The price formula is not valid. Example: *1.25 or +5';

    IF @BaseFormula IS NOT NULL
        SET @BaseFormula = (SELECT F.[Clean] FROM [contract].[FormulaParts](@BaseFormula) AS F);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request = 'UPDATE'
        BEGIN
            SELECT @ContractRoomID = NULL, @PeriodID = NULL;
            SELECT @ContractRoomID = T.[ContractRoomID],
                   @PeriodID       = T.[PeriodID]
            FROM   [contract].[ContractRates] AS T
            WHERE  T.[RateID] = @RateID
            AND    T.[Active] = 1;
        END;

        SELECT @ContractID = R.[ContractID],
               @RevisionID = R.[RevisionID]
        FROM   [contract].[ContractRooms] AS X
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[RevisionID] = X.[RevisionID]
                       AND R.[Active] = 1
        WHERE  X.[ContractRoomID] = @ContractRoomID
        AND    X.[Active] = 1;

        IF @ContractID IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                       WHERE P.[PeriodID] = @PeriodID AND P.[RevisionID] = @RevisionID AND P.[Active] = 1
                       AND   P.[MainPeriodID] IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'Prices are entered for a period that has its own prices.';

        SELECT @RoomFormula = X.[BaseFormula]
        FROM   [contract].[ContractRooms] AS X
        WHERE  X.[ContractRoomID] = @ContractRoomID;

        IF @Request = 'CREATE'
        BEGIN
            IF EXISTS (SELECT 1 FROM [contract].[ContractRates] AS T
                       WHERE T.[ContractRoomID] = @ContractRoomID AND T.[PeriodID] = @PeriodID AND T.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The price was entered by another user. Reload it.';

            SET @RateID   = NEXT VALUE FOR [contract].[RateID];
            SET @FromBase = IIF(@BaseRate IS NULL, 1, 0);

            INSERT INTO [contract].[ContractRates]
                   ([RateID], [ContractRoomID], [PeriodID], [BaseRate], [BaseFormula], [CreatedBy], [CreatedTerminal])
            VALUES (@RateID, @ContractRoomID, @PeriodID, ISNULL(@BaseRate, 0), NULLIF(@BaseFormula, @RoomFormula),
                    @UserId, @UserTerminal);
        END
        ELSE
        BEGIN
            SELECT @RowVer = CONVERT(bigint, T.[Version])
            FROM   [contract].[ContractRates] AS T WITH (UPDLOCK, HOLDLOCK)
            WHERE  T.[RateID] = @RateID
            AND    T.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            UPDATE [contract].[ContractRates]
            SET    [BaseRate]        = ISNULL(@BaseRate, [BaseRate]),
                   [BaseFormula]     = IIF(@BaseFormula IS NULL, [BaseFormula], NULLIF(@BaseFormula, @RoomFormula)),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [RateID] = @RateID;
        END;

        EXECUTE [contract].[RecalcContractRates] @ContractRoomID, @PeriodID, @FromBase, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @RateID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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

/* Odanın kombinasyonları x kendi fiyatı olan dönemler: çarpanlar ve fiyatlar. RatePaxID 0 ise hücre tamamen hesaptan
   gelir ve değişiklik CREATE ile yazılır. RoomAdultMultiply ve RoomChildMultiply kombinasyonun kendi çarpanlarıdır. */
CREATE OR ALTER PROCEDURE [contract].[GetContractRatePaxesList]
(
    @UserId         int,
    @Language       varchar(3) = 'EN',
    @ContractRoomID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RevisionID int = NULL;
    DECLARE @ContractID int = NULL;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractRates';

    SELECT @RevisionID = R.[RevisionID],
           @ContractID = R.[ContractID]
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[RevisionID] = X.[RevisionID]
                   AND R.[Active] = 1
    WHERE  X.[ContractRoomID] = @ContractRoomID;

    SELECT V.[RatePaxID], V.[ContractPaxID], V.[ContractRoomID], V.[PaxOrder], V.[Adult], V.[Child],
           ISNULL(D.[ChildText], N'') AS [ChildText], V.[IsOpen], V.[IsVisible], V.[PeriodID], C.[Code], V.[DateFrom],
           V.[DateTo], V.[UnitRate], K.[AdultMultiply] AS [RoomAdultMultiply], K.[ChildMultiply] AS [RoomChildMultiply],
           V.[AdultMultiply], V.[ChildMultiply], V.[AdultRate], V.[ChildRate], V.[TotalRate], V.[IsOwnMultiply],
           V.[IsManual], V.[RowVersion]
    FROM   [contract].[RoomPrices](@RevisionID) AS V
           INNER JOIN [contract].[ContractRoomPaxes] AS K
                   ON K.[ContractPaxID] = V.[ContractPaxID]
           LEFT JOIN [contract].[PeriodCodes](@ContractID) AS C
                  ON C.[PeriodID] = V.[PeriodID]
           OUTER APPLY (SELECT STRING_AGG(CONCAT(B.[F], '-', FORMAT(B.[T], N'0.##'), ' %', FORMAT(B.[D], N'0.##')),
                                          ' + ') WITHIN GROUP (ORDER BY B.[N]) AS [ChildText]
                        FROM   (VALUES (1, K.[Child1From], K.[Child1To], K.[Child1Disc]),
                                       (2, K.[Child2From], K.[Child2To], K.[Child2Disc]),
                                       (3, K.[Child3From], K.[Child3To], K.[Child3Disc]),
                                       (4, K.[Child4From], K.[Child4To], K.[Child4Disc]),
                                       (5, K.[Child5From], K.[Child5To], K.[Child5Disc])) AS B ([N], [F], [T], [D])
                        WHERE  B.[T] > 0) AS D
    WHERE  V.[ContractRoomID] = @ContractRoomID
    AND    V.[PricePeriodID] = V.[PeriodID]
    ORDER BY V.[PaxOrder], V.[DateFrom], V.[PeriodID];
END
GO

/* @Request: CREATE | UPDATE | DELETE. Hücre @ContractPaxID + @PeriodID'dir. NULL gelen alan değişmez.
   Çarpan  : o dönemde geçerlidir; @AllPeriods = 1 ise kendi fiyatı olan bütün dönemlere yazılır. Kombinasyonun
             çarpanıyla aynıysa hücre ona döner. Çarpanı değişen fiyat yeniden hesaplanır (elle yazılmışsa kalkar).
   Fiyat   : @AdultRate, @ChildRate elle yazılan fiyattır; hesaplananla aynıysa hücre hesaba döner.
   DELETE  : hücre tamamen hesaba döner. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractRatePaxes]
(
    @RatePaxID     int,
    @ContractPaxID int            = NULL,
    @PeriodID      int            = NULL,
    @AdultMultiply numeric(8, 3)  = NULL,
    @ChildMultiply numeric(7, 3)  = NULL,
    @AdultRate     numeric(15, 3) = NULL,
    @ChildRate     numeric(15, 3) = NULL,
    @AllPeriods    tinyint        = 0,
    @RowVersion    bigint         = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel     int;
    DECLARE @ContractID     int = NULL;
    DECLARE @RevisionID     int = NULL;
    DECLARE @ContractRoomID int = NULL;
    DECLARE @RowVer         bigint = NULL;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [contract].[RequireContractRowGrant] @UserId, @GrantLevel, 'ContractRates';
    EXECUTE [contract].[RequireEntryOpen];

    IF @AdultMultiply < 0 OR @ChildMultiply < 0 OR @AdultRate < 0 OR @ChildRate < 0
        EXECUTE [system].[RaiseError] 400, 0, N'Multipliers and prices cannot be negative.';

    IF @AllPeriods = 1 AND (@AdultRate IS NOT NULL OR @ChildRate IS NOT NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'Only the multipliers can be applied to all periods.';

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @ContractPaxID = NULL, @PeriodID = NULL;
            SELECT @ContractPaxID = E.[ContractPaxID],
                   @PeriodID      = E.[PeriodID]
            FROM   [contract].[ContractRatePaxes] AS E
            WHERE  E.[RatePaxID] = @RatePaxID
            AND    E.[Active] = 1;
        END;

        SELECT @ContractID     = R.[ContractID],
               @RevisionID     = R.[RevisionID],
               @ContractRoomID = X.[ContractRoomID]
        FROM   [contract].[ContractRoomPaxes] AS K
               INNER JOIN [contract].[ContractRooms] AS X
                       ON  X.[ContractRoomID] = K.[ContractRoomID]
                       AND X.[Active] = 1
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[RevisionID] = X.[RevisionID]
                       AND R.[Active] = 1
        WHERE  K.[ContractPaxID] = @ContractPaxID
        AND    K.[Active] = 1;

        IF @ContractID IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                       WHERE P.[PeriodID] = @PeriodID AND P.[RevisionID] = @RevisionID AND P.[Active] = 1
                       AND   P.[MainPeriodID] IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'Prices are entered for a period that has its own prices.';

        SELECT @RowVer = CONVERT(bigint, E.[Version])
        FROM   [contract].[ContractRatePaxes] AS E WITH (UPDLOCK, HOLDLOCK)
        WHERE  E.[ContractPaxID] = @ContractPaxID
        AND    E.[PeriodID] = @PeriodID
        AND    E.[Active] = 1;

        IF @Request = 'CREATE' AND @RowVer IS NOT NULL
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

        IF @Request <> 'CREATE' AND @RowVer IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request <> 'CREATE' AND @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

        CREATE TABLE #Cells
        (
            [PeriodID]      int            NOT NULL PRIMARY KEY,
            [RatePaxID]     int            NOT NULL,
            [AdultMultiply] numeric(8, 3)  NULL,
            [ChildMultiply] numeric(7, 3)  NULL,
            [AdultRate]     numeric(15, 3) NULL,
            [ChildRate]     numeric(15, 3) NULL,
            [IsEmpty]       bit            NOT NULL
        );

        INSERT INTO #Cells ([PeriodID], [RatePaxID], [AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate],
                            [IsEmpty])
        SELECT V.[PeriodID], V.[RatePaxID], N.[AdultMultiply], N.[ChildMultiply], N.[AdultRate], N.[ChildRate],
               IIF(COALESCE(N.[AdultMultiply], N.[ChildMultiply], N.[AdultRate], N.[ChildRate]) IS NULL, 1, 0)
        FROM   [contract].[RoomPrices](@RevisionID) AS V
               INNER JOIN [contract].[ContractRoomPaxes] AS K
                       ON K.[ContractPaxID] = V.[ContractPaxID]
               LEFT JOIN [contract].[ContractRatePaxes] AS E
                      ON  E.[ContractPaxID] = V.[ContractPaxID]
                      AND E.[PeriodID] = V.[PeriodID]
                      AND E.[Active] = 1
               CROSS APPLY (SELECT ISNULL(@AdultMultiply, V.[AdultMultiply]) AS [AdultMultiply],
                                   ISNULL(@ChildMultiply, V.[ChildMultiply]) AS [ChildMultiply]) AS M
               CROSS APPLY (SELECT ISNULL(@AdultRate, IIF(M.[AdultMultiply] <> V.[AdultMultiply], NULL,
                                                          E.[AdultRate])) AS [AdultRate],
                                   ISNULL(@ChildRate, IIF(M.[ChildMultiply] <> V.[ChildMultiply], NULL,
                                                          E.[ChildRate])) AS [ChildRate]) AS W
               CROSS APPLY (SELECT IIF(@Request = 'DELETE', NULL, NULLIF(M.[AdultMultiply], K.[AdultMultiply]))
                                       AS [AdultMultiply],
                                   IIF(@Request = 'DELETE', NULL, NULLIF(M.[ChildMultiply], K.[ChildMultiply]))
                                       AS [ChildMultiply],
                                   IIF(@Request = 'DELETE', NULL,
                                       NULLIF(W.[AdultRate], CONVERT(numeric(15, 3), V.[UnitRate] * M.[AdultMultiply])))
                                       AS [AdultRate],
                                   IIF(@Request = 'DELETE', NULL,
                                       NULLIF(W.[ChildRate], CONVERT(numeric(15, 3), V.[UnitRate] * M.[ChildMultiply])))
                                       AS [ChildRate]) AS N
        WHERE  V.[ContractRoomID] = @ContractRoomID
        AND    V.[ContractPaxID] = @ContractPaxID
        AND    V.[PricePeriodID] = V.[PeriodID]
        AND    (V.[PeriodID] = @PeriodID OR (@AllPeriods = 1 AND @Request <> 'DELETE'));

        UPDATE E
        SET    [AdultMultiply]   = S.[AdultMultiply],
               [ChildMultiply]   = S.[ChildMultiply],
               [AdultRate]       = S.[AdultRate],
               [ChildRate]       = S.[ChildRate],
               [Active]          = IIF(S.[IsEmpty] = 1, 9, 1),
               [UpdatedBy]       = @UserId,
               [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt]       = SYSUTCDATETIME()
        FROM   [contract].[ContractRatePaxes] AS E
               INNER JOIN #Cells AS S
                       ON S.[RatePaxID] = E.[RatePaxID]
        WHERE  NOT EXISTS (SELECT E.[AdultMultiply], E.[ChildMultiply], E.[AdultRate], E.[ChildRate]
                           INTERSECT
                           SELECT S.[AdultMultiply], S.[ChildMultiply], S.[AdultRate], S.[ChildRate]);

        INSERT INTO [contract].[ContractRatePaxes]
               ([ContractPaxID], [PeriodID], [AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate], [CreatedBy],
                [CreatedTerminal])
        SELECT @ContractPaxID, S.[PeriodID], S.[AdultMultiply], S.[ChildMultiply], S.[AdultRate], S.[ChildRate],
               @UserId, @UserTerminal
        FROM   #Cells AS S
        WHERE  S.[RatePaxID] = 0
        AND    S.[IsEmpty] = 0;

        -- Hesaba dönen hücrenin satırı kapanır; ItemID o zaman 0'dır.
        SET @RatePaxID = ISNULL((SELECT E.[RatePaxID] FROM [contract].[ContractRatePaxes] AS E
                                 WHERE E.[ContractPaxID] = @ContractPaxID AND E.[PeriodID] = @PeriodID
                                 AND   E.[Active] = 1), 0);

        COMMIT TRANSACTION;

        SELECT @RatePaxID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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
