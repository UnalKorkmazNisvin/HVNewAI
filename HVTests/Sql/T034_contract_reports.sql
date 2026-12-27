/* ============================================================================
   HappyVerse - SQL kabul testi T034: Kontrat raporları (Sql\117)
   Yalnızca okur, hiçbir şeyi değiştirmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T034_contract_reports.sql
   Kapsam:
     - Metinler    : ekranın yeni metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Yetki       : bilinmeyen kullanıcı 403, bilinmeyen rapor 400 alır
     - Seçimler    : listelenen gruplar ve bölgeler tablolardan sayılanla aynıdır
     - Kontratlar  : satır sayısı tablolarla aynı; operatör, sezon, tarih ve grup süzgeçleri doğru; sayfalar kesişmez
     - Aksiyonlar  : operatörün onaylı, bugün satışta olan aksiyonları tablolarla aynı; operatör kodları doğru
     - Opsiyonlar  : dönem satırları tablolarla aynı
     - Çakışmalar  : çiftler [contract].[ActionConflicts] ile aynı
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 5000;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);
DECLARE @Message nvarchar(4000);

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES (N'Stay Between'), (N'Sale Between'), (N'Signed Since'), (N'Conflicts With'),
              (N'Open Contract'), (N'Sort By')) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Yetki ---------- */
DECLARE @User  int = (SELECT MIN(U.[UsersID])
                      FROM   [system].[Users] AS U
                      WHERE  EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                                     WHERE G.[Form] = 10240 AND G.[Grants] BETWEEN 10439 AND 10444));
DECLARE @Today date = CONVERT(date, SYSDATETIME());
DECLARE @Error int;

INSERT @Results VALUES (N'A user can read contracts', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractReportsList] @UserId = -1, @Report = 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the reports', N'50403', @Error, IIF(@Error = 50403, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 9;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown report is refused', N'50400', @Error, IIF(@Error = 50400, 1, 0));

/* ---------- Raporlar ---------- */
DECLARE @Choices TABLE ([Kind] varchar(20), [ID] int, [Code] nvarchar(100), [Name] nvarchar(400));
DECLARE @Prices TABLE
    ([ContractID] int, [HotelCode] nvarchar(100), [HotelName] nvarchar(400), [GroupName] nvarchar(400),
     [RegionName] nvarchar(400), [OperatorCode] nvarchar(100), [SeasonCode] nvarchar(100), [BoardCode] nvarchar(100),
     [CurrencyCode] nvarchar(100), [MarketCode] nvarchar(100), [UsageID] int, [RevisionID] int, [RevisionNo] smallint,
     [DateFrom] date, [DateTo] date, [SalesFrom] date, [SalesTo] date, [Signed] varchar(10), [Status] tinyint,
     [HotelStatus] tinyint, [ApplicationID] int, [PaymentID] int, [IsDirectPayment] tinyint, [BuyingContractID] int,
     [Shares] nvarchar(max), [Countries] nvarchar(max), [TotalCount] int);
DECLARE @Actions TABLE
    ([ContractID] int, [HotelCode] nvarchar(100), [HotelName] nvarchar(400), [GroupName] nvarchar(400),
     [RegionName] nvarchar(400), [OperatorCode] nvarchar(100), [SeasonCode] nvarchar(100), [BoardCode] nvarchar(100),
     [CurrencyCode] nvarchar(100), [MarketCode] nvarchar(100), [UsageID] int, [ActionID] int, [CategoryID] int,
     [Status] tinyint, [DateFrom] date, [DateTo] date, [SalesFrom] date, [SalesTo] date, [ApplicationID] int,
     [AffectingID] int, [AmountTypeID] int, [Amount] numeric(15, 2), [ChildAmount] numeric(15, 2), [RelationID] int,
     [BoardID] int, [OptionID] int, [DayAgeMin] smallint, [DayAgeMax] smallint, [StayPay] varchar(400),
     [Calculation] tinyint, [Signed] varchar(10), [PaymentRate] numeric(6, 2), [PaymentDate] varchar(10),
     [Notes] nvarchar(400), [BuyingOperators] nvarchar(max), [SellingOperators] nvarchar(max), [TotalCount] int);
DECLARE @Periods TABLE
    ([ContractID] int, [HotelCode] nvarchar(100), [HotelName] nvarchar(400), [GroupName] nvarchar(400),
     [RegionName] nvarchar(400), [OperatorCode] nvarchar(100), [SeasonCode] nvarchar(100), [BoardCode] nvarchar(100),
     [CurrencyCode] nvarchar(100), [MarketCode] nvarchar(100), [UsageID] int, [RevisionID] int, [RevisionNo] smallint,
     [Status] tinyint, [SalesFrom] date, [SalesTo] date, [Signed] varchar(10), [PeriodID] int,
     [PeriodCode] varchar(10), [DateFrom] date, [DateTo] date, [Days] int, [ReleaseDays] smallint, [MinStay] smallint,
     [ChangeID] int, [TotalCount] int);
DECLARE @Conflicts TABLE
    ([ContractID] int, [HotelCode] nvarchar(100), [HotelName] nvarchar(400), [GroupName] nvarchar(400),
     [RegionName] nvarchar(400), [OperatorCode] nvarchar(100), [SeasonCode] nvarchar(100), [BoardCode] nvarchar(100),
     [CurrencyCode] nvarchar(100), [MarketCode] nvarchar(100), [UsageID] int, [ActionID] int, [CategoryID] int,
     [Status] tinyint, [DateFrom] date, [DateTo] date, [SalesFrom] date, [SalesTo] date, [AmountTypeID] int,
     [Amount] numeric(15, 2), [ChildAmount] numeric(15, 2), [OtherActionID] int, [OtherCategoryID] int,
     [OtherStatus] tinyint, [OtherDateFrom] date, [OtherDateTo] date, [OtherSalesFrom] date, [OtherSalesTo] date,
     [OtherAmountTypeID] int, [OtherAmount] numeric(15, 2), [OtherChildAmount] numeric(15, 2), [OnBuying] int,
     [OnSelling] int, [IsAllowed] int, [TotalCount] int);
DECLARE @OperatorID int;
DECLARE @SeasonID   int;
DECLARE @GroupID    int;
DECLARE @StayFrom   date;
DECLARE @StayTo     date;
DECLARE @Expected   int;
DECLARE @Actual     int;
DECLARE @Pages      int;

BEGIN TRY
    /* Seçimler */
    INSERT @Choices
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 0;

    SELECT @Expected = COUNT(DISTINCT G.[UpperID])
    FROM   [contract].[Contracts] AS C
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           INNER JOIN [system].[Geographics] AS G
                   ON G.[GeographicID] = H.[SubRegionID]
           INNER JOIN [system].[Geographics] AS R
                   ON R.[GeographicID] = G.[UpperID]
    WHERE  C.[Active] = 1;
    SET @Actual = (SELECT COUNT(*) FROM @Choices WHERE [Kind] = 'Region' AND [Name] <> N'');
    INSERT @Results VALUES (N'Regions of the contract hotels', @Expected, @Actual,
                            IIF(@Actual = @Expected AND @Actual > 0, 1, 0));

    SELECT @Expected = COUNT(*)
    FROM  (SELECT H.[GroupID]
           FROM   [common].[Hotels] AS H
                  INNER JOIN [common].[Hotels] AS X
                          ON X.[HotelID] = H.[GroupID]
           WHERE  EXISTS (SELECT 1 FROM [contract].[Contracts] AS C
                          WHERE C.[HotelID] = H.[HotelID] AND C.[Active] = 1)
           GROUP BY H.[GroupID]
           HAVING COUNT(*) > 1) AS L;
    SET @Actual = (SELECT COUNT(*) FROM @Choices WHERE [Kind] = 'HotelGroup');
    INSERT @Results VALUES (N'Hotel groups with more than one contract hotel', @Expected, @Actual,
                            IIF(@Actual = @Expected, 1, 0));

    /* Kontratlar: örnek, en çok kontratta paylaşımı olan operatör ve en çok kontratlı sezon */
    SELECT TOP (1) @OperatorID = S.[OperatorID]
    FROM   [contract].[ContractShares] AS S
    WHERE  S.[Active] = 1
    GROUP BY S.[OperatorID]
    ORDER BY COUNT(*) DESC, S.[OperatorID];
    SELECT TOP (1) @SeasonID = C.[SeasonID]
    FROM   [contract].[Contracts] AS C
    WHERE  C.[Active] = 1
    GROUP BY C.[SeasonID]
    ORDER BY COUNT(*) DESC, C.[SeasonID];
    -- Konaklama haftası: o sezonda en çok görülen fiyat tarihlerinin ortası.
    SELECT TOP (1) @StayFrom = DATEADD(DAY, DATEDIFF(DAY, R.[DateFrom], R.[DateTo]) / 2, R.[DateFrom])
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[ContractID] = R.[ContractID]
                   AND C.[Active] = 1
                   AND C.[SeasonID] = @SeasonID
    WHERE  R.[Active] = 1
    AND    R.[Status] = 1
    GROUP BY R.[DateFrom], R.[DateTo]
    ORDER BY COUNT(*) DESC, R.[DateFrom], R.[DateTo];
    SET @StayTo = DATEADD(DAY, 6, @StayFrom);

    INSERT @Prices
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 1, @PageSize = 7;
    INSERT @Prices
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 1, @PageSize = 7, @Page = 2;

    SELECT @Expected = COUNT(*)
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[Active] = 1
    WHERE  C.[Active] = 1;
    SELECT @Actual = MAX(P.[TotalCount]), @Pages = COUNT(DISTINCT P.[RevisionID]) FROM @Prices AS P;
    INSERT @Results VALUES (N'Contracts: every active price is a row', @Expected, @Actual,
                            IIF(@Actual = @Expected AND @Actual > 0, 1, 0));
    INSERT @Results VALUES (N'Contracts: pages do not overlap', N'14', @Pages, IIF(@Pages = 14, 1, 0));

    DELETE @Prices;
    INSERT @Prices
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 1, @OperatorID = @OperatorID,
            @SeasonID = @SeasonID, @Status = 1, @StayFrom = @StayFrom, @StayTo = @StayTo, @SortBy = 'OPERATOR';
    SELECT @Expected = COUNT(*),
           @Actual   = COUNT(P.[RevisionID])
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[Active] = 1
                   AND R.[Status] = 1
                   AND R.[DateFrom] <= @StayTo
                   AND R.[DateTo] >= @StayFrom
           LEFT JOIN @Prices AS P
                  ON P.[RevisionID] = R.[RevisionID]
    WHERE  C.[Active] = 1
    AND    C.[SeasonID] = @SeasonID
    AND    @OperatorID IN (SELECT C.[OperatorID]
                           UNION ALL
                           SELECT S.[OperatorID] FROM [contract].[ContractShares] AS S
                           WHERE S.[ContractID] = C.[ContractID] AND S.[Active] = 1);
    SET @Pages = (SELECT COUNT(*) FROM @Prices);
    INSERT @Results VALUES (N'Contracts of an operator, season and stay range', @Expected,
                            CONCAT(@Actual, IIF(@Pages = @Actual, N'', CONCAT(N' of ', @Pages))),
                            IIF(@Actual = @Expected AND @Pages = @Expected, 1, 0));

    SELECT TOP (1) @GroupID = C.[ID] FROM @Choices AS C WHERE C.[Kind] = 'HotelGroup' ORDER BY C.[ID];
    DELETE @Prices;
    INSERT @Prices
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 1, @HotelGroupID = @GroupID;
    SELECT @Expected = COUNT(DISTINCT H.[HotelCode])
    FROM   [common].[Hotels] AS H
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[HotelID] = H.[HotelID]
                   AND C.[Active] = 1
    WHERE  H.[GroupID] = @GroupID;
    SET @Actual = (SELECT COUNT(DISTINCT P.[HotelCode]) FROM @Prices AS P);
    INSERT @Results VALUES (N'Contracts of a hotel group', ISNULL(CONVERT(nvarchar(20), @Expected), N''), @Actual,
                            IIF(@GroupID IS NULL OR @Actual = @Expected, 1, 0));

    /* Aksiyonlar: en çok aksiyonda geçen operatör, onaylı ve bugün satışta */
    SELECT TOP (1) @OperatorID = X.[OperatorID]
    FROM   [contract].[ContractActionOperators] AS X
    WHERE  X.[Active] = 1
    GROUP BY X.[OperatorID]
    ORDER BY COUNT(*) DESC, X.[OperatorID];

    INSERT @Actions
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 2, @OperatorID = @OperatorID, @Status = 1,
            @SaleFrom = @Today, @SaleTo = @Today, @PageSize = 500;
    SELECT @Expected = COUNT(*)
    FROM   [contract].[ContractActions] AS A
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[ContractID] = A.[ContractID]
                   AND C.[Active] = 1
           INNER JOIN [contract].[ContractActionOperators] AS X
                   ON  X.[ActionID] = A.[ActionID]
                   AND X.[OperatorID] = @OperatorID
                   AND X.[Active] = 1
    WHERE  A.[Active] = 1
    AND    A.[Status] = 1
    AND    @Today BETWEEN A.[SalesFrom] AND A.[SalesTo];
    SELECT @Actual = ISNULL(MAX(A.[TotalCount]), 0), @Pages = COUNT(DISTINCT A.[ActionID]) FROM @Actions AS A;
    INSERT @Results VALUES (N'Actions of an operator on sale today', @Expected, @Actual,
                            IIF(@Actual = @Expected AND @Pages = IIF(@Expected > 500, 500, @Expected), 1, 0));

    -- Raporda birleştirilmiş kodların sayısı, aksiyonun alış ve satış operatörlerinin sayısıdır.
    SELECT @Pages = COUNT(*)
    FROM   @Actions AS A
           CROSS APPLY (SELECT ISNULL(SUM(X.[IsBuying]), 0) AS [Buying], ISNULL(SUM(X.[IsSelling]), 0) AS [Selling]
                        FROM   [contract].[ContractActionOperators] AS X
                        WHERE  X.[ActionID] = A.[ActionID]
                        AND    X.[Active] = 1) AS O
    WHERE  O.[Buying] <> IIF(A.[BuyingOperators] = N'', 0, 1 + LEN(A.[BuyingOperators])
                             - LEN(REPLACE(A.[BuyingOperators], N',', N'')))
    OR     O.[Selling] <> IIF(A.[SellingOperators] = N'', 0, 1 + LEN(A.[SellingOperators])
                              - LEN(REPLACE(A.[SellingOperators], N',', N'')));
    INSERT @Results VALUES (N'Actions: buying and selling operators are complete', N'0 differences',
                            CONCAT(@Pages, N' differences'), IIF(@Pages = 0, 1, 0));

    /* Opsiyonlar */
    INSERT @Periods
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 3, @SeasonID = @SeasonID,
            @StayFrom = @StayFrom, @StayTo = @StayTo, @PageSize = 500;
    SELECT @Expected = COUNT(*)
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[Active] = 1
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON  P.[RevisionID] = R.[RevisionID]
                   AND P.[Active] = 1
                   AND P.[DateFrom] <= @StayTo
                   AND P.[DateTo] >= @StayFrom
    WHERE  C.[Active] = 1
    AND    C.[SeasonID] = @SeasonID;
    SELECT @Actual = ISNULL(MAX(P.[TotalCount]), 0), @Pages = COUNT(IIF(P.[PeriodCode] = '', 1, NULL))
    FROM   @Periods AS P;
    INSERT @Results VALUES (N'Release days: every period of the season in the range', @Expected, @Actual,
                            IIF(@Actual = @Expected, 1, 0));
    INSERT @Results VALUES (N'Release days: every period has its code', N'0 without', CONCAT(@Pages, N' without'),
                            IIF(@Pages = 0, 1, 0));

    /* Çakışmalar */
    INSERT @Conflicts
    EXECUTE [contract].[GetContractReportsList] @UserId = @User, @Report = 4, @SeasonID = @SeasonID, @PageSize = 500;
    SELECT @Expected = COUNT(*)
    FROM   [contract].[Contracts] AS C
           CROSS APPLY [contract].[ActionConflicts](C.[ContractID], 0, @Today) AS X
    WHERE  C.[Active] = 1
    AND    C.[SeasonID] = @SeasonID;
    SET @Actual = (SELECT ISNULL(MAX(X.[TotalCount]), 0) FROM @Conflicts AS X);
    INSERT @Results VALUES (N'Conflicts: every pair of the season', @Expected, @Actual,
                            IIF(@Actual = @Expected, 1, 0));
    SET @Pages = (SELECT COUNT(*) FROM @Conflicts AS X
                  WHERE X.[ActionID] >= X.[OtherActionID] OR X.[OnBuying] + X.[OnSelling] = 0);
    INSERT @Results VALUES (N'Conflicts: a pair is listed once, with its side', N'0 differences',
                            CONCAT(@Pages, N' differences'), IIF(@Pages = 0, 1, 0));
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

INSERT @Results VALUES (N'The reports run without an error', N'', ISNULL(@Message, N''),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T034: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T034: all ', @Total, N' tests passed.');
GO
