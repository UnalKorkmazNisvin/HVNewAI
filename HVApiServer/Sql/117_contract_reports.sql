/* ============================================================================
   HappyVerse - Kontrat raporları (form 10240 Contract Entry; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 093, 096 ve 102 çalışmış olmalıdır. Tablo açmaz, kayıt değiştirmez.

   Eski [tscontract].[tspGetContractReports] yordamının kontratla ilgili raporlarının karşılığı:
     1 Kontratlar : Operator Contracts, Hotel Contracts ve Group Hotels; her fiyat (revizyon) bir satır
     2 Aksiyonlar : Tour Operator Actions, Hotel Action, Action List, NV List, EB, Active ve General Promos
     3 Opsiyonlar : Options; dönemlerin opsiyon günü, minimum konaklaması ve sezon değişimi kuralı
     4 Çakışmalar : Promo Conflicts; çakışan aksiyon çiftleri, kural 102'deki [contract].[ActionConflicts]
   Kişi ve ciro raporları rezervasyonları okur; onlar rezervasyonla birlikte taşınır.
   Tarih süzgeçleri kesişime bakar: @StayFrom - @StayTo ile bir gün bile ortak olan satır gelir. Eskisi yalnızca
   aralığın tamamen içinde kalanı getirirdi; sezonun ortasını sorana o sezonun kontratı görünmezdi.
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
                (1862, N'Stay Between', N'Konaklama Aralığı'),
                (1863, N'Sale Between', N'Satış Aralığı'),
                (1864, N'Signed Since', N'İmza Tarihinden İtibaren'),
                (1865, N'Conflicts With', N'Çakıştığı Aksiyon'),
                (1866, N'Open Contract', N'Kontratı Aç'),
                (1867, N'Sort By', N'Sıralama')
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
    AND    [Order] BETWEEN 1862 AND 1867
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* @Report: 1 kontratlar, 2 aksiyonlar, 3 opsiyonlar, 4 çakışan aksiyonlar (script'in başı). 0 ise raporun ek seçim
   listeleri döner: birden çok kontratlı oteli olan gruplar (Kind HotelGroup) ve kontratlı bölgeler (Region).
   @OperatorID : 1 ve 3'te kontratın kendi ya da paylaşım operatörü, 2 ve 4'te aksiyonun geçerli olduğu operatör.
   @Status     : 1 ve 3'te fiyatın, 2 ve 4'te aksiyonun durumu (çakışmada iki aksiyonun da).
   @StayFrom / @StayTo, @SaleFrom / @SaleTo : satırın konaklama ve satış tarihleri bu aralıkla kesişir; bir ucu
     verilmezse o yön açıktır. 3'te konaklama dönemin, satış fiyatın tarihidir. 4'te iki aksiyon için de aranır.
   @SignedFrom : bu günden beri imzalananlar. @SortBy: HOTEL (varsayılan) ya da OPERATOR.
   Sayfa en çok 5000 satırdır; [TotalCount] süzgece uyan bütün satırların sayısıdır. */
CREATE OR ALTER PROCEDURE [contract].[GetContractReportsList]
(
    @UserId       int,
    @Language     varchar(3)    = 'EN',
    @Report       tinyint       = 0,
    @HotelGroupID int           = 0,
    @RegionID     int           = 0,
    @OperatorID   int           = 0,
    @SeasonID     int           = 0,
    @BoardID      int           = 0,
    @CurrencyID   int           = 0,
    @MarketID     int           = 0,
    @UsageID      int           = 0,
    @CategoryID   int           = 0,
    @Status       smallint      = 0,
    @StayFrom     date          = NULL,
    @StayTo       date          = NULL,
    @SaleFrom     date          = NULL,
    @SaleTo       date          = NULL,
    @SignedFrom   date          = NULL,
    @Search       nvarchar(100) = NULL,
    @SortBy       varchar(20)   = NULL,
    @Page         int           = NULL,
    @PageSize     int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    IF ISNULL(@Report, 0) > 4
        EXECUTE [system].[RaiseError] 400, 0, N'The report is not valid.';

    IF ISNULL(@Report, 0) = 0
    BEGIN
        WITH ContractHotels AS
        (
            SELECT H.[HotelID], H.[GroupID], G.[UpperID] AS [RegionID]
            FROM   [common].[Hotels] AS H
                   LEFT JOIN [system].[Geographics] AS G
                          ON G.[GeographicID] = H.[SubRegionID]
            WHERE  EXISTS (SELECT 1 FROM [contract].[Contracts] AS C
                           WHERE C.[HotelID] = H.[HotelID] AND C.[Active] = 1)
        )
        SELECT L.[Kind], L.[ID], L.[Code], L.[Name]
        FROM  (SELECT 'HotelGroup' AS [Kind], H.[HotelID] AS [ID], ISNULL(H.[HotelCode], '') AS [Code],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), H.[HotelCode], N'') AS [Name]
               FROM   [common].[Hotels] AS H
                      OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
               WHERE  H.[HotelID] IN (SELECT X.[GroupID] FROM ContractHotels AS X
                                      WHERE X.[GroupID] > 0
                                      GROUP BY X.[GroupID]
                                      HAVING COUNT(*) > 1)
               UNION ALL
               SELECT 'Region', G.[GeographicID], ISNULL(G.[GeographicCode], N''),
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), G.[GeographicCode], N'')
               FROM   [system].[Geographics] AS G
                      OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N
               WHERE  G.[GeographicID] IN (SELECT X.[RegionID] FROM ContractHotels AS X)) AS L
        ORDER BY L.[Kind], L.[Name], L.[ID];

        RETURN;
    END;

    DECLARE @Size       int    = IIF(ISNULL(@PageSize, 0) BETWEEN 1 AND 5000, @PageSize, 5000);
    DECLARE @Skip       bigint = IIF(ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);
    DECLARE @ByOperator bit    = IIF(UPPER(LTRIM(RTRIM(ISNULL(@SortBy, '')))) = 'OPERATOR', 1, 0);
    DECLARE @Today      date   = CONVERT(date, SYSDATETIME());
    DECLARE @FromStay   date   = ISNULL(@StayFrom, '00010101');
    DECLARE @ToStay     date   = ISNULL(@StayTo, '99991231');
    DECLARE @FromSale   date   = ISNULL(@SaleFrom, '00010101');
    DECLARE @ToSale     date   = ISNULL(@SaleTo, '99991231');
    DECLARE @Like       nvarchar(210) = NULL;

    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    -- Kontratın her raporda aynı olan bilgisi bir kez hazırlanır; aksiyon raporu kontrat başına onlarca satırdır.
    CREATE TABLE #Contracts
    (
        [ContractID]   int           NOT NULL PRIMARY KEY,
        [HotelCode]    nvarchar(100) NOT NULL,
        [HotelName]    nvarchar(400) NOT NULL,
        [GroupName]    nvarchar(400) NOT NULL,
        [RegionName]   nvarchar(400) NOT NULL,
        [OperatorCode] nvarchar(100) NOT NULL,
        [SeasonCode]   nvarchar(100) NOT NULL,
        [BoardCode]    nvarchar(100) NOT NULL,
        [CurrencyCode] nvarchar(100) NOT NULL,
        [MarketCode]   nvarchar(100) NOT NULL,
        [UsageID]      int           NOT NULL
    );

    INSERT INTO #Contracts ([ContractID], [HotelCode], [HotelName], [GroupName], [RegionName], [OperatorCode],
                            [SeasonCode], [BoardCode], [CurrencyCode], [MarketCode], [UsageID])
    SELECT C.[ContractID], ISNULL(H.[HotelCode], ''), COALESCE(NULLIF(HN.TextUser, N''), HN.TextEN, N''),
           COALESCE(NULLIF(XN.TextUser, N''), XN.TextEN, N''), COALESCE(NULLIF(RN.TextUser, N''), RN.TextEN, N''),
           ISNULL(O.[OperatorCode], N''), ISNULL(S.[CommonCode], N''), ISNULL(B.[CommonCode], N''),
           ISNULL(F.[FinancialCode], N''), ISNULL(M.[GeographicCode], N''), C.[UsageID]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [common].[Hotels] AS X
                  ON  X.[HotelID] = H.[GroupID]
                  AND X.[HotelID] <> H.[HotelID]
           OUTER APPLY [system].[CaptionTexts](X.[HotelName], @Language) AS XN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           LEFT JOIN [system].[Geographics] AS R
                  ON R.[GeographicID] = G.[UpperID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RN
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[OperatorID]
           LEFT JOIN [system].[Commons] AS S
                  ON S.[CommonID] = C.[SeasonID]
           LEFT JOIN [system].[Commons] AS B
                  ON B.[CommonID] = C.[BoardID]
           LEFT JOIN [system].[Financials] AS F
                  ON F.[FinancialID] = C.[CurrencyID]
           LEFT JOIN [system].[Geographics] AS M
                  ON M.[GeographicID] = C.[MarketID]
    WHERE  C.[Active] = 1
    AND    (ISNULL(@HotelGroupID, 0) <= 0 OR H.[GroupID] = @HotelGroupID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR G.[UpperID] = @RegionID)
    AND    (ISNULL(@SeasonID, 0) <= 0 OR C.[SeasonID] = @SeasonID)
    AND    (ISNULL(@BoardID, 0) <= 0 OR C.[BoardID] = @BoardID)
    AND    (ISNULL(@CurrencyID, 0) <= 0 OR C.[CurrencyID] = @CurrencyID)
    AND    (ISNULL(@MarketID, 0) <= 0 OR C.[MarketID] = @MarketID)
    AND    (ISNULL(@UsageID, 0) <= 0 OR C.[UsageID] = @UsageID)
    AND    (ISNULL(@OperatorID, 0) <= 0 OR @Report IN (2, 4) OR C.[OperatorID] = @OperatorID
            OR EXISTS (SELECT 1 FROM [contract].[ContractShares] AS Y
                       WHERE Y.[ContractID] = C.[ContractID] AND Y.[OperatorID] = @OperatorID AND Y.[Active] = 1))
    AND    (@Like IS NULL OR HN.TextEN LIKE @Like ESCAPE N'\' OR HN.TextUser LIKE @Like ESCAPE N'\'
            OR H.[HotelCode] LIKE @Like ESCAPE N'\' OR O.[OperatorCode] LIKE @Like ESCAPE N'\'
            OR C.[ContractID] = TRY_CONVERT(int, @Search))
    OPTION (RECOMPILE);

    IF @Report = 1
        SELECT C.*, R.[RevisionID], R.[RevisionNo], R.[DateFrom], R.[DateTo], R.[SalesFrom], R.[SalesTo],
               ISNULL(CONVERT(varchar(10), R.[Signed], 23), '') AS [Signed], R.[Status], R.[HotelStatus],
               T.[ApplicationID], T.[PaymentID], T.[IsDirectPayment],
               ISNULL(T.[BuyingContractID], 0) AS [BuyingContractID],
               ISNULL((SELECT STRING_AGG(CONVERT(nvarchar(max), Y.[OperatorCode]), N', ')
                              WITHIN GROUP (ORDER BY Y.[OperatorCode])
                       FROM   [contract].[ContractShares] AS X
                              INNER JOIN [common].[Operators] AS Y
                                      ON Y.[OperatorID] = X.[OperatorID]
                       WHERE  X.[ContractID] = C.[ContractID]
                       AND    X.[Active] = 1), N'') AS [Shares],
               ISNULL((SELECT STRING_AGG(CONVERT(nvarchar(max), Y.[GeographicCode]), N', ')
                              WITHIN GROUP (ORDER BY Y.[GeographicCode])
                       FROM   [contract].[ContractMarkets] AS X
                              INNER JOIN [system].[Geographics] AS Y
                                      ON Y.[GeographicID] = X.[CountryID]
                       WHERE  X.[ContractID] = C.[ContractID]
                       AND    X.[Active] = 1), N'') AS [Countries],
               COUNT(*) OVER () AS [TotalCount]
        FROM   #Contracts AS C
               INNER JOIN [contract].[Contracts] AS T
                       ON T.[ContractID] = C.[ContractID]
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[Active] = 1
        WHERE  (ISNULL(@Status, 0) <= 0 OR R.[Status] = @Status)
        AND    R.[DateFrom] <= @ToStay AND R.[DateTo] >= @FromStay
        AND    R.[SalesFrom] <= @ToSale AND R.[SalesTo] >= @FromSale
        AND    (@SignedFrom IS NULL OR R.[Signed] >= @SignedFrom)
        ORDER BY IIF(@ByOperator = 1, C.[OperatorCode], N''), C.[HotelName], C.[HotelCode], C.[ContractID],
                 R.[RevisionNo]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

    IF @Report = 2
    BEGIN
        -- Operatör kodları yalnızca sayfadaki aksiyonlar için birleştirilir.
        WITH Actions AS
        (
            SELECT A.[ActionID], COUNT(*) OVER () AS [TotalCount],
                   ROW_NUMBER() OVER (ORDER BY IIF(@ByOperator = 1, C.[OperatorCode], N''), C.[HotelName],
                                               C.[HotelCode], C.[ContractID], A.[CategoryID], A.[SalesFrom],
                                               A.[ActionID]) AS [RowNo]
            FROM   #Contracts AS C
                   INNER JOIN [contract].[ContractActions] AS A
                           ON  A.[ContractID] = C.[ContractID]
                           AND A.[Active] = 1
            WHERE  (ISNULL(@CategoryID, 0) <= 0 OR A.[CategoryID] = @CategoryID)
            AND    (ISNULL(@Status, 0) <= 0 OR A.[Status] = @Status)
            AND    A.[DateFrom] <= @ToStay AND A.[DateTo] >= @FromStay
            AND    A.[SalesFrom] <= @ToSale AND A.[SalesTo] >= @FromSale
            AND    (@SignedFrom IS NULL OR A.[Signed] >= @SignedFrom)
            AND    (ISNULL(@OperatorID, 0) <= 0
                    OR EXISTS (SELECT 1 FROM [contract].[ContractActionOperators] AS X
                               WHERE X.[ActionID] = A.[ActionID] AND X.[OperatorID] = @OperatorID
                               AND   X.[Active] = 1))
        )
        SELECT C.*, A.[ActionID], A.[CategoryID], A.[Status], A.[DateFrom], A.[DateTo], A.[SalesFrom], A.[SalesTo],
               A.[ApplicationID], A.[AffectingID], A.[AmountTypeID], A.[Amount], A.[ChildAmount],
               ISNULL(A.[RelationID], 0) AS [RelationID], ISNULL(A.[BoardID], 0) AS [BoardID],
               ISNULL(A.[OptionID], 0) AS [OptionID], A.[DayAgeMin], A.[DayAgeMax], A.[StayPay], A.[Calculation],
               ISNULL(CONVERT(varchar(10), A.[Signed], 23), '') AS [Signed], A.[PaymentRate],
               ISNULL(CONVERT(varchar(10), A.[PaymentDate], 23), '') AS [PaymentDate], A.[Notes],
               ISNULL((SELECT STRING_AGG(CONVERT(nvarchar(max), Y.[OperatorCode]), N', ')
                              WITHIN GROUP (ORDER BY Y.[OperatorCode])
                       FROM   [contract].[ContractActionOperators] AS X
                              INNER JOIN [common].[Operators] AS Y
                                      ON Y.[OperatorID] = X.[OperatorID]
                       WHERE  X.[ActionID] = A.[ActionID]
                       AND    X.[Active] = 1
                       AND    X.[IsBuying] = 1), N'') AS [BuyingOperators],
               ISNULL((SELECT STRING_AGG(CONVERT(nvarchar(max), Y.[OperatorCode]), N', ')
                              WITHIN GROUP (ORDER BY Y.[OperatorCode])
                       FROM   [contract].[ContractActionOperators] AS X
                              INNER JOIN [common].[Operators] AS Y
                                      ON Y.[OperatorID] = X.[OperatorID]
                       WHERE  X.[ActionID] = A.[ActionID]
                       AND    X.[Active] = 1
                       AND    X.[IsSelling] = 1), N'') AS [SellingOperators],
               P.[TotalCount]
        FROM   Actions AS P
               INNER JOIN [contract].[ContractActions] AS A
                       ON A.[ActionID] = P.[ActionID]
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = A.[ContractID]
        WHERE  P.[RowNo] > @Skip
        AND    P.[RowNo] <= @Skip + @Size
        ORDER BY P.[RowNo]
        OPTION (RECOMPILE);
    END;

    IF @Report = 3
        SELECT C.*, R.[RevisionID], R.[RevisionNo], R.[Status], R.[SalesFrom], R.[SalesTo],
               ISNULL(CONVERT(varchar(10), R.[Signed], 23), '') AS [Signed], P.[PeriodID],
               ISNULL(K.[Code], '') AS [PeriodCode], P.[DateFrom], P.[DateTo],
               DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1 AS [Days], P.[ReleaseDays], P.[MinStay], P.[ChangeID],
               COUNT(*) OVER () AS [TotalCount]
        FROM   #Contracts AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[Active] = 1
               INNER JOIN [contract].[ContractPeriods] AS P
                       ON  P.[RevisionID] = R.[RevisionID]
                       AND P.[Active] = 1
               OUTER APPLY (SELECT X.[Code] FROM [contract].[PeriodCodes](C.[ContractID]) AS X
                            WHERE X.[PeriodID] = P.[PeriodID]) AS K
        WHERE  (ISNULL(@Status, 0) <= 0 OR R.[Status] = @Status)
        AND    P.[DateFrom] <= @ToStay AND P.[DateTo] >= @FromStay
        AND    R.[SalesFrom] <= @ToSale AND R.[SalesTo] >= @FromSale
        AND    (@SignedFrom IS NULL OR R.[Signed] >= @SignedFrom)
        ORDER BY IIF(@ByOperator = 1, C.[OperatorCode], N''), C.[HotelName], C.[HotelCode], C.[ContractID],
                 R.[RevisionNo], P.[DateFrom]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

    IF @Report = 4
        SELECT C.*, A.[ActionID], A.[CategoryID], A.[Status], A.[DateFrom], A.[DateTo], A.[SalesFrom], A.[SalesTo],
               A.[AmountTypeID], A.[Amount], A.[ChildAmount], B.[ActionID] AS [OtherActionID],
               B.[CategoryID] AS [OtherCategoryID], B.[Status] AS [OtherStatus], B.[DateFrom] AS [OtherDateFrom],
               B.[DateTo] AS [OtherDateTo], B.[SalesFrom] AS [OtherSalesFrom], B.[SalesTo] AS [OtherSalesTo],
               B.[AmountTypeID] AS [OtherAmountTypeID], B.[Amount] AS [OtherAmount],
               B.[ChildAmount] AS [OtherChildAmount], X.[OnBuying], X.[OnSelling],
               IIF(A.[AllowOverlap] = 1 OR B.[AllowOverlap] = 1, 1, 0) AS [IsAllowed],
               COUNT(*) OVER () AS [TotalCount]
        FROM   #Contracts AS C
               CROSS APPLY [contract].[ActionConflicts](C.[ContractID], 0, @Today) AS X
               INNER JOIN [contract].[ContractActions] AS A
                       ON A.[ActionID] = X.[ActionID]
               INNER JOIN [contract].[ContractActions] AS B
                       ON B.[ActionID] = X.[OtherActionID]
        WHERE  (ISNULL(@CategoryID, 0) <= 0 OR @CategoryID IN (A.[CategoryID], B.[CategoryID]))
        AND    (ISNULL(@Status, 0) <= 0 OR (A.[Status] = @Status AND B.[Status] = @Status))
        AND    A.[DateFrom] <= @ToStay AND A.[DateTo] >= @FromStay
        AND    B.[DateFrom] <= @ToStay AND B.[DateTo] >= @FromStay
        AND    A.[SalesFrom] <= @ToSale AND A.[SalesTo] >= @FromSale
        AND    B.[SalesFrom] <= @ToSale AND B.[SalesTo] >= @FromSale
        AND    (@SignedFrom IS NULL OR A.[Signed] >= @SignedFrom OR B.[Signed] >= @SignedFrom)
        AND    (ISNULL(@OperatorID, 0) <= 0
                OR 2 = (SELECT COUNT(*) FROM [contract].[ContractActionOperators] AS Y
                        WHERE Y.[ActionID] IN (A.[ActionID], B.[ActionID]) AND Y.[OperatorID] = @OperatorID
                        AND   Y.[Active] = 1))
        ORDER BY IIF(@ByOperator = 1, C.[OperatorCode], N''), C.[HotelName], C.[HotelCode], C.[ContractID],
                 A.[ActionID], B.[ActionID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);
END
GO
