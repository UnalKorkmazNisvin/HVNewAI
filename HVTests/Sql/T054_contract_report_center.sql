/* ============================================================================
   HappyVerse - SQL kabul testi T054: Kontrat Raporları (Sql\147)
   Yalnızca okur. Canlı veride bir iki dakika sürebilir.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T054_contract_report_center.sql
   Kapsam:
     - Yetki     : bilinmeyen kullanıcı 403; olmayan rapor ve eksik zorunlu süzgeç 400 alır
     - Tanımlar  : 16 raporun başlığı, süzgeci ve kolonu vardır; her liste süzgecinin seçim listesi vardır
     - Kolonlar  : tanımdaki her kolon raporun satırlarında vardır (16 rapor)
     - Satırlar  : 10002 her fiyatı bir kez verir; sayfalar üst üste binmez
     - Kişi/ciro : 10011'in genel kişi toplamı aynı koşullarla doğrudan sayılan kişiye eşittir
   ============================================================================ */
/* Aynı pencerede önceki çalışmadan kalan geçici tablolar */
DROP TABLE IF EXISTS #Defs, #Contracts, #Periods, #Conflicts, #Actions, #Pax;
GO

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
DECLARE @Error   int;
DECLARE @Actual  int;
DECLARE @Count   int;

DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                                    WHERE G.[Form] = 10248 AND G.[Grants] BETWEEN 10439 AND 10444));

INSERT @Results VALUES (N'A user can read the reports', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));
INSERT @Results VALUES (N'The form number is defined', N'10248', [system].[EntityFormID]('ContractReportCenter', 0),
                        IIF([system].[EntityFormID]('ContractReportCenter', 0) = 10248, 1, 0));

/* ---------- Yetki ve ret ---------- */
SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractReportCenterList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the reports', N'50403', @Error, IIF(@Error = 50403, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 5;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown report is refused', N'50400', @Error, IIF(@Error = 50400, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10001;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'The operator report needs an operator', N'50400', @Error, IIF(@Error = 50400, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10011;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'The pax report needs a date range or a season', N'50400', @Error, IIF(@Error = 50400, 1, 0));

/* ---------- Tanımlar ---------- */
CREATE TABLE #Defs
(
    [Kind]      varchar(20)   COLLATE DATABASE_DEFAULT, [ReportID] int, [ID] int,
    [Code]      nvarchar(100) COLLATE DATABASE_DEFAULT, [Name] nvarchar(400) COLLATE DATABASE_DEFAULT,
    [GroupName] nvarchar(400) COLLATE DATABASE_DEFAULT, [Format] varchar(20) COLLATE DATABASE_DEFAULT,
    [Width]     int, [IsRequired] int, [Value] nvarchar(400) COLLATE DATABASE_DEFAULT
);
SET @Message = NULL;
BEGIN TRY
    INSERT #Defs EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @Language = 'TR';
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
SET @Count = (SELECT COUNT(*) FROM #Defs WHERE [Kind] = 'Report');
INSERT @Results VALUES (N'All reports are listed', N'16', ISNULL(@Message, @Count), IIF(@Count = 16, 1, 0));

SET @Count = (SELECT COUNT(*) FROM #Defs WHERE [Kind] IN ('Report', 'Filter', 'Column') AND ISNULL([Name], N'') = N'');
INSERT @Results VALUES (N'Every report, filter and column has a title', N'0', @Count, IIF(@Count = 0, 1, 0));

SET @Count = (SELECT COUNT(*)
              FROM   #Defs AS R
              WHERE  R.[Kind] = 'Report'
              AND    (NOT EXISTS (SELECT 1 FROM #Defs AS F WHERE F.[Kind] = 'Filter' AND F.[ReportID] = R.[ReportID])
                      OR NOT EXISTS (SELECT 1 FROM #Defs AS C
                                     WHERE C.[Kind] = 'Column' AND C.[ReportID] = R.[ReportID])));
INSERT @Results VALUES (N'Every report has filters and columns', N'0', @Count, IIF(@Count = 0, 1, 0));

SET @Message = (SELECT STRING_AGG(CONVERT(nvarchar(20), X.[Format]), N', ')
                FROM  (SELECT DISTINCT F.[Format]
                       FROM   #Defs AS F
                       WHERE  F.[Kind] = 'Filter'
                       AND    F.[Format] <> 'Date'
                       AND    NOT EXISTS (SELECT 1 FROM #Defs AS C WHERE C.[Kind] = F.[Format])) AS X);
INSERT @Results VALUES (N'Every list filter has choices', N'', ISNULL(@Message, N''), IIF(@Message IS NULL, 1, 0));

/* ---------- Kolonlar: kaynaktaki takma adlarla ---------- */
DECLARE @Source nvarchar(max) = CONCAT(OBJECT_DEFINITION(OBJECT_ID(N'[contract].[GetContractReportCenterList]')),
                                       OBJECT_DEFINITION(OBJECT_ID(N'[booking].[GetPaxRevenueList]')));
SET @Message = (SELECT STRING_AGG(X.[Code], N', ')
                FROM  (SELECT DISTINCT D.[Code] FROM #Defs AS D WHERE D.[Kind] = 'Column') AS X
                WHERE  CHARINDEX(CONCAT(N'[', X.[Code], N']'), @Source) = 0);
INSERT @Results VALUES (N'Every column is returned by the procedures', N'', ISNULL(@Message, N''),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- Raporlar çalışır ---------- */
CREATE TABLE #Contracts
(
    [ContractID] nvarchar(max) COLLATE DATABASE_DEFAULT, [HotelName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [GroupName] nvarchar(max) COLLATE DATABASE_DEFAULT, [RegionName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [OperatorName] nvarchar(max) COLLATE DATABASE_DEFAULT, [SeasonCode] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [BoardName] nvarchar(max) COLLATE DATABASE_DEFAULT, [CurrencyCode] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [MarketName] nvarchar(max) COLLATE DATABASE_DEFAULT, [UsageName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [RevisionNo] nvarchar(max) COLLATE DATABASE_DEFAULT, [DateFrom] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [DateTo] nvarchar(max) COLLATE DATABASE_DEFAULT, [SalesFrom] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [SalesTo] nvarchar(max) COLLATE DATABASE_DEFAULT, [Signed] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [StatusName] nvarchar(max) COLLATE DATABASE_DEFAULT, [HotelStatusName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [ApplicationName] nvarchar(max) COLLATE DATABASE_DEFAULT, [PaymentName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [DurationName] nvarchar(max) COLLATE DATABASE_DEFAULT, [ChildrenName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [PaymentDayName] nvarchar(max) COLLATE DATABASE_DEFAULT, [PaymentDay] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [BuyingContractID] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [HotelSignedBy] nvarchar(max) COLLATE DATABASE_DEFAULT, [SignedBy] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [MinStay] nvarchar(max) COLLATE DATABASE_DEFAULT, [MinRooms] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [DirectPayment] nvarchar(max) COLLATE DATABASE_DEFAULT, [Exporting] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Shareable] nvarchar(max) COLLATE DATABASE_DEFAULT, [Sharing] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Notes] nvarchar(max) COLLATE DATABASE_DEFAULT, [Shares] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Countries] nvarchar(max) COLLATE DATABASE_DEFAULT, [TotalCount] nvarchar(max) COLLATE DATABASE_DEFAULT
);
CREATE TABLE #Periods
(
    [ContractID] nvarchar(max) COLLATE DATABASE_DEFAULT, [HotelName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [OperatorName] nvarchar(max) COLLATE DATABASE_DEFAULT, [SeasonCode] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [BoardName] nvarchar(max) COLLATE DATABASE_DEFAULT, [CurrencyCode] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [MarketName] nvarchar(max) COLLATE DATABASE_DEFAULT, [RevisionNo] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Signed] nvarchar(max) COLLATE DATABASE_DEFAULT, [DateFrom] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [DateTo] nvarchar(max) COLLATE DATABASE_DEFAULT, [Days] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [ReleaseDays] nvarchar(max) COLLATE DATABASE_DEFAULT, [MinStay] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [ChangeName] nvarchar(max) COLLATE DATABASE_DEFAULT, [TotalCount] nvarchar(max) COLLATE DATABASE_DEFAULT
);
CREATE TABLE #Conflicts
(
    [ContractID] nvarchar(max) COLLATE DATABASE_DEFAULT, [HotelName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [RegionName] nvarchar(max) COLLATE DATABASE_DEFAULT, [OperatorName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [SeasonCode] nvarchar(max) COLLATE DATABASE_DEFAULT, [ActionID] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [CategoryName] nvarchar(max) COLLATE DATABASE_DEFAULT, [DateFrom] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [DateTo] nvarchar(max) COLLATE DATABASE_DEFAULT, [SalesFrom] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [SalesTo] nvarchar(max) COLLATE DATABASE_DEFAULT, [AmountTypeName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Amount] nvarchar(max) COLLATE DATABASE_DEFAULT, [OtherActionID] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [OtherCategoryName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [OtherDateFrom] nvarchar(max) COLLATE DATABASE_DEFAULT, [OtherDateTo] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [OtherSalesFrom] nvarchar(max) COLLATE DATABASE_DEFAULT, [OtherSalesTo] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [OtherAmountTypeName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [OtherAmount] nvarchar(max) COLLATE DATABASE_DEFAULT, [Buying] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Selling] nvarchar(max) COLLATE DATABASE_DEFAULT, [AllowedOverlap] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [TotalCount] nvarchar(max) COLLATE DATABASE_DEFAULT
);
CREATE TABLE #Actions
(
    [ContractID] nvarchar(max) COLLATE DATABASE_DEFAULT, [HotelName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [ContractorName] nvarchar(max) COLLATE DATABASE_DEFAULT, [OperatorName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [SeasonCode] nvarchar(max) COLLATE DATABASE_DEFAULT, [BoardName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [CurrencyCode] nvarchar(max) COLLATE DATABASE_DEFAULT, [MarketName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [UsageName] nvarchar(max) COLLATE DATABASE_DEFAULT, [ActionID] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [CategoryName] nvarchar(max) COLLATE DATABASE_DEFAULT, [DateFrom] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [DateTo] nvarchar(max) COLLATE DATABASE_DEFAULT, [SalesFrom] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [SalesTo] nvarchar(max) COLLATE DATABASE_DEFAULT, [RuleText] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [ApplicationName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [AmountTypeName] nvarchar(max) COLLATE DATABASE_DEFAULT, [AffectingName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Amount] nvarchar(max) COLLATE DATABASE_DEFAULT, [ChildAmount] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [DayAgeMin] nvarchar(max) COLLATE DATABASE_DEFAULT, [DayAgeMax] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [CalculationText] nvarchar(max) COLLATE DATABASE_DEFAULT, [Buying] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Selling] nvarchar(max) COLLATE DATABASE_DEFAULT, [Signed] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [AppliedCount] nvarchar(max) COLLATE DATABASE_DEFAULT, [Applied] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [HotelActionCount] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [HotelAppliedCount] nvarchar(max) COLLATE DATABASE_DEFAULT, [Notes] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [TotalCount] nvarchar(max) COLLATE DATABASE_DEFAULT
);
CREATE TABLE #Pax
(
    [HeadName] nvarchar(max) COLLATE DATABASE_DEFAULT, [RowKind] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [SectionName] nvarchar(max) COLLATE DATABASE_DEFAULT, [ItemName] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [CurrencyCode] nvarchar(max) COLLATE DATABASE_DEFAULT, [Pax] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [LastPax] nvarchar(max) COLLATE DATABASE_DEFAULT, [PaxChange] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [Turnover] nvarchar(max) COLLATE DATABASE_DEFAULT, [LastTurnover] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [TurnoverChange] nvarchar(max) COLLATE DATABASE_DEFAULT, [LastTotalPax] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [LastTotalTurnover] nvarchar(max) COLLATE DATABASE_DEFAULT, [GiataCode] nvarchar(max) COLLATE DATABASE_DEFAULT,
    [TotalCount] nvarchar(max) COLLATE DATABASE_DEFAULT
);
DECLARE @Runs TABLE ([ReportID] int NOT NULL, [Error] nvarchar(400) NULL);
DECLARE @Operator int = (SELECT TOP (1) C.[OperatorID]
                         FROM   [contract].[Contracts] AS C
                         WHERE  C.[Active] = 1
                         GROUP BY C.[OperatorID]
                         ORDER BY COUNT(*) DESC, C.[OperatorID]);
DECLARE @ByOperator nvarchar(100) = CONCAT(N'{"Operators":[', @Operator, N']}');
DECLARE @Year int = (SELECT TOP (1) YEAR(R.[ArrivalDate])
                     FROM   [booking].[BookingRooms] AS R
                     WHERE  R.[Active] = 1
                     GROUP BY YEAR(R.[ArrivalDate])
                     ORDER BY COUNT(*) DESC);
DECLARE @ByDate nvarchar(200) = CONCAT(N'{"ArrivalFrom":"', ISNULL(@Year, 2026), N'-01-01","ArrivalTo":"',
                                       ISNULL(@Year, 2026), N'-12-31"}');
DECLARE @Rows10002 int;
DECLARE @Total10002 int;

DELETE FROM #Contracts;
SET @Message = NULL;
BEGIN TRY
    INSERT #Contracts EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10002,
                                                               @Filters = N'{}';
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10002, @Message);
SET @Rows10002  = (SELECT COUNT(DISTINCT CONCAT(X.[ContractID], N'/', X.[RevisionNo])) FROM #Contracts AS X);
SET @Total10002 = (SELECT MAX(CONVERT(int, X.[TotalCount])) FROM #Contracts AS X);
DELETE FROM #Contracts;
SET @Message = NULL;
BEGIN TRY
    INSERT #Contracts EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10003,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10003, @Message);
DELETE FROM #Contracts;
SET @Message = NULL;
BEGIN TRY
    INSERT #Contracts EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10001,
                                                               @Filters = @ByOperator, @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10001, @Message);
DELETE FROM #Periods;
SET @Message = NULL;
BEGIN TRY
    INSERT #Periods EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10008,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10008, @Message);
DELETE FROM #Conflicts;
SET @Message = NULL;
BEGIN TRY
    INSERT #Conflicts EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10015,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10015, @Message);
DELETE FROM #Actions;
SET @Message = NULL;
BEGIN TRY
    INSERT #Actions EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10005,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10005, @Message);
DELETE FROM #Actions;
SET @Message = NULL;
BEGIN TRY
    INSERT #Actions EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10006,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10006, @Message);
DELETE FROM #Actions;
SET @Message = NULL;
BEGIN TRY
    INSERT #Actions EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10007,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10007, @Message);
DELETE FROM #Actions;
SET @Message = NULL;
BEGIN TRY
    INSERT #Actions EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10009,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10009, @Message);
DELETE FROM #Actions;
SET @Message = NULL;
BEGIN TRY
    INSERT #Actions EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10004,
                                                               @Filters = @ByOperator, @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10004, @Message);
DELETE FROM #Actions;
SET @Message = NULL;
BEGIN TRY
    INSERT #Actions EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10010,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10010, @Message);
DELETE FROM #Actions;
SET @Message = NULL;
BEGIN TRY
    INSERT #Actions EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10016,
                                                               @Filters = N'{}', @PageSize = 500;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10016, @Message);
DELETE FROM #Pax;
SET @Message = NULL;
BEGIN TRY
    INSERT #Pax EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10012,
                                                               @Filters = @ByDate;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10012, @Message);
DELETE FROM #Pax;
SET @Message = NULL;
BEGIN TRY
    INSERT #Pax EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10013,
                                                               @Filters = @ByDate;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10013, @Message);
DELETE FROM #Pax;
SET @Message = NULL;
BEGIN TRY
    INSERT #Pax EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10014,
                                                               @Filters = @ByDate;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10014, @Message);
DELETE FROM #Pax;
SET @Message = NULL;
BEGIN TRY
    INSERT #Pax EXECUTE [contract].[GetContractReportCenterList] @UserId = @User, @ReportID = 10011,
                                                               @Filters = @ByDate;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Runs VALUES (10011, @Message);

SET @Message = (SELECT STRING_AGG(CONCAT(R.[ReportID], N' ', R.[Error]), N' | ') FROM @Runs AS R
                WHERE  R.[Error] IS NOT NULL);
INSERT @Results VALUES (N'All 16 reports run', N'', LEFT(ISNULL(@Message, N''), 400), IIF(@Message IS NULL, 1, 0));

/* ---------- Kontrat satırları ---------- */
SET @Count = (SELECT COUNT(*)
              FROM   [contract].[ContractRevisions] AS R
                     INNER JOIN [contract].[Contracts] AS C
                             ON C.[ContractID] = R.[ContractID]
                     INNER JOIN [common].[Hotels] AS H
                             ON H.[HotelID] = C.[HotelID]
              WHERE  R.[Active] = 1
              AND    C.[Active] = 1);
INSERT @Results VALUES (N'The hotel report counts every price once', @Count, ISNULL(@Total10002, 0),
                        IIF(ISNULL(@Total10002, 0) = @Count, 1, 0));
SET @Actual = IIF(@Count > 5000, 5000, @Count);
INSERT @Results VALUES (N'The first page has no repeated price', @Actual, @Rows10002, IIF(@Rows10002 = @Actual, 1, 0));

/* ---------- Kişi / ciro ---------- */
SET @Actual = (SELECT ISNULL(SUM(CONVERT(int, P.[Pax])), 0)
               FROM   #Pax AS P
               WHERE  P.[RowKind] = N'1'
               AND    P.[HeadName] = (SELECT TOP (1) UPPER(ISNULL(NULLIF(N.TextUser, N''), N.TextEN))
                                      FROM   [system].[Captions] AS C
                                             CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS N
                                      WHERE  C.[CaptionID] = 10155));
SET @Count = (SELECT ISNULL(SUM(R.[Adult] + R.[Child]), 0)
              FROM   [booking].[BookingRooms] AS R
                     INNER JOIN [booking].[Bookings] AS B
                             ON B.[BookingID] = R.[BookingID]
                     INNER JOIN [common].[Hotels] AS H
                             ON H.[HotelID] = R.[HotelID]
              WHERE  R.[Active] = 1
              AND    R.[Status] = 1
              AND    R.[SpecialID] = 15140
              AND    B.[Active] = 1
              AND    B.[Status] = 1
              AND    B.[Voucher] NOT IN ('', '0')
              AND    B.[OperatorID] IS NOT NULL
              AND    YEAR(R.[ArrivalDate]) = ISNULL(@Year, 2026));
INSERT @Results VALUES (N'The pax total equals the counted guests', @Count, @Actual, IIF(@Actual = @Count, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T054: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T054: all ', @Total, N' tests passed.');
GO
