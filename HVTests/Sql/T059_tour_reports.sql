/* T059 - Turların kontrol ekranları ve raporları (Sql\156_excursion_tour_reports.sql).
   Bütün kayıtlar 2098 ve 2099 yıllarındadır ve işlem geri alınır; kalıcı kayıt bırakmaz.
   Sorgu, bütün rapor formlarında Read ve Satış'ta Update yetkisi olan etkin bir kullanıcı ister. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @Results TABLE ([TestNo] int IDENTITY, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400),
                        [Passed] bit);
DECLARE @Error int;
DECLARE @Text  nvarchar(400);
DECLARE @User        int;
DECLARE @Eur         int = (SELECT F.[FinancialID] FROM [system].[Financials] AS F
                            WHERE F.[FinancialType] = 1132 AND F.[FinancialCode] = N'EUR' AND F.[Active] = 1);
DECLARE @Try         int = (SELECT F.[FinancialID] FROM [system].[Financials] AS F
                            WHERE F.[FinancialType] = 1132 AND F.[FinancialCode] = N'TRY' AND F.[Active] = 1);
DECLARE @Tour        int = (SELECT MIN(E.[ExcursionID]) FROM [common].[Excursions] AS E
                            WHERE E.[CategoryID] = 10402 AND E.[Active] = 1);
DECLARE @Service1    int;
DECLARE @Service2    int;
DECLARE @Company     int;
DECLARE @Operator    int = (SELECT MIN(O.[OperatorID]) FROM [common].[Operators] AS O WHERE O.[Active] = 1);
DECLARE @Guide       int = (SELECT MIN(P.[PersonID]) FROM [operation].[Persons] AS P
                            WHERE P.[TypeID] = 10345 AND P.[Active] = 1);
DECLARE @VehicleType int = (SELECT TOP (1) O.[OperationID] FROM [operation].[Operations] AS O
                            WHERE  O.[Types] = 1633 AND O.[Order] > 0 AND O.[Active] = 1
                            ORDER BY O.[Order], O.[OperationID]);
DECLARE @Hotel       int;
DECLARE @Region      int;
DECLARE @Area        int;

SELECT TOP (1) @Hotel = H.[HotelID], @Region = U.[GeographicID], @Area = U.[ReferID]
FROM   [common].[Hotels] AS H
       INNER JOIN [system].[Geographics] AS G
               ON G.[GeographicID] = H.[SubRegionID] AND G.[GeographicType] = 1115
       INNER JOIN [system].[Geographics] AS U
               ON U.[GeographicID] = G.[UpperID] AND U.[GeographicType] = 1114
       INNER JOIN [system].[Geographics] AS A
               ON A.[GeographicID] = U.[ReferID]
WHERE  H.[Active] = 1
ORDER BY H.[HotelID];

SELECT TOP (1) @Company = E.[InvoicingID], @Service1 = MIN(E.[ExcursionID]), @Service2 = MAX(E.[ExcursionID])
FROM   [common].[Excursions] AS E
       INNER JOIN [common].[Company] AS C
               ON C.[CompanyID] = E.[InvoicingID]
WHERE  E.[CategoryID] <> 10402
AND    E.[Active] = 1
GROUP BY E.[InvoicingID]
HAVING COUNT(*) > 1
ORDER BY E.[InvoicingID];
DECLARE @Figures  TABLE ([Group1] nvarchar(400), [Group2] nvarchar(400), [CurrencyCode] nvarchar(100), [Tickets] int,
                         [Adult] int, [Child] int, [Infant] int, [TotalPax] int, [Amount] decimal(18, 2),
                         [CancelledTickets] int, [CancelledPax] int, [CancelledAmount] decimal(18, 2), [NoShows] int,
                         [SharePercent] decimal(18, 2), [PaxAverage] decimal(18, 2), [CancelPercent] decimal(18, 2),
                         [LastPax] int, [LastAmount] decimal(18, 2), [PaxChange] decimal(18, 2),
                         [AmountChange] decimal(18, 2), [RowKind] int, [TotalCount] int);
DECLARE @Yearly   TABLE ([YearNo] int, [Group1] nvarchar(400), [Group2] nvarchar(400), [M01] int, [M02] int, [M03] int,
                         [M04] int, [M05] int, [M06] int, [M07] int, [M08] int, [M09] int, [M10] int, [M11] int,
                         [M12] int, [TotalPax] int, [LastPax] int, [PaxChange] decimal(18, 2), [RowKind] int,
                         [TotalCount] int);
DECLARE @Prices   TABLE ([ResultName] nvarchar(400), [TicketCode] nvarchar(20), [SoldDate] varchar(10),
                         [TourDate] varchar(10), [TourName] nvarchar(400), [RegionName] nvarchar(400),
                         [HotelName] nvarchar(400), [OperatorName] nvarchar(400), [GuideName] nvarchar(400),
                         [SellingName] nvarchar(400), [ContractID] int, [PaidAdults] int, [PaidChildren] int,
                         [AdultPrice] decimal(18, 2), [ChildPrice] decimal(18, 2), [ListAmount] decimal(18, 2),
                         [ExpectedAmount] decimal(18, 2), [ExpectedCurrency] nvarchar(100),
                         [RecordedAmount] decimal(18, 2), [CurrencyCode] nvarchar(100), [Difference] decimal(18, 2),
                         [SettledAmount] decimal(18, 2), [TotalCount] int);
DECLARE @Costs    TABLE ([CompanyName] nvarchar(400), [ServiceName] nvarchar(400), [TourName] nvarchar(400),
                         [ResultName] nvarchar(400), [ContractID] int, [AdultPrice] decimal(18, 2),
                         [ChildPrice] decimal(18, 2), [Tickets] int, [PaidAdults] int, [PaidChildren] int,
                         [CostAmount] decimal(18, 2), [CurrencyCode] nvarchar(100), [VatRate] decimal(18, 2),
                         [TotalCount] int);
DECLARE @Controls TABLE ([TourDate] varchar(10), [TourName] nvarchar(400), [ResultName] nvarchar(400), [Tickets] int,
                         [TotalPax] int, [SalesAmount] decimal(18, 2), [CostAmount] decimal(18, 2),
                         [CurrencyCode] nvarchar(100), [Margin] decimal(18, 2), [MarginPercent] decimal(18, 2),
                         [MissingSales] int, [MissingCosts] int, [MissingNames] nvarchar(max), [TotalCount] int);
DECLARE @Usage    TABLE ([CarrierName] nvarchar(400), [VehicleTypeName] nvarchar(400), [TourName] nvarchar(400),
                         [TaskTypeName] nvarchar(400), [Days] int, [Tasks] int, [TotalPax] int, [Seats] int,
                         [Occupancy] decimal(18, 2), [PaxPerTask] decimal(18, 2), [TotalCount] int);
DECLARE @Guides   TABLE ([TourGuideName] nvarchar(400), [TourName] nvarchar(400), [Days] int, [Tasks] int,
                         [Tickets] int, [Adult] int, [Child] int, [Infant] int, [TotalPax] int, [RowKind] int,
                         [TotalCount] int);
DECLARE @Tickets  TABLE ([TicketCode] nvarchar(20), [GuideName] nvarchar(400), [SoldDate] varchar(10),
                         [TourDate] varchar(10), [CancelledOn] varchar(10), [CancelDays] int,
                         [CancelNote] nvarchar(max),
                         [TourName] nvarchar(400), [OperatorName] nvarchar(400), [HotelName] nvarchar(400),
                         [RoomNumber] nvarchar(40), [ClientName] nvarchar(400), [Voucher] nvarchar(100), [Adult] int,
                         [Child] int, [Infant] int, [SellingName] nvarchar(400), [PaymentName] nvarchar(400),
                         [Provision] nvarchar(100), [Amount] decimal(18, 2), [SettledAmount] decimal(18, 2),
                         [CurrencyCode] nvarchar(100), [StatusName] nvarchar(400), [Notes] nvarchar(max),
                         [TotalCount] int);
DECLARE @Lines    TABLE ([Kind] varchar(20), [ReportID] int, [ID] int, [Code] nvarchar(100), [Name] nvarchar(400),
                         [GroupName] nvarchar(100), [Format] varchar(20), [Width] int, [IsRequired] int,
                         [Value] nvarchar(400), [Type] int);

SELECT TOP (1) @User = U.[UsersID]
FROM   [system].[Users] AS U
WHERE  U.[Active] = 1
AND    U.[Status] = 1
AND   ([system].[IsSuperUser](U.[UsersID]) = 1
       OR (SELECT COUNT(DISTINCT G.[Form]) FROM [system].[UserGrantRows](U.[UsersID]) AS G
           WHERE  G.[Form] IN (10321, 10322, 10324, 12270, 12271, 12272, 12273, 12275)
           AND    G.[Grants] BETWEEN 10439 AND 10444) = 8)
ORDER BY U.[UsersID];

IF @User IS NULL OR @Tour IS NULL OR @Hotel IS NULL OR @Service1 IS NULL OR @Guide IS NULL OR @VehicleType IS NULL
    THROW 50001, N'T059: a user with grants, a tour, a hotel, two services of a company and a guide are needed.', 1;

BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [excursion].[ExcursionDetails] SET [Active] = 0 WHERE [ExcursionID] = @Tour AND [Active] = 1;
    UPDATE [excursion].[TourCosts] SET [Active] = 0 WHERE [ProductID] IN (@Service1, @Service2) AND [Active] = 1;
    INSERT INTO [excursion].[ExcursionDetails] ([Types], [ExcursionID], [ServiceID], [Order], [Count])
    VALUES (101, @Tour, @Service1, 1, 1), (101, @Tour, @Service2, 2, 1);

    -- Alış: 10 / 4; aynı günlere sıfır fiyatlı ikinci kontrat; 10 Haziran satışlarına promosyon 8 / 3.
    INSERT INTO [excursion].[TourContracts]
           ([ContractID], [CategoryID], [MainID], [CompanyID], [ProviderID], [OperatorID], [CurrencyID], [RateBaseID],
            [AreaID], [DateFrom], [DateTo], [SalesFrom], [SalesTo])
    VALUES (2000000001, 14601, NULL, @Company, @Company, NULL, @Eur, 14181, @Area, '20990101', '20991231', '20990101',
            '20991231'),
           (2000000002, 14601, NULL, @Company, @Company, NULL, @Eur, 14181, @Area, '20990101', '20991231', '20990101',
            '20991231'),
           (2000000003, 14604, NULL, @Company, NULL, @Operator, @Eur, 14181, @Area, '20980101', '20991231', '20980101',
            '20991231');
    INSERT INTO [excursion].[TourContracts]
           ([ContractID], [CategoryID], [MainID], [CompanyID], [ProviderID], [OperatorID], [CurrencyID], [RateBaseID],
            [AreaID], [DateFrom], [DateTo], [SalesFrom], [SalesTo])
    VALUES (2000000004, 14606, 2000000001, @Company, @Company, NULL, @Eur, 15982, @Area, '20990601', '20990630',
            '20990610', '20990610');
    INSERT INTO [excursion].[TourCosts] ([CostID], [ContractID], [ProductID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (2000000001, 2000000001, @Service1, 10, 4, 5, 12), (2000000002, 2000000002, @Service1, 0, 0, 5, 12),
           (2000000003, 2000000004, @Service1, 8, 3, 5, 12);
    INSERT INTO [excursion].[TourSales] ([SaleID], [ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom],
                                         [AgeTo])
    VALUES (2000000001, 2000000003, @Tour, @Region, 50, 20, 5, 12);

    /* 1 doğru (120), 2 tutarı farklı (45), 3 tutarsız, 4 elle (99), 5 ücretsiz, 6 iptal, 7 geçen yıl, 8 başka döviz. */
    INSERT INTO [excursion].[TicketSales]
           ([TicketSaleID], [GuideID], [ExcursionID], [HotelID], [OperatorID], [SoldDate], [TourDate], [SellingID],
            [SellingAmount], [CurrencyID], [PaymentID], [Adult], [Child], [Infant], [CancelledOn], [Status])
    VALUES (2000000001, @Guide, @Tour, @Hotel, @Operator, '20990610', '20990615', 14184, 0, NULL, 16418, 2, 1, 1, NULL,
            1),
           (2000000002, @Guide, @Tour, @Hotel, @Operator, '20990611', '20990615', 14184, 0, NULL, 16418, 1, 0, 0, NULL,
            1),
           (2000000003, @Guide, @Tour, @Hotel, @Operator, '20990611', '20990615', 14184, 0, NULL, 16418, 1, 0, 0, NULL,
            1),
           (2000000004, @Guide, @Tour, @Hotel, @Operator, '20990611', '20990615', 14185, 99, @Eur, 16418, 1, 0, 0, NULL,
            1),
           (2000000005, @Guide, @Tour, @Hotel, @Operator, '20990611', '20990615', 14186, 0, NULL, 16418, 1, 0, 0, NULL,
            1),
           (2000000006, @Guide, @Tour, @Hotel, @Operator, '20990611', '20990615', 14184, 0, NULL, 16418, 1, 0, 0,
            '20990612', 3),
           (2000000007, @Guide, @Tour, @Hotel, @Operator, '20980611', '20980615', 14184, 0, NULL, 16418, 2, 0, 0, NULL,
            1),
           (2000000008, @Guide, @Tour, @Hotel, @Operator, '20990611', '20990615', 14184, 0, NULL, 16419, 1, 0, 0, NULL,
            1);
    INSERT INTO [excursion].[TicketPaxes] ([TicketSaleID], [PaxNo], [TitleID], [FullName], [Age], [Phone], [IsNoShow])
    VALUES (2000000001, 1, 13078, N'T059 One', 40, '+49 1', 0), (2000000001, 2, 13079, N'T059 Two', 40, '', 1),
           (2000000001, 3, 13080, N'T059 Three', 8, '', 0), (2000000001, 4, 13081, N'T059 Four', 1, '', 0),
           (2000000002, 1, 13078, N'T059 Five', 40, '', 0);
    INSERT INTO [excursion].[TicketAmounts] ([TicketSaleID], [Side], [LineNo], [CurrencyID], [Amount])
    SELECT V.[ID], S.[Side], 1, V.[CurrencyID], V.[Amount]
    FROM  (VALUES (2000000001, @Eur, 120), (2000000002, @Eur, 45), (2000000004, @Eur, 99), (2000000006, @Eur, 50),
                  (2000000007, @Eur, 100), (2000000008, @Try, 50)) AS V ([ID], [CurrencyID], [Amount])
           CROSS JOIN (VALUES (1), (2)) AS S ([Side]);

    INSERT INTO [excursion].[TransferTasks]
           ([TransferTaskID], [TypeID], [ExcursionID], [TourDate], [PlanCode], [TaskNo], [StartTime], [VehicleTypeID],
            [GuideID])
    VALUES (2000000001, 15804, @Tour, '20990615', 'A', 1, '08:00', @VehicleType, @Guide),
           (2000000002, 15804, @Tour, '20990615', 'B', 2, '08:00', 10051, @Guide);
    INSERT INTO [excursion].[TicketPlans] ([TicketSaleID], [PickupTaskID], [DropTaskID], [PlanTime])
    VALUES (2000000001, 2000000001, 2000000001, '08:20'), (2000000006, 2000000001, 2000000001, '08:20');

    /* Tanımlar: her formun her raporu, kolonu ve süzgeci */
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 0;
    UPDATE @Lines SET [Type] = 0 WHERE [Type] IS NULL;
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 1;
    UPDATE @Lines SET [Type] = 1 WHERE [Type] IS NULL;
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 2;
    UPDATE @Lines SET [Type] = 2 WHERE [Type] IS NULL;
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 3;
    UPDATE @Lines SET [Type] = 3 WHERE [Type] IS NULL;
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 4;
    UPDATE @Lines SET [Type] = 4 WHERE [Type] IS NULL;
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 5;
    UPDATE @Lines SET [Type] = 5 WHERE [Type] IS NULL;
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 6;
    UPDATE @Lines SET [Type] = 6 WHERE [Type] IS NULL;
    INSERT @Lines ([Kind], [ReportID], [ID], [Code], [Name], [GroupName], [Format], [Width], [IsRequired], [Value])
        EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN', @Type = 7;
    UPDATE @Lines SET [Type] = 7 WHERE [Type] IS NULL;
    SET @Text = (SELECT STRING_AGG(X.[Count], N',') WITHIN GROUP (ORDER BY X.[Type])
                 FROM (SELECT L.[Type], COUNT(*) AS [Count] FROM @Lines AS L WHERE L.[Kind] = 'Report'
                       GROUP BY L.[Type]) AS X);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Reports of the forms',
                  N'10,1,1,1,1,1,1,1')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONVERT(nvarchar(20), SUM(LEN(D.[Fields]) - LEN(REPLACE(D.[Fields], ',', '')) + 1)
                        - (SELECT COUNT(*) FROM @Lines AS L WHERE L.[Kind] = 'Column'))
                 FROM [excursion].[TourReportDefinitions]() AS D);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Defined columns that are listed',
                  N'0')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONVERT(nvarchar(20), SUM(LEN(D.[Filters]) - LEN(REPLACE(D.[Filters], ',', '')) + 1)
                        - (SELECT COUNT(*) FROM @Lines AS L WHERE L.[Kind] = 'Filter'))
                 FROM [excursion].[TourReportDefinitions]() AS D);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Defined filters that are listed',
                  N'0')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONVERT(nvarchar(20), COUNT(*))
                 FROM @Lines AS L WHERE L.[Kind] IN ('Report', 'Filter', 'Column')
                 AND L.[Name] = N'');
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Names that are empty',
                  N'0')) AS X ([Test], [Expected]);

    DELETE @Figures;
    INSERT @Figures EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40021, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15","Groupings":[1,9]}';
    SET @Text = (SELECT CONCAT(F.[Tickets], N' ', F.[TotalPax], N' ', F.[Amount], N' ', F.[CancelledTickets], N' ',
                               F.[CancelledPax], N' ', F.[CancelledAmount], N' ', F.[NoShows])
                 FROM @Figures AS F WHERE F.[RowKind] = 1 AND F.[CurrencyCode] = N'EUR');
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Statistics: total in EUR',
                  N'5 8 264.00 1 1 50.00 1')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONCAT(F.[Tickets], N' ', F.[TotalPax], N' ', F.[Amount], N' ', F.[CancelledTickets], N' ',
                               F.[CancelledPax], N' ', F.[CancelledAmount], N' ', F.[NoShows])
                 FROM @Figures AS F WHERE F.[RowKind] = 1 AND F.[CurrencyCode] = N'TRY');
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Statistics: total in TRY',
                  N'1 1 50.00 0 0 0.00 0')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONCAT(F.[Tickets], N' ', F.[TotalPax], N' ', F.[Amount], N' ', F.[CancelledTickets], N' ',
                               F.[CancelledPax], N' ', F.[CancelledAmount], N' ', F.[NoShows])
                 FROM @Figures AS F WHERE F.[RowKind] IS NULL AND F.[CurrencyCode] = N'EUR');
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Statistics: tour and month',
                  N'5 8 264.00 1 1 50.00 1')) AS X ([Test], [Expected]);
    SET @Text = (SELECT MIN(F.[Group2]) FROM @Figures AS F WHERE F.[RowKind] IS NULL);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Statistics: the month',
                  N'2099-06')) AS X ([Test], [Expected]);

    DELETE @Figures;
    INSERT @Figures EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40026, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15","Groupings":[2]}';
    SET @Text = (SELECT CONCAT(F.[SharePercent], N' ', F.[PaxAverage], N' ', F.[CancelPercent], N' ', F.[LastPax], N' ',
                               F.[LastAmount], N' ', F.[PaxChange], N' ', F.[AmountChange])
                 FROM @Figures AS F WHERE F.[RowKind] IS NULL AND F.[CurrencyCode] = N'EUR');
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Sales performance: against last year',
                  N'100.00 33.00 16.67 2 100.00 300.00 164.00')) AS X ([Test], [Expected]);

    DELETE @Figures;
    INSERT @Figures EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40006, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT CONVERT(nvarchar(20), COUNT(*)) FROM @Figures);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Region statistics: rows',
                  N'4')) AS X ([Test], [Expected]);

    DELETE @Figures;
    INSERT @Figures EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40009, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT CONVERT(nvarchar(20), COUNT(*)) FROM @Figures);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Guide performance: rows',
                  N'4')) AS X ([Test], [Expected]);

    DELETE @Yearly;
    INSERT @Yearly EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40007, @Filters = N'{"Years":[2099],"Groupings":[1]}';
    SET @Text = (SELECT CONCAT(Y.[YearNo], N' ', Y.[M06], N' ', Y.[TotalPax], N' ', Y.[LastPax], N' ', Y.[PaxChange])
                 FROM @Yearly AS Y WHERE Y.[RowKind] = 1);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Yearly statistics',
                  N'2099 9 9 2 350.00')) AS X ([Test], [Expected]);

    DELETE @Prices;
    INSERT @Prices EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40022, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT STRING_AGG(CONCAT(X.[ResultName], N' ', X.[Count]), N'; ')
                        WITHIN GROUP (ORDER BY X.[ResultName])
                 FROM (SELECT P.[ResultName], COUNT(*) AS [Count] FROM @Prices AS P GROUP BY P.[ResultName]) AS X);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Price control: results',
                  N'Amount differs 1; Correct 3; Currency differs 1; No amount recorded 1')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONCAT(P.[PaidAdults], N' ', P.[PaidChildren], N' ', P.[ExpectedAmount], N' ',
                               P.[RecordedAmount])
                 FROM @Prices AS P WHERE P.[PaidChildren] = 1);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Price control: child price and free infant',
                  N'2 1 120.00 120.00')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONVERT(nvarchar(20), P.[Difference])
                 FROM @Prices AS P WHERE P.[ResultName] = N'Amount differs');
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Price control: difference',
                  N'-5.00')) AS X ([Test], [Expected]);

    DELETE @Prices;
    INSERT @Prices EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40022, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15","PriceResults":[1,2,3,4]}';
    SET @Text = (SELECT CONVERT(nvarchar(20), COUNT(*)) FROM @Prices);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Price control: only the problems',
                  N'3')) AS X ([Test], [Expected]);

    DELETE @Costs;
    INSERT @Costs EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40023, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT CONCAT(C.[ContractID], N' ', C.[Tickets], N' ', C.[CostAmount])
                 FROM @Costs AS C WHERE C.[AdultPrice] = 10);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Cost prices: contract with a price',
                  N'2000000001 5 50.00')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONCAT(C.[Tickets], N' ', C.[PaidAdults], N' ', C.[PaidChildren], N' ', C.[CostAmount])
                 FROM @Costs AS C WHERE C.[AdultPrice] = 8);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Cost prices: promotion',
                  N'1 2 1 19.00')) AS X ([Test], [Expected]);
    SET @Text = (SELECT CONCAT(C.[ResultName], N' ', C.[Tickets]) FROM @Costs AS C WHERE C.[ContractID] IS NULL);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Cost prices: service without a price',
                  N'No cost price 6')) AS X ([Test], [Expected]);

    DELETE @Controls;
    INSERT @Controls EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40025, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT CONCAT(COUNT(*), N' ', 
                               SUM(IIF(C.[ResultName] = N'Different currencies' AND C.[Margin] IS NULL, 1, 0)))
                 FROM @Controls AS C);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Cost control: two currencies are not subtracted',
                  N'2 2')) AS X ([Test], [Expected]);

    DELETE @Controls;
    INSERT @Controls EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40025, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15","Payments":[16418]}';
    SET @Text = (SELECT CONCAT(C.[ResultName], N' ', C.[Tickets], N' ', C.[TotalPax], N' ', C.[SalesAmount],
                               N' ', C.[CostAmount],
                               N' ', C.[Margin], N' ', C.[MissingSales], N' ', C.[MissingCosts]) FROM @Controls AS C);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Cost control: one currency',
                  N'Cost is missing 5 8 264.00 59.00 205.00 1 1')) AS X ([Test], [Expected]);

    DELETE @Usage;
    INSERT @Usage EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40024, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT CONCAT(SUM(U.[TotalPax]), N' ', SUM(U.[Tasks])) FROM @Usage AS U);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Transfer usage: pax, seats and tasks',
                  N'3 2')) AS X ([Test], [Expected]);

    DELETE @Guides;
    INSERT @Guides EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40008, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT CONCAT(G.[Days], N' ', G.[Tasks], N' ', G.[Tickets], N' ', G.[TotalPax]) FROM @Guides AS G
                 WHERE G.[RowKind] = 1);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Tour guide summary',
                  N'1 2 1 4')) AS X ([Test], [Expected]);

    DELETE @Tickets;
    INSERT @Tickets EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40010, @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15"}';
    SET @Text = (SELECT CONVERT(nvarchar(20), COUNT(*)) FROM @Tickets);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Ticket check list: valid and cancelled',
                  N'7')) AS X ([Test], [Expected]);

    DELETE @Tickets;
    INSERT @Tickets EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40003, @Filters = N'{"CancelFrom":"2099-06-12","CancelTo":"2099-06-12"}';
    SET @Text = (SELECT CONCAT(COUNT(*), N' ', MIN(T.[CancelDays]), N' ', SUM(T.[Amount])) FROM @Tickets AS T);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Cancellations by cancel date',
                  N'1 3 50.00')) AS X ([Test], [Expected]);

    DELETE @Tickets;
    INSERT @Tickets EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @Language = 'EN',
        @ReportID = 40003, @Filters = N'{"CancelFrom":"2099-06-13","CancelTo":"2099-06-14"}';
    SET @Text = (SELECT CONVERT(nvarchar(20), COUNT(*)) FROM @Tickets);
    INSERT @Results SELECT X.[Test], X.[Expected], @Text, IIF(@Text = X.[Expected], 1, 0)
    FROM (VALUES (N'Days without a cancellation',
                  N'0')) AS X ([Test], [Expected]);
END TRY
BEGIN CATCH
    INSERT @Results VALUES (N'Unexpected error', N'none', CONCAT(ERROR_NUMBER(), N' ', ERROR_MESSAGE()), 0);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

/* Reddedilenler */
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @ReportID = 40001;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A list without dates', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @ReportID = 40021,
        @Filters = N'{"TourFrom":"2098-01-01","TourTo":"2099-12-31","Groupings":[1]}';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'More than 400 days', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @ReportID = 40021,
        @Filters = N'{"TourFrom":"2099-06-15","TourTo":"2099-06-15","Groupings":[1,2,3]}';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Three groupings', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @ReportID = 40007, @Filters = N'{"Groupings":[1]}';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'No year', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourReportCenterList] @UserId = @User, @ReportID = 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An unknown report', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourReportCenterList] @UserId = -1, @Type = 2;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A user without grants: definitions', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourReportCenterList] @UserId = -1, @ReportID = 40022;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A user without grants: rows', N'50403', @Error, IIF(@Error = 50403, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], IIF(R.[Passed] = 1, 'PASS', 'FAIL') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

SELECT COUNT(*) AS [Tests], SUM(IIF(R.[Passed] = 1, 1, 0)) AS [Passed], SUM(IIF(R.[Passed] = 0, 1, 0)) AS [Failed]
FROM   @Results AS R;

IF EXISTS (SELECT 1 FROM @Results AS R WHERE R.[Passed] = 0)
    THROW 50001, N'T059 failed.', 1;
GO
