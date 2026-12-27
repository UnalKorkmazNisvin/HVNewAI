/* ============================================================================
   HappyVerse - Otel kontratları, 2. aşama: dönemler, odalar, kişi kombinasyonları, odaların operatör payları
   (form 10242 Contract Periods, 10241 Contract Rooms; 25.12.2026)
   Tekrar çalıştırılabilir. Önce 039, 041, 093 (bu aşamayla değişen halleri) ve 095 çalışmış olmalıdır; ardından
   099 ve R001 çalışır (dönem ve oda yordamları 099'daki fiyat yordamlarını çağırır).

   Tablolar: [contract].[ContractPeriods]    revizyonun fiyat dönemleri
             [contract].[ContractRooms]      revizyonda satılan odalar; oda kartından farklı olabilen kapasite
             [contract].[ContractRoomPaxes]  odanın kişi kombinasyonları
             [contract].[ContractRoomShares] kontratın odası x paylaşımdaki operatör
   Numaralar: eski sistemden gelen kayıt eski numarasını korur. Yeni dönem ve oda 1.000.001'den, kombinasyon ve
             operatör payı 10.000.001'den başlar (eski operatör payı numaraları 1.000.000'u geçmiştir).
   Dönemler: - Bir revizyonun dönemleri boşluksuz ve kesişmesiz ardışıktır: ilki revizyonun ilk gününde başlar,
               sonuncusu son gününde biter. Yeni dönem, içine düştüğü dönemi böler; tarihi değişen dönem komşusunu
               da değiştirir; silinen dönemin günleri komşusuna geçer.
             - [MainPeriodID] dolu dönem o dönemin fiyatlarını kullanır. Dönem kodu (A, B, C ...) saklanmaz, kendi
               fiyatı olan dönemlerin tarih sırasından üretilir ([contract].[PeriodCodes]).
   Odalar  : - Oda kontratın bütün revizyonlarına birlikte eklenir ve birlikte kapatılır. Kontratta açık olan oda
               otel kartından silinemez (039).
             - [ContractCode] oda eklenirken oda kartından alınır; kart sonradan değişse de kontratta kalır.
               [BaseRoomID] NULL ise fiyatı başka odadan türemez, [SellingRoomID] NULL ise kontenjanı kendinindir.
             - [BaseFormula] fiyatın [BaseRoomID] odasından nasıl türediğidir (*1.25, +5 ...); 099 hesaplar.
             - Yayındaki revizyonun kontenjanı oda ekranından değişmez (422).
             - Kombinasyonlar oda kartıyla aynı kurallarla üretilir ([common].[BuildRoomPaxes], 041); kapasite, yaş
               bandı ya da çarpan değişince yenilenir. Aynı kalan kombinasyon numarasını ve işaretlerini korur.
   Kayıt   : 'ContractEntryOpen' = 0 iken Crud yordamları 422 döner (093).
   Yetki   : [contract].[RequireContractRowGrant]; yazma 10242 ya da 10241, okuma kontrat formlarından biri.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[PeriodID]'))
    CREATE SEQUENCE [contract].[PeriodID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ContractRoomID]'))
    CREATE SEQUENCE [contract].[ContractRoomID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ContractPaxID]'))
    CREATE SEQUENCE [contract].[ContractPaxID] AS int START WITH 10000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[RoomShareID]'))
    CREATE SEQUENCE [contract].[RoomShareID] AS int START WITH 10000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[contract].[ContractPeriods]', N'U') IS NULL
    CREATE TABLE [contract].[ContractPeriods]
    (
        [PeriodID]         int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[PeriodID]),
        [RevisionID]       int            NOT NULL,
        [MainPeriodID]     int            NULL,      -- NULL: dönemin kendi fiyatı var
        [DateFrom]         date           NOT NULL,
        [DateTo]           date           NOT NULL,
        [MinStay]          smallint       NOT NULL DEFAULT ((0)),
        [ReleaseDays]      smallint       NOT NULL DEFAULT ((0)),
        [ChangeID]         int            NOT NULL DEFAULT ((14313)),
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
        CONSTRAINT [PK_contract_ContractPeriods] PRIMARY KEY CLUSTERED ([PeriodID]),
        CONSTRAINT [FK_contract_ContractPeriods_Revisions] FOREIGN KEY ([RevisionID])
            REFERENCES [contract].[ContractRevisions] ([RevisionID]),
        CONSTRAINT [FK_contract_ContractPeriods_Main] FOREIGN KEY ([MainPeriodID])
            REFERENCES [contract].[ContractPeriods] ([PeriodID]),
        CONSTRAINT [CK_contract_ContractPeriods_Values]
            CHECK ([DateFrom] <= [DateTo] AND [MinStay] >= 0 AND [ReleaseDays] >= 0 AND [MainPeriodID] <> [PeriodID]
                   AND [ChangeID] IN (14312, 14313, 14314)),
        INDEX [UX_contract_ContractPeriods_From] UNIQUE ([RevisionID], [DateFrom])
            INCLUDE ([DateTo], [MainPeriodID], [MinStay], [ReleaseDays], [ChangeID]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractPeriods_Main] ([MainPeriodID]) WHERE [MainPeriodID] IS NOT NULL,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractPeriodsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractRooms]', N'U') IS NULL
    CREATE TABLE [contract].[ContractRooms]
    (
        [ContractRoomID]   int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ContractRoomID]),
        [RevisionID]       int            NOT NULL,
        [RoomID]           int            NOT NULL,
        [Order]            smallint       NOT NULL DEFAULT ((0)),
        [ContractCode]     varchar(20)    NOT NULL DEFAULT (''),   -- eklenirken oda kartından alınır
        [BaseRoomID]       int            NULL,      -- fiyatın türediği oda (aynı revizyonda)
        [BaseFormula]      varchar(20)    NOT NULL DEFAULT (''),
        [SellingRoomID]    int            NULL,      -- kontenjanı kullanılan oda (aynı revizyonda)
        [Allotment]        smallint       NOT NULL DEFAULT ((0)),
        [Guaranteed]       smallint       NOT NULL DEFAULT ((0)),
        [SingleUse]        smallint       NOT NULL DEFAULT ((0)),
        [StandardBeds]     tinyint        NOT NULL DEFAULT ((0)),
        [AdultMin]         tinyint        NOT NULL,
        [AdultMax]         tinyint        NOT NULL,
        [ChildMin]         tinyint        NOT NULL DEFAULT ((0)),
        [ChildMax]         tinyint        NOT NULL DEFAULT ((0)),
        [InfantMin]        tinyint        NOT NULL DEFAULT ((0)),
        [InfantMax]        tinyint        NOT NULL DEFAULT ((0)),
        [MaxPax]           tinyint        NOT NULL,
        [BedRooms]         tinyint        NOT NULL DEFAULT ((0)),
        [ExtraInfant]      tinyint        NOT NULL DEFAULT ((0)),
        [InfantAge]        numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Details]          varchar(4000)  NOT NULL DEFAULT ('{}'),  -- childAges ve Adults: oda kartıyla aynı biçim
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
        CONSTRAINT [PK_contract_ContractRooms] PRIMARY KEY CLUSTERED ([ContractRoomID]),
        CONSTRAINT [FK_contract_ContractRooms_Revisions] FOREIGN KEY ([RevisionID])
            REFERENCES [contract].[ContractRevisions] ([RevisionID]),
        CONSTRAINT [FK_contract_ContractRooms_Rooms] FOREIGN KEY ([RoomID]) REFERENCES [common].[Rooms] ([RoomID]),
        CONSTRAINT [FK_contract_ContractRooms_Base] FOREIGN KEY ([BaseRoomID])
            REFERENCES [common].[Rooms] ([RoomID]),
        CONSTRAINT [FK_contract_ContractRooms_Selling] FOREIGN KEY ([SellingRoomID])
            REFERENCES [common].[Rooms] ([RoomID]),
        CONSTRAINT [CK_contract_ContractRooms_Values]
            CHECK ([BaseRoomID] <> [RoomID] AND [SellingRoomID] <> [RoomID] AND [Allotment] >= 0 AND [Guaranteed] >= 0
                   AND [SingleUse] >= 0 AND [ExtraInfant] <= 1 AND [InfantAge] BETWEEN 0 AND 18
                   AND ISJSON([Details]) = 1),
        CONSTRAINT [CK_contract_ContractRooms_Capacity]
            CHECK ([AdultMin] <= [AdultMax] AND [ChildMin] <= [ChildMax] AND [InfantMin] <= [InfantMax]
                   AND [MaxPax] >= 1),
        INDEX [UX_contract_ContractRooms_Room] UNIQUE ([RevisionID], [RoomID]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractRooms_Room] ([RoomID], [Active]) INCLUDE ([RevisionID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractRoomsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractRoomPaxes]', N'U') IS NULL
    CREATE TABLE [contract].[ContractRoomPaxes]
    (
        [ContractPaxID]    int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ContractPaxID]),
        [ContractRoomID]   int            NOT NULL,
        [PaxOrder]         smallint       NOT NULL,
        [Adult]            smallint       NOT NULL,
        [Child]            smallint       NOT NULL,
        [Child1From]       smallint       NOT NULL DEFAULT ((0)),
        [Child1To]         numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child1Disc]       numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child2From]       smallint       NOT NULL DEFAULT ((0)),
        [Child2To]         numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child2Disc]       numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child3From]       smallint       NOT NULL DEFAULT ((0)),
        [Child3To]         numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child3Disc]       numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child4From]       smallint       NOT NULL DEFAULT ((0)),
        [Child4To]         numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child4Disc]       numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child5From]       smallint       NOT NULL DEFAULT ((0)),
        [Child5To]         numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [Child5Disc]       numeric(6, 2)  NOT NULL DEFAULT ((0)),
        [AdultMultiply]    numeric(8, 3)  NOT NULL,
        [ChildMultiply]    numeric(7, 3)  NOT NULL,
        [IsOpen]           tinyint        NOT NULL DEFAULT ((1)),   -- 0: kombinasyon satılmaz
        [IsVisible]        tinyint        NOT NULL DEFAULT ((1)),   -- 0: fiyat ekranında gizli (bebekli kombinasyon)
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
        CONSTRAINT [PK_contract_ContractRoomPaxes] PRIMARY KEY CLUSTERED ([ContractPaxID]),
        CONSTRAINT [FK_contract_ContractRoomPaxes_Rooms] FOREIGN KEY ([ContractRoomID])
            REFERENCES [contract].[ContractRooms] ([ContractRoomID]),
        CONSTRAINT [CK_contract_ContractRoomPaxes_Values]
            CHECK ([Adult] >= 0 AND [Child] BETWEEN 0 AND 5 AND [Adult] + [Child] >= 1 AND [IsOpen] <= 1
                   AND [IsVisible] <= 1),
        INDEX [UX_contract_ContractRoomPaxes_Order] UNIQUE ([ContractRoomID], [PaxOrder]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractRoomPaxesHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractRoomShares]', N'U') IS NULL
    CREATE TABLE [contract].[ContractRoomShares]
    (
        [RoomShareID]      int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[RoomShareID]),
        [ContractID]       int            NOT NULL,
        [RoomID]           int            NOT NULL,
        [OperatorID]       int            NOT NULL,
        [RoomCode]         varchar(20)    NULL,      -- operatörün kullandığı kod; NULL: odanın kontrat kodu
        [IsOpen]           tinyint        NOT NULL DEFAULT ((1)),   -- 0: operatör bu odayı satamaz
        [IsExporting]      tinyint        NOT NULL DEFAULT ((1)),
        [Allotment]        smallint       NOT NULL DEFAULT ((0)),
        [Guaranteed]       smallint       NOT NULL DEFAULT ((0)),
        [SingleUse]        smallint       NOT NULL DEFAULT ((0)),
        [PoolOperatorID]   int            NULL,      -- kontenjanı kullanılan operatör; NULL: kendisi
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
        CONSTRAINT [PK_contract_ContractRoomShares] PRIMARY KEY CLUSTERED ([RoomShareID]),
        CONSTRAINT [FK_contract_ContractRoomShares_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        CONSTRAINT [FK_contract_ContractRoomShares_Rooms] FOREIGN KEY ([RoomID])
            REFERENCES [common].[Rooms] ([RoomID]),
        CONSTRAINT [FK_contract_ContractRoomShares_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [FK_contract_ContractRoomShares_Pool] FOREIGN KEY ([PoolOperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [CK_contract_ContractRoomShares_Values]
            CHECK ([IsOpen] <= 1 AND [IsExporting] <= 1 AND [Allotment] >= 0 AND [Guaranteed] >= 0
                   AND [SingleUse] >= 0 AND [PoolOperatorID] <> [OperatorID]),
        INDEX [UX_contract_ContractRoomShares_Room] UNIQUE ([ContractID], [RoomID], [OperatorID]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractRoomShares_Operator] ([OperatorID], [RoomID], [Active]) INCLUDE ([ContractID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractRoomSharesHistory]));
GO

/* Dönem ve oda satırlarının yetkisi. @Entity: ContractPeriods (10242) ya da ContractRooms (10241). Okumada (10444)
   kontrat ekranını açan formlardan (093 RequireContractsGrant) birinin yetkisi yeter: ekran hepsini birlikte okur. */
CREATE OR ALTER PROCEDURE [contract].[RequireContractRowGrant]
(
    @UserId int,
    @Level  int,
    @Entity varchar(40)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID](@Entity, 0);

    IF @Level = 10444
        EXECUTE [contract].[RequireContractsGrant] @UserId, @Level;
    ELSE
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;
END
GO

/* Fiyat formülünü çözer: bir ya da iki işlem, işaret ve sayı (*1.25, +5, *1.5+10). Boşluk atlanır, virgül nokta,
   x çarpma sayılır. [Clean] formülün saklanan biçimidir; formül yoksa ('' ya da 0) boştur. [IsValid] = 0 ise metin
   formül değildir. Sayılar en çok iki ondalıklıdır; fazlası hesapta yuvarlanır (eski sistemdeki gibi). */
CREATE OR ALTER FUNCTION [contract].[FormulaParts]
(
    @Formula varchar(30)
)
RETURNS TABLE
AS
RETURN
    SELECT IIF(T.[Text] = '0', '', T.[Text]) AS [Clean],
           LEFT(T.[Text], 1) AS [Sign1], N.[Number1], O.[Sign2], N.[Number2],
           CONVERT(bit, CASE
               WHEN T.[Text] IN ('', '0') THEN 1
               WHEN LEFT(T.[Text], 1) NOT IN ('+', '-', '*') OR N.[Number1] IS NULL THEN 0
               WHEN O.[Sign2] <> '' AND N.[Number2] IS NULL THEN 0
               WHEN V.[Text1] LIKE '%[^0-9.]%' OR V.[Text2] LIKE '%[^0-9.]%' THEN 0
               ELSE 1
           END) AS [IsValid],
           CONVERT(bit, IIF(V.[Text1] LIKE '%.[0-9][0-9][0-9]%' OR V.[Text2] LIKE '%.[0-9][0-9][0-9]%', 1, 0))
               AS [IsLong]
    FROM   (SELECT REPLACE(REPLACE(REPLACE(UPPER(ISNULL(@Formula, '')), ' ', ''), ',', '.'), 'X', '*') AS [Text]) AS T
           CROSS APPLY (SELECT PATINDEX('%[-+*]%', SUBSTRING(T.[Text], 2, 30)) AS [At]) AS P
           CROSS APPLY (SELECT IIF(P.[At] = 0, SUBSTRING(T.[Text], 2, 30), SUBSTRING(T.[Text], 2, P.[At] - 1))
                                   AS [Text1],
                               IIF(P.[At] = 0, '', SUBSTRING(T.[Text], P.[At] + 2, 30)) AS [Text2]) AS V
           CROSS APPLY (SELECT IIF(P.[At] = 0, '', SUBSTRING(T.[Text], P.[At] + 1, 1)) AS [Sign2]) AS O
           CROSS APPLY (SELECT TRY_CONVERT(numeric(15, 2), NULLIF(V.[Text1], '')) AS [Number1],
                               TRY_CONVERT(numeric(15, 2), NULLIF(V.[Text2], '')) AS [Number2]) AS N;
GO

/* Kontratın dönem kodları: kendi fiyatı olan dönemler tarih sırasıyla A, B ... Z, AA ...; başka dönemin fiyatını
   kullanan dönem onun kodunu taşır. */
CREATE OR ALTER FUNCTION [contract].[PeriodCodes]
(
    @ContractID int
)
RETURNS TABLE
AS
RETURN
    SELECT P.[PeriodID],
           CONCAT(IIF(N.[No] > 25, CHAR(64 + N.[No] / 26), ''), CHAR(65 + N.[No] % 26)) AS [Code]
    FROM   [contract].[ContractPeriods] AS P
           INNER JOIN (SELECT M.[PeriodID],
                              ROW_NUMBER() OVER (PARTITION BY M.[RevisionID]
                                                 ORDER BY M.[DateFrom], M.[PeriodID]) - 1 AS [No]
                       FROM   [contract].[ContractPeriods] AS M
                              INNER JOIN [contract].[ContractRevisions] AS R
                                      ON R.[RevisionID] = M.[RevisionID]
                       WHERE  R.[ContractID] = @ContractID
                       AND    M.[Active] = 1
                       AND    M.[MainPeriodID] IS NULL) AS N
                   ON N.[PeriodID] = ISNULL(P.[MainPeriodID], P.[PeriodID])
    WHERE  P.[Active] = 1;
GO

/* Revizyonun tarihi değişince: yeni tarihlerin dışında kalan dönem kapanır, ilk ve son dönem yeni tarihlere uzar ya
   da kısalır. Fiyatı başka dönemde kullanılan dönem dışarıda kalamaz (409). */
CREATE OR ALTER PROCEDURE [contract].[FitContractPeriods]
(
    @RevisionID   int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @DateFrom date;
    DECLARE @DateTo   date;

    SELECT @DateFrom = R.[DateFrom],
           @DateTo   = R.[DateTo]
    FROM   [contract].[ContractRevisions] AS R
    WHERE  R.[RevisionID] = @RevisionID;

    IF NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                   WHERE P.[RevisionID] = @RevisionID AND P.[Active] = 1)
        RETURN;

    IF NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                   WHERE P.[RevisionID] = @RevisionID AND P.[Active] = 1
                   AND   P.[DateFrom] <= @DateTo AND P.[DateTo] >= @DateFrom)
        EXECUTE [system].[RaiseError] 422, 0, N'None of the periods is within the new dates. Change the periods first.';

    IF EXISTS (SELECT 1
               FROM   [contract].[ContractPeriods] AS P
                      INNER JOIN [contract].[ContractPeriods] AS M
                              ON M.[PeriodID] = P.[MainPeriodID]
               WHERE  P.[RevisionID] = @RevisionID
               AND    P.[Active] = 1
               AND    P.[DateFrom] <= @DateTo
               AND    P.[DateTo] >= @DateFrom
               AND    (M.[DateFrom] > @DateTo OR M.[DateTo] < @DateFrom))
        EXECUTE [system].[RaiseError] 409, 0,
            N'The prices of a period outside the new dates are used by another period.';

    UPDATE [contract].[ContractPeriods]
    SET    [Active]          = 9,
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    WHERE  [RevisionID] = @RevisionID
    AND    [Active] = 1
    AND    ([DateFrom] > @DateTo OR [DateTo] < @DateFrom);

    WITH Ends AS
    (
        SELECT P.[DateFrom], P.[DateTo], P.[UpdatedBy], P.[UpdatedTerminal], P.[UpdatedAt],
               IIF(ROW_NUMBER() OVER (ORDER BY P.[DateFrom]) = 1, @DateFrom, P.[DateFrom]) AS [NewFrom],
               IIF(ROW_NUMBER() OVER (ORDER BY P.[DateFrom] DESC) = 1, @DateTo, P.[DateTo]) AS [NewTo]
        FROM   [contract].[ContractPeriods] AS P
        WHERE  P.[RevisionID] = @RevisionID
        AND    P.[Active] = 1
    )
    UPDATE Ends
    SET    [DateFrom]        = [NewFrom],
           [DateTo]          = [NewTo],
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    WHERE  [DateFrom] <> [NewFrom]
    OR     [DateTo] <> [NewTo];
END
GO

/* Kontrat odalarının kişi kombinasyonlarını üretir (kurallar: [common].[BuildRoomPaxes], 041). İç yordam. Aynı
   kombinasyon (yetişkin + çocuk bantları) numarasını ve işaretlerini korur; yenisi oda kartındaki işaretlerle başlar;
   artık üretilmeyen kapanır (Active = 9). @ContractRoomID ve @RoomID NULL ise kontratın bütün odaları. */
CREATE OR ALTER PROCEDURE [contract].[SetContractRoomPaxes]
(
    @ContractID     int,
    @ContractRoomID int,
    @UserId         int,
    @UserTerminal   varchar(60),
    @RoomID         int = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    CREATE TABLE #Rooms
    (
        [RoomID]     int           NOT NULL PRIMARY KEY,   -- ContractRoomID
        [CardRoomID] int           NOT NULL,
        [ChildrenID] int           NOT NULL,
        [StdBed]     smallint      NOT NULL,
        [AdultMin]   smallint      NOT NULL,
        [AdultMax]   smallint      NOT NULL,
        [ChildMax]   smallint      NOT NULL,
        [MaxPax]     smallint      NOT NULL,
        [InfantAge]  numeric(6, 2) NOT NULL,
        [AdultOnly]  bit           NOT NULL,
        [Details]    varchar(max)  NOT NULL
    );

    INSERT INTO #Rooms
    SELECT X.[ContractRoomID], X.[RoomID], C.[ChildrenID], IIF(X.[StandardBeds] > 0, X.[StandardBeds], X.[AdultMin]),
           X.[AdultMin], X.[AdultMax], IIF(X.[ChildMax] > 5, 5, X.[ChildMax]), X.[MaxPax], X.[InfantAge],
           IIF(ISNULL(TRY_CONVERT(int, JSON_VALUE(IIF(ISJSON(H.[Details]) = 1, H.[Details], '{}'),
                                                  '$.Operationals.AdultOnly')), 0) = 1, 1, 0), X.[Details]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[RevisionID] = R.[RevisionID]
                   AND X.[Active] = 1
    WHERE  C.[ContractID] = @ContractID
    AND    (@ContractRoomID IS NULL OR X.[ContractRoomID] = @ContractRoomID)
    AND    (@RoomID IS NULL OR X.[RoomID] = @RoomID);

    CREATE TABLE #AdultsOld
    (
        [RoomID] int           NOT NULL,
        [Adult]  smallint      NOT NULL,
        [Multi]  numeric(8, 3) NOT NULL,
        [Ord]    int           NOT NULL
    );

    CREATE TABLE #Adults
    (
        [RoomID] int           NOT NULL,
        [Adult]  smallint      NOT NULL,
        [Multi]  numeric(8, 3) NOT NULL,
        PRIMARY KEY ([RoomID], [Adult])
    );

    CREATE TABLE #Paxes
    (
        [RoomID]   int           NOT NULL,
        [PaxOrder] smallint      NOT NULL,
        [Adult]    smallint      NOT NULL,
        [Child]    smallint      NOT NULL,
        [Multi]    numeric(8, 3) NOT NULL,
        [ChdMulti] numeric(7, 3) NOT NULL,
        [Infant]   bit           NOT NULL,
        [C10] smallint NOT NULL, [C11] numeric(6, 2) NOT NULL, [C12] numeric(6, 2) NOT NULL,
        [C20] smallint NOT NULL, [C21] numeric(6, 2) NOT NULL, [C22] numeric(6, 2) NOT NULL,
        [C30] smallint NOT NULL, [C31] numeric(6, 2) NOT NULL, [C32] numeric(6, 2) NOT NULL,
        [C40] smallint NOT NULL, [C41] numeric(6, 2) NOT NULL, [C42] numeric(6, 2) NOT NULL,
        [C50] smallint NOT NULL, [C51] numeric(6, 2) NOT NULL, [C52] numeric(6, 2) NOT NULL,
        PRIMARY KEY ([RoomID], [PaxOrder])
    );

    EXECUTE [common].[BuildRoomPaxes];

    -- Yetişkin çarpanları odanın aralığını birebir karşılamıyorsa listesi yeniden yazılır (oda kartındaki kural).
    UPDATE X
    SET    [Details]         = JSON_MODIFY(R.[Details], N'$.Adults', JSON_QUERY(N.[Json])),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN #Rooms AS R
                   ON R.[RoomID] = X.[ContractRoomID]
           CROSS APPLY (SELECT (SELECT A.[Adult] AS [Adult], A.[Multi] AS [Multi]
                                FROM   #Adults AS A
                                WHERE  A.[RoomID] = R.[RoomID]
                                ORDER BY A.[Adult]
                                FOR JSON PATH) AS [Json]) AS N
    WHERE  EXISTS (SELECT 1
                   FROM   (SELECT A.[Adult], A.[Multi] FROM #Adults AS A WHERE A.[RoomID] = R.[RoomID]) AS A
                          FULL JOIN (SELECT O.[Adult], O.[Multi]
                                     FROM   #AdultsOld AS O
                                     WHERE  O.[RoomID] = R.[RoomID]) AS O
                                 ON  O.[Adult] = A.[Adult]
                                 AND O.[Multi] = A.[Multi]
                   WHERE  A.[Adult] IS NULL
                   OR     O.[Adult] IS NULL);

    -- Kombinasyonun var olan satırı: aynı yetişkin ve aynı çocuk bantları.
    CREATE TABLE #Matches
    (
        [ContractPaxID] int      NOT NULL PRIMARY KEY,
        [RoomID]        int      NOT NULL,
        [PaxOrder]      smallint NOT NULL,
        UNIQUE ([RoomID], [PaxOrder])
    );

    INSERT INTO #Matches ([ContractPaxID], [RoomID], [PaxOrder])
    SELECT MIN(X.[ContractPaxID]), P.[RoomID], P.[PaxOrder]
    FROM   #Paxes AS P
           INNER JOIN [contract].[ContractRoomPaxes] AS X
                   ON  X.[ContractRoomID] = P.[RoomID]
                   AND X.[Active] = 1
                   AND X.[Adult] = P.[Adult]
                   AND X.[Child] = P.[Child]
                   AND X.[Child1From] = P.[C10] AND X.[Child1To] = P.[C11]
                   AND X.[Child2From] = P.[C20] AND X.[Child2To] = P.[C21]
                   AND X.[Child3From] = P.[C30] AND X.[Child3To] = P.[C31]
                   AND X.[Child4From] = P.[C40] AND X.[Child4To] = P.[C41]
                   AND X.[Child5From] = P.[C50] AND X.[Child5To] = P.[C51]
    GROUP BY P.[RoomID], P.[PaxOrder];

    UPDATE X
    SET    [Active]          = 9,
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRoomPaxes] AS X
           INNER JOIN #Rooms AS R
                   ON R.[RoomID] = X.[ContractRoomID]
    WHERE  X.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM #Matches AS M WHERE M.[ContractPaxID] = X.[ContractPaxID]);

    UPDATE X
    SET    [PaxOrder]        = P.[PaxOrder],
           [Child1Disc]      = P.[C12],
           [Child2Disc]      = P.[C22],
           [Child3Disc]      = P.[C32],
           [Child4Disc]      = P.[C42],
           [Child5Disc]      = P.[C52],
           [AdultMultiply]   = P.[Multi],
           [ChildMultiply]   = P.[ChdMulti],
           [IsVisible]       = IIF(P.[Infant] = 1, 0, X.[IsVisible]),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRoomPaxes] AS X
           INNER JOIN #Matches AS M
                   ON M.[ContractPaxID] = X.[ContractPaxID]
           INNER JOIN #Paxes AS P
                   ON  P.[RoomID] = M.[RoomID]
                   AND P.[PaxOrder] = M.[PaxOrder]
    WHERE  X.[PaxOrder] <> P.[PaxOrder]
    OR     X.[Child1Disc] <> P.[C12]
    OR     X.[Child2Disc] <> P.[C22]
    OR     X.[Child3Disc] <> P.[C32]
    OR     X.[Child4Disc] <> P.[C42]
    OR     X.[Child5Disc] <> P.[C52]
    OR     X.[AdultMultiply] <> P.[Multi]
    OR     X.[ChildMultiply] <> P.[ChdMulti]
    OR     (P.[Infant] = 1 AND X.[IsVisible] = 1);

    INSERT INTO [contract].[ContractRoomPaxes]
           ([ContractRoomID], [PaxOrder], [Adult], [Child],
            [Child1From], [Child1To], [Child1Disc], [Child2From], [Child2To], [Child2Disc],
            [Child3From], [Child3To], [Child3Disc], [Child4From], [Child4To], [Child4Disc],
            [Child5From], [Child5To], [Child5Disc], [AdultMultiply], [ChildMultiply], [IsOpen], [IsVisible],
            [CreatedBy], [CreatedTerminal])
    SELECT P.[RoomID], P.[PaxOrder], P.[Adult], P.[Child],
           P.[C10], P.[C11], P.[C12], P.[C20], P.[C21], P.[C22], P.[C30], P.[C31], P.[C32],
           P.[C40], P.[C41], P.[C42], P.[C50], P.[C51], P.[C52], P.[Multi], P.[ChdMulti],
           IIF(K.[Status] = 0, 0, 1), IIF(P.[Infant] = 1 OR K.[Category] = 0, 0, 1), @UserId, @UserTerminal
    FROM   #Paxes AS P
           INNER JOIN #Rooms AS R
                   ON R.[RoomID] = P.[RoomID]
           OUTER APPLY (SELECT TOP (1) Y.[Status], Y.[Category]
                        FROM   [common].[RoomPaxes] AS Y
                        WHERE  Y.[RoomID] = R.[CardRoomID]
                        AND    Y.[Active] = 1
                        AND    Y.[Level] = 1
                        AND    Y.[Adult] = P.[Adult]
                        AND    Y.[Child] = P.[Child]
                        AND    Y.[Child1From] = P.[C10] AND Y.[Child1To] = P.[C11]
                        AND    Y.[Child2From] = P.[C20] AND Y.[Child2To] = P.[C21]
                        AND    Y.[Child3From] = P.[C30] AND Y.[Child3To] = P.[C31]
                        AND    Y.[Child4From] = P.[C40] AND Y.[Child4To] = P.[C41]
                        AND    Y.[Child5From] = P.[C50] AND Y.[Child5To] = P.[C51]
                        ORDER BY Y.[PaxOrder]) AS K
    WHERE  NOT EXISTS (SELECT 1 FROM #Matches AS M WHERE M.[RoomID] = P.[RoomID] AND M.[PaxOrder] = P.[PaxOrder]);
END
GO

/* Kontratın odası x paylaşımdaki operatör satırlarını tamamlar: eksik satır odanın kontenjanıyla açılır, odası ya da
   operatörü kontrattan çıkan satır kapanır. Kullanıcının kapattığı (IsOpen = 0) satıra dokunmaz. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[FitContractRoomShares]
(
    @ContractID   int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    CREATE TABLE #Shares
    (
        [RoomID]     int      NOT NULL,
        [OperatorID] int      NOT NULL,
        [Allotment]  smallint NOT NULL,
        [Guaranteed] smallint NOT NULL,
        [SingleUse]  smallint NOT NULL,
        PRIMARY KEY ([RoomID], [OperatorID])
    );

    WITH Rooms AS
    (
        SELECT X.[RoomID], X.[Allotment], X.[Guaranteed], X.[SingleUse],
               ROW_NUMBER() OVER (PARTITION BY X.[RoomID] ORDER BY R.[RevisionNo]) AS [No]
        FROM   [contract].[ContractRevisions] AS R
               INNER JOIN [contract].[ContractRooms] AS X
                       ON  X.[RevisionID] = R.[RevisionID]
                       AND X.[Active] = 1
        WHERE  R.[ContractID] = @ContractID
        AND    R.[Active] = 1
    )
    INSERT INTO #Shares ([RoomID], [OperatorID], [Allotment], [Guaranteed], [SingleUse])
    SELECT X.[RoomID], S.[OperatorID], X.[Allotment], X.[Guaranteed], X.[SingleUse]
    FROM   Rooms AS X
           INNER JOIN [contract].[ContractShares] AS S
                   ON  S.[ContractID] = @ContractID
                   AND S.[Active] = 1
    WHERE  X.[No] = 1;

    UPDATE X
    SET    [Active]          = 9,
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRoomShares] AS X
    WHERE  X.[ContractID] = @ContractID
    AND    X.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM #Shares AS S
                       WHERE S.[RoomID] = X.[RoomID] AND S.[OperatorID] = X.[OperatorID]);

    INSERT INTO [contract].[ContractRoomShares]
           ([ContractID], [RoomID], [OperatorID], [Allotment], [Guaranteed], [SingleUse], [CreatedBy],
            [CreatedTerminal])
    SELECT @ContractID, S.[RoomID], S.[OperatorID], S.[Allotment], S.[Guaranteed], S.[SingleUse], @UserId,
           @UserTerminal
    FROM   #Shares AS S
    WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractRoomShares] AS X
                       WHERE X.[ContractID] = @ContractID AND X.[RoomID] = S.[RoomID]
                       AND   X.[OperatorID] = S.[OperatorID] AND X.[Active] = 1);

    -- Yayındaki kontratın yeni oda ve operatörlerinin kontenjan satırları (Sql\107).
    EXECUTE [contract].[FitContractAllotments] @ContractID;
END
GO

/* Yeni revizyon, kontratın kendinden önceki son revizyonunun dönemleri, odaları ve fiyatlarıyla başlar. Yeni tarihlerin dışında
   kalan dönem alınmaz; fiyatı alınan dönem dışarıda kaldıysa onu kullanan ilk dönem yerine geçer. İç yordam.
   Kontrat kopyalama (115) başka kontratın revizyonunu @SourceID ile verir; @Years dönemleri o kadar yıl kaydırır.
   Bitişik dönemler bitişik kalır: dönem, sonrakinin kaydırılmış başlangıcından bir gün önce biter (29 Şubat). */
CREATE OR ALTER PROCEDURE [contract].[CopyRevisionRows]
(
    @RevisionID   int,
    @UserId       int,
    @UserTerminal varchar(60),
    @SourceID     int = NULL,
    @Years        int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ContractID int;
    DECLARE @DateFrom   date;
    DECLARE @DateTo     date;

    SELECT @ContractID = R.[ContractID],
           @DateFrom   = R.[DateFrom],
           @DateTo     = R.[DateTo]
    FROM   [contract].[ContractRevisions] AS R
    WHERE  R.[RevisionID] = @RevisionID;

    IF @SourceID IS NULL
        SELECT TOP (1) @SourceID = R.[RevisionID]
        FROM   [contract].[ContractRevisions] AS R
        WHERE  R.[ContractID] = @ContractID
        AND    R.[RevisionID] <> @RevisionID
        AND    R.[Active] = 1
        ORDER BY R.[RevisionNo] DESC;

    CREATE TABLE #Periods
    (
        [NewID]    int  NOT NULL PRIMARY KEY,
        [OldID]    int  NOT NULL UNIQUE,
        [GroupID]  int  NOT NULL,
        [DateFrom] date NOT NULL,
        [DateTo]   date NOT NULL
    );

    INSERT INTO #Periods ([NewID], [OldID], [GroupID], [DateFrom], [DateTo])
    SELECT NEXT VALUE FOR [contract].[PeriodID], S.[PeriodID], S.[GroupID], S.[DateFrom], S.[DateTo]
    FROM  (SELECT P.[PeriodID], ISNULL(P.[MainPeriodID], P.[PeriodID]) AS [GroupID],
                  DATEADD(YEAR, @Years, P.[DateFrom]) AS [DateFrom],
                  IIF(LEAD(P.[DateFrom]) OVER (ORDER BY P.[DateFrom]) = DATEADD(DAY, 1, P.[DateTo]),
                      DATEADD(DAY, -1, DATEADD(YEAR, @Years, LEAD(P.[DateFrom]) OVER (ORDER BY P.[DateFrom]))),
                      DATEADD(YEAR, @Years, P.[DateTo])) AS [DateTo]
           FROM   [contract].[ContractPeriods] AS P
           WHERE  P.[RevisionID] = @SourceID
           AND    P.[Active] = 1) AS S
    WHERE  S.[DateFrom] <= @DateTo
    AND    S.[DateTo] >= @DateFrom
    AND    S.[DateFrom] <= S.[DateTo];

    INSERT INTO [contract].[ContractPeriods]
           ([PeriodID], [RevisionID], [MainPeriodID], [DateFrom], [DateTo], [MinStay], [ReleaseDays], [ChangeID],
            [CreatedBy], [CreatedTerminal])
    SELECT N.[NewID], @RevisionID, NULLIF(M.[NewID], N.[NewID]), N.[DateFrom], N.[DateTo], P.[MinStay],
           P.[ReleaseDays], P.[ChangeID], @UserId, @UserTerminal
    FROM   #Periods AS N
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON P.[PeriodID] = N.[OldID]
           CROSS APPLY (SELECT TOP (1) G.[NewID]
                        FROM   #Periods AS G
                               INNER JOIN [contract].[ContractPeriods] AS Q
                                       ON Q.[PeriodID] = G.[OldID]
                        WHERE  G.[GroupID] = N.[GroupID]
                        ORDER BY IIF(G.[OldID] = G.[GroupID], 0, 1), Q.[DateFrom]) AS M;

    EXECUTE [contract].[FitContractPeriods] @RevisionID, @UserId, @UserTerminal;

    INSERT INTO [contract].[ContractRooms]
           ([RevisionID], [RoomID], [Order], [ContractCode], [BaseRoomID], [BaseFormula], [SellingRoomID], [Allotment],
            [Guaranteed], [SingleUse], [StandardBeds], [AdultMin], [AdultMax], [ChildMin], [ChildMax], [InfantMin],
            [InfantMax], [MaxPax], [BedRooms], [ExtraInfant], [InfantAge], [Details], [CreatedBy], [CreatedTerminal])
    SELECT @RevisionID, X.[RoomID], X.[Order], X.[ContractCode], X.[BaseRoomID], X.[BaseFormula], X.[SellingRoomID],
           X.[Allotment], X.[Guaranteed], X.[SingleUse], X.[StandardBeds], X.[AdultMin], X.[AdultMax], X.[ChildMin],
           X.[ChildMax], X.[InfantMin], X.[InfantMax], X.[MaxPax], X.[BedRooms], X.[ExtraInfant], X.[InfantAge],
           X.[Details], @UserId, @UserTerminal
    FROM   [contract].[ContractRooms] AS X
    WHERE  X.[RevisionID] = @SourceID
    AND    X.[Active] = 1;

    INSERT INTO [contract].[ContractRoomPaxes]
           ([ContractRoomID], [PaxOrder], [Adult], [Child],
            [Child1From], [Child1To], [Child1Disc], [Child2From], [Child2To], [Child2Disc],
            [Child3From], [Child3To], [Child3Disc], [Child4From], [Child4To], [Child4Disc],
            [Child5From], [Child5To], [Child5Disc], [AdultMultiply], [ChildMultiply], [IsOpen], [IsVisible],
            [CreatedBy], [CreatedTerminal])
    SELECT N.[ContractRoomID], P.[PaxOrder], P.[Adult], P.[Child],
           P.[Child1From], P.[Child1To], P.[Child1Disc], P.[Child2From], P.[Child2To], P.[Child2Disc],
           P.[Child3From], P.[Child3To], P.[Child3Disc], P.[Child4From], P.[Child4To], P.[Child4Disc],
           P.[Child5From], P.[Child5To], P.[Child5Disc], P.[AdultMultiply], P.[ChildMultiply], P.[IsOpen],
           P.[IsVisible], @UserId, @UserTerminal
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN [contract].[ContractRooms] AS N
                   ON  N.[RevisionID] = @RevisionID
                   AND N.[RoomID] = X.[RoomID]
                   AND N.[Active] = 1
           INNER JOIN [contract].[ContractRoomPaxes] AS P
                   ON  P.[ContractRoomID] = X.[ContractRoomID]
                   AND P.[Active] = 1
    WHERE  X.[RevisionID] = @SourceID
    AND    X.[Active] = 1;

    EXECUTE [contract].[CopyRevisionRates] @SourceID, @RevisionID, @UserId, @UserTerminal;   -- #Periods, 099
END
GO

/* Kontratın dönemleri, revizyon ve tarih sırasıyla. @RevisionID <= 0 ise bütün revizyonlar. */
CREATE OR ALTER PROCEDURE [contract].[GetContractPeriodsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @RevisionID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractPeriods';

    SELECT P.[PeriodID], P.[RevisionID], R.[RevisionNo], K.[Code], P.[DateFrom], P.[DateTo],
           DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1 AS [Days], P.[MinStay], P.[ReleaseDays], P.[ChangeID],
           ISNULL(P.[MainPeriodID], 0) AS [MainPeriodID], CONVERT(bigint, P.[Version]) AS [RowVersion]
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON  P.[RevisionID] = R.[RevisionID]
                   AND P.[Active] = 1
           LEFT JOIN [contract].[PeriodCodes](@ContractID) AS K
                  ON K.[PeriodID] = P.[PeriodID]
    WHERE  R.[ContractID] = @ContractID
    AND    R.[Active] = 1
    AND    (ISNULL(@RevisionID, 0) <= 0 OR R.[RevisionID] = @RevisionID)
    ORDER BY R.[RevisionNo], P.[DateFrom], P.[PeriodID];
END
GO

/* @Request: CREATE | UPDATE | DELETE. NULL gelen alan değişmez; @MainPeriodID 0 ise dönemin kendi fiyatı olur.
   CREATE: @DateFrom gününü içeren dönemi böler ve o dönemin sonuna kadar sürer (@DateTo verilmez); verilmeyen alanlar
     bölünen dönemden, fiyatlar onun kullandığı dönemden alınır. Revizyonun ilk dönemi bütün tarihleri kaplar.
   UPDATE: @DateFrom önceki dönemin sonunu, @DateTo sonraki dönemin başını da değiştirir; komşu dönem yutulamaz.
   DELETE: günler önceki döneme (ilk dönemse sonrakine) geçer. Fiyatı başka dönemde kullanılan dönem silinemez. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractPeriods]
(
    @PeriodID     int,
    @RevisionID   int         = NULL,
    @DateFrom     date        = NULL,
    @DateTo       date        = NULL,
    @MinStay      smallint    = NULL,
    @ReleaseDays  smallint    = NULL,
    @ChangeID     int         = NULL,
    @MainPeriodID int         = NULL,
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
    DECLARE @RowVer     bigint = NULL;
    DECLARE @RowFrom    date;
    DECLARE @RowTo      date;
    DECLARE @PrevID     int = NULL;
    DECLARE @PrevFrom   date;
    DECLARE @NextID     int = NULL;
    DECLARE @NextTo     date;
    DECLARE @RowMain    int = NULL;
    DECLARE @PriceID    int = NULL;   -- fiyatı kopyalanacak dönem

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [contract].[RequireContractRowGrant] @UserId, @GrantLevel, 'ContractPeriods';
    EXECUTE [contract].[RequireEntryOpen];

    IF @MinStay < 0 OR @ReleaseDays < 0 OR @ChangeID NOT IN (14312, 14313, 14314)
        EXECUTE [system].[RaiseError] 400, 0, N'One of the period values is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SET @RevisionID = NULL;
            SELECT @RevisionID = P.[RevisionID]
            FROM   [contract].[ContractPeriods] AS P
            WHERE  P.[PeriodID] = @PeriodID
            AND    P.[Active] = 1;
        END;

        SELECT @ContractID = R.[ContractID]
        FROM   [contract].[ContractRevisions] AS R
        WHERE  R.[RevisionID] = @RevisionID
        AND    R.[Active] = 1;

        IF @ContractID IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF @Request = 'CREATE'
        BEGIN
            SET @PeriodID = NEXT VALUE FOR [contract].[PeriodID];

            IF NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                           WHERE P.[RevisionID] = @RevisionID AND P.[Active] = 1)
            BEGIN
                IF ISNULL(@MainPeriodID, 0) > 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The first period must have its own prices.';

                INSERT INTO [contract].[ContractPeriods]
                       ([PeriodID], [RevisionID], [DateFrom], [DateTo], [MinStay], [ReleaseDays], [ChangeID],
                        [CreatedBy], [CreatedTerminal])
                SELECT @PeriodID, R.[RevisionID], R.[DateFrom], R.[DateTo], ISNULL(@MinStay, 0),
                       ISNULL(@ReleaseDays, 0), ISNULL(@ChangeID, 14313), @UserId, @UserTerminal
                FROM   [contract].[ContractRevisions] AS R
                WHERE  R.[RevisionID] = @RevisionID;
            END
            ELSE
            BEGIN
                SELECT @PrevID      = P.[PeriodID],
                       @PriceID     = ISNULL(P.[MainPeriodID], P.[PeriodID]),
                       @RowTo       = P.[DateTo],
                       @MinStay     = ISNULL(@MinStay, P.[MinStay]),
                       @ReleaseDays = ISNULL(@ReleaseDays, P.[ReleaseDays]),
                       @ChangeID    = ISNULL(@ChangeID, P.[ChangeID])
                FROM   [contract].[ContractPeriods] AS P
                WHERE  P.[RevisionID] = @RevisionID
                AND    P.[Active] = 1
                AND    @DateFrom > P.[DateFrom]
                AND    @DateFrom <= P.[DateTo];

                IF @PrevID IS NULL
                    EXECUTE [system].[RaiseError] 400, 0,
                        N'The start date must be inside an existing period, after its first day.';

                UPDATE [contract].[ContractPeriods]
                SET    [DateTo]          = DATEADD(DAY, -1, @DateFrom),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [PeriodID] = @PrevID;

                INSERT INTO [contract].[ContractPeriods]
                       ([PeriodID], [RevisionID], [MainPeriodID], [DateFrom], [DateTo], [MinStay], [ReleaseDays],
                        [ChangeID], [CreatedBy], [CreatedTerminal])
                VALUES (@PeriodID, @RevisionID, NULLIF(@MainPeriodID, 0), @DateFrom, @RowTo, @MinStay, @ReleaseDays,
                        @ChangeID, @UserId, @UserTerminal);
            END;
        END
        ELSE
        BEGIN
            SELECT @RowVer   = CONVERT(bigint, P.[Version]),
                   @RowFrom  = P.[DateFrom],
                   @RowTo    = P.[DateTo],
                   @RowMain  = P.[MainPeriodID],
                   @DateFrom = ISNULL(@DateFrom, P.[DateFrom]),
                   @DateTo   = ISNULL(@DateTo, P.[DateTo])
            FROM   [contract].[ContractPeriods] AS P WITH (UPDLOCK, HOLDLOCK)
            WHERE  P.[PeriodID] = @PeriodID
            AND    P.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            SELECT TOP (1) @PrevID = P.[PeriodID], @PrevFrom = P.[DateFrom]
            FROM   [contract].[ContractPeriods] AS P
            WHERE  P.[RevisionID] = @RevisionID
            AND    P.[Active] = 1
            AND    P.[DateFrom] < @RowFrom
            ORDER BY P.[DateFrom] DESC;

            SELECT TOP (1) @NextID = P.[PeriodID], @NextTo = P.[DateTo]
            FROM   [contract].[ContractPeriods] AS P
            WHERE  P.[RevisionID] = @RevisionID
            AND    P.[Active] = 1
            AND    P.[DateFrom] > @RowFrom
            ORDER BY P.[DateFrom];
        END;

        IF @Request = 'UPDATE'
        BEGIN
            IF @DateFrom > @DateTo
               OR (@DateFrom <> @RowFrom AND (@PrevID IS NULL OR @DateFrom <= @PrevFrom))
               OR (@DateTo <> @RowTo AND (@NextID IS NULL OR @DateTo >= @NextTo))
                EXECUTE [system].[RaiseError] 400, 0,
                    N'The dates must stay between the neighbouring periods; the first and last day are fixed.';

            -- Tekil index (RevisionID, DateFrom): komşular ve dönem tek UPDATE ile yazılır.
            UPDATE P
            SET    [DateFrom]        = CASE WHEN P.[PeriodID] = @PeriodID THEN @DateFrom
                                            WHEN P.[PeriodID] = @NextID AND @DateTo <> @RowTo
                                                THEN DATEADD(DAY, 1, @DateTo)
                                            ELSE P.[DateFrom] END,
                   [DateTo]          = CASE WHEN P.[PeriodID] = @PeriodID THEN @DateTo
                                            WHEN P.[PeriodID] = @PrevID AND @DateFrom <> @RowFrom
                                                THEN DATEADD(DAY, -1, @DateFrom)
                                            ELSE P.[DateTo] END,
                   [MinStay]         = IIF(P.[PeriodID] = @PeriodID, ISNULL(@MinStay, P.[MinStay]), P.[MinStay]),
                   [ReleaseDays]     = IIF(P.[PeriodID] = @PeriodID, ISNULL(@ReleaseDays, P.[ReleaseDays]),
                                           P.[ReleaseDays]),
                   [ChangeID]        = IIF(P.[PeriodID] = @PeriodID, ISNULL(@ChangeID, P.[ChangeID]), P.[ChangeID]),
                   [MainPeriodID]    = IIF(P.[PeriodID] = @PeriodID,
                                           NULLIF(ISNULL(@MainPeriodID, P.[MainPeriodID]), 0), P.[MainPeriodID]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            FROM   [contract].[ContractPeriods] AS P
            WHERE  P.[PeriodID] = @PeriodID
            OR     (P.[PeriodID] = @PrevID AND @DateFrom <> @RowFrom)
            OR     (P.[PeriodID] = @NextID AND @DateTo <> @RowTo);
        END
        ELSE IF @Request = 'DELETE'
        BEGIN
            IF EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                       WHERE P.[MainPeriodID] = @PeriodID AND P.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The prices of this period are used by another period.';

            UPDATE [contract].[ContractPeriods]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [PeriodID] = @PeriodID;

            IF @PrevID IS NOT NULL
                UPDATE [contract].[ContractPeriods]
                SET    [DateTo]          = @RowTo,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [PeriodID] = @PrevID;
            ELSE
                UPDATE [contract].[ContractPeriods]
                SET    [DateFrom]        = @RowFrom,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [PeriodID] = @NextID;
        END;

        -- Fiyatı kullanılan dönem aynı revizyondadır ve kendi fiyatı vardır; başkasına fiyat veren dönem başka
        -- dönemin fiyatını kullanamaz.
        IF @Request <> 'DELETE'
           AND EXISTS (SELECT 1
                       FROM   [contract].[ContractPeriods] AS P
                              INNER JOIN [contract].[ContractPeriods] AS M
                                      ON M.[PeriodID] = P.[MainPeriodID]
                       WHERE  P.[RevisionID] = @RevisionID
                       AND    P.[Active] = 1
                       AND    (M.[RevisionID] <> P.[RevisionID] OR M.[Active] <> 1 OR M.[MainPeriodID] IS NOT NULL))
            EXECUTE [system].[RaiseError] 400, 0, N'The period whose prices are used must have its own prices.';

        -- Kendi fiyatına geçen dönem, o güne kadar kullandığı fiyatlarla başlar (099).
        IF @Request = 'UPDATE'
            SET @PriceID = @RowMain;
        IF @PriceID IS NOT NULL
           AND EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                       WHERE P.[PeriodID] = @PeriodID AND P.[MainPeriodID] IS NULL AND P.[Active] = 1)
            EXECUTE [contract].[CopyPeriodRates] @PriceID, @PeriodID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @PeriodID AS ItemID, 1 AS RequestResult;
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

/* Kontratın odaları, revizyon ve sırayla. @RevisionID <= 0 ise bütün revizyonlar. PaxCount satışa açık
   kombinasyon sayısıdır. */
CREATE OR ALTER PROCEDURE [contract].[GetContractRoomsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @RevisionID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractRooms';

    SELECT X.[ContractRoomID], X.[RevisionID], R.[RevisionNo], X.[RoomID],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName], X.[Order],
           X.[ContractCode], ISNULL(X.[BaseRoomID], 0) AS [BaseRoomID], ISNULL(B.[ContractCode], '') AS [BaseCode],
           X.[BaseFormula], ISNULL(X.[SellingRoomID], 0) AS [SellingRoomID],
           ISNULL(S.[ContractCode], '') AS [SellingCode], X.[Allotment], X.[Guaranteed], X.[SingleUse],
           X.[StandardBeds], X.[AdultMin], X.[AdultMax], X.[ChildMin], X.[ChildMax], X.[InfantMin],
           X.[InfantMax], X.[MaxPax], X.[BedRooms], X.[ExtraInfant], X.[InfantAge],
           (SELECT COUNT(*) FROM [contract].[ContractRoomPaxes] AS P
            WHERE P.[ContractRoomID] = X.[ContractRoomID] AND P.[Active] = 1 AND P.[IsOpen] = 1) AS [PaxCount],
           X.[Details], CONVERT(bigint, X.[Version]) AS [RowVersion]
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[RevisionID] = R.[RevisionID]
                   AND X.[Active] = 1
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = X.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS N
           LEFT JOIN [contract].[ContractRooms] AS B
                  ON  B.[RevisionID] = X.[RevisionID]
                  AND B.[RoomID] = X.[BaseRoomID]
                  AND B.[Active] = 1
           LEFT JOIN [contract].[ContractRooms] AS S
                  ON  S.[RevisionID] = X.[RevisionID]
                  AND S.[RoomID] = X.[SellingRoomID]
                  AND S.[Active] = 1
    WHERE  R.[ContractID] = @ContractID
    AND    R.[Active] = 1
    AND    (ISNULL(@RevisionID, 0) <= 0 OR R.[RevisionID] = @RevisionID)
    ORDER BY R.[RevisionNo], X.[Order], X.[ContractRoomID];
END
GO

/* @Request: CREATE | UPDATE | DELETE. NULL gelen alan değişmez; @BaseRoomID ve @SellingRoomID 0 ise temizlenir;
   @ContractCode boş ise oda kartının kodu yazılır.
   CREATE: @ContractID + @RoomID; oda kontratın bütün revizyonlarına oda kartındaki kapasiteyle eklenir. ItemID ilk
     fiyattaki satırdır. Diğer alanlar CREATE'te kullanılmaz; sonradan UPDATE edilir.
   UPDATE: yalnızca o revizyonun satırı. Yeni formül bütün dönemlere uygulanır, yeni baz odayla fiyat o odadan
     yeniden hesaplanır; ikisi de bu odadan türeyen fiyatları değiştirir (099).
   DELETE: oda bütün revizyonlardan çıkar. Fiyatı ya da kontenjanı başka odada kullanılan oda silinemez (409). */
CREATE OR ALTER PROCEDURE [contract].[CrudContractRooms]
(
    @ContractRoomID int,
    @ContractID     int            = NULL,
    @RoomID         int            = NULL,
    @Order          smallint       = NULL,
    @ContractCode   varchar(20)    = NULL,
    @BaseRoomID     int            = NULL,
    @BaseFormula    varchar(20)    = NULL,
    @SellingRoomID  int            = NULL,
    @Allotment      smallint       = NULL,
    @Guaranteed     smallint       = NULL,
    @SingleUse      smallint       = NULL,
    @StandardBeds   tinyint        = NULL,
    @AdultMin       tinyint        = NULL,
    @AdultMax       tinyint        = NULL,
    @ChildMin       tinyint        = NULL,
    @ChildMax       tinyint        = NULL,
    @InfantMin      tinyint        = NULL,
    @InfantMax      tinyint        = NULL,
    @MaxPax         tinyint        = NULL,
    @BedRooms       tinyint        = NULL,
    @ExtraInfant    tinyint        = NULL,
    @InfantAge      numeric(6, 2)  = NULL,
    @Details        varchar(4000)  = NULL,
    @RowVersion     bigint         = NULL,
    @UserId         int,
    @UserTerminal   varchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @RevisionID int = NULL;
    DECLARE @HotelID    int = NULL;
    DECLARE @RowRoom    int = NULL;
    DECLARE @RowVer     bigint;
    DECLARE @RowAllot   smallint;
    DECLARE @CardCode   varchar(20);
    DECLARE @Changed    bit = 0;
    DECLARE @RowFormula varchar(20);
    DECLARE @RowBase    int;
    DECLARE @NewFormula bit;
    DECLARE @NewBase    bit;
    DECLARE @Cycle      bit;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [contract].[RequireContractRowGrant] @UserId, @GrantLevel, 'ContractRooms';
    EXECUTE [contract].[RequireEntryOpen];

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SET @ContractID = NULL;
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
        END;

        EXECUTE [contract].[LockContractHotel] @ContractID, @HotelID OUTPUT;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Rooms] AS K WITH (UPDLOCK, HOLDLOCK)
                           WHERE K.[RoomID] = @RoomID AND K.[HotelID] = @HotelID AND K.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The room is not an active room of the hotel.';

            IF NOT EXISTS (SELECT 1 FROM [common].[Rooms] AS K
                           WHERE K.[RoomID] = @RoomID AND K.[AdultMax] >= 1 AND K.[AdultMin] <= K.[AdultMax])
                EXECUTE [system].[RaiseError] 422, 0, N'Enter the capacity of the room in the hotel card first.';

            IF NOT EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                           WHERE R.[ContractID] = @ContractID AND R.[Active] = 1
                           AND   NOT EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS X
                                             WHERE X.[RevisionID] = R.[RevisionID] AND X.[RoomID] = @RoomID
                                             AND   X.[Active] = 1))
                EXECUTE [system].[RaiseError] 409, 0, N'The room is already in this contract.';

            INSERT INTO [contract].[ContractRooms]
                   ([RevisionID], [RoomID], [Order], [ContractCode], [StandardBeds], [AdultMin], [AdultMax],
                    [ChildMin], [ChildMax], [InfantMin], [InfantMax], [MaxPax], [BedRooms], [ExtraInfant], [InfantAge],
                    [Details], [CreatedBy], [CreatedTerminal])
            SELECT R.[RevisionID], K.[RoomID], K.[Order], ISNULL(K.[AlterCode], ''), K.[StandartBed], K.[AdultMin],
                   K.[AdultMax],
                   IIF(K.[ChildMin] > K.[ChildMax], K.[ChildMax], K.[ChildMin]), K.[ChildMax],
                   IIF(K.[InfantMin] > K.[InfantMax], K.[InfantMax], K.[InfantMin]), K.[InfantMax],
                   IIF(K.[MaxPax] > 0, K.[MaxPax], K.[AdultMax] + K.[ChildMax]), K.[BedRooms],
                   IIF(K.[InfantSts] > 0, 1, 0), K.[InfantAge],
                   CONCAT('{"childAges":', ISNULL(JSON_QUERY(J.[Json], '$.childAges'), '[]'),
                          ',"Adults":', ISNULL(JSON_QUERY(J.[Json], '$.Adults'), '[]'), '}'), @UserId, @UserTerminal
            FROM   [contract].[ContractRevisions] AS R
                   INNER JOIN [common].[Rooms] AS K
                           ON K.[RoomID] = @RoomID
                   CROSS APPLY (SELECT IIF(ISJSON(K.[Details]) = 1, K.[Details], '{}') AS [Json]) AS J
            WHERE  R.[ContractID] = @ContractID
            AND    R.[Active] = 1
            AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS X
                               WHERE X.[RevisionID] = R.[RevisionID] AND X.[RoomID] = @RoomID AND X.[Active] = 1);

            SELECT TOP (1) @ContractRoomID = X.[ContractRoomID]
            FROM   [contract].[ContractRevisions] AS R
                   INNER JOIN [contract].[ContractRooms] AS X
                           ON  X.[RevisionID] = R.[RevisionID]
                           AND X.[RoomID] = @RoomID
                           AND X.[Active] = 1
            WHERE  R.[ContractID] = @ContractID
            AND    R.[Active] = 1
            ORDER BY R.[RevisionNo];

            SET @Changed = 1;
        END
        ELSE
        BEGIN
            SELECT @RowRoom  = X.[RoomID],
                   @RowVer   = CONVERT(bigint, X.[Version]),
                   @RowAllot = X.[Allotment],
                   @CardCode = ISNULL(K.[AlterCode], ''),
                   @RowFormula = X.[BaseFormula],
                   @RowBase  = X.[BaseRoomID],
                   @Changed  = IIF(X.[StandardBeds] <> ISNULL(@StandardBeds, X.[StandardBeds])
                                   OR X.[AdultMin] <> ISNULL(@AdultMin, X.[AdultMin])
                                   OR X.[AdultMax] <> ISNULL(@AdultMax, X.[AdultMax])
                                   OR X.[ChildMax] <> ISNULL(@ChildMax, X.[ChildMax])
                                   OR X.[MaxPax] <> ISNULL(@MaxPax, X.[MaxPax])
                                   OR X.[InfantAge] <> ISNULL(@InfantAge, X.[InfantAge])
                                   OR X.[Details] <> ISNULL(@Details, X.[Details]), 1, 0)
            FROM   [contract].[ContractRooms] AS X WITH (UPDLOCK, HOLDLOCK)
                   INNER JOIN [common].[Rooms] AS K
                           ON K.[RoomID] = X.[RoomID]
            WHERE  X.[ContractRoomID] = @ContractRoomID
            AND    X.[Active] = 1;

            IF @RowRoom IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'UPDATE'
        BEGIN
            IF ISNULL(NULLIF(@RoomID, 0), @RowRoom) <> @RowRoom
                EXECUTE [system].[RaiseError] 422, 0, N'The room of a contract row cannot be changed.';

            IF ISNULL(@Allotment, @RowAllot) <> @RowAllot
               AND EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                           WHERE R.[RevisionID] = @RevisionID AND R.[Status] = 1)
                EXECUTE [system].[RaiseError] 422, 0,
                    N'The allotment of a published contract is changed on the allotment screen.';

            IF @Details IS NOT NULL AND ISJSON(@Details) = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The room details are not valid JSON.';

            -- Formül: işaret ve sayı, isteğe bağlı ikinci işlem (*1.25, +5, *1.5+10).
            IF EXISTS (SELECT 1 FROM [contract].[FormulaParts](@BaseFormula) AS F
                       WHERE F.[IsValid] = 0 OR F.[IsLong] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The price formula is not valid. Example: *1.25 or +5';
            IF @BaseFormula IS NOT NULL
                SET @BaseFormula = (SELECT F.[Clean] FROM [contract].[FormulaParts](@BaseFormula) AS F);

            IF EXISTS (SELECT 1
                       FROM  (VALUES (@BaseRoomID), (@SellingRoomID)) AS V ([RoomID])
                       WHERE  V.[RoomID] > 0
                       AND    (V.[RoomID] = @RowRoom
                               OR NOT EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS X
                                              WHERE X.[RevisionID] = @RevisionID AND X.[RoomID] = V.[RoomID]
                                              AND   X.[Active] = 1)))
                EXECUTE [system].[RaiseError] 400, 0, N'The base room must be another room of the same contract.';

            -- Fiyat zinciri kendine dönemez: yeni baz odanın bazları arasında bu oda olamaz.
            IF @BaseRoomID > 0
            BEGIN
                WITH Bases AS
                (
                    SELECT X.[RoomID], X.[BaseRoomID], 1 AS [Depth]
                    FROM   [contract].[ContractRooms] AS X
                    WHERE  X.[RevisionID] = @RevisionID
                    AND    X.[RoomID] = @BaseRoomID
                    AND    X.[Active] = 1
                    UNION ALL
                    SELECT X.[RoomID], X.[BaseRoomID], B.[Depth] + 1
                    FROM   Bases AS B
                           INNER JOIN [contract].[ContractRooms] AS X
                                   ON  X.[RevisionID] = @RevisionID
                                   AND X.[RoomID] = B.[BaseRoomID]
                                   AND X.[Active] = 1
                    WHERE  B.[BaseRoomID] <> @RowRoom
                    AND    B.[Depth] < 50
                )
                SELECT @Cycle = MAX(IIF(B.[BaseRoomID] = @RowRoom OR B.[Depth] = 50, 1, 0))
                FROM   Bases AS B;
                IF @Cycle = 1
                    EXECUTE [system].[RaiseError] 400, 0, N'The price of the base room already depends on this room.';
            END;

            SET @NewFormula = IIF(@BaseFormula <> @RowFormula, 1, 0);
            SET @NewBase    = IIF(@BaseRoomID > 0 AND @BaseRoomID <> ISNULL(@RowBase, 0), 1, 0);

            UPDATE [contract].[ContractRooms]
            SET    [Order]           = ISNULL(@Order, [Order]),
                   [ContractCode]    = IIF(@ContractCode IS NULL, [ContractCode],
                                           ISNULL(NULLIF(LTRIM(RTRIM(@ContractCode)), ''), @CardCode)),
                   [BaseRoomID]      = NULLIF(ISNULL(@BaseRoomID, [BaseRoomID]), 0),
                   [BaseFormula]     = ISNULL(@BaseFormula, [BaseFormula]),
                   [SellingRoomID]   = NULLIF(ISNULL(@SellingRoomID, [SellingRoomID]), 0),
                   [Allotment]       = ISNULL(@Allotment, [Allotment]),
                   [Guaranteed]      = ISNULL(@Guaranteed, [Guaranteed]),
                   [SingleUse]       = ISNULL(@SingleUse, [SingleUse]),
                   [StandardBeds]    = ISNULL(@StandardBeds, [StandardBeds]),
                   [AdultMin]        = ISNULL(@AdultMin, [AdultMin]),
                   [AdultMax]        = ISNULL(@AdultMax, [AdultMax]),
                   [ChildMin]        = ISNULL(@ChildMin, [ChildMin]),
                   [ChildMax]        = ISNULL(@ChildMax, [ChildMax]),
                   [InfantMin]       = ISNULL(@InfantMin, [InfantMin]),
                   [InfantMax]       = ISNULL(@InfantMax, [InfantMax]),
                   [MaxPax]          = ISNULL(@MaxPax, [MaxPax]),
                   [BedRooms]        = ISNULL(@BedRooms, [BedRooms]),
                   [ExtraInfant]     = ISNULL(@ExtraInfant, [ExtraInfant]),
                   [InfantAge]       = ISNULL(@InfantAge, [InfantAge]),
                   [Details]         = ISNULL(@Details, [Details]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ContractRoomID] = @ContractRoomID;

            IF EXISTS (SELECT 1
                       FROM   [contract].[ContractRooms] AS X
                              INNER JOIN [contract].[ContractRooms] AS Y
                                      ON  Y.[RevisionID] = X.[RevisionID]
                                      AND Y.[ContractRoomID] <> X.[ContractRoomID]
                                      AND Y.[ContractCode] = X.[ContractCode]
                                      AND Y.[Active] = 1
                       WHERE  X.[ContractRoomID] = @ContractRoomID
                       AND    @ContractCode IS NOT NULL)
                EXECUTE [system].[RaiseError] 409, 0, N'Another room of the contract has the same code.';

            IF @NewFormula = 1 OR @NewBase = 1
                EXECUTE [contract].[SetRoomFormula] @ContractRoomID, @NewFormula, @NewBase, @UserId, @UserTerminal;
        END
        ELSE IF @Request = 'DELETE'
        BEGIN
            IF EXISTS (SELECT 1
                       FROM   [contract].[ContractRevisions] AS R
                              INNER JOIN [contract].[ContractRooms] AS X
                                      ON  X.[RevisionID] = R.[RevisionID]
                                      AND X.[Active] = 1
                       WHERE  R.[ContractID] = @ContractID
                       AND    R.[Active] = 1
                       AND    (X.[BaseRoomID] = @RowRoom OR X.[SellingRoomID] = @RowRoom))
                EXECUTE [system].[RaiseError] 409, 0,
                    N'The price or the allotment of this room is used by another room of the contract.';

            UPDATE X
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            FROM   [contract].[ContractRoomPaxes] AS X
                   INNER JOIN [contract].[ContractRooms] AS Y
                           ON Y.[ContractRoomID] = X.[ContractRoomID]
                   INNER JOIN [contract].[ContractRevisions] AS R
                           ON R.[RevisionID] = Y.[RevisionID]
            WHERE  R.[ContractID] = @ContractID
            AND    Y.[RoomID] = @RowRoom
            AND    X.[Active] = 1;

            UPDATE X
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            FROM   [contract].[ContractRooms] AS X
                   INNER JOIN [contract].[ContractRevisions] AS R
                           ON R.[RevisionID] = X.[RevisionID]
            WHERE  R.[ContractID] = @ContractID
            AND    X.[RoomID] = @RowRoom
            AND    X.[Active] = 1;
        END;

        IF @Changed = 1 AND @Request = 'CREATE'
            EXECUTE [contract].[SetContractRoomPaxes] @ContractID, NULL, @UserId, @UserTerminal, @RoomID;
        ELSE IF @Changed = 1 AND @Request = 'UPDATE'
            EXECUTE [contract].[SetContractRoomPaxes] @ContractID, @ContractRoomID, @UserId, @UserTerminal;

        IF @Request <> 'UPDATE'
            EXECUTE [contract].[FitContractRoomShares] @ContractID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @ContractRoomID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() = 547
            EXECUTE [system].[RaiseError] 400, 0, N'The room capacity or one of the other values is not valid.';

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

/* Kontrat odasının kombinasyonları. ChildText: çocukların bantları (oda kartının Paxes sekmesiyle aynı biçim). */
CREATE OR ALTER PROCEDURE [contract].[GetContractRoomPaxesList]
(
    @UserId         int,
    @Language       varchar(3) = 'EN',
    @ContractRoomID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractRooms';

    SELECT X.[ContractPaxID], X.[ContractRoomID], X.[PaxOrder], X.[Adult], X.[Child],
           ISNULL((SELECT STRING_AGG(CONCAT(K.[F], '-', FORMAT(K.[T], N'0.##'), ' %', FORMAT(K.[D], N'0.##')), ' + ')
                          WITHIN GROUP (ORDER BY K.[N])
                   FROM   (VALUES (1, X.[Child1From], X.[Child1To], X.[Child1Disc]),
                                  (2, X.[Child2From], X.[Child2To], X.[Child2Disc]),
                                  (3, X.[Child3From], X.[Child3To], X.[Child3Disc]),
                                  (4, X.[Child4From], X.[Child4To], X.[Child4Disc]),
                                  (5, X.[Child5From], X.[Child5To], X.[Child5Disc])) AS K ([N], [F], [T], [D])
                   WHERE  K.[T] > 0), N'') AS [ChildText],
           X.[AdultMultiply], X.[ChildMultiply], X.[IsOpen], X.[IsVisible],
           CONVERT(bigint, X.[Version]) AS [RowVersion]
    FROM   [contract].[ContractRoomPaxes] AS X
    WHERE  X.[ContractRoomID] = @ContractRoomID
    AND    X.[Active] = 1
    ORDER BY X.[PaxOrder];
END
GO

/* Yalnızca UPDATE: satışa açık (@IsOpen) ve fiyat ekranında görünür (@IsVisible) işaretleri. Kombinasyonlar odanın
   kapasitesinden üretilir; elle eklenmez ve silinmez (422). */
CREATE OR ALTER PROCEDURE [contract].[CrudContractRoomPaxes]
(
    @ContractPaxID int,
    @IsOpen        tinyint     = NULL,
    @IsVisible     tinyint     = NULL,
    @RowVersion    bigint      = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF ISNULL(@Request, '') <> 'UPDATE'
        EXECUTE [system].[RaiseError] 422, 0, N'Room pax combinations are created by the room; only flags can change.';

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10442, 'ContractRooms';
    EXECUTE [contract].[RequireEntryOpen];

    IF @IsOpen > 1 OR @IsVisible > 1
        EXECUTE [system].[RaiseError] 400, 0, N'Flags must be 0 or 1.';

    IF NOT EXISTS (SELECT 1 FROM [contract].[ContractRoomPaxes] AS X
                   WHERE X.[ContractPaxID] = @ContractPaxID AND X.[Active] = 1)
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    UPDATE [contract].[ContractRoomPaxes]
    SET    [IsOpen]          = ISNULL(@IsOpen, [IsOpen]),
           [IsVisible]       = ISNULL(@IsVisible, [IsVisible]),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    WHERE  [ContractPaxID] = @ContractPaxID
    AND    [Active] = 1
    AND    (@RowVersion IS NULL OR CONVERT(bigint, [Version]) = @RowVersion);

    IF @@ROWCOUNT = 0
        EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

    SELECT @ContractPaxID AS ItemID, 1 AS RequestResult;
END
GO

/* Odaların operatör payları: paylaşımdaki her operatör için odanın kodu, kontenjanı ve satışa açıklığı.
   @RoomID <= 0 ise kontratın bütün odaları. PoolCode: kontenjanı kullanılan operatör (boş: kendisi). */
CREATE OR ALTER PROCEDURE [contract].[GetContractRoomSharesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @RoomID     int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10444, 'ContractRooms';

    SELECT X.[RoomShareID], X.[ContractID], X.[RoomID], X.[OperatorID],
           ISNULL(O.[OperatorCode], N'') AS [OperatorCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [OperatorName],
           COALESCE(X.[RoomCode], C.[ContractCode], '') AS [RoomCode], X.[IsOpen], X.[IsExporting],
           X.[Allotment], X.[Guaranteed], X.[SingleUse], ISNULL(X.[PoolOperatorID], 0) AS [PoolOperatorID],
           ISNULL(Q.[OperatorCode], N'') AS [PoolCode], CONVERT(bigint, X.[Version]) AS [RowVersion]
    FROM   [contract].[ContractRoomShares] AS X
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = X.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
           LEFT JOIN [common].[Operators] AS Q
                  ON Q.[OperatorID] = X.[PoolOperatorID]
           OUTER APPLY (SELECT TOP (1) Y.[ContractCode], Y.[Order]
                        FROM   [contract].[ContractRevisions] AS R
                               INNER JOIN [contract].[ContractRooms] AS Y
                                       ON  Y.[RevisionID] = R.[RevisionID]
                                       AND Y.[RoomID] = X.[RoomID]
                                       AND Y.[Active] = 1
                        WHERE  R.[ContractID] = X.[ContractID]
                        AND    R.[Active] = 1
                        ORDER BY R.[RevisionNo]) AS C
    WHERE  X.[ContractID] = @ContractID
    AND    X.[Active] = 1
    AND    (ISNULL(@RoomID, 0) <= 0 OR X.[RoomID] = @RoomID)
    ORDER BY C.[Order], X.[RoomID], O.[OperatorCode], X.[RoomShareID];
END
GO

/* Yalnızca UPDATE: satırlar kontratın odaları ve paylaşımlarıyla birlikte açılır ve kapanır (422). NULL gelen alan
   değişmez; @RoomCode boş ise odanın kontrat koduna, @PoolOperatorID 0 ise operatörün kendi kontenjanına döner.
   Birlikte işaretlenen operatörlerden ([contract].[JointOperators], Sql\093) birinin odası satışa ya da export'a
   açılınca diğerlerinin aynı odası da açılır; kapatmak yalnızca o operatör içindir. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractRoomShares]
(
    @RoomShareID    int,
    @RoomCode       varchar(20) = NULL,
    @IsOpen         tinyint     = NULL,
    @IsExporting    tinyint     = NULL,
    @Allotment      smallint    = NULL,
    @Guaranteed     smallint    = NULL,
    @SingleUse      smallint    = NULL,
    @PoolOperatorID int         = NULL,
    @RowVersion     bigint      = NULL,
    @UserId         int,
    @UserTerminal   varchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @OperatorID int = NULL, @ContractID int, @RoomID int;
    DECLARE @Opened TABLE ([IsOpen] bit NOT NULL, [IsExporting] bit NOT NULL);

    IF ISNULL(@Request, '') <> 'UPDATE'
        EXECUTE [system].[RaiseError] 422, 0, N'Room sharing rows follow the rooms and the operators of the contract.';

    EXECUTE [contract].[RequireContractRowGrant] @UserId, 10442, 'ContractRooms';
    EXECUTE [contract].[RequireEntryOpen];

    IF @IsOpen > 1 OR @IsExporting > 1 OR @Allotment < 0 OR @Guaranteed < 0 OR @SingleUse < 0
        EXECUTE [system].[RaiseError] 400, 0, N'One of the sharing values is not valid.';

    SELECT @OperatorID = X.[OperatorID], @ContractID = X.[ContractID], @RoomID = X.[RoomID]
    FROM   [contract].[ContractRoomShares] AS X
    WHERE  X.[RoomShareID] = @RoomShareID
    AND    X.[Active] = 1;

    IF @OperatorID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    IF @PoolOperatorID = @OperatorID
        SET @PoolOperatorID = 0;

    IF @PoolOperatorID > 0
       AND NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O
                       WHERE O.[OperatorID] = @PoolOperatorID AND O.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';

    BEGIN TRANSACTION;

    UPDATE [contract].[ContractRoomShares]
    SET    [RoomCode]        = IIF(@RoomCode IS NULL, [RoomCode], NULLIF(LTRIM(RTRIM(@RoomCode)), '')),
           [IsOpen]          = ISNULL(@IsOpen, [IsOpen]),
           [IsExporting]     = ISNULL(@IsExporting, [IsExporting]),
           [Allotment]       = ISNULL(@Allotment, [Allotment]),
           [Guaranteed]      = ISNULL(@Guaranteed, [Guaranteed]),
           [SingleUse]       = ISNULL(@SingleUse, [SingleUse]),
           [PoolOperatorID]  = NULLIF(ISNULL(@PoolOperatorID, [PoolOperatorID]), 0),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    OUTPUT IIF(inserted.[IsOpen] = 1 AND deleted.[IsOpen] = 0, 1, 0),
           IIF(inserted.[IsExporting] = 1 AND deleted.[IsExporting] = 0, 1, 0)
    INTO   @Opened ([IsOpen], [IsExporting])
    WHERE  [RoomShareID] = @RoomShareID
    AND    [Active] = 1
    AND    (@RowVersion IS NULL OR CONVERT(bigint, [Version]) = @RowVersion);

    IF @@ROWCOUNT = 0
        EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

    UPDATE X
    SET    [IsOpen]          = IIF(P.[IsOpen] = 1, 1, X.[IsOpen]),
           [IsExporting]     = IIF(P.[IsExporting] = 1, 1, X.[IsExporting]),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRoomShares] AS X
           INNER JOIN [contract].[JointOperators]() AS J
                   ON J.[OperatorID] = X.[OperatorID]
           CROSS JOIN @Opened AS P
    WHERE  X.[ContractID] = @ContractID
    AND    X.[RoomID] = @RoomID
    AND    X.[RoomShareID] <> @RoomShareID
    AND    X.[Active] = 1
    AND    ((P.[IsOpen] = 1 AND X.[IsOpen] = 0) OR (P.[IsExporting] = 1 AND X.[IsExporting] = 0))
    AND    EXISTS (SELECT 1 FROM [contract].[JointOperators]() AS O WHERE O.[OperatorID] = @OperatorID);

    COMMIT TRANSACTION;

    SELECT @RoomShareID AS ItemID, 1 AS RequestResult;
END
GO
