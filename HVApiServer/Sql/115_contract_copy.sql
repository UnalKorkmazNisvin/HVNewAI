/* ============================================================================
   HappyVerse - Kontrat kopyalama (form 10240 Contract Entry; 26.12.2026)
   Tekrar çalıştırılabilir. Önce 093, 096 (bu script'le değişen hali), 099, 102, 107 ve 110 çalışmış olmalıdır.

   Yeni kontrat, aynı otelin bir kontratından taslak olarak açılır (eski tspServiceOfCopying). Kullanım (2026'da
   girilen kontratların 3/4'ü kopyadır): sonraki sezon, aynı sezonda başka operatör, alıştan satış kontratı.

   Kopyalanan : kontratın alanları, ülkeleri, iptal koşulları, paylaşımdaki operatörleri; seçilen fiyatın (revizyon)
                dönemleri, odaları, kombinasyonları ve fiyatları; oda paylaşımları; kontratla alınan (TakenID 14308)
                aksiyonlar odaları, operatörleri, ödemeleri ve birleşme satırlarıyla.
   Değişen    : dönem ve aksiyon tarihleri, iki kontratın başlangıç yılları arasındaki fark kadar kayar. Kontratın
                operatörü değişirse eski operatörün yerine yenisi geçer. Fiyat @PriceRate yüzdesiyle değişebilir.
   Kopyalanmaz: diğer revizyonlar, sonradan alınan aksiyonlar (SPO), günlük kontenjan ve stop sale. Yeni kontratın gün
                satırları yayına alınınca oda sayılarından açılır (107).
   Durum      : kontrat, otel onayı ve aksiyonlar taslaktır (3); yayına alma ayrı işlemdir, çakışma orada denetlenir.
   Yetki      : 10240 Create; aksiyon kopyalanıyorsa 10244 Create da. 'ContractEntryOpen' = 0 iken 422 döner (093).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Ekran metinleri (label, 1003). Masaüstünün aynı metinleri tr.json'dadır. Yalnızca İngilizcesi label'larda olmayan
   metin eklenir. */
IF EXISTS (SELECT 1
           FROM   [system].[Captions] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CaptionID]')
           WHERE  C.[CaptionID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CaptionID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Captions were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    INSERT INTO [system].[Captions]
        ([CaptionID], [CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level],
         [IconID])
    SELECT NEXT VALUE FOR [system].[CaptionID] OVER (ORDER BY V.[Order]),
           1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1851, N'Copy Contract', N'Kontratı Kopyala'),
                (1852, N'Price Change (%)', N'Fiyat Değişimi (%)'),
                (1853, N'Copy Prices', N'Fiyatları Kopyala'),
                (1854, N'Copy Allotments', N'Kontenjanları Kopyala'),
                (1855, N'Copy Actions', N'Aksiyonları Kopyala')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                              CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                       WHERE  C.[CaptionType] = 1003
                       AND    C.[Active] = 1
                       AND    T.TextEN = V.[NameEN]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1851 AND 1855
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Kopyanın önerisi: seçilen sezonda (@SeasonID <= 0 ise kaynağın bir yıl sonraki sezonu) kontratın tarihleri. Tarihler
   sonraki sezonda bir yıl, seçilen sezonda iki sezonun başlangıç yılları arasındaki fark kadar kayar; kayan tarihler o
   sezona hiç değmiyorsa sezonun tarihleri gelir. Ucu açık sezon (S9999: 2021 - 2099) kendiliğinden önerilmez ve yılı
   anlamlı değildir: seçilirse tarihler kaymaz. Satış tarihleri konaklama tarihlerini aşmaz (093
   RequireContractDates). ...Count: kopyalanacak satırlar. EntryOpen 0 ise kontrat girişi eski sistemdedir. */
CREATE OR ALTER PROCEDURE [contract].[GetContractCopiesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @SeasonID   int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    WITH Source AS
    (
        SELECT C.[ContractID], R.[RevisionID], R.[DateFrom], R.[DateTo], R.[SalesFrom], R.[SalesTo], S.[CommonID],
               -- 400 günden uzun sezon ucu açıktır.
               IIF(DATEDIFF(DAY, S.[DateFrom], S.[DateTo]) <= 400, S.[DateFrom], R.[DateFrom]) AS [SeasonFrom]
        FROM   [contract].[Contracts] AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[RevisionNo] = 0
                       AND R.[Active] = 1
               INNER JOIN [system].[Commons] AS S
                       ON S.[CommonID] = C.[SeasonID]
        WHERE  C.[ContractID] = @ContractID
        AND    C.[Active] = 1
    )
    SELECT S.[ContractID], ISNULL(N.[CommonID], S.[CommonID]) AS [SeasonID], F.[DateFrom], F.[DateTo],
           IIF(D.[SalesFrom] > F.[DateFrom], F.[DateFrom], D.[SalesFrom]) AS [SalesFrom],
           IIF(D.[SalesTo] > F.[DateTo] OR D.[SalesTo] < F.[DateFrom], F.[DateTo], D.[SalesTo]) AS [SalesTo],
           (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS X
            WHERE X.[RevisionID] = S.[RevisionID] AND X.[Active] = 1) AS [PeriodCount],
           (SELECT COUNT(*) FROM [contract].[ContractRooms] AS X
            WHERE X.[RevisionID] = S.[RevisionID] AND X.[Active] = 1) AS [RoomCount],
           (SELECT COUNT(*) FROM [contract].[ContractShares] AS X
            WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1) AS [ShareCount],
           (SELECT COUNT(*) FROM [contract].[ContractActions] AS X
            WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1 AND X.[TakenID] = 14308) AS [ActionCount],
           ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'ContractEntryOpen'), 0) AS [EntryOpen]
    FROM   Source AS S
           -- Sonraki sezon: bir yıl sonraki günleri en çok kapsayan sezon; birden çoksa en kısası.
           OUTER APPLY (SELECT TOP (1) X.[CommonID], X.[DateFrom], X.[DateTo]
                        FROM   [system].[Commons] AS X
                               CROSS APPLY (SELECT DATEADD(YEAR, 1, S.[DateFrom]) AS [DateFrom],
                                                   DATEADD(YEAR, 1, S.[DateTo]) AS [DateTo]) AS Y
                        WHERE  X.[CommonType] = 1197
                        AND    X.[Active] = 1
                        AND   ((@SeasonID > 0 AND X.[CommonID] = @SeasonID)
                               OR (ISNULL(@SeasonID, 0) <= 0 AND X.[Status] = 1
                                   AND X.[DateFrom] <= Y.[DateTo] AND X.[DateTo] >= Y.[DateFrom]
                                   AND DATEDIFF(DAY, X.[DateFrom], X.[DateTo]) <= 400))
                        ORDER BY DATEDIFF(DAY, IIF(X.[DateFrom] > Y.[DateFrom], X.[DateFrom], Y.[DateFrom]),
                                               IIF(X.[DateTo] < Y.[DateTo], X.[DateTo], Y.[DateTo])) DESC,
                                 DATEDIFF(DAY, X.[DateFrom], X.[DateTo]), X.[CommonID]) AS N
           CROSS APPLY (SELECT CASE WHEN N.[CommonID] IS NULL OR DATEDIFF(DAY, N.[DateFrom], N.[DateTo]) > 400 THEN 0
                                    WHEN ISNULL(@SeasonID, 0) <= 0 THEN 1
                                    ELSE ISNULL(DATEDIFF(YEAR, S.[SeasonFrom], N.[DateFrom]), 0) END AS [Years]) AS Y
           CROSS APPLY (SELECT DATEADD(YEAR, Y.[Years], S.[DateFrom]) AS [DateFrom],
                               DATEADD(YEAR, Y.[Years], S.[DateTo]) AS [DateTo],
                               DATEADD(YEAR, Y.[Years], S.[SalesFrom]) AS [SalesFrom],
                               DATEADD(YEAR, Y.[Years], S.[SalesTo]) AS [SalesTo]) AS D
           CROSS APPLY (SELECT IIF(D.[DateFrom] > N.[DateTo] OR D.[DateTo] < N.[DateFrom], N.[DateFrom], D.[DateFrom])
                                   AS [DateFrom],
                               IIF(D.[DateFrom] > N.[DateTo] OR D.[DateTo] < N.[DateFrom], N.[DateTo], D.[DateTo])
                                   AS [DateTo]) AS F;
END
GO

/* Kopyalanan revizyonun fiyatlarını @PriceRate yüzdesiyle değiştirir. Elle yazılan fiyatlar (bazı olmayan oda, bazından
   farklı girilmiş hücre) yüzdeyle, bazı olan odalar baz odanın yeni fiyatından kendi formülüyle hesaplanır; formüldeki
   ekleme (+10) yüzdeyle değişmez. Kombinasyonda elle yazılan fiyat da yüzdeyle değişir. Eski sistemden formülüyle
   uyuşmadan gelmiş birim fiyat korunur ve yüzdeyle değişir. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[ChangeRevisionPrices]
(
    @RevisionID   int,
    @PriceRate    numeric(7, 3),
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Factor numeric(9, 5) = 1 + @PriceRate / 100;

    CREATE TABLE #Prices
    (
        [PeriodID]   int            NOT NULL,
        [RoomID]     int            NOT NULL,
        [RateID]     int            NOT NULL,
        [BaseRoomID] int            NULL,      -- NULL: fiyatı kendisinindir
        [Formula]    varchar(20)    NOT NULL,
        [BaseRate]   numeric(15, 2) NOT NULL,
        [UnitRate]   numeric(15, 2) NOT NULL,
        [ByFormula]  bit            NOT NULL,
        PRIMARY KEY ([PeriodID], [RoomID]),
        INDEX [IX_Prices_Base] ([PeriodID], [BaseRoomID])
    );

    INSERT INTO #Prices ([PeriodID], [RoomID], [RateID], [BaseRoomID], [Formula], [BaseRate], [UnitRate], [ByFormula])
    SELECT T.[PeriodID], X.[RoomID], T.[RateID], IIF(B.[UnitRate] = T.[BaseRate], X.[BaseRoomID], NULL), F.[Formula],
           T.[BaseRate], T.[UnitRate],
           IIF([contract].[ApplyFormula](T.[BaseRate], F.[Formula]) = T.[UnitRate], 1, 0)
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN [contract].[ContractRates] AS T
                   ON  T.[ContractRoomID] = X.[ContractRoomID]
                   AND T.[Active] = 1
           CROSS APPLY (SELECT ISNULL(T.[BaseFormula], X.[BaseFormula]) AS [Formula]) AS F
           LEFT JOIN [contract].[ContractRooms] AS M
                  ON  M.[RevisionID] = X.[RevisionID]
                  AND M.[RoomID] = X.[BaseRoomID]
                  AND M.[RoomID] <> X.[RoomID]
                  AND M.[Active] = 1
           LEFT JOIN [contract].[ContractRates] AS B
                  ON  B.[ContractRoomID] = M.[ContractRoomID]
                  AND B.[PeriodID] = T.[PeriodID]
                  AND B.[Active] = 1
    WHERE  X.[RevisionID] = @RevisionID
    AND    X.[Active] = 1;

    CREATE TABLE #NewPrices
    (
        [RateID]   int            NOT NULL PRIMARY KEY,
        [BaseRate] numeric(15, 2) NOT NULL,
        [UnitRate] numeric(15, 2) NOT NULL
    );

    WITH Chain AS
    (
        SELECT P.[PeriodID], P.[RoomID], P.[RateID], N.[BaseRate], U.[UnitRate]
        FROM   #Prices AS P
               CROSS APPLY (SELECT CONVERT(numeric(15, 2), P.[BaseRate] * @Factor) AS [BaseRate]) AS N
               CROSS APPLY (SELECT IIF(P.[ByFormula] = 1, [contract].[ApplyFormula](N.[BaseRate], P.[Formula]),
                                       CONVERT(numeric(15, 2), P.[UnitRate] * @Factor)) AS [UnitRate]) AS U
        WHERE  P.[BaseRoomID] IS NULL
        UNION ALL
        SELECT P.[PeriodID], P.[RoomID], P.[RateID], H.[UnitRate],
               CONVERT(numeric(15, 2), IIF(P.[ByFormula] = 1, [contract].[ApplyFormula](H.[UnitRate], P.[Formula]),
                                           P.[UnitRate] * @Factor))
        FROM   Chain AS H
               INNER JOIN #Prices AS P
                       ON  P.[PeriodID] = H.[PeriodID]
                       AND P.[BaseRoomID] = H.[RoomID]
    )
    INSERT INTO #NewPrices ([RateID], [BaseRate], [UnitRate])
    SELECT H.[RateID], H.[BaseRate], H.[UnitRate]
    FROM   Chain AS H;

    -- Birbirini baz alan odalar zincire girmez; onların fiyatları da yüzdeyle değişir.
    INSERT INTO #NewPrices ([RateID], [BaseRate], [UnitRate])
    SELECT P.[RateID], P.[BaseRate] * @Factor, P.[UnitRate] * @Factor
    FROM   #Prices AS P
    WHERE  NOT EXISTS (SELECT 1 FROM #NewPrices AS N WHERE N.[RateID] = P.[RateID]);

    IF EXISTS (SELECT 1 FROM #NewPrices AS N WHERE N.[UnitRate] < 0)
        EXECUTE [system].[RaiseError] 422, 0, N'The formula gives a negative price for one of the rooms.';

    UPDATE T
    SET    [BaseRate]        = N.[BaseRate],
           [UnitRate]        = N.[UnitRate],
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRates] AS T
           INNER JOIN #NewPrices AS N
                   ON N.[RateID] = T.[RateID]
    WHERE  T.[BaseRate] <> N.[BaseRate]
    OR     T.[UnitRate] <> N.[UnitRate];

    UPDATE E
    SET    [AdultRate]       = ROUND(E.[AdultRate] * @Factor, 2),
           [ChildRate]       = ROUND(E.[ChildRate] * @Factor, 2),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN [contract].[ContractRoomPaxes] AS K
                   ON K.[ContractRoomID] = X.[ContractRoomID]
           INNER JOIN [contract].[ContractRatePaxes] AS E
                   ON  E.[ContractPaxID] = K.[ContractPaxID]
                   AND E.[Active] = 1
    WHERE  X.[RevisionID] = @RevisionID
    AND   (E.[AdultRate] IS NOT NULL OR E.[ChildRate] IS NOT NULL);
END
GO

/* Kaynak kontratla alınan aksiyonları yeni kontrata taslak olarak kopyalar; tarihleri @Years yıl kayar. Yalnızca yeni
   kontratta olan odalar ve operatörler alınır; kaynağın operatörü yerine yeni kontratın operatörü geçer. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[CopyContractActions]
(
    @SourceID     int,
    @ContractID   int,
    @Years        int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @OldOperator int = (SELECT C.[OperatorID] FROM [contract].[Contracts] AS C
                                WHERE C.[ContractID] = @SourceID);
    DECLARE @NewOperator int;
    DECLARE @Signed      date;

    SELECT @NewOperator = C.[OperatorID],
           @Signed      = R.[Signed]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[RevisionNo] = 0
                   AND R.[Active] = 1
    WHERE  C.[ContractID] = @ContractID;

    CREATE TABLE #Actions
    (
        [NewID] int NOT NULL PRIMARY KEY,
        [OldID] int NOT NULL UNIQUE
    );

    INSERT INTO #Actions ([NewID], [OldID])
    SELECT NEXT VALUE FOR [contract].[ActionID] OVER (ORDER BY A.[Order], A.[ActionID]), A.[ActionID]
    FROM   [contract].[ContractActions] AS A
    WHERE  A.[ContractID] = @SourceID
    AND    A.[Active] = 1
    AND    A.[TakenID] = 14308;

    -- Kaynak operatör -> yeni kontratın operatörü. İkisi aynı satıra düşerse yeni operatörün kendi satırı geçerlidir.
    CREATE TABLE #Operators
    (
        [ActionID]    int NOT NULL,   -- yeni aksiyon
        [OldActionID] int NOT NULL,
        [OperatorID]  int NOT NULL,   -- yeni kontrattaki operatör
        [OldOperator] int NOT NULL,
        PRIMARY KEY ([ActionID], [OperatorID])
    );

    INSERT INTO #Operators ([ActionID], [OldActionID], [OperatorID], [OldOperator])
    SELECT S.[NewID], S.[OldID], S.[OperatorID], S.[OldOperator]
    FROM  (SELECT N.[NewID], N.[OldID], T.[OperatorID], O.[OperatorID] AS [OldOperator],
                  ROW_NUMBER() OVER (PARTITION BY N.[NewID], T.[OperatorID]
                                     ORDER BY IIF(O.[OperatorID] = T.[OperatorID], 0, 1)) AS [No]
           FROM   #Actions AS N
                  INNER JOIN [contract].[ContractActionOperators] AS O
                          ON  O.[ActionID] = N.[OldID]
                          AND O.[Active] = 1
                  CROSS APPLY (SELECT IIF(O.[OperatorID] = @OldOperator, @NewOperator, O.[OperatorID])
                                          AS [OperatorID]) AS T
           WHERE  EXISTS (SELECT 1 FROM [contract].[ContractOperators]() AS X
                          WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = T.[OperatorID])) AS S
    WHERE  S.[No] = 1;

    INSERT INTO [contract].[ContractActions]
           ([ActionID], [ContractID], [Order], [CategoryID], [ApplicationID], [AmountTypeID], [AffectingID], [TakenID],
            [RelationID], [BoardID], [OptionID], [NoteID], [Calculation], [CalculationEx], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo], [Signed], [Released], [PaymentDate], [PaymentRate], [Amount], [ChildAmount],
            [ChildAgeFrom], [ChildAgeTo], [DayAgeMin], [DayAgeMax], [ChildPlaceID], [IsObligatory], [StayPay],
            [IsExporting], [AllowOverlap], [Status], [Notes], [CreatedBy], [CreatedTerminal])
    SELECT N.[NewID], @ContractID, A.[Order], A.[CategoryID], A.[ApplicationID], A.[AmountTypeID], A.[AffectingID],
           A.[TakenID], A.[RelationID], A.[BoardID], A.[OptionID], A.[NoteID], A.[Calculation], A.[CalculationEx],
           DATEADD(YEAR, @Years, A.[DateFrom]), DATEADD(YEAR, @Years, A.[DateTo]),
           DATEADD(YEAR, @Years, A.[SalesFrom]), DATEADD(YEAR, @Years, A.[SalesTo]), @Signed,
           DATEADD(YEAR, @Years, A.[Released]), DATEADD(YEAR, @Years, A.[PaymentDate]), A.[PaymentRate], A.[Amount],
           A.[ChildAmount], A.[ChildAgeFrom], A.[ChildAgeTo], A.[DayAgeMin], A.[DayAgeMax], A.[ChildPlaceID],
           A.[IsObligatory], A.[StayPay], A.[IsExporting], A.[AllowOverlap], 3, A.[Notes], @UserId, @UserTerminal
    FROM   #Actions AS N
           INNER JOIN [contract].[ContractActions] AS A
                   ON A.[ActionID] = N.[OldID];

    INSERT INTO [contract].[ContractActionRooms] ([ActionID], [RoomID], [CreatedBy], [CreatedTerminal])
    SELECT N.[NewID], X.[RoomID], @UserId, @UserTerminal
    FROM   #Actions AS N
           INNER JOIN [contract].[ContractActionRooms] AS X
                   ON  X.[ActionID] = N.[OldID]
                   AND X.[Active] = 1
    WHERE  EXISTS (SELECT 1
                   FROM   [contract].[ContractRevisions] AS R
                          INNER JOIN [contract].[ContractRooms] AS K
                                  ON  K.[RevisionID] = R.[RevisionID]
                                  AND K.[RoomID] = X.[RoomID]
                                  AND K.[Active] = 1
                   WHERE  R.[ContractID] = @ContractID
                   AND    R.[Active] = 1);

    INSERT INTO [contract].[ContractActionOperators]
           ([ActionID], [OperatorID], [IsBuying], [IsSelling], [IsExporting], [Amount], [Calculation], [CalculationEx],
            [DateFrom], [DateTo], [SalesFrom], [SalesTo], [CreatedBy], [CreatedTerminal])
    SELECT N.[ActionID], N.[OperatorID], O.[IsBuying], O.[IsSelling], O.[IsExporting], O.[Amount], O.[Calculation],
           O.[CalculationEx], DATEADD(YEAR, @Years, O.[DateFrom]), DATEADD(YEAR, @Years, O.[DateTo]),
           DATEADD(YEAR, @Years, O.[SalesFrom]), DATEADD(YEAR, @Years, O.[SalesTo]), @UserId, @UserTerminal
    FROM   #Operators AS N
           INNER JOIN [contract].[ContractActionOperators] AS O
                   ON  O.[ActionID] = N.[OldActionID]
                   AND O.[OperatorID] = N.[OldOperator]
                   AND O.[Active] = 1;

    INSERT INTO [contract].[ContractActionPayments]
           ([ActionID], [OperatorID], [IsBuying], [PaymentRate], [PaymentDate], [ReportDate], [StopDate], [CreatedBy],
            [CreatedTerminal])
    SELECT N.[ActionID], N.[OperatorID], P.[IsBuying], P.[PaymentRate], DATEADD(YEAR, @Years, P.[PaymentDate]),
           DATEADD(YEAR, @Years, P.[ReportDate]), DATEADD(YEAR, @Years, P.[StopDate]), @UserId, @UserTerminal
    FROM   #Operators AS N
           INNER JOIN [contract].[ContractActionPayments] AS P
                   ON  P.[ActionID] = N.[OldActionID]
                   AND P.[OperatorID] = N.[OldOperator]
                   AND P.[Active] = 1;

    -- Çiftin küçük numarası [ActionID]'dedir (102).
    INSERT INTO [contract].[ContractActionCombos] ([ActionID], [OtherActionID], [CreatedBy], [CreatedTerminal])
    SELECT IIF(A.[NewID] < B.[NewID], A.[NewID], B.[NewID]), IIF(A.[NewID] < B.[NewID], B.[NewID], A.[NewID]), @UserId,
           @UserTerminal
    FROM   [contract].[ContractActionCombos] AS C
           INNER JOIN #Actions AS A
                   ON A.[OldID] = C.[ActionID]
           INNER JOIN #Actions AS B
                   ON B.[OldID] = C.[OtherActionID]
    WHERE  C.[Active] = 1;
END
GO

/* @Request: yalnızca CREATE; @SourceContractID kontratından taslak bir kontrat açar ve numarasını döndürür.
     @SourceRevisionID : fiyatı kopyalanacak revizyon; verilmezse ilk fiyat (RevisionNo 0, eski sistemdeki gibi).
     @SeasonID ... @InfantAge, @CountryIDs, @Remarks : NULL ise kaynağınki. Pazar değişiyorsa ülkeler verilmelidir.
     @BuyingContractID : satış kontratında; NULL ise kaynak alış kontratıysa kaynağın kendisi, kaynak aynı sezonun
                         satış kontratıysa onun bağlantısı. 0: bağlantısız.
     @PriceRate        : fiyatların değişim yüzdesi (5 = yüzde 5 artar), -99 ile 900 arası.
     @CopyPrices 0     : dönemler ve odalar gelir, fiyat gelmez.
     @CopyAllotments 0 : oda ve operatör kontenjanları 0 gelir.
     @CopyActions 0    : aksiyonlar gelmez. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractCopies]
(
    @ContractID       int,
    @SourceContractID int            = NULL,
    @SourceRevisionID int            = NULL,
    @OperatorID       int            = NULL,
    @SeasonID         int            = NULL,
    @BoardID          int            = NULL,
    @CurrencyID       int            = NULL,
    @UsageID          int            = NULL,
    @MarketID         int            = NULL,
    @CountryIDs       varchar(4000)  = NULL,
    @BuyingContractID int            = NULL,
    @InfantAge        decimal(5, 2)  = NULL,
    @DateFrom         date           = NULL,
    @DateTo           date           = NULL,
    @SalesFrom        date           = NULL,
    @SalesTo          date           = NULL,
    @Signed           date           = NULL,
    @Notes            nvarchar(400)  = NULL,
    @Remarks          nvarchar(3200) = NULL,
    @PriceRate        numeric(7, 3)  = 0,
    @CopyPrices       tinyint        = 1,
    @CopyAllotments   tinyint        = 1,
    @CopyActions      tinyint        = 1,
    @UserId           int,
    @UserTerminal     varchar(60),
    @Request          varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @HotelID     int = NULL;
    DECLARE @OldOperator int;
    DECLARE @OldSeason   int;
    DECLARE @OldUsage    int;
    DECLARE @OldMarket   int;
    DECLARE @OldBuying   int;
    DECLARE @OldFrom     date;
    DECLARE @RevisionID  int;
    DECLARE @Years       int;
    DECLARE @Countries   TABLE ([CountryID] int NOT NULL PRIMARY KEY);

    IF ISNULL(@Request, '') <> 'CREATE'
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE.';

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10443;
    IF ISNULL(@CopyActions, 1) = 1
        EXECUTE [contract].[RequireActionGrant] @UserId, 10443;
    EXECUTE [contract].[RequireEntryOpen];

    IF @SourceContractID IS NULL OR @DateFrom IS NULL OR @DateTo IS NULL OR @SalesFrom IS NULL OR @SalesTo IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The source contract, the stay dates and the sales dates are required.';

    IF @PriceRate NOT BETWEEN -99 AND 900 OR @InfantAge NOT BETWEEN 0 AND 18 OR @CopyPrices > 1
       OR @CopyAllotments > 1 OR @CopyActions > 1
        EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

    IF @OperatorID IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM [common].[Operators] AS X WHERE X.[OperatorID] = @OperatorID AND X.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';

    IF @SeasonID IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS X
                       WHERE X.[CommonID] = @SeasonID AND X.[CommonType] = 1197 AND X.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The season is not valid.';

    IF @BoardID IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS X
                       WHERE X.[CommonID] = @BoardID AND X.[CommonType] = 1151 AND X.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The board is not valid.';

    IF @CurrencyID IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM [system].[Financials] AS X
                       WHERE X.[FinancialID] = @CurrencyID AND X.[FinancialType] = 1132 AND X.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The currency is not valid.';

    IF @MarketID IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS X
                       WHERE X.[GeographicID] = @MarketID AND X.[GeographicType] IN (1112, 1123) AND X.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The market is not valid.';

    IF @UsageID IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM [contract].[ContractOptions]() AS P WHERE P.[Kind] = 'Usage' AND P.[ID] = @UsageID)
        EXECUTE [system].[RaiseError] 400, 0, N'One of the contract options is not valid.';

    IF EXISTS (SELECT 1 FROM STRING_SPLIT(ISNULL(@CountryIDs, ''), ',') AS S
               WHERE LTRIM(RTRIM(S.[value])) <> '' AND TRY_CONVERT(int, S.[value]) IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'The country list is not valid.';

    INSERT INTO @Countries ([CountryID])
    SELECT DISTINCT TRY_CONVERT(int, S.[value])
    FROM   STRING_SPLIT(ISNULL(@CountryIDs, ''), ',') AS S
    WHERE  LTRIM(RTRIM(S.[value])) <> '';

    IF @CountryIDs IS NOT NULL
       AND (NOT EXISTS (SELECT 1 FROM @Countries)
            OR EXISTS (SELECT 1 FROM @Countries AS S
                       WHERE NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS X
                                         WHERE X.[GeographicID] = S.[CountryID] AND X.[GeographicType] = 1112
                                         AND   X.[Active] = 1)))
        EXECUTE [system].[RaiseError] 400, 0, N'The country list is not valid.';

    EXECUTE [contract].[RequireContractDates] @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] @SourceContractID, @HotelID OUTPUT;

        SELECT @OldOperator = C.[OperatorID],
               @OldSeason   = C.[SeasonID],
               @OldUsage    = C.[UsageID],
               @OldMarket   = C.[MarketID],
               @OldBuying   = C.[BuyingContractID],
               @OldFrom     = R.[DateFrom]
        FROM   [contract].[Contracts] AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[RevisionNo] = 0
                       AND R.[Active] = 1
        WHERE  C.[ContractID] = @SourceContractID
        AND    C.[Active] = 1;

        SELECT @SourceRevisionID = MAX(R.[RevisionID])
        FROM   [contract].[ContractRevisions] AS R
        WHERE  R.[ContractID] = @SourceContractID
        AND    R.[Active] = 1
        AND   ((ISNULL(@SourceRevisionID, 0) <= 0 AND R.[RevisionNo] = 0) OR R.[RevisionID] = @SourceRevisionID);

        IF @SourceRevisionID IS NULL OR @OldFrom IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @CountryIDs IS NULL AND ISNULL(@MarketID, @OldMarket) <> @OldMarket
            EXECUTE [system].[RaiseError] 400, 0, N'The countries are required when the market changes.';

        IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The hotel is not valid.';

        SET @OperatorID = ISNULL(@OperatorID, @OldOperator);
        SET @SeasonID   = ISNULL(@SeasonID, @OldSeason);
        SET @UsageID    = ISNULL(@UsageID, @OldUsage);
        SET @Years      = DATEDIFF(YEAR, @OldFrom, @DateFrom);

        IF @BuyingContractID IS NULL AND @UsageID = 13807
            SET @BuyingContractID = CASE WHEN @OldUsage = 13806 THEN @SourceContractID
                                         WHEN @SeasonID = @OldSeason
                                              THEN (SELECT X.[ContractID] FROM [contract].[Contracts] AS X
                                                    WHERE X.[ContractID] = @OldBuying AND X.[HotelID] = @HotelID
                                                    AND   X.[UsageID] = 13806 AND X.[Active] = 1) END;

        SET @ContractID = NEXT VALUE FOR [contract].[ContractID];
        SET @RevisionID = NEXT VALUE FOR [contract].[RevisionID];
        EXECUTE [contract].[RequireBuyingContract] @ContractID, @UsageID, @BuyingContractID, @HotelID;

        INSERT INTO [contract].[Contracts]
               ([ContractID], [CompanyID], [HotelID], [OperatorID], [SeasonID], [BoardID], [CurrencyID], [UsageID],
                [MarketID], [BuyingContractID], [ApplicationID], [PricingID], [DurationID], [ChildrenID], [PaymentID],
                [PaymentDayID], [PaymentDay], [InfantAge], [MinRooms], [MinStay], [IsDirectPayment], [IsExporting],
                [IsShareable], [IsSharing], [IsFreeSale], [SignedBy], [HotelSignedBy], [HotelSignedByEx],
                [ReferenceID], [CreatedBy], [CreatedTerminal])
        SELECT @ContractID, C.[CompanyID], C.[HotelID], @OperatorID, @SeasonID, ISNULL(@BoardID, C.[BoardID]),
               ISNULL(@CurrencyID, C.[CurrencyID]), @UsageID, ISNULL(@MarketID, C.[MarketID]),
               NULLIF(@BuyingContractID, 0), C.[ApplicationID], C.[PricingID], C.[DurationID], C.[ChildrenID],
               C.[PaymentID], C.[PaymentDayID], C.[PaymentDay], ISNULL(@InfantAge, C.[InfantAge]), C.[MinRooms],
               C.[MinStay], C.[IsDirectPayment], C.[IsExporting], C.[IsShareable], C.[IsSharing],
               C.[IsFreeSale], C.[SignedBy], C.[HotelSignedBy], C.[HotelSignedByEx], C.[ContractID], @UserId,
               @UserTerminal
        FROM   [contract].[Contracts] AS C
        WHERE  C.[ContractID] = @SourceContractID;

        INSERT INTO [contract].[ContractRevisions]
               ([RevisionID], [ContractID], [RevisionNo], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed],
                [Status], [HotelStatus], [Notes], [Remarks], [CreatedBy], [CreatedTerminal])
        SELECT @RevisionID, @ContractID, 0, @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed, 3, 3,
               ISNULL(@Notes, N''), ISNULL(@Remarks, R.[Remarks]), @UserId, @UserTerminal
        FROM   [contract].[ContractRevisions] AS R
        WHERE  R.[RevisionID] = @SourceRevisionID;

        INSERT INTO [contract].[ContractMarkets] ([ContractID], [CountryID], [CreatedBy], [CreatedTerminal])
        SELECT @ContractID, S.[CountryID], @UserId, @UserTerminal
        FROM   @Countries AS S
        UNION ALL
        SELECT @ContractID, M.[CountryID], @UserId, @UserTerminal
        FROM   [contract].[ContractMarkets] AS M
        WHERE  M.[ContractID] = @SourceContractID
        AND    M.[Active] = 1
        AND    @CountryIDs IS NULL;

        INSERT INTO [contract].[ContractCancellations]
               ([ContractID], [LineNo], [DaysBefore], [Nights], [CreatedBy], [CreatedTerminal])
        SELECT @ContractID, X.[LineNo], X.[DaysBefore], X.[Nights], @UserId, @UserTerminal
        FROM   [contract].[ContractCancellations] AS X
        WHERE  X.[ContractID] = @SourceContractID
        AND    X.[Active] = 1;

        -- Paylaşımın tarihleri boş: yeni kontratın tarihleri geçerlidir (eski sistemdeki gibi).
        INSERT INTO [contract].[ContractShares]
               ([ContractID], [OperatorID], [SharingID], [IsExporting], [CreatedBy], [CreatedTerminal])
        SELECT @ContractID, S.[OperatorID], S.[SharingID], S.[IsExporting], @UserId, @UserTerminal
        FROM   [contract].[ContractShares] AS S
        WHERE  S.[ContractID] = @SourceContractID
        AND    S.[Active] = 1
        AND    S.[OperatorID] NOT IN (@OperatorID, @OldOperator);

        EXECUTE [contract].[CopyRevisionRows] @RevisionID, @UserId, @UserTerminal, @SourceRevisionID, @Years;

        IF NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                       WHERE P.[RevisionID] = @RevisionID AND P.[Active] = 1)
           AND EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                       WHERE P.[RevisionID] = @SourceRevisionID AND P.[Active] = 1)
            EXECUTE [system].[RaiseError] 422, 0,
                N'None of the periods of the source contract is within the new dates.';

        IF ISNULL(@CopyPrices, 1) = 0
        BEGIN
            DELETE T
            FROM   [contract].[ContractRates] AS T
                   INNER JOIN [contract].[ContractRooms] AS X
                           ON X.[ContractRoomID] = T.[ContractRoomID]
            WHERE  X.[RevisionID] = @RevisionID;

            -- Kombinasyonun döneme özel çarpanı kalır, elle yazılan fiyatı kalkar.
            DELETE E
            FROM   [contract].[ContractRatePaxes] AS E
                   INNER JOIN [contract].[ContractPeriods] AS P
                           ON P.[PeriodID] = E.[PeriodID]
            WHERE  P.[RevisionID] = @RevisionID
            AND    COALESCE(E.[AdultMultiply], E.[ChildMultiply]) IS NULL;

            UPDATE E
            SET    [AdultRate] = NULL,
                   [ChildRate] = NULL
            FROM   [contract].[ContractRatePaxes] AS E
                   INNER JOIN [contract].[ContractPeriods] AS P
                           ON P.[PeriodID] = E.[PeriodID]
            WHERE  P.[RevisionID] = @RevisionID
            AND    COALESCE(E.[AdultRate], E.[ChildRate]) IS NOT NULL;
        END
        ELSE IF ISNULL(@PriceRate, 0) <> 0
            EXECUTE [contract].[ChangeRevisionPrices] @RevisionID, @PriceRate, @UserId, @UserTerminal;

        -- Oda paylaşımları: eski operatörün satırı yeni kontratta yoktur, onun havuzunu kullanan kendi havuzuna geçer.
        INSERT INTO [contract].[ContractRoomShares]
               ([ContractID], [RoomID], [OperatorID], [RoomCode], [IsOpen], [IsExporting], [Allotment], [Guaranteed],
                [SingleUse], [PoolOperatorID], [CreatedBy], [CreatedTerminal])
        SELECT @ContractID, X.[RoomID], X.[OperatorID], X.[RoomCode], X.[IsOpen], X.[IsExporting], X.[Allotment],
               X.[Guaranteed], X.[SingleUse],
               (SELECT O.[OperatorID] FROM [contract].[ContractOperators]() AS O
                WHERE O.[ContractID] = @ContractID AND O.[OperatorID] = X.[PoolOperatorID]), @UserId, @UserTerminal
        FROM   [contract].[ContractRoomShares] AS X
               INNER JOIN [contract].[ContractShares] AS S
                       ON  S.[ContractID] = @ContractID
                       AND S.[OperatorID] = X.[OperatorID]
                       AND S.[Active] = 1
               INNER JOIN [contract].[ContractRooms] AS K
                       ON  K.[RevisionID] = @RevisionID
                       AND K.[RoomID] = X.[RoomID]
                       AND K.[Active] = 1
        WHERE  X.[ContractID] = @SourceContractID
        AND    X.[Active] = 1;

        -- Kaynakta satırı eksik olan oda x operatör, odanın kontenjanıyla açılır.
        EXECUTE [contract].[FitContractRoomShares] @ContractID, @UserId, @UserTerminal;

        IF ISNULL(@CopyAllotments, 1) = 0
        BEGIN
            UPDATE [contract].[ContractRooms]
            SET    [Allotment] = 0, [Guaranteed] = 0, [SingleUse] = 0
            WHERE  [RevisionID] = @RevisionID;

            UPDATE [contract].[ContractRoomShares]
            SET    [Allotment] = 0, [Guaranteed] = 0, [SingleUse] = 0
            WHERE  [ContractID] = @ContractID;
        END;

        IF ISNULL(@CopyActions, 1) = 1
            EXECUTE [contract].[CopyContractActions] @SourceContractID, @ContractID, @Years, @UserId, @UserTerminal;

        EXECUTE [contract].[RequireValidContract] @ContractID;

        COMMIT TRANSACTION;

        SELECT @ContractID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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
