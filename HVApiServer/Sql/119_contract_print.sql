/* ============================================================================
   HappyVerse - Kontrat çıktısı (Contract Monitor, Print düğmesi; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 099 ve 102 çalışmış olmalıdır. Tablo açmaz, kayıt değiştirmez.

   Eski sistemin "Hotel Contract" çıktısının (ContractReportWithPaxes.xlsx) karşılığı. Yordam çıktının satırlarını
   sırasıyla verir; yerleşim masaüstündeki şablondadır (HVDesktop\Assets\Reports, uContractPrint):
     [Block]     : şablonun Block_... adlı satır bloğu; PageBreak ise buradan sonrası yeni sayfadadır
     [Cells]     : bloktaki <#Ad> etiketlerinin değerleri (JSON). Sayı 1234.50, tarih yyyy-mm-dd biçimindedir
     [RowHeight] : bloğun ilk satırının yüksekliği (punto); 0 ise şablondaki
   Çıktı karşı tarafa verilen belgedir: metinleri kullanıcının dilinden bağımsız İngilizcedir, @Language okunmaz.

   Seçenekler eski sistemin "Contract Print Options" penceresindekilerdir. @OperatorID dolu ise (Tour Operator Based)
   belge paylaşılan operatör için hazırlanır: taraf ve not onundur, odalar onun kodu ve kontenjanıyla yazılır, ona
   kapalı oda çıkmaz, yalnızca onun alışında geçerli aksiyonlar onun tarih, tutar ve ödemesiyle basılır.

   Eskisinden bilerek farklı: sayfaya sığmayan oda atlanmaz, sonraki sayfaya geçer; fiyatların sonundaki boş sayfa
   çıkmaz; operatörün oda kodları yalnızca fiyatlarda değil bütün bölümlerdedir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* @RevisionID 0 ise kontratın kendisi (RevisionNo 0), @OperatorID 0 ise kontratın operatörü. Kontrat ya da revizyon
   yoksa, kontrat operatörle paylaşılmamışsa 404. Diğer seçenekler: 1 basılır, 0 basılmaz. */
CREATE OR ALTER PROCEDURE [contract].[GetContractPrintsList]
(
    @UserId        int,
    @Language      varchar(3) = 'EN',
    @ContractID    int        = 0,
    @RevisionID    int        = 0,
    @OperatorID    int        = 0,
    @Combinations  tinyint    = 1,   -- odaların kişi kombinasyonları
    @Rooms         tinyint    = 1,
    @Periods       tinyint    = 1,
    @ChildPolicies tinyint    = 1,
    @OtherTerms    tinyint    = 1,
    @RoomFeatures  tinyint    = 1,
    @Averages      tinyint    = 1,   -- ADR sütunu
    @HotelChain    tinyint    = 1,
    @PriceEffect   numeric(5, 2) = 0    -- fiyatların yüzde etkisi (Prices sekmesi); kayıt değişmez
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    -- Sayfa: A4 yatay, %90 ölçek; satırlara kalan yükseklik (punto). Şablonun satır yükseklikleriyle birlikte değişir.
    DECLARE @FirstPage   numeric(9, 2) = 160;
    DECLARE @NextPage    numeric(9, 2) = 470;
    DECLARE @LineHeight  numeric(9, 2) = 10.5;
    DECLARE @ShortHeight numeric(9, 2) = 10.5;
    DECLARE @LongHeight  numeric(9, 2) = 17;
    DECLARE @LongName    int           = 40;    -- bundan uzun oda adı iki satır tutar
    DECLARE @Columns     int           = 12;    -- bir sayfadaki dönem sütunu
    DECLARE @FreeSale    int           = 99;

    DECLARE @PartyID int, @ContractOperatorID int;
    DECLARE @BoardCode nvarchar(10), @BoardName nvarchar(200), @CurrencyID int, @Sign nvarchar(5),
            @InvoiceMonth varchar(10), @SalesFrom date, @RevisionNo int, @Remarks nvarchar(3200),
            @Header nvarchar(max);

    IF ISNULL(@RevisionID, 0) <= 0
        SET @RevisionID = (SELECT R.[RevisionID] FROM [contract].[ContractRevisions] AS R
                           WHERE R.[ContractID] = @ContractID AND R.[RevisionNo] = 0 AND R.[Active] = 1);

    SET @OperatorID  = ISNULL(@OperatorID, 0);
    SET @PriceEffect = ISNULL(@PriceEffect, 0);

    IF @PriceEffect <= -100
        EXECUTE [system].[RaiseError] 400, 0, N'The price effect must be between -99.99 and 999.99.';

    SELECT @PartyID = IIF(@OperatorID > 0, @OperatorID, C.[OperatorID]), @ContractOperatorID = C.[OperatorID],
           @CurrencyID = C.[CurrencyID], @SalesFrom = R.[SalesFrom],
           @RevisionNo = R.[RevisionNo], @Remarks = IIF(H.[ShareID] IS NULL, R.[Remarks], H.[Remarks]),
           @BoardCode = B.[CommonCode], @BoardName = N.TextEN,
           @InvoiceMonth = IIF(S.[CommonCode] LIKE N'W%', 'December', 'July'),
           @Sign = CASE C.[CurrencyID] WHEN 30042 THEN N'Fr' WHEN 30059 THEN N'€' WHEN 30062 THEN N'£'
                                       WHEN 30154 THEN N'₺' WHEN 30160 THEN N'$' ELSE F.[FinancialCode] END
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[RevisionID] = @RevisionID
                   AND R.[Active] = 1
           INNER JOIN [system].[Commons] AS B
                   ON B.[CommonID] = C.[BoardID]
           INNER JOIN [system].[Commons] AS S
                   ON S.[CommonID] = C.[SeasonID]
           INNER JOIN [system].[Financials] AS F
                   ON F.[FinancialID] = C.[CurrencyID]
           LEFT JOIN [contract].[ContractShares] AS H
                  ON  H.[ContractID] = C.[ContractID]
                  AND H.[OperatorID] = @OperatorID
                  AND H.[Active] = 1
           OUTER APPLY [system].[CaptionTexts](B.[CommonName], 'EN') AS N
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1
    AND    (@OperatorID IN (0, C.[OperatorID]) OR H.[ShareID] IS NOT NULL);

    IF @PartyID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'The contract was not found.';

    CREATE TABLE #Lines
    (
        [Part]      tinyint       NOT NULL,
        [Key1]      int           NOT NULL DEFAULT ((0)),
        [Key2]      int           NOT NULL DEFAULT ((0)),
        [Key3]      int           NOT NULL DEFAULT ((0)),
        [Key4]      int           NOT NULL DEFAULT ((0)),
        [Block]     varchar(30)   COLLATE DATABASE_DEFAULT NOT NULL,
        [Cells]     nvarchar(max) COLLATE DATABASE_DEFAULT NOT NULL DEFAULT (N'{}'),
        [RowHeight] numeric(9, 2) NOT NULL DEFAULT ((0))
    );

    /* ---------- Başlık ---------- */
    SET @Header =
    (
        SELECT NH.[Name] AS [HotelName], R.[DateFrom], R.[DateTo], F.[FinancialCode] AS [CurrencyCode],
               @BoardCode AS [BoardCode],
               CONCAT(C.[ContractID], IIF(R.[RevisionNo] > 0, CONCAT(' - ', R.[RevisionNo]), '')) AS [ContractNo],
               R.[RevisionNo], R.[Signed],
               CASE WHEN S.[CommonCode] LIKE N'S20[0-9][0-9]' THEN CONCAT(N'Summer - ', RIGHT(S.[CommonCode], 2))
                    WHEN S.[CommonCode] LIKE N'W20[0-9][0-9]'
                    THEN CONCAT(N'Winter - ', RIGHT(S.[CommonCode], 2), N'-',
                                RIGHT(CONCAT(N'0', (RIGHT(S.[CommonCode], 2) + 1) % 100), 2))
                    ELSE S.[CommonCode] END AS [Season],
               CASE WHEN S.[CommonCode] LIKE N'S20[0-9][0-9]' THEN CONCAT(N'S', RIGHT(S.[CommonCode], 2))
                    WHEN S.[CommonCode] LIKE N'W20[0-9][0-9]'
                    THEN CONCAT(N'W', RIGHT(S.[CommonCode], 2), N'-',
                                RIGHT(CONCAT(N'0', (RIGHT(S.[CommonCode], 2) + 1) % 100), 2))
                    ELSE S.[CommonCode] END AS [SeasonCode],
               O.[OperatorCode], K.[CommonCode] AS [HotelClass], H.[GiataCode],
               NULLIF(H.[TotalRooms], 0) AS [HotelUnits], NS.TextEN AS [SubRegion], NR.TextEN AS [Region],
               IIF(@HotelChain = 1, N'Hotel Chain', N'') AS [ChainTitle],
               IIF(@HotelChain = 1, CONCAT(N': ', COALESCE(NULLIF(NG.TextTR, N''), NG.TextEN)), N'') AS [HotelChain],
               JH.[town] AS [HotelTown], JH.[address] AS [HotelAddress], JH.[city] AS [HotelCity],
               JH.[country] AS [HotelCountry], JH.[phone] AS [HotelPhone], JH.[email] AS [HotelMail],
               JH.[www] AS [HotelWeb], JH.[officialname] AS [HotelCompany], JH.[taxoffice] AS [HotelTaxOffice],
               JH.[taxno] AS [HotelTaxNo], C.[HotelSignedBy] AS [HotelSigner], C.[HotelSignedByEx] AS [HotelSignerEx],
               IIF(C.[HotelSignedByEx] <> N'', C.[HotelSignedByEx], C.[HotelSignedBy]) AS [HotelFooter],
               NO.[Name] AS [OperatorName], JO.[address] AS [OperatorAddress], JO.[city] AS [OperatorCity],
               JO.[country] AS [OperatorCountry], JO.[phone] AS [OperatorPhone], JO.[email] AS [OperatorMail],
               JO.[www] AS [OperatorWeb], JO.[officialname] AS [OperatorCompany],
               JO.[taxoffice] AS [OperatorTaxOffice], JO.[taxno] AS [OperatorTaxNo], C.[SignedBy] AS [OperatorSigner],
               NM.TextEN AS [Market],
               IIF(C.[PricingID] = 13950 AND C.[DurationID] = 14170, N'X', N'') AS [PersonNight],
               IIF(C.[PricingID] = 13950 AND C.[DurationID] = 14171, N'X', N'') AS [PersonWeek],
               IIF(C.[PricingID] = 13951 AND C.[DurationID] = 14170, N'X', N'') AS [UnitNight],
               IIF(C.[PaymentID] = 13915, N'TL(₺)',
                   CASE C.[CurrencyID] WHEN 30042 THEN N'CHF(Fr)' WHEN 30059 THEN N'Euro(€)' WHEN 30062 THEN N'GBP(£)'
                                       WHEN 30160 THEN N'USD($)' ELSE F.[FinancialCode] END) AS [PaymentCurrency],
               CONCAT(IIF(C.[PaymentDay] = 0, N'have to be made before ',
                          CONCAT(N'done ', C.[PaymentDay], N' days after ')),
                      CASE C.[PaymentDayID] WHEN 13918 THEN N'C/In' WHEN 13919 THEN N'C/Out' ELSE N'invoice' END,
                      N' date of the bookings.',
                      IIF(C.[PaymentID] = 13915, N' The invoice''s exchange rate is the buying rate of the Central Bank'
                                                 + N' of Turkish Republic on C/In day.', N'')) AS [PaymentText]
        FROM   [contract].[Contracts] AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON R.[RevisionID] = @RevisionID
               INNER JOIN [common].[Hotels] AS H
                       ON H.[HotelID] = C.[HotelID]
               INNER JOIN [common].[Operators] AS O
                       ON O.[OperatorID] = @PartyID
               INNER JOIN [system].[Commons] AS S
                       ON S.[CommonID] = C.[SeasonID]
               INNER JOIN [system].[Financials] AS F
                       ON F.[FinancialID] = C.[CurrencyID]
               LEFT JOIN [system].[Commons] AS K
                      ON K.[CommonID] = H.[ClassID]
               LEFT JOIN [system].[Geographics] AS GS
                      ON GS.[GeographicID] = H.[SubRegionID]
               LEFT JOIN [system].[Geographics] AS GR
                      ON GR.[GeographicID] = GS.[UpperID]
               LEFT JOIN [system].[Geographics] AS GM
                      ON GM.[GeographicID] = C.[MarketID]
               LEFT JOIN [common].[Hotels] AS HG
                      ON  HG.[HotelID] = H.[GroupID]
                      AND HG.[HotelID] <> H.[HotelID]
               OUTER APPLY [system].[CaptionTexts](GS.[GeographicName], 'EN') AS NS
               OUTER APPLY [system].[CaptionTexts](GR.[GeographicName], 'EN') AS NR
               OUTER APPLY [system].[CaptionTexts](GM.[GeographicName], 'EN') AS NM
               OUTER APPLY [system].[CaptionTexts](HG.[HotelName], 'EN') AS NG
               OUTER APPLY (SELECT COALESCE(NULLIF(T.TextTR, N''), T.TextEN) AS [Name]
                            FROM   [system].[CaptionTexts](H.[HotelName], 'EN') AS T) AS NH
               -- Büyük harfle kayıtlı ad okunur yazılır (ATIK TOURS: Atik Tours). Küçük harfi ya da rakamı olan ve üç
               -- harfe kadar olan kelime (kısaltma) olduğu gibi kalır.
               OUTER APPLY (SELECT STRING_AGG(
                                       IIF(W.[value] COLLATE Latin1_General_BIN2 LIKE N'%[a-z0-9]%'
                                           OR LEN(REPLACE(REPLACE(W.[value], N'(', N''), N')', N'')) <= 3,
                                           W.[value] COLLATE Latin1_General_CI_AS, P.[Text]), N' ')
                                       WITHIN GROUP (ORDER BY W.[ordinal]) AS [Name]
                            FROM   [system].[CaptionTexts](O.[OperatorName], 'EN') AS T
                                   CROSS APPLY STRING_SPLIT(COALESCE(NULLIF(T.TextTR, N''), T.TextEN), N' ', 1) AS W
                                   CROSS APPLY (SELECT STRING_AGG(CONCAT(
                                                           UPPER(LEFT(D.[value], 1)) COLLATE Latin1_General_CI_AS,
                                                           LOWER(SUBSTRING(D.[value], 2, 4000)
                                                                 COLLATE Latin1_General_CI_AS)), N'-')
                                                           WITHIN GROUP (ORDER BY D.[ordinal]) AS [Text]
                                                FROM   STRING_SPLIT(W.[value], N'-', 1) AS D) AS P) AS NO
               OUTER APPLY OPENJSON(IIF(ISJSON(H.[Commons]) = 1, H.[Commons], N'{}'), N'$.commonaddress')
                           WITH ([address] nvarchar(400), [city] nvarchar(100), [country] nvarchar(100),
                                 [town] nvarchar(100), [www] nvarchar(200), [officialname] nvarchar(200),
                                 [taxoffice] nvarchar(100), [taxno] nvarchar(40),
                                 [phone] nvarchar(60) N'$.phone.main', [email] nvarchar(200) N'$.email.main') AS JH
               OUTER APPLY OPENJSON(IIF(ISJSON(O.[Commons]) = 1, O.[Commons], N'{}'), N'$.commonaddress')
                           WITH ([address] nvarchar(400), [city] nvarchar(100), [country] nvarchar(100),
                                 [www] nvarchar(200), [officialname] nvarchar(200), [taxoffice] nvarchar(100),
                                 [taxno] nvarchar(40), [phone] nvarchar(60) N'$.phone.main',
                                 [email] nvarchar(200) N'$.email.main') AS JO
        WHERE  C.[ContractID] = @ContractID
        FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER
    );
    INSERT INTO #Lines ([Part], [Block], [Cells]) VALUES (1, 'Header', @Header);

    /* ---------- Dönemler: başka dönemin fiyatını kullanan dönem onun sütunundadır ---------- */
    SELECT P.[PeriodID], ISNULL(P.[MainPeriodID], P.[PeriodID]) AS [PricePeriodID], P.[DateFrom], P.[DateTo],
           P.[ReleaseDays], P.[MinStay], P.[ChangeID], DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1 AS [Days],
           ROW_NUMBER() OVER (ORDER BY P.[DateFrom], P.[PeriodID]) AS [PeriodNo],
           IIF(P.[MainPeriodID] IS NULL,
               ROW_NUMBER() OVER (PARTITION BY IIF(P.[MainPeriodID] IS NULL, 1, 0)
                                  ORDER BY P.[DateFrom], P.[PeriodID]), NULL) AS [PriceNo]
    INTO   #Periods
    FROM   [contract].[ContractPeriods] AS P
    WHERE  P.[RevisionID] = @RevisionID
    AND    P.[Active] = 1;

    DECLARE @PeriodCount int = (SELECT COUNT(*) FROM #Periods AS P WHERE P.[PriceNo] IS NOT NULL);
    DECLARE @GroupCount  int = IIF(@PeriodCount = 0, 1, (@PeriodCount + @Columns - 1) / @Columns);

    -- Sayfadaki 12 sütunun yeri; dönemi olmayan sütun boş kalır, yalnızca harfi yazılır.
    SELECT N.[No], (N.[No] - 1) / @Columns AS [GroupNo], (N.[No] - 1) % @Columns + 1 AS [ColumnNo], P.[PeriodID],
           CONCAT(IIF(N.[No] > 26, CHAR(64 + (N.[No] - 1) / 26), ''), CHAR(65 + (N.[No] - 1) % 26)) AS [Code]
    INTO   #Slots
    FROM  (SELECT TOP (@GroupCount * @Columns) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No]
           FROM   sys.all_columns AS A) AS N
           LEFT JOIN #Periods AS P
                  ON P.[PriceNo] = N.[No];

    /* ---------- Odalar ---------- */
    SELECT X.[ContractRoomID], ROW_NUMBER() OVER (ORDER BY X.[Order], X.[ContractRoomID]) AS [RoomNo],
           COALESCE(NULLIF(H.[RoomCode], ''), X.[ContractCode]) AS [ContractCode], N.TextEN AS [RoomName],
           -- Baz oda, oda kartının operatör koduyla yazılır (DZ); bazı olmayan odada kendi kodudur.
           CASE WHEN BK.[RoomID] IS NULL THEN COALESCE(NULLIF(K.[AlterCode], ''), X.[ContractCode])
                ELSE COALESCE(NULLIF(BK.[AlterCode], ''), BK.[RoomCode]) END AS [BaseCode],
           X.[BaseFormula], ISNULL(H.[Allotment], X.[Allotment]) AS [Allotment],
           X.[Guaranteed], X.[SingleUse], X.[StandardBeds], X.[AdultMin],
           X.[AdultMax], X.[ChildMin], X.[ChildMax], X.[InfantMin], X.[InfantMax], X.[MaxPax], X.[BedRooms],
           X.[ExtraInfant], X.[Details], K.[Features],
           IIF(K.[ViewID] = 100602, N'', ISNULL(NV.TextEN, N'')) AS [ViewName], NA.TextEN AS [AllotmentName],
           IIF(LEN(N.TextEN) > @LongName, @LongHeight, @ShortHeight) AS [RowHeight]
    INTO   #Rooms
    FROM   [contract].[ContractRooms] AS X
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = X.[RoomID]
           LEFT JOIN [contract].[ContractRoomShares] AS H
                  ON  H.[ContractID] = @ContractID
                  AND H.[RoomID] = X.[RoomID]
                  AND H.[OperatorID] = @OperatorID
                  AND H.[Active] = 1
           LEFT JOIN [common].[Rooms] AS BK
                  ON BK.[RoomID] = X.[BaseRoomID]
           LEFT JOIN [system].[Commons] AS V
                  ON V.[CommonID] = K.[ViewID]
           LEFT JOIN [system].[Captions] AS A
                  ON A.[CaptionID] = K.[AllotmentID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], 'EN') AS N
           OUTER APPLY [system].[CaptionTexts](V.[CommonName], 'EN') AS NV
           OUTER APPLY [system].[CaptionTexts](A.[CaptionName], 'EN') AS NA
    WHERE  X.[RevisionID] = @RevisionID
    AND    X.[Active] = 1
    AND    ISNULL(H.[IsOpen], 1) = 1;

    /* Fiyatlar. Standart yatağı birden çok olan odada bir kişilik satır basılmaz. 10 numaralı satır odanın kendi
       fiyatıdır, 11 formül satırının çarpanını verir. */
    SELECT P.[ContractRoomID], P.[ContractPaxID], P.[PaxOrder], P.[PeriodID], P.[PricePeriodID], P.[UnitRate],
           P.[AdultMultiply] + P.[ChildMultiply] AS [Multiply], P.[TotalRate], T.[BaseFormula],
           IIF(@Combinations = 1 AND P.[PaxOrder] <> 10 AND P.[IsVisible] = 1
               AND NOT (P.[Adult] = 1 AND R.[StandardBeds] > 1), 1, 0) AS [IsPrinted]
    INTO   #Prices
    FROM   [contract].[RoomPrices](@RevisionID) AS P
           INNER JOIN #Rooms AS R
                   ON R.[ContractRoomID] = P.[ContractRoomID]
           LEFT JOIN [contract].[ContractRates] AS T
                  ON  T.[ContractRoomID] = P.[ContractRoomID]
                  AND T.[PeriodID] = P.[PricePeriodID]
                  AND T.[Active] = 1;

    -- Etki her fiyata ayrı ayrı uygulanır ve kuruşa yuvarlanır; ortalamalar bu fiyatlardan hesaplanır.
    IF @PriceEffect <> 0
        UPDATE #Prices
        SET    [UnitRate]  = FLOOR([UnitRate] * (100 + @PriceEffect) + 0.5) / 100,
               [TotalRate] = FLOOR([TotalRate] * (100 + @PriceEffect) + 0.5) / 100;

    CREATE UNIQUE CLUSTERED INDEX [IX_Prices] ON #Prices ([ContractRoomID], [PaxOrder], [PeriodID]);

    -- Odanın sayfası: oda bölünmez. İlk oda ilk sayfaya sığmıyorsa fiyatlar ikinci sayfadan başlar.
    SELECT R.[ContractRoomID], CONVERT(int, R.[RoomNo]) AS [RoomNo],
           CONVERT(numeric(9, 2), R.[RowHeight] + @LineHeight * (1 + P.[Rows])) AS [Height]
    INTO   #Heights
    FROM   #Rooms AS R
           CROSS APPLY (SELECT COUNT(DISTINCT P.[PaxOrder]) AS [Rows]
                        FROM   #Prices AS P
                        WHERE  P.[ContractRoomID] = R.[ContractRoomID]
                        AND    P.[IsPrinted] = 1) AS P;

    WITH Pages AS
    (
        SELECT H.[ContractRoomID], H.[RoomNo], IIF(H.[Height] <= @FirstPage, 1, 2) AS [PageNo], H.[Height] AS [Used]
        FROM   #Heights AS H
        WHERE  H.[RoomNo] = 1
        UNION ALL
        SELECT H.[ContractRoomID], H.[RoomNo], P.[PageNo] + N.[IsNext],
               CONVERT(numeric(9, 2), IIF(N.[IsNext] = 1, 0, P.[Used]) + H.[Height])
        FROM   Pages AS P
               INNER JOIN #Heights AS H
                       ON H.[RoomNo] = P.[RoomNo] + 1
               CROSS APPLY (SELECT IIF(P.[Used] + H.[Height] > IIF(P.[PageNo] = 1, @FirstPage, @NextPage), 1, 0)
                                       AS [IsNext]) AS N
    )
    SELECT P.[ContractRoomID], P.[RoomNo], P.[PageNo]
    INTO   #Pages
    FROM   Pages AS P
    OPTION (MAXRECURSION 0);

    /* Bir satırın bir sayfadaki dönem hücreleri: "P1":"81.00", ... LineNo 0 oda, 1 formül, diğerleri kombinasyon. */
    SELECT L.[ContractRoomID], L.[LineNo], L.[GroupNo],
           STRING_AGG(CONVERT(nvarchar(max), CONCAT(N'"P', L.[ColumnNo], N'":"', STRING_ESCAPE(L.[Text], 'json'),
                                                    N'"')), N',') AS [Periods]
    INTO   #Cells
    FROM  (SELECT R.[ContractRoomID], 0 AS [LineNo], S.[GroupNo], S.[ColumnNo],
                  ISNULL(CONVERT(nvarchar(40), NULLIF(V.[UnitRate], 0)), N'-') AS [Text]
           FROM   #Rooms AS R
                  CROSS JOIN #Slots AS S
                  OUTER APPLY (SELECT TOP (1) CONVERT(numeric(15, 2), P.[UnitRate]) AS [UnitRate]
                               FROM   #Prices AS P
                               WHERE  P.[ContractRoomID] = R.[ContractRoomID]
                               AND    P.[PeriodID] = S.[PeriodID]) AS V
           UNION ALL
           SELECT R.[ContractRoomID], 1, S.[GroupNo], S.[ColumnNo],
                  ISNULL(IIF(V.[UnitRate] > 0,
                             CONCAT(F.[Formula], N'  X ', REPLACE(CONVERT(numeric(9, 2), V.[Multiply]), '.', ',')),
                             NULL), N'-')
           FROM   #Rooms AS R
                  CROSS JOIN #Slots AS S
                  OUTER APPLY (SELECT TOP (1) P.[UnitRate], P.[Multiply], P.[BaseFormula]
                               FROM   #Prices AS P
                               WHERE  P.[ContractRoomID] = R.[ContractRoomID]
                               AND    P.[PeriodID] = S.[PeriodID]
                               AND    P.[PaxOrder] > 10
                               ORDER BY P.[PaxOrder]) AS V
                  CROSS APPLY (SELECT ISNULL(V.[BaseFormula], R.[BaseFormula]) AS [Text]) AS T
                  CROSS APPLY (SELECT IIF(T.[Text] IN ('+0', '-0', '*0', '*1', '*0.00', '*1.00', '+0.00'), '',
                                          REPLACE(REPLACE(T.[Text], '*', ' X '), '.', ',')) AS [Formula]) AS F
           UNION ALL
           SELECT K.[ContractRoomID], K.[PaxOrder], S.[GroupNo], S.[ColumnNo],
                  ISNULL(CONVERT(nvarchar(40), NULLIF(CONVERT(numeric(15, 2), P.[TotalRate]), 0)), N'-')
           FROM  (SELECT DISTINCT P.[ContractRoomID], P.[PaxOrder] FROM #Prices AS P WHERE P.[IsPrinted] = 1) AS K
                  CROSS JOIN #Slots AS S
                  LEFT JOIN #Prices AS P
                         ON  P.[ContractRoomID] = K.[ContractRoomID]
                         AND P.[PaxOrder] = K.[PaxOrder]
                         AND P.[PeriodID] = S.[PeriodID]) AS L
    GROUP BY L.[ContractRoomID], L.[LineNo], L.[GroupNo];

    /* ---------- Fiyat sayfaları: önce oda sayfası, içinde 12'şer dönem ---------- */
    INSERT INTO #Lines ([Part], [Key1], [Key2], [Block], [Cells])
    SELECT 2, G.[PageNo], G.[GroupNo], IIF(G.[PageNo] = 1 AND G.[GroupNo] = 0, 'RatesFirst', 'RatesNext'),
           CONCAT(N'{"AverageTitle":"', IIF(@Averages = 1, CONCAT(N'ADR(', STRING_ESCAPE(@Sign, 'json'), N')'), N''),
                  N'",', H.[Text], N'}')
    FROM  (SELECT DISTINCT P.[PageNo], S.[GroupNo] FROM #Pages AS P CROSS JOIN #Slots AS S) AS G
           CROSS APPLY (SELECT STRING_AGG(CONVERT(nvarchar(max), CONCAT(
                                   N'"S', S.[ColumnNo], N'":"', S.[Code],
                                   N'","R', S.[ColumnNo], N'":"', P.[ReleaseDays],
                                   N'","M', S.[ColumnNo], N'":"', P.[MinStay],
                                   N'","A', S.[ColumnNo], N'":"', IIF(P.[PeriodID] IS NULL, N'', T.TextEN),
                                   N'","D', S.[ColumnNo], N'":"', D.[Text], N'"')), N',') AS [Text]
                        FROM   #Slots AS S
                               LEFT JOIN #Periods AS P
                                      ON P.[PeriodID] = S.[PeriodID]
                               OUTER APPLY (SELECT STRING_AGG(CONCAT(FORMAT(X.[DateFrom], 'dd.MM.', 'en-US'), N' - ',
                                                                     FORMAT(X.[DateTo], 'dd.MM.', 'en-US')), N'  ')
                                                       WITHIN GROUP (ORDER BY X.[DateFrom]) AS [Text]
                                            FROM   #Periods AS X
                                            WHERE  X.[PricePeriodID] = S.[PeriodID]) AS D
                               CROSS JOIN [contract].[Contracts] AS C
                               INNER JOIN [system].[Captions] AS E
                                       ON E.[CaptionID] = C.[ApplicationID]
                               CROSS APPLY [system].[CaptionTexts](E.[CaptionName], 'EN') AS T
                        WHERE  S.[GroupNo] = G.[GroupNo]
                        AND    C.[ContractID] = @ContractID) AS H;

    INSERT INTO #Lines ([Part], [Key1], [Key2], [Key3], [Key4], [Block], [Cells], [RowHeight])
    SELECT 2, P.[PageNo], C.[GroupNo], R.[RoomNo], C.[LineNo],
           CASE C.[LineNo] WHEN 0 THEN 'RateRoom' WHEN 1 THEN 'RateFormula' ELSE 'RatePax' END,
           CONCAT(LEFT(J.[Text], LEN(J.[Text]) - 1), IIF(J.[Text] = N'{}', N'', N','), C.[Periods], N'}'),
           IIF(C.[LineNo] = 0, R.[RowHeight], 0)
    FROM   #Cells AS C
           INNER JOIN #Rooms AS R
                   ON R.[ContractRoomID] = C.[ContractRoomID]
           INNER JOIN #Pages AS P
                   ON P.[ContractRoomID] = C.[ContractRoomID]
           -- Ortalama, dönemlerin gün sayısıyla ağırlıklıdır; fiyatı olmayan dönem sayılmaz.
           OUTER APPLY (SELECT SUM(X.[UnitRate] * D.[Days]) / SUM(D.[Days]) AS [UnitRate],
                               SUM(X.[TotalRate] * D.[Days]) / SUM(D.[Days]) AS [TotalRate]
                        FROM   #Prices AS X
                               INNER JOIN #Periods AS D
                                       ON D.[PeriodID] = X.[PeriodID]
                        WHERE  X.[ContractRoomID] = C.[ContractRoomID]
                        AND    X.[PaxOrder] = IIF(C.[LineNo] = 0, 10, C.[LineNo])
                        AND    X.[UnitRate] > 0) AS A
           LEFT JOIN [contract].[ContractRoomPaxes] AS K
                  ON  K.[ContractRoomID] = C.[ContractRoomID]
                  AND K.[PaxOrder] = C.[LineNo]
                  AND K.[Active] = 1
                  AND C.[LineNo] > 1
           -- Dönemlerde ayrı çarpan varsa hepsi yazılır: 2 !! 2,5
           OUTER APPLY (SELECT STRING_AGG(REPLACE(FORMAT(M.[Multiply], '0.##', 'en-US'), '.', ','), N' !! ')
                                   WITHIN GROUP (ORDER BY M.[FirstNo]) AS [Text]
                        FROM   (SELECT X.[Multiply], MIN(D.[PeriodNo]) AS [FirstNo]
                                FROM   #Prices AS X
                                       INNER JOIN #Periods AS D
                                               ON D.[PeriodID] = X.[PeriodID]
                                WHERE  X.[ContractPaxID] = K.[ContractPaxID]
                                GROUP BY X.[Multiply]) AS M) AS M
           OUTER APPLY (SELECT STRING_AGG(CONCAT(N'+(', FORMAT(V.[AgeFrom], '0.##', 'en-US'), N'-',
                                                 FORMAT(V.[AgeTo], '0.##', 'en-US'), N')'), N'')
                                   WITHIN GROUP (ORDER BY V.[No]) AS [Text]
                        FROM   (VALUES (1, K.[Child1From], K.[Child1To]), (2, K.[Child2From], K.[Child2To]),
                                       (3, K.[Child3From], K.[Child3To]), (4, K.[Child4From], K.[Child4To]),
                                       (5, K.[Child5From], K.[Child5To])) AS V ([No], [AgeFrom], [AgeTo])
                        WHERE  V.[No] <= K.[Child]) AS H
           CROSS APPLY (SELECT CASE
                                   WHEN C.[LineNo] = 0 THEN
                                       (SELECT R.[ContractCode] AS [Code], R.[RoomName] AS [Name],
                                               IIF(@Averages = 1, CONVERT(int, ROUND(A.[UnitRate], 0)), NULL)
                                                   AS [Average],
                                               LOWER(R.[BaseCode] COLLATE Latin1_General_CI_AS) AS [BaseCode],
                                               IIF(R.[Allotment] = @FreeSale, 'FS', CONVERT(varchar(10), R.[Allotment]))
                                                   AS [Allotment]
                                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
                                   WHEN C.[LineNo] = 1 THEN N'{}'
                                   ELSE
                                       (SELECT CONCAT(K.[Adult], N' + ', K.[Child], N' + ', R.[ExtraInfant])
                                                   AS [Capacity],
                                               CONCAT(CASE K.[Adult] WHEN 0 THEN N'BAS' WHEN 1 THEN N'SNG'
                                                                     WHEN 2 THEN N'DBL' WHEN 3 THEN N'TRP'
                                                                     WHEN 4 THEN N'QUA' WHEN 5 THEN N'PNT'
                                                                     WHEN 6 THEN N'SXT' WHEN 7 THEN N'SPT'
                                                                     WHEN 8 THEN N'OCT'
                                                                     ELSE CONCAT(K.[Adult], N'A') END, H.[Text])
                                                   AS [Name],
                                               IIF(@Averages = 1 AND K.[Adult] = 2 AND K.[Child] = 0,
                                                   CONVERT(int, ROUND(A.[TotalRate], 0)), NULL) AS [Average],
                                               M.[Text] AS [Multiply]
                                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
                               END AS [Text]) AS J;

    INSERT INTO #Lines ([Part], [Key1], [Block], [Cells])
    SELECT 2, 2147483647, 'RatesTotal',
           (SELECT ISNULL(SUM(IIF(R.[Allotment] <> @FreeSale, R.[Allotment], 0)), 0) AS [Allotment],
                   MAX(REPLACE(CONVERT(numeric(6, 2), C.[InfantAge]), '.', ',')) AS [InfantAge],
                   CASE WHEN SUM(R.[ExtraInfant]) > 0
                        THEN N'The infant which is not specified in child combinations but in capacity, is free of '
                             + N'charge in all rooms.'
                        WHEN SUM(R.[InfantMax]) > 0 THEN N'Free of charge in all rooms.'
                        ELSE N'' END AS [InfantText]
            FROM   [contract].[Contracts] AS C
                   LEFT JOIN #Rooms AS R
                          ON 1 = 1
            WHERE  C.[ContractID] = @ContractID
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    INSERT INTO #Lines ([Part], [Key1], [Key2], [Key3], [Block])
    SELECT 2, L.[Key1], L.[Key2], -1, 'PageBreak'
    FROM   #Lines AS L
    WHERE  L.[Block] = 'RatesNext';

    /* ---------- Oda, dönem ve çocuk listeleri ---------- */
    DECLARE @Pricing nvarchar(60), @Duration nvarchar(60), @Children nvarchar(60);

    SELECT @Pricing = MAX(IIF(P.[CaptionID] = C.[PricingID], N.TextEN, NULL)),
           @Duration = MAX(IIF(P.[CaptionID] = C.[DurationID], N.TextEN, NULL)),
           @Children = MAX(IIF(P.[CaptionID] = C.[ChildrenID], N.TextEN, NULL))
    FROM   [contract].[Contracts] AS C
           INNER JOIN [system].[Captions] AS P
                   ON P.[CaptionID] IN (C.[PricingID], C.[DurationID], C.[ChildrenID])
           CROSS APPLY [system].[CaptionTexts](P.[CaptionName], 'EN') AS N
    WHERE  C.[ContractID] = @ContractID;

    INSERT INTO #Lines ([Part], [Key1], [Block])
    VALUES (3, 0, 'PageBreak'), (3, 1, 'RoomsTitle'), (4, 0, 'PageBreak'), (4, 1, 'PeriodsTitle'),
           (5, 0, 'PageBreak'), (5, 1, 'ChildTitle');

    INSERT INTO #Lines ([Part], [Key1], [Key2], [Block], [Cells])
    SELECT V.[Part], 2, R.[RoomNo], V.[Block], J.[Text]
    FROM   #Rooms AS R
           CROSS JOIN (VALUES (3, 'RoomsRow'), (5, 'ChildRoom')) AS V ([Part], [Block])
           CROSS APPLY (SELECT (SELECT R.[ContractCode] AS [Code], R.[RoomName] AS [Name], @Pricing AS [Pricing],
                                       @Duration AS [Duration], @Children AS [Children], R.[ViewName] AS [View],
                                       R.[AllotmentName], R.[Allotment], R.[Guaranteed], R.[SingleUse],
                                       -- En az ödenen yetişkin: eski çıktıda da en az yetişkinle aynıdır.
                                       R.[AdultMin] AS [MinCharge], R.[AdultMin], R.[AdultMax], R.[ChildMin],
                                       R.[ChildMax], R.[InfantMin], R.[InfantMax], R.[MaxPax], R.[BedRooms],
                                       R.[ExtraInfant], UPPER(R.[BaseCode] COLLATE Latin1_General_CI_AS) AS [BaseCode],
                                       ISNULL(NULLIF(R.[BaseFormula], ''), '+0') AS [Formula]
                                FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS [Text]) AS J;

    INSERT INTO #Lines ([Part], [Key1], [Key2], [Block], [Cells])
    SELECT 4, 2, P.[PeriodNo], 'PeriodsRow',
           (SELECT P.[PeriodNo], S.[Code], P.[DateFrom], P.[DateTo], M.[PeriodNo] AS [Shared], P.[ReleaseDays],
                   P.[MinStay], N.TextEN AS [Change], P.[Days]
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
    FROM   #Periods AS P
           INNER JOIN #Periods AS M
                   ON M.[PeriodID] = P.[PricePeriodID]
           INNER JOIN #Slots AS S
                   ON S.[PeriodID] = P.[PricePeriodID]
           LEFT JOIN [system].[Captions] AS C
                  ON C.[CaptionID] = P.[ChangeID]
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS N;

    /* Odanın çocuk yaşları ve yetişkin çarpanları. childAges.Ord: onlar basamağı kaçıncı çocuk, birler basamağı yaş
       sınırının sırası (0 en küçük yaş). Yetişkinler ilk satırın sağındadır. */
    INSERT INTO #Lines ([Part], [Key1], [Key2], [Key3], [Block], [Cells])
    SELECT 5, 2, R.[RoomNo], N.[ChildNo], 'ChildAges', CONCAT(N'{', STRING_AGG(V.[Text], N','), N'}')
    FROM   #Rooms AS R
           CROSS JOIN (VALUES (1), (2), (3), (4), (5)) AS N ([ChildNo])
           CROSS APPLY (SELECT CONCAT(N'"AgeText', A.[Ord] % 10, N'":"Age', A.[Ord] % 10,
                                      N'","Age', A.[Ord] % 10, N'":"', A.[Age],
                                      N'","Disc', A.[Ord] % 10, N'":"% ', A.[Disc], N'"') AS [Text]
                        FROM   OPENJSON(R.[Details], N'$.childAges')
                               WITH ([Ord] int, [Age] varchar(10), [Disc] varchar(10)) AS A
                        WHERE  A.[Ord] / 10 = N.[ChildNo]
                        AND    A.[Ord] % 10 BETWEEN 1 AND 5
                        AND    TRY_CONVERT(numeric(9, 2), A.[Age]) > 0
                        UNION ALL
                        SELECT CONCAT(N'"AdultText', U.[No], N'":"Adlt","Adult', U.[No], N'":"', U.[Adult],
                                      N'","MultiText', U.[No], N'":"Mlti","Multi', U.[No], N'":"', U.[Multi], N'"')
                        FROM   (SELECT ROW_NUMBER() OVER (ORDER BY D.[Adult]) AS [No], D.[Adult], D.[Multi]
                                FROM   OPENJSON(R.[Details], N'$.Adults')
                                       WITH ([Adult] int, [Multi] varchar(10)) AS D) AS U
                        WHERE  N.[ChildNo] = 1
                        AND    U.[No] <= 4) AS V
    GROUP BY R.[RoomNo], N.[ChildNo];

    INSERT INTO #Lines ([Part], [Key1], [Key2], [Key3], [Block])
    SELECT 5, 2, R.[RoomNo], 9, 'ChildGap'
    FROM   #Rooms AS R;

    /* ---------- Aksiyonlar: kontrat yapılırken alınanlar ---------- */
    SELECT CASE WHEN A.[CategoryID] = 14108 THEN 1
                WHEN A.[CategoryID] = 14107 THEN 2
                WHEN A.[CategoryID] = 14113 THEN 3
                WHEN A.[CategoryID] = 14106 AND A.[RelationID] = 13980 THEN 4
                WHEN A.[CategoryID] = 14114 THEN 5
                WHEN A.[CategoryID] = 14123 THEN 6
                WHEN A.[CategoryID] = 22317 THEN 7
                WHEN A.[CategoryID] = 14117 AND A.[RelationID] = 14052 THEN 8
                WHEN A.[CategoryID] = 14117 AND A.[RelationID] = 14053 THEN 9
                WHEN A.[CategoryID] = 14116 THEN 10
                WHEN A.[CategoryID] IN (14109, 14110, 14111, 14112) THEN 11
                WHEN A.[CategoryID] = 14117 AND A.[RelationID] = 14051 THEN 12
           END AS [Kind],
           ROW_NUMBER() OVER (ORDER BY V.[SalesFrom], A.[Order], A.[ActionID]) AS [RowNo], V.[DateFrom], V.[DateTo],
           V.[SalesFrom], V.[SalesTo], V.[PaymentDate], A.[CategoryID], A.[AmountTypeID], A.[ApplicationID],
           V.[Amount], A.[ChildAmount], A.[ChildAgeFrom], A.[ChildAgeTo], A.[DayAgeMax], V.[PaymentRate], A.[Notes],
           A.[IsObligatory], NN.TextEN AS [Detail], NP.TextEN AS [Place], NB.TextEN AS [Board], NC.TextEN AS [Category]
    INTO   #Actions
    FROM   [contract].[ContractActions] AS A
           LEFT JOIN [contract].[ContractActionOperators] AS O
                  ON  O.[ActionID] = A.[ActionID]
                  AND O.[OperatorID] = @OperatorID
                  AND O.[IsBuying] = 1
                  AND O.[Active] = 1
           LEFT JOIN [contract].[ContractActionPayments] AS Y
                  ON  Y.[ActionID] = A.[ActionID]
                  AND Y.[OperatorID] = @OperatorID
                  AND Y.[IsBuying] = 1
                  AND Y.[Active] = 1
           CROSS APPLY (SELECT ISNULL(O.[DateFrom], A.[DateFrom]) AS [DateFrom],
                               ISNULL(O.[DateTo], A.[DateTo]) AS [DateTo],
                               ISNULL(O.[SalesFrom], A.[SalesFrom]) AS [SalesFrom],
                               ISNULL(O.[SalesTo], A.[SalesTo]) AS [SalesTo],
                               ISNULL(O.[Amount], A.[Amount]) AS [Amount],
                               ISNULL(Y.[PaymentDate], A.[PaymentDate]) AS [PaymentDate],
                               ISNULL(Y.[PaymentRate], A.[PaymentRate]) AS [PaymentRate]) AS V
           LEFT JOIN [system].[Captions] AS CN
                  ON CN.[CaptionID] = A.[NoteID]
           LEFT JOIN [system].[Captions] AS CP
                  ON CP.[CaptionID] = A.[ChildPlaceID]
           LEFT JOIN [system].[Captions] AS CC
                  ON CC.[CaptionID] = A.[CategoryID]
           LEFT JOIN [system].[Commons] AS CB
                  ON CB.[CommonID] = A.[BoardID]
           OUTER APPLY [system].[CaptionTexts](CN.[CaptionName], 'EN') AS NN
           OUTER APPLY [system].[CaptionTexts](CP.[CaptionName], 'EN') AS NP
           OUTER APPLY [system].[CaptionTexts](CC.[CaptionName], 'EN') AS NC
           OUTER APPLY [system].[CaptionTexts](CB.[CommonName], 'EN') AS NB
    WHERE  A.[ContractID] = @ContractID
    AND    A.[Active] = 1
    AND    A.[TakenID] = 14308
    AND    (@OperatorID = 0 OR O.[ActionID] IS NOT NULL)
    AND    (@RevisionNo = 0 OR V.[SalesFrom] >= @SalesFrom);

    INSERT INTO #Lines ([Part], [Key1], [Key2], [Block], [Cells], [RowHeight])
    SELECT 6, A.[Kind], 1000 + A.[RowNo],
           CASE A.[Kind] WHEN 1 THEN 'EarlyRow' WHEN 8 THEN 'GalaRow' WHEN 9 THEN 'GalaRow' WHEN 10 THEN 'OfferRow'
                         WHEN 11 THEN 'BoardRow' WHEN 12 THEN 'GuideRow' ELSE 'DiscountRow' END,
           (SELECT CASE A.[Kind] WHEN 1 THEN N'EB' WHEN 2 THEN N'Turbo' WHEN 3 THEN N'Senior' WHEN 4 THEN N'Long Stay'
                                 WHEN 5 THEN N'Honeymoon' WHEN 6 THEN N'Expedient Reduction'
                                 WHEN 7 THEN N'Group Booking Reduction'
                                 WHEN 8 THEN N'Christmas  Dinner Supplement  on 24.12'
                                 WHEN 9 THEN N'New Year  Dinner Supplement  on 31.12' WHEN 10 THEN N'Special Offers'
                                 WHEN 11 THEN CONCAT(ISNULL(A.[Board], A.[Category]), N' from ', @BoardName)
                                 WHEN 12 THEN IIF(A.[AmountTypeID] = 14040, N'Contributions (Fix Amount)',
                                                  N'Contributions (Percentage)') END AS [Type],
                   A.[DateFrom], A.[DateTo], A.[SalesFrom], A.[SalesTo], A.[PaymentDate],
                   CONCAT(T.[Rate], N'%') AS [PaymentRate], A.[Amount] AS [Value],
                   CASE WHEN A.[Kind] IN (8, 9) THEN CONCAT(T.[Amount], N' ', @Sign)
                        WHEN A.[AmountTypeID] = 14040 THEN CONCAT(T.[Amount], N' ', @Sign)
                        ELSE CONCAT(T.[Amount], N'%') END AS [Amount],
                   CASE A.[Kind] WHEN 2 THEN CONCAT(N'P.Adult P. Night for min. ', A.[DayAgeMax],
                                                    N' nights accommodation.')
                                 WHEN 3 THEN CONCAT(A.[DayAgeMax], N' years & older')
                                 WHEN 4 THEN CONCAT(A.[DayAgeMax], N' Night or more')
                                 WHEN 12 THEN IIF(A.[AmountTypeID] = 14040,
                                                  CONCAT(@Sign, N' (+20%VAT will be added and invoiced in ',
                                                         @InvoiceMonth, N')'),
                                                  N'% ( will be deducted from each invoices. )')
                                 ELSE N'' END AS [Rule],
                   IIF(A.[IsObligatory] = 1, N'P', N'') AS [Obligatory],
                   IIF(A.[ChildAgeTo] > 0, CONCAT(T.[AgeFrom], N' - ', T.[AgeTo]), N'') AS [ChildAge],
                   IIF(A.[ChildAmount] = 0, N'Free', CONCAT(T.[ChildAmount], N' ', @Sign)) AS [ChildPrice],
                   A.[Place], CASE A.[ApplicationID] WHEN 14128 THEN N'Arrival' WHEN 14129 THEN N'Stay' ELSE N'' END
                                  AS [BasedOn],
                   IIF(A.[DayAgeMax] > 0, A.[DayAgeMax], NULL) AS [MinNights], A.[Detail], A.[Notes]
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
           -- Not hücresi 11 sütundur (yaklaşık 45 harf); uzun not satırı yükseltir.
           IIF(LEN(A.[Notes]) > 90, 10 * CEILING(LEN(A.[Notes]) / 45.0), 0)
    FROM   #Actions AS A
           CROSS APPLY (SELECT REPLACE(FORMAT(A.[Amount], '0.##', 'en-US'), '.', ',') AS [Amount],
                               REPLACE(FORMAT(A.[ChildAmount], '0.##', 'en-US'), '.', ',') AS [ChildAmount],
                               REPLACE(FORMAT(A.[ChildAgeFrom], '0.##', 'en-US'), '.', ',') AS [AgeFrom],
                               REPLACE(FORMAT(A.[ChildAgeTo], '0.##', 'en-US'), '.', ',') AS [AgeTo],
                               REPLACE(FORMAT(A.[PaymentRate], '0.##', 'en-US'), '.', ',') AS [Rate]) AS T
    WHERE  A.[Kind] IS NOT NULL;

    -- Bölüm başlığı (Title) bölümün ilk türünden, sütun başlığı (Head) her türden önce gelir.
    INSERT INTO #Lines ([Part], [Key1], [Key2], [Block], [Cells])
    SELECT 6, V.[Kind], V.[Key2], V.[Block], CONCAT(N'{"Title":"', V.[Title], N'"}')
    FROM  (VALUES (1, 0, 'SectionTitle', N'EB, SENIOR, LONG STAY DISCOUNTS - SUPPLEMENTS', 1, 7),
                  (2, 0, 'SectionTitle', N'EB, SENIOR, LONG STAY DISCOUNTS - SUPPLEMENTS', 1, 7),
                  (3, 0, 'SectionTitle', N'EB, SENIOR, LONG STAY DISCOUNTS - SUPPLEMENTS', 1, 7),
                  (4, 0, 'SectionTitle', N'EB, SENIOR, LONG STAY DISCOUNTS - SUPPLEMENTS', 1, 7),
                  (5, 0, 'SectionTitle', N'EB, SENIOR, LONG STAY DISCOUNTS - SUPPLEMENTS', 1, 7),
                  (6, 0, 'SectionTitle', N'EB, SENIOR, LONG STAY DISCOUNTS - SUPPLEMENTS', 1, 7),
                  (7, 0, 'SectionTitle', N'EB, SENIOR, LONG STAY DISCOUNTS - SUPPLEMENTS', 1, 7),
                  (8, 0, 'SectionTitle', N'CHRISTMAS & NEW YEAR, GALA DINNER SUPPLEMENTS', 8, 9),
                  (9, 0, 'SectionTitle', N'CHRISTMAS & NEW YEAR, GALA DINNER SUPPLEMENTS', 8, 9),
                  (10, 0, 'SectionTitle', N'SPECIAL OFFERS (SPO)', 10, 10),
                  (11, 0, 'SectionTitle', N'BOARD SUPPLEMENTS', 11, 11),
                  (12, 0, 'SectionTitle', N'CONTRIBUTIONS', 12, 12),
                  (1, 1, 'EarlyHead', N'', 1, 1), (2, 1, 'DiscountHead', N'Min. Accommodation', 2, 2),
                  (3, 1, 'DiscountHead', N'Year', 3, 3), (4, 1, 'DiscountHead', N'Night', 4, 4),
                  (5, 1, 'DiscountHead', N'', 5, 5), (6, 1, 'DiscountHead', N'', 6, 6),
                  (7, 1, 'DiscountHead', N'', 7, 7), (8, 1, 'GalaHead', N'', 8, 9), (9, 1, 'GalaHead', N'', 8, 9),
                  (10, 1, 'OfferHead', N'', 10, 10), (11, 1, 'BoardHead', N'', 11, 11),
                  (12, 1, 'GuideHead', N'', 12, 12), (1, 9000, 'EarlyNote', N'', 1, 1))
           AS V ([Kind], [Key2], [Block], [Title], [FirstKind], [LastKind])
    WHERE  EXISTS (SELECT 1 FROM #Actions AS A WHERE A.[Kind] = V.[Kind])
    AND    NOT EXISTS (SELECT 1 FROM #Actions AS A WHERE A.[Kind] >= V.[FirstKind] AND A.[Kind] < V.[Kind]);

    -- Türün sonunda bir boş satır; iki gala satırı birlikte durur.
    INSERT INTO #Lines ([Part], [Key1], [Key2], [Block])
    SELECT 6, A.[Kind], 9999, 'Gap'
    FROM   #Actions AS A
    WHERE  A.[Kind] IS NOT NULL
    AND    NOT (A.[Kind] = 8 AND EXISTS (SELECT 1 FROM #Actions AS X WHERE X.[Kind] = 9))
    GROUP BY A.[Kind];

    INSERT INTO #Lines ([Part], [Key1], [Block])
    SELECT 6, 0, 'PageBreak'
    WHERE  EXISTS (SELECT 1 FROM #Actions AS A WHERE A.[Kind] IS NOT NULL);

    /* ---------- Notlar: revizyonun notu ve operatörlerin ek kontenjanı ----------
       Operatör kartında printInfo 1 olan her operatör, printInfoMain 1 olanlar ana operatörüyle tek satırdır. Novaturas
       (1166-1168) ve VAS ülkeleri kartlarında ana operatör olmadan da birleşir. */
    DECLARE @Shares nvarchar(max);

    WITH Shares AS
    (
        SELECT S.[RoomID], S.[OperatorID], S.[Allotment], O.[OperatorCode], O.[AlterCode], P.[IsMain], G.[IsVas],
               G.[IsNova], N.TextEN AS [OperatorName], M.TextEN AS [Country],
               CASE WHEN P.[IsMain] = 0 THEN O.[OperatorID] WHEN G.[IsNova] = 1 THEN 1166 WHEN G.[IsVas] = 1 THEN 1131
                    ELSE ISNULL(NULLIF(O.[MainOperatorID], 0), O.[OperatorID]) END AS [GroupID]
        FROM   [contract].[ContractRoomShares] AS S
               INNER JOIN [common].[Operators] AS O
                       ON O.[OperatorID] = S.[OperatorID]
               CROSS APPLY (SELECT IIF(ISJSON(O.[Details]) = 1, O.[Details], '{}') AS [Json]) AS J
               CROSS APPLY (SELECT IIF(JSON_VALUE(J.[Json], '$.operationals.printInfoMain') = '1', 1, 0) AS [IsMain],
                                   IIF(JSON_VALUE(J.[Json], '$.operationals.printInfo') = '1', 1, 0) AS [IsOwn]) AS P
               CROSS APPLY (SELECT IIF(O.[OperatorID] IN (1166, 1167, 1168), 1, 0) AS [IsNova],
                                   IIF(O.[MainOperatorID] = 1131 OR O.[OperatorID] BETWEEN 1131 AND 1134, 1, 0)
                                       AS [IsVas]) AS G
               OUTER APPLY (SELECT MAX(K.[GeographicID]) AS [ID] FROM [system].[Geographics] AS K
                            WHERE K.[GeographicID] = O.[MarketID] AND K.[GeographicType] = 1123) AS K
               LEFT JOIN [system].[Geographics] AS L
                      ON L.[GeographicID] = ISNULL(K.[ID], O.[CountryID])
               OUTER APPLY [system].[CaptionTexts](O.[OperatorName], 'EN') AS N
               OUTER APPLY [system].[CaptionTexts](L.[GeographicName], 'EN') AS M
        WHERE  S.[ContractID] = @ContractID
        AND    S.[Active] = 1
        AND    S.[IsOpen] = 1
        AND    S.[Allotment] > 0
        AND    (P.[IsMain] = 1 OR P.[IsOwn] = 1)
        AND    S.[OperatorID] <> @OperatorID    -- belge kendisine hazırlanan operatörün kontenjanı fiyatlardadır
        AND    (S.[OperatorID] = @ContractOperatorID
                OR EXISTS (SELECT 1 FROM [contract].[ContractShares] AS X
                           WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = S.[OperatorID] AND X.[Active] = 1))
    ),
    Texts AS
    (
        SELECT G.[GroupID], G.[OperatorCode],
               CONCAT(N'**Additional Allotment for ',
                      CASE WHEN G.[IsMain] = 0 THEN G.[AlterCode] WHEN G.[IsNova] = 1 THEN N'NOVATURAS Group'
                           WHEN G.[IsVas] = 1 THEN N'VAS' ELSE G.[AlterCode] END, N': ', R.[Text], N' -',
                      CASE WHEN G.[IsMain] = 0 THEN G.[OperatorName] WHEN G.[IsNova] = 1 THEN N'NOVATURAS Group'
                           ELSE G.[AlterCode] END,
                      N' (', IIF(G.[IsMain] = 1 AND G.[IsVas] = 1, N'Balkan Markets', G.[Country]), N')') AS [Text]
        FROM  (SELECT S.*, ROW_NUMBER() OVER (PARTITION BY S.[GroupID], S.[IsMain]
                                              ORDER BY IIF(S.[OperatorID] = S.[GroupID], 0, 1), S.[OperatorCode],
                                                       S.[RoomID]) AS [No]
               FROM   Shares AS S) AS G
               CROSS APPLY (SELECT STRING_AGG(CONVERT(nvarchar(max), CONCAT(N'+', Q.[Allotment], N' ', Q.[Code])), N' ')
                                       WITHIN GROUP (ORDER BY Q.[RoomNo]) AS [Text]
                            FROM   (SELECT T.[ContractCode] AS [Code], T.[RoomNo], MAX(S.[Allotment]) AS [Allotment]
                                    FROM   Shares AS S
                                           INNER JOIN [contract].[ContractRooms] AS X
                                                   ON  X.[RevisionID] = @RevisionID
                                                   AND X.[RoomID] = S.[RoomID]
                                                   AND X.[Active] = 1
                                           INNER JOIN #Rooms AS T
                                                   ON T.[ContractRoomID] = X.[ContractRoomID]
                                    WHERE  S.[GroupID] = G.[GroupID]
                                    AND    S.[IsMain] = G.[IsMain]
                                    GROUP BY T.[ContractCode], T.[RoomNo]) AS Q) AS R
        WHERE  G.[No] = 1
        AND    R.[Text] IS NOT NULL
    )
    SELECT @Shares = STRING_AGG(T.[Text], NCHAR(10)) WITHIN GROUP (ORDER BY T.[OperatorCode], T.[GroupID])
    FROM   Texts AS T;

    DECLARE @Text nvarchar(max) = CONCAT(REPLACE(@Remarks, NCHAR(13), N''), NCHAR(10), @Shares);

    -- Not kutusu 23 satırdır; bir satıra yaklaşık 190 harf sığar. Fazlası için kutunun ilk satırı büyür (en çok 400).
    INSERT INTO #Lines ([Part], [Key1], [Block], [Cells], [RowHeight])
    SELECT 7, V.[Key1], V.[Block], V.[Cells], V.[RowHeight]
    FROM  (SELECT SUM(CEILING((LEN(L.[value]) + 1) / 190.0)) AS [Rows] FROM STRING_SPLIT(@Text, NCHAR(10)) AS L) AS N
           CROSS APPLY (VALUES (0, 'PageBreak', N'{}', 0),
                               (1, 'RemarksTitle', N'{}', 0),
                               (2, 'Remarks', CONCAT(N'{"Remarks":"', STRING_ESCAPE(@Text, 'json'), N'","Signed":"',
                                                     JSON_VALUE(@Header, '$.Signed'), N'"}'),
                                IIF(N.[Rows] > 22, IIF(N.[Rows] > 57, 400, 11.25 * (N.[Rows] - 21)), 0)))
                       AS V ([Key1], [Block], [Cells], [RowHeight]);

    /* ---------- Sözleşme koşulları (metni şablondadır) ve oda özellikleri ---------- */
    INSERT INTO #Lines ([Part], [Key1], [Block])
    VALUES (8, 0, 'PageBreak'), (8, 1, 'TermsEN'), (8, 2, 'PageBreak'), (8, 3, 'TermsTR'),
           (9, 0, 'PageBreak'), (9, 1, 'FeaturesTitle');

    INSERT INTO #Lines ([Part], [Key1], [Key2], [Block], [Cells])
    SELECT 9, 2, R.[RoomNo], 'FeaturesRow',
           (SELECT R.[ContractCode] AS [Code], R.[RoomName] AS [Name],
                   ISNULL(NULLIF(JSON_VALUE(J.[Json], '$.extras.Sqm'), N'') + N' m²', N'') AS [Size],
                   F.[Bathroom], F.[Shower], F.[Bathtub], F.[ShowerOrBath], F.[Jacuzzi], F.[Balcony],
                   F.[FrenchBalcony], F.[BalconyOrTerrace], F.[BalconyOrFrench], F.[Terrace], F.[Connection],
                   F.[BedRooms], F.[WifiFree], F.[WifiCharge], F.[SafeFree], F.[SafeCharge], F.[MinibarFree],
                   F.[MinibarCharge]
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
    FROM   #Rooms AS R
           CROSS APPLY (SELECT IIF(ISJSON(R.[Features]) = 1, R.[Features], N'{}') AS [Json]) AS J
           -- 'P' işaret yazı tipinde (Wingdings 2) onay işaretidir; banyo, balkon ve yatak odası sayıyla yazılır.
           CROSS APPLY (SELECT ISNULL(MAX(IIF(X.[Item] = 100607, X.[Number], NULL)), N'No') AS [Bathroom],
                               MAX(IIF(X.[Item] = 100606, X.[Mark], N'')) AS [Shower],
                               MAX(IIF(X.[Item] = 237019, X.[Mark], N'')) AS [Bathtub],
                               MAX(IIF(X.[Item] = 237016, X.[Mark], N'')) AS [ShowerOrBath],
                               MAX(IIF(X.[Item] = 100613, X.[Mark], N'')) AS [Jacuzzi],
                               ISNULL(MAX(IIF(X.[Item] = 100609, X.[Number], NULL)), N'No') AS [Balcony],
                               MAX(IIF(X.[Item] = 100611, X.[Mark], N'')) AS [FrenchBalcony],
                               MAX(IIF(X.[Item] = 100612, X.[Mark], N'')) AS [BalconyOrTerrace],
                               MAX(IIF(X.[Item] = 100621, X.[Mark], N'')) AS [BalconyOrFrench],
                               MAX(IIF(X.[Item] = 100610, X.[Mark], N'')) AS [Terrace],
                               MAX(IIF(X.[Item] = 100622, X.[Mark], N'')) AS [Connection],
                               ISNULL(MAX(IIF(X.[Item] = 100628, X.[Number], NULL)), N'No') AS [BedRooms],
                               MAX(IIF(X.[Item] = 100614, X.[Mark], N'')) AS [WifiFree],
                               MAX(IIF(X.[Item] = 240211, X.[Mark], N'')) AS [WifiCharge],
                               MAX(IIF(X.[Item] = 100626, X.[Mark], N'')) AS [SafeFree],
                               MAX(IIF(X.[Item] = 100627, X.[Mark], N'')) AS [SafeCharge],
                               MAX(IIF(X.[Item] = 100620, X.[Mark], N'')) AS [MinibarFree],
                               MAX(IIF(X.[Item] = 236694, X.[Mark], N'')) AS [MinibarCharge]
                        FROM   (SELECT E.[Item], IIF(E.[Sts] = 1, N'P', N'') AS [Mark],
                                       CONVERT(nvarchar(10), NULLIF(E.[Sts], 0)) AS [Number]
                                FROM   OPENJSON(J.[Json], N'$.features') WITH ([Item] int, [Sts] int) AS E) AS X) AS F;

    -- Seçilmeyen bölümler sayfa sonlarıyla birlikte çıkar.
    DELETE L
    FROM   #Lines AS L
           INNER JOIN (VALUES (3, @Rooms), (4, @Periods), (5, @ChildPolicies), (8, @OtherTerms), (9, @RoomFeatures))
                      AS V ([Part], [IsPrinted])
                   ON V.[Part] = L.[Part]
    WHERE  V.[IsPrinted] = 0;

    SELECT ROW_NUMBER() OVER (ORDER BY L.[Part], L.[Key1], L.[Key2], L.[Key3], L.[Key4]) AS [LineID], L.[Block],
           L.[Cells], L.[RowHeight]
    FROM   #Lines AS L
    ORDER BY [LineID];
END
GO
