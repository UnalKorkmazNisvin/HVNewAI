/* ============================================================================
   HappyVerse - SQL kabul testi T062: Transfer operasyonunun kontrol ekranları, istatistikleri ve raporları (Sql\161)
   Kalıcı değişiklik bırakmaz: deneme kayıtları transaction içinde açılır ve ROLLBACK ile geri alınır (yalnızca
   sequence'lar ilerler). Deneme günü 15.06.2099'dur. Altı rapor formunda Read yetkisi olan bir kullanıcı gerekir.
   Deneme günü:
     A  2 yetişkin + 1 çocuk, geliş 15.06 ve dönüş 22.06; gelişte 1 kişi görevsiz; 1. yolcunun iki oteli çakışıyor
     B  1 yetişkin + 1 bebek, VIP, görevsiz; aynı kodlu uçağın inişi 10 dakika farklı; 18.06'da otel değiştiriyor
     C  1 yetişkin, Pas Transfer: bir firma göndermiş ve Pas aracına verilmiş
     L  1 yetişkin, bir yıl önce;  X  iptal
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 5000;

DECLARE @Results TABLE ([TestNo] int IDENTITY, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400),
                        [Passed] bit);
DECLARE @Checks  TABLE ([No] int IDENTITY, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400));
DECLARE @Tasks TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [MoveDate] varchar(10), [DirectionName] nvarchar(400), [TaskNo] int, [PlanCode] varchar(6),
    [StartTime] varchar(12), [EndTime] varchar(12), [AirportCode] nvarchar(100), [TerminalName] nvarchar(400),
    [RegionName] nvarchar(400), [ClassName] nvarchar(400), [VehicleTypeName] nvarchar(400),
    [VehicleCode] nvarchar(40), [Plate] varchar(40), [CarrierName] nvarchar(400), [DriverName] nvarchar(200),
    [TransferistName] nvarchar(200), [MeetingPoint] nvarchar(80), [FlightCodes] varchar(max), [Adult] int,
    [Child] int, [Infant] int, [TotalPax] int, [Seats] int, [Kilometer] decimal(9, 2),
    [TransferNotes] nvarchar(540), [TotalCount] int
);
DECLARE @Names TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [MoveDate] varchar(10), [DirectionName] nvarchar(400), [FlightCode] varchar(12), [Port] varchar(4),
    [FlightTime] varchar(8), [OperatorName] nvarchar(400), [Voucher] varchar(40), [GuestNames] nvarchar(200),
                                 [NationalityCode] nvarchar(40),
    [GenderName] nvarchar(400),
    [RegionName] nvarchar(400), [SubRegionName] nvarchar(400), [HotelName] nvarchar(400), [ClassName] nvarchar(400),
    [Adult] int, [Child] int, [Infant] int, [PickupDate] varchar(10), [PickupTime] varchar(5),
    [TaskNo] int, [PlanCode] varchar(6), [VehicleCode] nvarchar(40), [TransferistName] nvarchar(200),
    [Notes] nvarchar(1200), [TotalCount] int
);
DECLARE @Sums TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [MoveDate] varchar(10), [DirectionName] nvarchar(400), [FlightCode] varchar(12), [AirlineName] nvarchar(400),
    [PortFrom] varchar(4), [PortTo] varchar(4), [Port] varchar(4), [TakeOff] varchar(8), [Landing] varchar(8),
    [FlightTime] varchar(8), [TerminalName] nvarchar(400), [OperatorName] nvarchar(400), [RegionName] nvarchar(400),
    [SubRegionName] nvarchar(400), [HotelName] nvarchar(400), [Flights] int, [Bookings] int, [Hotels] int,
    [Adult] int, [Child] int, [Infant] int, [TotalPax] int, [Planned] int, [Unplanned] int, [Tasks] int,
    [TotalCount] int
);
DECLARE @Clashes TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [MoveDate] varchar(10), [DirectionName] nvarchar(400), [FlightCode] varchar(12), [PortFrom] varchar(4),
    [PortTo] varchar(4), [TakeOff] varchar(8), [Landing] varchar(8), [Bookings] int, [TotalPax] int,
    [Voucher] varchar(400), [TotalCount] int
);
DECLARE @Stays TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [Voucher] varchar(40), [OperatorName] nvarchar(400), [GuestNames] nvarchar(max), [Adult] int, [Child] int,
    [Infant] int, [HotelName] nvarchar(400), [SubRegionName] nvarchar(400), [ArrivalDate] varchar(10),
    [DepartureDate] varchar(10), [ArrivalFlight] varchar(12), [DepartureFlight] varchar(12), [TotalCount] int
);
DECLARE @Lines TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [MoveDate] varchar(10), [DirectionName] nvarchar(400), [FlightCode] varchar(12), [PortFrom] varchar(4),
    [PortTo] varchar(4), [Port] varchar(4), [TakeOff] varchar(8), [Landing] varchar(8), [FlightTime] varchar(8),
    [TerminalName] nvarchar(400), [OperatorName] nvarchar(400), [Voucher] varchar(40), [GuestNames] nvarchar(max),
    [MaskedName] nvarchar(400), [RegionName] nvarchar(400), [SubRegionName] nvarchar(400),
    [HotelName] nvarchar(400), [TargetName] nvarchar(400), [ClassName] nvarchar(400), [PickupDate] varchar(10),
    [PickupTime] varchar(5), [TaskNo] int, [PlanCode] varchar(6), [StartTime] varchar(12),
    [VehicleTypeName] nvarchar(400), [VehicleCode] nvarchar(40), [Plate] varchar(40), [CarrierName] nvarchar(400),
    [DriverName] nvarchar(200), [TransferistName] nvarchar(200), [MeetingPoint] nvarchar(80),
    [PasName] nvarchar(400), [Notes] nvarchar(max), [TransferNotes] nvarchar(540),
    [Adult] int, [Child] int, [Infant] int, [TotalPax] int,
    [TotalCount] int
);
DECLARE @Days TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [MoveDate] nvarchar(400), [ArrFlights] int, [ArrPax] int, [ArrUnplanned] int, [ArrTasks] int, [DepFlights] int,
    [DepPax] int, [DepUnplanned] int, [DepTasks] int, [SubPax] int, [SubTasks] int, [TotalPax] int, [RowKind] int,
    [TotalCount] int
);
DECLARE @Cars TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [Group1] nvarchar(400), [Group2] nvarchar(400), [Tasks] int, [Flights] int, [Adult] int, [Child] int,
    [Infant] int, [TotalPax] int, [Seats] int, [Occupancy] decimal(18, 2), [Kilometer] decimal(18, 2),
    [ArrTasks] int, [ArrAdult] int, [ArrChild] int, [ArrInfant] int, [ArrPax] int, [ArrKilometer] decimal(18, 2),
    [DepTasks] int, [DepAdult] int, [DepChild] int, [DepInfant] int, [DepPax] int, [DepKilometer] decimal(18, 2),
    [SubTasks] int, [SubPax] int, [RowKind] int, [TotalCount] int
);
DECLARE @Figures TABLE
(
    [Report] int NOT NULL DEFAULT 0,
    [Group1] nvarchar(400), [Group2] nvarchar(400), [Adult] int, [Child] int, [Infant] int, [TotalPax] int,
    [ArrAdult] int, [ArrChild] int, [ArrInfant] int, [ArrPax] int, [ArrMale] int, [ArrFemale] int, [DepAdult] int,
    [DepChild] int, [DepInfant] int, [DepPax] int, [DepMale] int, [DepFemale] int, [SubPax] int, [Unplanned] int,
    [SharePercent] decimal(18, 2), [LastPax] int, [PaxChange] decimal(18, 2), [RowKind] int, [TotalCount] int
);
DECLARE @Definitions TABLE
(
    [Kind] varchar(20), [ReportID] int, [ID] int, [Code] nvarchar(100), [Name] nvarchar(400),
                                 [GroupName] nvarchar(400),
    [Format] varchar(20), [Width] int, [IsRequired] int, [Value] nvarchar(400)
);
DECLARE @Prints TABLE ([No] int IDENTITY, [Report] int NOT NULL DEFAULT 0, [Kind] varchar(10), [Cells] nvarchar(max),
                       [TotalCount] int);
DECLARE @PrintDay nvarchar(400) = N'{"DateFrom":"2099-06-15","DateTo":"2099-06-15","Print":"1"}';
DECLARE @PlanDay  date          = '20990720';
DECLARE @PrintPlan nvarchar(400) = N'{"DateFrom":"2099-07-20","DateTo":"2099-07-20","Print":"1"}';
DECLARE @PrintAll nvarchar(400) = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30","Print":"1"}';
DECLARE @Error    int = 0;
DECLARE @Message  nvarchar(400) = N'';
DECLARE @Day      date = '20990615';
DECLARE @Range    nvarchar(400) = N'{"DateFrom":"2099-06-15","DateTo":"2099-06-15"}';
DECLARE @Month    nvarchar(400) = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30"}';
DECLARE @Filters  nvarchar(400);
DECLARE @User     int;
DECLARE @HotelA   int;
DECLARE @HotelB   int;
DECLARE @NameA    nvarchar(400);
DECLARE @Operator int = (SELECT MIN(O.[OperatorID]) FROM [common].[Operators] AS O WHERE O.[Active] = 1);
DECLARE @Company  int = (SELECT MIN(C.[CompanyID]) FROM [common].[Company] AS C WHERE C.[Active] = 1);
DECLARE @Service  int = (SELECT MIN(B.[ServiceID]) FROM [booking].[Bookings] AS B
                         WHERE B.[OperatorID] IS NOT NULL AND B.[ServiceID] <> 100541);
DECLARE @CarType  int = (SELECT TOP (1) O.[OperationID] FROM [operation].[Operations] AS O
                         WHERE  O.[Types] = 1633 AND O.[Active] = 1 AND O.[Order] > 4
                         ORDER BY O.[Order], O.[OperationID]);
DECLARE @PasType  int = (SELECT MIN(O.[OperationID]) FROM [operation].[Operations] AS O
                         WHERE O.[Types] = 1633 AND O.[OptionsID] = 23256);
DECLARE @Airport  int = (SELECT MIN(G.[GeographicID]) FROM [system].[Geographics] AS G
                         WHERE G.[GeographicType] = 1116 AND G.[GeographicCode] = N'AYT' AND G.[Active] = 1);
DECLARE @Airline  varchar(2);
DECLARE @AirName  nvarchar(400);
-- Araç tipleri koltuk sırasındadır; sırası olmayan tip sondadır.
DECLARE @IsCarFirst bit = (SELECT IIF(MAX(IIF(O.[OperationID] = @CarType, X.[Sort], 0))
                                      < MAX(IIF(O.[OperationID] = @PasType, X.[Sort], 0)), 1, 0)
                           FROM   [operation].[Operations] AS O
                                  CROSS APPLY (SELECT IIF(O.[Order] = 0, 999, O.[Order]) AS [Sort]) AS X
                           WHERE  O.[OperationID] IN (@CarType, @PasType));
DECLARE @Seats    int = (SELECT O.[Order] FROM [operation].[Operations] AS O WHERE O.[OperationID] = @CarType);
DECLARE @Code     varchar(12);
DECLARE @Tasks2   TABLE ([ID] int, [PlanCode] varchar(6));

SELECT TOP (1) @Airline = C.[CompanyCode], @AirName = C.[CompanyName]
FROM   [common].[Company] AS C
WHERE  C.[Category] = 6 AND C.[Active] = 1 AND LEN(C.[CompanyCode]) = 2
ORDER BY C.[CompanyCode], C.[CompanyID];
SET @Code = @Airline + '0620';
-- Aynı bölgede olmayan iki otel.
SELECT TOP (1) @HotelA = H.[HotelID]
FROM   [common].[Hotels] AS H
       INNER JOIN [system].[Geographics] AS G
               ON G.[GeographicID] = H.[SubRegionID] AND G.[GeographicType] = 1115
WHERE  H.[Active] = 1
ORDER BY H.[HotelID];
SELECT TOP (1) @HotelB = H.[HotelID]
FROM   [common].[Hotels] AS H
WHERE  H.[Active] = 1
AND    H.[SubRegionID] <> (SELECT X.[SubRegionID] FROM [common].[Hotels] AS X WHERE X.[HotelID] = @HotelA)
ORDER BY H.[HotelID];
SELECT @NameA = COALESCE(NULLIF(T.TextUser, N''), T.TextEN)
FROM   [common].[Hotels] AS H
       CROSS APPLY [system].[CaptionTexts](H.[HotelName], 'EN') AS T
WHERE  H.[HotelID] = @HotelA;

SELECT TOP (1) @User = U.[UsersID]
FROM   [system].[Users] AS U
WHERE  U.[Active] = 1
AND    U.[Status] = 1
AND   ([system].[IsSuperUser](U.[UsersID]) = 1
       OR (SELECT COUNT(DISTINCT G.[Form]) FROM [system].[UserGrantRows](U.[UsersID]) AS G
           WHERE  G.[Form] IN (10330, 10334, 12265, 12266, 12267, 12268) AND G.[Grants] BETWEEN 10439 AND 10444) = 6)
ORDER BY U.[UsersID];
INSERT @Results VALUES (N'A user who may read the six forms exists', N'user', @User, IIF(@User IS NULL, 0, 1));
INSERT @Results VALUES (N'Airline, Pas vehicle type, airport and two hotels exist', N'yes',
                        CONCAT(@Airline, N' ', @PasType, N' ', @Airport, N' ', @HotelA, N' ', @HotelB),
                        IIF(@Airline IS NULL OR @PasType IS NULL OR @Airport IS NULL OR @HotelA IS NULL
                            OR @HotelB IS NULL, 0, 1));

/* ---------- Eşleme, menü ve tanımlar ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'The form of type ', V.[Type]), CONCAT(V.[FormID], N' transferreportcenter ', V.[Type]), X.[Actual],
       IIF(X.[Actual] = CONCAT(V.[FormID], N' transferreportcenter ', V.[Type]), 1, 0)
FROM  (VALUES (0, 10334), (1, 12265), (2, 12266), (3, 12267), (4, 12268), (5, 10330)) AS V ([Type], [FormID])
       LEFT JOIN [system].[System] AS S
              ON S.[SystemID] = V.[FormID]
       CROSS APPLY (SELECT CONCAT([system].[EntityFormID]('TransferReportCenter', V.[Type]), N' ',
                                  JSON_VALUE(S.[Details], '$.screen.entity'), N' ',
                                  JSON_VALUE(S.[Details], '$.screen.type')) AS [Actual]) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every filter and column of every report is defined', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM  (SELECT REPLACE(J.[value], N'!', N'') AS [Key], 'F' AS [Kind]
       FROM   [operation].[TransferReportDefinitions]() AS D
              CROSS APPLY OPENJSON(N'["' + REPLACE(D.[Filters], ',', '","') + N'"]') AS J
       UNION ALL
       SELECT J.[value], 'C'
       FROM   [operation].[TransferReportDefinitions]() AS D
              CROSS APPLY OPENJSON(N'["' + REPLACE(D.[Fields], ',', '","') + N'"]') AS J) AS X
WHERE (X.[Kind] = 'F' AND X.[Key] COLLATE DATABASE_DEFAULT NOT IN
          (SELECT F.[FilterKey] COLLATE DATABASE_DEFAULT FROM [operation].[TransferReportFilters]() AS F))
OR    (X.[Kind] = 'C' AND X.[Key] COLLATE DATABASE_DEFAULT NOT IN
          (SELECT F.[FieldKey] COLLATE DATABASE_DEFAULT FROM [operation].[TransferReportFields]() AS F));
INSERT INTO @Definitions EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0;
INSERT INTO @Definitions EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 1;
INSERT INTO @Definitions EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 2;
INSERT INTO @Definitions EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 3;
INSERT INTO @Definitions EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 4;
INSERT INTO @Definitions EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 5;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Reports of the six forms', N'25 reports, 0 without a name or column',
       CONCAT(COUNT(*), N' reports, ', SUM(X.[IsEmpty]), N' without a name or column'),
       IIF(COUNT(*) = 25 AND SUM(X.[IsEmpty]) = 0, 1, 0)
FROM   @Definitions AS R
       CROSS APPLY (SELECT IIF(R.[Name] <> N'' AND COUNT(*) > 0, 0, 1) AS [IsEmpty]
                    FROM   @Definitions AS C
                    WHERE  C.[Kind] = 'Column'
                    AND    C.[ReportID] = R.[ReportID]) AS X
WHERE  R.[Kind] = 'Report';

/* ---------- Yetki ve hatalı istek ---------- */
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] -1, 'EN', 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A user without grants: definitions', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] -1, 'EN', 0, 30025, @Range;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A user without grants: rows', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 9;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A form that does not exist', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A report that does not exist', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30001;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A report without dates', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Filters = N'{"DateFrom":"2099-06-01","DateTo":"2099-07-02"}';
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30005, @Filters;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A name list of 32 days', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Filters = N'{"DateFrom":"2099-06-02","DateTo":"2099-06-01"}';
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30016, @Filters;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A range that ends before it starts', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Filters = N'{"DateFrom":"2099-06-01","DateTo":"2099-06-02"}';
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30012, @Filters;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Totals without a grouping', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Filters = N'{"DateFrom":"2099-06-01","DateTo":"2099-06-02","Groupings":[1,2,3]}';
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30021, @Filters;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Three groupings', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Filters = N'{"DateFrom":"2099-06-01","DateTo":"2099-06-02","Groupings":[10]}';
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30017, @Filters;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Weekly detail by day', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Filters = N'{"DateFrom":"2099-06-01","DateTo":"2099-06-02","TaskGroupings":[6]}';
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30022, @Filters;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A task total by flight company', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Filters = N'{"DateFrom":"2099-06-01","DateTo":"2099-06-02","Groupings":[2,11]}';
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30017, @Filters;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Weekly detail by region and month', N'50400', @Error, IIF(@Error = 50400, 1, 0));

/* ---------- Deneme kayıtları ---------- */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    INSERT INTO [booking].[Bookings] ([OperatorID], [CompanyID], [Voucher], [SoldDate], [ArrivalDate],
                                 [DepartureDate],
                                      [ServiceID])
    VALUES (@Operator, NULL, 'T062-A', @Day, @Day, '20990622', @Service),
           (@Operator, NULL, 'T062-B', @Day, @Day, '20990622', @Service),
           (NULL, @Company, 'T062-C', @Day, @Day, '20990622', 100546),
           (@Operator, NULL, 'T062-L', @Day, '20980615', '20980622', @Service),
           (@Operator, NULL, 'T062-X', @Day, @Day, '20990622', @Service);

    INSERT INTO [booking].[BookingGuests] ([BookingID], [GuestNo], [GuestType], [TitleID], [FirstName], [LastName])
    SELECT B.[BookingID], V.[No], V.[GuestType], V.[TitleID], V.[FirstName], N'Trial'
    FROM  (VALUES ('T062-A', 1, 1, 13078, N'Adam'), ('T062-A', 2, 1, 13079, N'Berta'), ('T062-A', 3, 2, 13080,
                                 N'Cem'),
                  ('T062-B', 1, 1, 13079, N'Dora'), ('T062-B', 2, 3, 13081, N'Efe'), ('T062-C', 1, 1, 13078, N'Finn'),
                  ('T062-L', 1, 1, 13078, N'Last'), ('T062-X', 1, 1, 13078, N'Cancelled'))
              AS V ([Voucher], [No], [GuestType], [TitleID], [FirstName])
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[Voucher] = V.[Voucher] AND B.[SoldDate] = @Day;

    INSERT INTO [booking].[BookingFlights]
           ([BookingID], [Direction], [FlightDate], [FlightCode], [PortFrom], [PortTo], [TakeOff], [Landing],
            [IsNextDay])
    SELECT B.[BookingID], V.[Direction], V.[FlightDate], @Code, V.[PortFrom], V.[PortTo], V.[TakeOff], V.[Landing], 0
    FROM  (VALUES ('T062-A', 1, '20990615', 'DUS', 'AYT', '10:00', '14:00'),
                  ('T062-A', 2, '20990622', 'AYT', 'DUS', '02:00', '05:00'),
                  ('T062-B', 1, '20990615', 'DUS', 'AYT', '10:00', '14:10'),
                  ('T062-C', 1, '20990615', 'DUS', 'AYT', '10:00', '14:00'),
                  ('T062-L', 1, '20980615', 'DUS', 'AYT', '10:00', '14:00'),
                  ('T062-X', 1, '20990615', 'DUS', 'AYT', '11:00', '15:00'))
              AS V ([Voucher], [Direction], [FlightDate], [PortFrom], [PortTo], [TakeOff], [Landing])
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[Voucher] = V.[Voucher] AND B.[SoldDate] = @Day;
    INSERT INTO [booking].[BookingFlightGuests] ([BookingFlightID], [BookingGuestID], [Status])
    SELECT F.[BookingFlightID], G.[BookingGuestID], 1
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = F.[BookingID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = F.[BookingID] AND B.[Voucher] LIKE 'T062-%' AND B.[SoldDate] = @Day;

    INSERT INTO [booking].[BookingRooms] ([BookingID], [HotelID], [ArrivalDate], [DepartureDate], [Adult], [Child],
                                          [Infant])
    SELECT B.[BookingID], IIF(V.[Hotel] = 1, @HotelA, @HotelB), V.[ArrivalDate], V.[DepartureDate], 1, 0, 0
    FROM  (VALUES ('T062-A', 1, '20990615', '20990622'), ('T062-A', 2, '20990620', '20990621'),
                  ('T062-B', 1, '20990615', '20990618'), ('T062-B', 2, '20990618', '20990622'),
                  ('T062-C', 1, '20990615', '20990622'), ('T062-L', 1, '20980615', '20980622'),
                  ('T062-X', 1, '20990615', '20990622'))
              AS V ([Voucher], [Hotel], [ArrivalDate], [DepartureDate])
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[Voucher] = V.[Voucher] AND B.[SoldDate] = @Day;
    INSERT INTO [booking].[BookingRoomGuests] ([BookingRoomID], [BookingGuestID])
    SELECT R.[BookingRoomID], G.[BookingGuestID]
    FROM   [booking].[BookingRooms] AS R
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = R.[BookingID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = R.[BookingID] AND B.[Voucher] LIKE 'T062-%' AND B.[SoldDate] = @Day
    WHERE  R.[HotelID] = @HotelA
    OR     B.[Voucher] <> 'T062-A'
    OR     G.[GuestNo] = 1;
    UPDATE [booking].[Bookings] SET [Status] = 3 WHERE [Voucher] = 'T062-X' AND [SoldDate] = @Day;

    INSERT INTO [operation].[TransferTasks]
           ([TypeID], [TaskDate], [PlanCode], [TaskNo], [StartAt], [EndAt], [AirportID], [VehicleTypeID], [Plate],
            [Kilometer])
    OUTPUT INSERTED.[TransferTaskID], INSERTED.[PlanCode] INTO @Tasks2
    VALUES (15801, @Day, 'A1', 1, '20990615 14:30', '20990615 16:00', @Airport, @CarType, '07 T 062', 40),
           (15801, @Day, 'P1', 2, '20990615 14:30', NULL, @Airport, @PasType, '', 0),
           (15801, @Day, 'E1', 3, '20990615 20:00', NULL, @Airport, @CarType, '', 10),
           (15802, '20990622', 'D1', 1, '20990621 23:30', '20990622 00:30', @Airport, @CarType, '', 50);

    INSERT INTO [operation].[GuestTransfers]
           ([BookingID], [BookingGuestID], [BookingFlightID], [HotelID], [ClassID], [TransferTaskID], [PlanTime],
            [Notes])
    SELECT F.[BookingID], G.[BookingGuestID], F.[BookingFlightID], @HotelA, IIF(B.[Voucher] = 'T062-B', 15825, 15823),
           T.[ID], IIF(F.[Direction] = 2, '23:30', NULL), IIF(B.[Voucher] = 'T062-B', IIF(G.[GuestNo] = 1,
                                 N'wheelchair', N'pram'), N'')
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = F.[BookingID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = F.[BookingID] AND B.[Voucher] LIKE 'T062-%' AND B.[SoldDate] = @Day
           LEFT JOIN @Tasks2 AS T
                  ON T.[PlanCode] = CASE WHEN F.[Direction] = 2 THEN 'D1'
                                         WHEN B.[Voucher] = 'T062-C' THEN 'P1'
                                         WHEN B.[Voucher] = 'T062-A' AND G.[GuestNo] <> 2 THEN 'A1' END;

    INSERT INTO @Prints ([Kind], [Cells], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30001, @PrintDay;
    UPDATE @Prints SET [Report] = 30001 WHERE [Report] = 0;
    INSERT INTO @Prints ([Kind], [Cells], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30002, @PrintDay;
    UPDATE @Prints SET [Report] = 30002 WHERE [Report] = 0;
    INSERT INTO @Prints ([Kind], [Cells], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30003, @PrintDay;
    UPDATE @Prints SET [Report] = 30003 WHERE [Report] = 0;
    INSERT INTO @Prints ([Kind], [Cells], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30004, @PrintDay;
    UPDATE @Prints SET [Report] = 30004 WHERE [Report] = 0;
    INSERT INTO @Prints ([Kind], [Cells], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30005, @PrintDay;
    UPDATE @Prints SET [Report] = 30005 WHERE [Report] = 0;
    INSERT INTO @Prints ([Kind], [Cells], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30006, @PrintAll;
    UPDATE @Prints SET [Report] = 30006 WHERE [Report] = 0;

    /* Günlük planın iki sayfası: 11 uçuş, uçuşta bir yetişkin; 11. uçuşta iki yetişkin ve bir bebek. 1. ve 11. uçuşun
       aracı bir tipte, 2. uçuşunki başka tipte; ötekiler görevsizdir. Aynı gün bir de dönüş uçuşu vardır. */
    SAVE TRANSACTION T062Plan;
    INSERT INTO [booking].[Bookings] ([OperatorID], [Voucher], [SoldDate], [ArrivalDate], [DepartureDate], [ServiceID])
    SELECT @Operator, CONCAT('T062P-', V.[No]), @PlanDay, IIF(V.[No] = 12, '20990713', @PlanDay),
           IIF(V.[No] = 12, @PlanDay, '20990727'), @Service
    FROM  (VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9), (10), (11), (12)) AS V ([No]);
    INSERT INTO [booking].[BookingGuests] ([BookingID], [GuestNo], [GuestType], [FirstName], [LastName])
    SELECT B.[BookingID], V.[No], IIF(V.[No] = 3, 3, 1), N'Plan', N'Trial'
    FROM   [booking].[Bookings] AS B
           INNER JOIN (VALUES (1), (2), (3)) AS V ([No])
                   ON V.[No] = 1 OR B.[Voucher] = 'T062P-11'
    WHERE  B.[Voucher] LIKE 'T062P-%';
    INSERT INTO [booking].[BookingFlights]
           ([BookingID], [Direction], [FlightDate], [FlightCode], [PortFrom], [PortTo], [TakeOff], [Landing],
            [IsNextDay])
    SELECT B.[BookingID], IIF(N.[No] = 12, 2, 1), @PlanDay, @Code, IIF(N.[No] = 12, 'AYT', 'DUS'),
           IIF(N.[No] = 12, 'DUS', 'AYT'), '06:00', CONCAT(N.[No] + 9, ':00'), 0
    FROM   [booking].[Bookings] AS B
           CROSS APPLY (SELECT CONVERT(int, SUBSTRING(B.[Voucher], 7, 2)) AS [No]) AS N
    WHERE  B.[Voucher] LIKE 'T062P-%';
    INSERT INTO [booking].[BookingFlightGuests] ([BookingFlightID], [BookingGuestID], [Status])
    SELECT F.[BookingFlightID], G.[BookingGuestID], 1
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = F.[BookingID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = F.[BookingID] AND B.[Voucher] LIKE 'T062P-%';
    INSERT INTO [booking].[BookingRooms] ([BookingID], [HotelID], [ArrivalDate], [DepartureDate], [Adult], [Child],
                                          [Infant])
    SELECT B.[BookingID], @HotelA, B.[ArrivalDate], B.[DepartureDate], 1, 0, 0
    FROM   [booking].[Bookings] AS B
    WHERE  B.[Voucher] LIKE 'T062P-%';
    INSERT INTO [booking].[BookingRoomGuests] ([BookingRoomID], [BookingGuestID])
    SELECT R.[BookingRoomID], G.[BookingGuestID]
    FROM   [booking].[BookingRooms] AS R
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = R.[BookingID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = R.[BookingID] AND B.[Voucher] LIKE 'T062P-%';
    INSERT INTO [operation].[TransferTasks]
           ([TypeID], [TaskDate], [PlanCode], [TaskNo], [StartAt], [AirportID], [VehicleTypeID], [Plate], [Kilometer])
    VALUES (15801, @PlanDay, 'C1', 1, '20990720 10:00', @Airport, @CarType, '', 0),
           (15801, @PlanDay, 'P1', 2, '20990720 11:00', @Airport, @PasType, '', 0);
    INSERT INTO [operation].[GuestTransfers]
           ([BookingID], [BookingGuestID], [BookingFlightID], [HotelID], [ClassID], [TransferTaskID], [Notes])
    SELECT F.[BookingID], G.[BookingGuestID], F.[BookingFlightID], @HotelA, 15823, T.[TransferTaskID], N''
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = F.[BookingID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = F.[BookingID] AND B.[Voucher] IN ('T062P-1', 'T062P-2', 'T062P-11')
           INNER JOIN [operation].[TransferTasks] AS T
                   ON  T.[TaskDate] = @PlanDay
                   AND T.[PlanCode] = IIF(B.[Voucher] = 'T062P-2', 'P1', 'C1');
    INSERT INTO @Prints ([Kind], [Cells], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30003, @PrintPlan;
    UPDATE @Prints SET [Report] = 1 WHERE [Report] = 0;
    ROLLBACK TRANSACTION T062Plan;

    INSERT INTO @Tasks ([MoveDate], [DirectionName], [TaskNo], [PlanCode], [StartTime], [EndTime], [AirportCode],
        [TerminalName], [RegionName], [ClassName], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName],
        [DriverName], [TransferistName], [MeetingPoint], [FlightCodes], [Adult], [Child], [Infant], [TotalPax],
        [Seats], [Kilometer], [TransferNotes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30001, @Month;
    UPDATE @Tasks SET [Report] = 30001 WHERE [Report] = 0;
    INSERT INTO @Tasks ([MoveDate], [DirectionName], [TaskNo], [PlanCode], [StartTime], [EndTime], [AirportCode],
        [TerminalName], [RegionName], [ClassName], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName],
        [DriverName], [TransferistName], [MeetingPoint], [FlightCodes], [Adult], [Child], [Infant], [TotalPax],
        [Seats], [Kilometer], [TransferNotes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30004, @Month;
    UPDATE @Tasks SET [Report] = 30004 WHERE [Report] = 0;
    INSERT INTO @Names ([MoveDate], [DirectionName], [FlightCode], [Port], [FlightTime], [OperatorName], [Voucher],
        [GuestNames], [NationalityCode],
        [GenderName], [RegionName], [SubRegionName], [HotelName], [ClassName], [Adult], [Child], [Infant],
        [PickupDate], [PickupTime], [TaskNo], [PlanCode], [VehicleCode], [TransferistName],
        [Notes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30005, @Range;
    UPDATE @Names SET [Report] = 30005 WHERE [Report] = 0;
    INSERT INTO @Names ([MoveDate], [DirectionName], [FlightCode], [Port], [FlightTime], [OperatorName], [Voucher],
        [GuestNames], [NationalityCode],
        [GenderName], [RegionName], [SubRegionName], [HotelName], [ClassName], [Adult], [Child], [Infant],
        [PickupDate], [PickupTime], [TaskNo], [PlanCode], [VehicleCode], [TransferistName],
        [Notes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30010, @Range;
    UPDATE @Names SET [Report] = 30010 WHERE [Report] = 0;
    INSERT INTO @Names ([MoveDate], [DirectionName], [FlightCode], [Port], [FlightTime], [OperatorName], [Voucher],
        [GuestNames], [NationalityCode],
        [GenderName], [RegionName], [SubRegionName], [HotelName], [ClassName], [Adult], [Child], [Infant],
        [PickupDate], [PickupTime], [TaskNo], [PlanCode], [VehicleCode], [TransferistName],
        [Notes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30011, @Range;
    UPDATE @Names SET [Report] = 30011 WHERE [Report] = 0;
    INSERT INTO @Names ([MoveDate], [DirectionName], [FlightCode], [Port], [FlightTime], [OperatorName], [Voucher],
        [GuestNames], [NationalityCode],
        [GenderName], [RegionName], [SubRegionName], [HotelName], [ClassName], [Adult], [Child], [Infant],
        [PickupDate], [PickupTime], [TaskNo], [PlanCode], [VehicleCode], [TransferistName],
        [Notes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30019, @Month;
    UPDATE @Names SET [Report] = 30019 WHERE [Report] = 0;
    SET @Filters = CONCAT(N'{"DateFrom":"2099-06-15","DateTo":"2099-06-22","FlightCode":" ', @Airline, N' 06",',
                          N'"Terminals":[-1]}');
    INSERT INTO @Names ([MoveDate], [DirectionName], [FlightCode], [Port], [FlightTime], [OperatorName], [Voucher],
        [GuestNames], [NationalityCode],
        [GenderName], [RegionName], [SubRegionName], [HotelName], [ClassName], [Adult], [Child], [Infant],
        [PickupDate], [PickupTime], [TaskNo], [PlanCode], [VehicleCode], [TransferistName],
        [Notes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30005, @Filters;
    UPDATE @Names SET [Report] = 2 WHERE [Report] = 0;
    SET @Filters = CONCAT(N'{"DateFrom":"2099-06-15","DateTo":"2099-06-15","FlightCode":" ', @Airline, N' 06"}');
    INSERT INTO @Names ([MoveDate], [DirectionName], [FlightCode], [Port], [FlightTime], [OperatorName], [Voucher],
        [GuestNames], [NationalityCode],
        [GenderName], [RegionName], [SubRegionName], [HotelName], [ClassName], [Adult], [Child], [Infant],
        [PickupDate], [PickupTime], [TaskNo], [PlanCode], [VehicleCode], [TransferistName],
        [Notes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30005, @Filters;
    UPDATE @Names SET [Report] = 3 WHERE [Report] = 0;
    SET @Filters = CONCAT(N'{"DateFrom":"2099-06-15","DateTo":"2099-06-22","Regions":[',
                          (SELECT G.[UpperID] FROM [common].[Hotels] AS H INNER JOIN [system].[Geographics] AS G
                           ON G.[GeographicID] = H.[SubRegionID] WHERE H.[HotelID] = @HotelA),
                                 N'],"Classes":[15823]}');
    INSERT INTO @Names ([MoveDate], [DirectionName], [FlightCode], [Port], [FlightTime], [OperatorName], [Voucher],
        [GuestNames], [NationalityCode],
        [GenderName], [RegionName], [SubRegionName], [HotelName], [ClassName], [Adult], [Child], [Infant],
        [PickupDate], [PickupTime], [TaskNo], [PlanCode], [VehicleCode], [TransferistName],
        [Notes], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30005, @Filters;
    UPDATE @Names SET [Report] = 1 WHERE [Report] = 0;
    INSERT INTO @Sums ([MoveDate], [DirectionName], [FlightCode], [AirlineName], [PortFrom], [PortTo], [Port],
        [TakeOff], [Landing], [FlightTime], [TerminalName], [OperatorName], [RegionName], [SubRegionName],
        [HotelName], [Flights], [Bookings], [Hotels], [Adult], [Child], [Infant], [TotalPax], [Planned], [Unplanned],
        [Tasks], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30008, @Range;
    UPDATE @Sums SET [Report] = 30008 WHERE [Report] = 0;
    INSERT INTO @Sums ([MoveDate], [DirectionName], [FlightCode], [AirlineName], [PortFrom], [PortTo], [Port],
        [TakeOff], [Landing], [FlightTime], [TerminalName], [OperatorName], [RegionName], [SubRegionName],
        [HotelName], [Flights], [Bookings], [Hotels], [Adult], [Child], [Infant], [TotalPax], [Planned], [Unplanned],
        [Tasks], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30009, @Range;
    UPDATE @Sums SET [Report] = 30009 WHERE [Report] = 0;
    INSERT INTO @Sums ([MoveDate], [DirectionName], [FlightCode], [AirlineName], [PortFrom], [PortTo], [Port],
        [TakeOff], [Landing], [FlightTime], [TerminalName], [OperatorName], [RegionName], [SubRegionName],
        [HotelName], [Flights], [Bookings], [Hotels], [Adult], [Child], [Infant], [TotalPax], [Planned], [Unplanned],
        [Tasks], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30014, @Range;
    UPDATE @Sums SET [Report] = 30014 WHERE [Report] = 0;
    INSERT INTO @Clashes ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [TakeOff], [Landing],
        [Bookings], [TotalPax], [Voucher], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30023, @Range;
    UPDATE @Clashes SET [Report] = 30023 WHERE [Report] = 0;
    INSERT INTO @Stays ([Voucher], [OperatorName], [GuestNames], [Adult], [Child], [Infant], [HotelName],
        [SubRegionName], [ArrivalDate], [DepartureDate], [ArrivalFlight], [DepartureFlight], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30024, @Month;
    UPDATE @Stays SET [Report] = 30024 WHERE [Report] = 0;
    INSERT INTO @Lines ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [Port], [TakeOff],
        [Landing], [FlightTime], [TerminalName], [OperatorName], [Voucher], [GuestNames], [MaskedName], [RegionName],
        [SubRegionName], [HotelName], [TargetName], [ClassName], [PickupDate], [PickupTime], [TaskNo], [PlanCode],
        [StartTime], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName], [DriverName], [TransferistName],
        [MeetingPoint], [PasName], [Notes], [TransferNotes],
        [Adult], [Child], [Infant], [TotalPax], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30002, @Range;
    UPDATE @Lines SET [Report] = 30002 WHERE [Report] = 0;
    INSERT INTO @Lines ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [Port], [TakeOff],
        [Landing], [FlightTime], [TerminalName], [OperatorName], [Voucher], [GuestNames], [MaskedName], [RegionName],
        [SubRegionName], [HotelName], [TargetName], [ClassName], [PickupDate], [PickupTime], [TaskNo], [PlanCode],
        [StartTime], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName], [DriverName], [TransferistName],
        [MeetingPoint], [PasName], [Notes], [TransferNotes],
        [Adult], [Child], [Infant], [TotalPax], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30003, @Range;
    UPDATE @Lines SET [Report] = 30003 WHERE [Report] = 0;
    INSERT INTO @Lines ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [Port], [TakeOff],
        [Landing], [FlightTime], [TerminalName], [OperatorName], [Voucher], [GuestNames], [MaskedName], [RegionName],
        [SubRegionName], [HotelName], [TargetName], [ClassName], [PickupDate], [PickupTime], [TaskNo], [PlanCode],
        [StartTime], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName], [DriverName], [TransferistName],
        [MeetingPoint], [PasName], [Notes], [TransferNotes],
        [Adult], [Child], [Infant], [TotalPax], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30018, @Range;
    UPDATE @Lines SET [Report] = 30018 WHERE [Report] = 0;
    INSERT INTO @Lines ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [Port], [TakeOff],
        [Landing], [FlightTime], [TerminalName], [OperatorName], [Voucher], [GuestNames], [MaskedName], [RegionName],
        [SubRegionName], [HotelName], [TargetName], [ClassName], [PickupDate], [PickupTime], [TaskNo], [PlanCode],
        [StartTime], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName], [DriverName], [TransferistName],
        [MeetingPoint], [PasName], [Notes], [TransferNotes],
        [Adult], [Child], [Infant], [TotalPax], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30025, @Range;
    UPDATE @Lines SET [Report] = 30025 WHERE [Report] = 0;
    INSERT INTO @Lines ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [Port], [TakeOff],
        [Landing], [FlightTime], [TerminalName], [OperatorName], [Voucher], [GuestNames], [MaskedName], [RegionName],
        [SubRegionName], [HotelName], [TargetName], [ClassName], [PickupDate], [PickupTime], [TaskNo], [PlanCode],
        [StartTime], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName], [DriverName], [TransferistName],
        [MeetingPoint], [PasName], [Notes], [TransferNotes],
        [Adult], [Child], [Infant], [TotalPax], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30026, @Range;
    UPDATE @Lines SET [Report] = 30026 WHERE [Report] = 0;
    INSERT INTO @Lines ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [Port], [TakeOff],
        [Landing], [FlightTime], [TerminalName], [OperatorName], [Voucher], [GuestNames], [MaskedName], [RegionName],
        [SubRegionName], [HotelName], [TargetName], [ClassName], [PickupDate], [PickupTime], [TaskNo], [PlanCode],
        [StartTime], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName], [DriverName], [TransferistName],
        [MeetingPoint], [PasName], [Notes], [TransferNotes],
        [Adult], [Child], [Infant], [TotalPax], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30006, @Month;
    UPDATE @Lines SET [Report] = 30006 WHERE [Report] = 0;
    SET @Filters = N'{"DateFrom":"2099-06-18","DateTo":"2099-06-18"}';
    INSERT INTO @Lines ([MoveDate], [DirectionName], [FlightCode], [PortFrom], [PortTo], [Port], [TakeOff],
        [Landing], [FlightTime], [TerminalName], [OperatorName], [Voucher], [GuestNames], [MaskedName], [RegionName],
        [SubRegionName], [HotelName], [TargetName], [ClassName], [PickupDate], [PickupTime], [TaskNo], [PlanCode],
        [StartTime], [VehicleTypeName], [VehicleCode], [Plate], [CarrierName], [DriverName], [TransferistName],
        [MeetingPoint], [PasName], [Notes], [TransferNotes],
        [Adult], [Child], [Infant], [TotalPax], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30025, @Filters;
    UPDATE @Lines SET [Report] = 2 WHERE [Report] = 0;
    INSERT INTO @Days ([MoveDate], [ArrFlights], [ArrPax], [ArrUnplanned], [ArrTasks], [DepFlights], [DepPax],
        [DepUnplanned], [DepTasks], [SubPax], [SubTasks], [TotalPax], [RowKind], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30016, @Month;
    UPDATE @Days SET [Report] = 30016 WHERE [Report] = 0;
    SET @Filters = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30","TaskGroupings":[13]}';
    INSERT INTO @Cars ([Group1], [Group2], [Tasks], [Flights], [Adult], [Child], [Infant], [TotalPax], [Seats],
        [Occupancy], [Kilometer], [ArrTasks], [ArrAdult], [ArrChild], [ArrInfant], [ArrPax], [ArrKilometer],
        [DepTasks], [DepAdult], [DepChild], [DepInfant], [DepPax], [DepKilometer], [SubTasks], [SubPax], [RowKind],
        [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30007, @Filters;
    UPDATE @Cars SET [Report] = 30007 WHERE [Report] = 0;
    SET @Filters = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30","TaskGroupings":[1]}';
    INSERT INTO @Cars ([Group1], [Group2], [Tasks], [Flights], [Adult], [Child], [Infant], [TotalPax], [Seats],
        [Occupancy], [Kilometer], [ArrTasks], [ArrAdult], [ArrChild], [ArrInfant], [ArrPax], [ArrKilometer],
        [DepTasks], [DepAdult], [DepChild], [DepInfant], [DepPax], [DepKilometer], [SubTasks], [SubPax], [RowKind],
        [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30022, @Filters;
    UPDATE @Cars SET [Report] = 30022 WHERE [Report] = 0;
    SET @Filters = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30","Groupings":[1,4]}';
    INSERT INTO @Figures ([Group1], [Group2], [Adult], [Child], [Infant], [TotalPax], [ArrAdult], [ArrChild],
        [ArrInfant], [ArrPax], [ArrMale], [ArrFemale], [DepAdult], [DepChild], [DepInfant], [DepPax], [DepMale],
        [DepFemale], [SubPax], [Unplanned], [SharePercent], [LastPax], [PaxChange], [RowKind], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30012, @Filters;
    UPDATE @Figures SET [Report] = 30012 WHERE [Report] = 0;
    SET @Filters = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30","Groupings":[6]}';
    INSERT INTO @Figures ([Group1], [Group2], [Adult], [Child], [Infant], [TotalPax], [ArrAdult], [ArrChild],
        [ArrInfant], [ArrPax], [ArrMale], [ArrFemale], [DepAdult], [DepChild], [DepInfant], [DepPax], [DepMale],
        [DepFemale], [SubPax], [Unplanned], [SharePercent], [LastPax], [PaxChange], [RowKind], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30013, @Filters;
    UPDATE @Figures SET [Report] = 30013 WHERE [Report] = 0;
    INSERT INTO @Figures ([Group1], [Group2], [Adult], [Child], [Infant], [TotalPax], [ArrAdult], [ArrChild],
        [ArrInfant], [ArrPax], [ArrMale], [ArrFemale], [DepAdult], [DepChild], [DepInfant], [DepPax], [DepMale],
        [DepFemale], [SubPax], [Unplanned], [SharePercent], [LastPax], [PaxChange], [RowKind], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30015, @Month;
    UPDATE @Figures SET [Report] = 30015 WHERE [Report] = 0;
    SET @Filters = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30","Groupings":[5]}';
    INSERT INTO @Figures ([Group1], [Group2], [Adult], [Child], [Infant], [TotalPax], [ArrAdult], [ArrChild],
        [ArrInfant], [ArrPax], [ArrMale], [ArrFemale], [DepAdult], [DepChild], [DepInfant], [DepPax], [DepMale],
        [DepFemale], [SubPax], [Unplanned], [SharePercent], [LastPax], [PaxChange], [RowKind], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30017, @Filters;
    UPDATE @Figures SET [Report] = 30017 WHERE [Report] = 0;
    SET @Filters = N'{"DateFrom":"2099-06-10","DateTo":"2099-06-30","Groupings":[5,11]}';
    INSERT INTO @Figures ([Group1], [Group2], [Adult], [Child], [Infant], [TotalPax], [ArrAdult], [ArrChild],
        [ArrInfant], [ArrPax], [ArrMale], [ArrFemale], [DepAdult], [DepChild], [DepInfant], [DepPax], [DepMale],
        [DepFemale], [SubPax], [Unplanned], [SharePercent], [LastPax], [PaxChange], [RowKind], [TotalCount])
    EXECUTE [operation].[GetTransferReportCenterList] @User, 'EN', 0, 30021, @Filters;
    UPDATE @Figures SET [Report] = 30021 WHERE [Report] = 0;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'The trial records were prepared and every report was read', N'0', CONCAT(@Error,
                                 N' ', @Message),
                        IIF(@Error = 0, 1, 0));

/* ---------- Beklenen satırlar ---------- */
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Tasks: one row per task, people from the passengers',
       N'E1 0 3 20:00; P1 1 2 14:30; A1 2 1 14:30; D1 3 1 23:30 -1',
       (SELECT STRING_AGG(CONCAT(R.[PlanCode], N' ', R.[TotalPax], N' ', R.[TaskNo], N' ', R.[StartTime]), N'; ')
                   WITHIN GROUP (ORDER BY R.[TotalPax], R.[TaskNo])
        FROM   @Tasks AS R
        WHERE  R.[Report] = 30001);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Names by flight: every passenger, the cancelled booking is missing',
       N'Trial Adam A1; Trial Berta ; Trial Cem A1; Trial Dora ; Trial Efe ; Trial Finn P1',
       (SELECT STRING_AGG(CONCAT(R.[GuestNames], N' ', R.[PlanCode]), N'; ')
                   WITHIN GROUP (ORDER BY R.[GuestNames])
        FROM   @Names AS R
        WHERE  R.[Report] = 30005);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Task passengers: one row per guest with the gender',
       N'1 A1 Trial Adam Male; 1 A1 Trial Cem ; 1 D1 Trial Adam Male; 1 D1 Trial Berta Female; 1 D1 Trial Cem ; '
       + N'2 P1 Trial Finn Male',
       (SELECT STRING_AGG(CONCAT(R.[TaskNo], N' ', R.[PlanCode], N' ', R.[GuestNames], N' ', R.[GenderName]), N'; ')
                   WITHIN GROUP (ORDER BY R.[PlanCode], R.[GuestNames])
        FROM   @Names AS R
        WHERE  R.[Report] = 30019);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'The flight code filter ignores blanks; the terminal filter is applied', N'6 0',
       CONCAT(SUM(IIF(R.[Report] = 3, 1, 0)), N' ', SUM(IIF(R.[Report] = 2, 1, 0)))
FROM   @Names AS R;
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Names without a task',
       N'Trial Berta; Trial Dora; Trial Efe',
       (SELECT STRING_AGG(R.[GuestNames], N'; ')
                   WITHIN GROUP (ORDER BY R.[GuestNames])
        FROM   @Names AS R
        WHERE  R.[Report] = 30011);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Region and class filters; the pick-up of a night flight is the day before',
       N'Trial Adam 2099-06-15  ; Trial Adam 2099-06-22 2099-06-21 23:30; Trial Berta 2099-06-15  ; '
       + N'Trial Berta 2099-06-22 2099-06-21 23:30; Trial Cem 2099-06-15  ; Trial Cem 2099-06-22 2099-06-21 23:30; '
       + N'Trial Finn 2099-06-15  ',
       (SELECT STRING_AGG(CONCAT(R.[GuestNames], N' ', R.[MoveDate], N' ', R.[PickupDate], N' ',
                                 R.[PickupTime]), N'; ')
                   WITHIN GROUP (ORDER BY R.[GuestNames], R.[MoveDate])
        FROM   @Names AS R
        WHERE  R.[Report] = 1);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Flight summary: two forms of the same code, planned and open',
       CONCAT(N'14:00 2 4 3 1 2 ', @AirName, N'; 14:10 1 1 0 1 0 ', @AirName),
       (SELECT STRING_AGG(CONCAT(R.[Landing], N' ', R.[Bookings], N' ', R.[TotalPax], N' ', R.[Planned], N' ',
                                 R.[Unplanned], N' ', R.[Tasks], N' ', R.[AirlineName]), N'; ')
                   WITHIN GROUP (ORDER BY R.[Landing])
        FROM   @Sums AS R
        WHERE  R.[Report] = 30008);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Hotel summary',
       CONCAT(@NameA, N' 2 3 5 3 2'),
       (SELECT STRING_AGG(CONCAT(R.[HotelName], N' ', R.[Flights], N' ', R.[Bookings], N' ', R.[TotalPax],
                                 N' ', R.[Planned], N' ', R.[Unplanned]), N'; ')
                   WITHIN GROUP (ORDER BY R.[HotelName])
        FROM   @Sums AS R
        WHERE  R.[Report] = 30009);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Flight and operator: the sending company is an operator of its own',
       N'14:00 1 1; 14:00 1 3; 14:10 1 1',
       (SELECT STRING_AGG(CONCAT(R.[FlightTime], N' ', R.[Bookings], N' ', R.[TotalPax]), N'; ')
                   WITHIN GROUP (ORDER BY R.[FlightTime], R.[TotalPax])
        FROM   @Sums AS R
        WHERE  R.[Report] = 30014);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Conflicting flights',
       N'14:00 2 4 T062-A, T062-C; 14:10 1 1 T062-B',
       (SELECT STRING_AGG(CONCAT(R.[Landing], N' ', R.[Bookings], N' ', R.[TotalPax], N' ', R.[Voucher]), N'; ')
                   WITHIN GROUP (ORDER BY R.[Landing])
        FROM   @Clashes AS R
        WHERE  R.[Report] = 30023);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Conflicting hotels: a change on the same day is none',
       N'T062-A Trial Adam 1 2099-06-15 2099-06-22 14:00 02:00; '
       + N'T062-A Trial Adam 1 2099-06-20 2099-06-21 14:00 02:00',
       (SELECT STRING_AGG(CONCAT(R.[Voucher], N' ', R.[GuestNames], N' ', R.[Adult], N' ', R.[ArrivalDate],
                                 N' ', R.[DepartureDate], N' ',
                                 RIGHT(R.[ArrivalFlight], 5), N' ', RIGHT(R.[DepartureFlight], 5)), N'; ')
                   WITHIN GROUP (ORDER BY R.[ArrivalDate])
        FROM   @Stays AS R
        WHERE  R.[Report] = 30024);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Task name list',
       N'A1 T062-A Trial Adam, Trial Cem 2; P1 T062-C Trial Finn 1',
       (SELECT STRING_AGG(CONCAT(R.[PlanCode], N' ', R.[Voucher], N' ', R.[GuestNames], N' ', R.[TotalPax]), N'; ')
                   WITHIN GROUP (ORDER BY R.[PlanCode])
        FROM   @Lines AS R
        WHERE  R.[Report] = 30002);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Daily transfer plan is not split by booking and has no name',
       N' 1 ; A1 2 ; P1 1 ;  1 ',
       (SELECT STRING_AGG(CONCAT(R.[PlanCode], N' ', R.[TotalPax], N' ', R.[GuestNames]), N'; ')
                   WITHIN GROUP (ORDER BY R.[FlightTime], R.[PlanCode])
        FROM   @Lines AS R
        WHERE  R.[Report] = 30003);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Pas transfers: received and given',
       N'Given T062-C; Received T062-C',
       (SELECT STRING_AGG(CONCAT(R.[PasName], N' ', R.[Voucher]), N'; ')
                   WITHIN GROUP (ORDER BY R.[PasName])
        FROM   @Lines AS R
        WHERE  R.[Report] = 30018);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Unassigned counts only the unassigned',
       N'T062-A Trial Berta 1; T062-B Trial Dora, Trial Efe 1',
       (SELECT STRING_AGG(CONCAT(R.[Voucher], N' ', R.[GuestNames], N' ', R.[TotalPax]), N'; ')
                   WITHIN GROUP (ORDER BY R.[Voucher])
        FROM   @Lines AS R
        WHERE  R.[Report] = 30025);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Unassigned also has the sub transfer',
       N'T062-B 1 1',
       (SELECT STRING_AGG(CONCAT(R.[Voucher], N' ', R.[TotalPax], N' ',
                                 IIF(R.[TargetName] <> N'' AND R.[TargetName] <> R.[HotelName], 1, 0)), N'; ')
                   WITHIN GROUP (ORDER BY R.[Voucher])
        FROM   @Lines AS R
        WHERE  R.[Report] = 2);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Special clients',
       N'T062-B 1 wheelchair / pram',
       (SELECT STRING_AGG(CONCAT(R.[Voucher], N' ', R.[TotalPax], N' ', R.[Notes]), N'; ')
                   WITHIN GROUP (ORDER BY R.[Voucher])
        FROM   @Lines AS R
        WHERE  R.[Report] = 30026);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Return information masks the name',
       N'Tr*** Ad** 3 2099-06-21 23:30',
       (SELECT STRING_AGG(CONCAT(R.[MaskedName], R.[GuestNames], N' ', R.[TotalPax], N' ', R.[PickupDate],
                                 N' ', R.[PickupTime]), N'; ')
                   WITHIN GROUP (ORDER BY R.[Voucher])
        FROM   @Lines AS R
        WHERE  R.[Report] = 30006);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Day summary with its total row',
       N'2099-06-15 2 5 2 2 0 0 0 0 5; 2099-06-18 0 0 0 0 0 0 0 1 1; 2099-06-22 0 0 0 0 1 3 1 0 3; '
       + N'Total 2 5 2 2 1 3 1 1 9',
       (SELECT STRING_AGG(CONCAT(R.[MoveDate], N' ', R.[ArrFlights], N' ', R.[ArrPax], N' ', R.[ArrUnplanned],
                                 N' ', R.[ArrTasks], N' ', R.[DepFlights], N' ', R.[DepPax], N' ',
                                 R.[DepTasks], N' ', R.[SubPax], N' ', R.[TotalPax]), N'; ')
                   WITHIN GROUP (ORDER BY ISNULL(R.[RowKind], 0), R.[MoveDate])
        FROM   @Days AS R
        WHERE  R.[Report] = 30016);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Task summary: seats and kilometres once per task',
       CONCAT(N'3 6 ', @Seats * 2 + ISNULL((SELECT O.[Order] FROM [operation].[Operations] AS O
                                            WHERE O.[OperationID] = @PasType), 0), N' 90.00'),
       (SELECT STRING_AGG(CONCAT(R.[Tasks], N' ', R.[TotalPax], N' ', R.[Seats], N' ', R.[Kilometer]), N'; ')
                   WITHIN GROUP (ORDER BY R.[Tasks])
        FROM   @Cars AS R
        WHERE  R.[Report] = 30007 AND R.[RowKind] = 1);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Transfer statistics by operator; the empty task is not counted',
       N'1 1 0 0; 1 2 1 3; 2 3 1 3',
       (SELECT STRING_AGG(CONCAT(R.[ArrTasks], N' ', R.[ArrPax], N' ', R.[DepTasks], N' ', R.[DepPax]), N'; ')
                   WITHIN GROUP (ORDER BY R.[ArrTasks], R.[ArrPax])
        FROM   @Cars AS R
        WHERE  R.[Report] = 30022);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Operator and hotel totals: total row',
       N'5 3 1 9 100.00',
       (SELECT STRING_AGG(CONCAT(R.[ArrPax], N' ', R.[DepPax], N' ', R.[SubPax], N' ', R.[TotalPax], N' ',
                                 R.[SharePercent]), N'; ')
                   WITHIN GROUP (ORDER BY R.[TotalPax])
        FROM   @Figures AS R
        WHERE  R.[Report] = 30012 AND R.[RowKind] = 1);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Flight company totals: the sub transfer has no row',
       CONCAT(@AirName, N' 8; Total 8'),
       (SELECT STRING_AGG(CONCAT(R.[Group1], N' ', R.[TotalPax]), N'; ')
                   WITHIN GROUP (ORDER BY IIF(R.[RowKind] = 1, 2, IIF(R.[Group1] = N'-', 1, 0)))
        FROM   @Figures AS R
        WHERE  R.[Report] = 30013);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Operator comparison with the last year',
       N'9 1 800.00',
       (SELECT STRING_AGG(CONCAT(R.[TotalPax], N' ', R.[LastPax], N' ', R.[PaxChange]), N'; ')
                   WITHIN GROUP (ORDER BY R.[TotalPax])
        FROM   @Figures AS R
        WHERE  R.[Report] = 30015 AND R.[RowKind] = 1);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Weekly detail: the first group is the day',
       N'2099-06-15 1; 2099-06-15 4; 2099-06-18 1; 2099-06-22 3',
       (SELECT STRING_AGG(CONCAT(R.[Group1], N' ', R.[TotalPax]), N'; ')
                   WITHIN GROUP (ORDER BY R.[Group1], R.[TotalPax])
        FROM   @Figures AS R
        WHERE  R.[Report] = 30017 AND R.[RowKind] IS NULL);
INSERT @Checks ([Test], [Expected], [Actual])
SELECT N'Flight statistics: genders, and last year in the same month',
       N'2099-06 2 1 1 1 1; 2099-06 0 1 0 0 0',
       (SELECT STRING_AGG(CONCAT(R.[Group1], N' ', R.[ArrMale], N' ', R.[ArrFemale], N' ', R.[DepMale], N' ',
                                 R.[DepFemale], N' ', R.[LastPax]), N'; ')
                   WITHIN GROUP (ORDER BY R.[ArrMale] DESC)
        FROM   @Figures AS R
        WHERE  R.[Report] = 30021 AND R.[RowKind] IS NULL);
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT C.[Test], C.[Expected], C.[Actual], IIF(C.[Actual] = C.[Expected], 1, 0)
FROM   @Checks AS C
ORDER BY C.[No];
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Names by hotel has the passengers of the day', N'6', COUNT(*), IIF(COUNT(*) = 6, 1, 0)
FROM   @Names AS R
WHERE  R.[Report] = 30010;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Vehicle order has only types with a vehicle per job', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM   @Tasks AS R
WHERE  R.[Report] = 30004
AND    NOT EXISTS (SELECT 1 FROM [operation].[Vehicles] AS V
                   WHERE  V.[OperationID] = 14348 AND V.[Active] = 1 AND V.[TypeID] IN (@CarType, @PasType));

/* ---------- Basılan raporlar ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Printout ', V.[Report], N': starts with its layout and a page, and every kind has a style'), N'1',
       COUNT(*), IIF(COUNT(*) = 1, 1, 0)
FROM  (VALUES (30001), (30002), (30003), (30004), (30005), (30006)) AS V ([Report])
       CROSS APPLY (SELECT MIN(P.[No]) AS [FirstNo] FROM @Prints AS P WHERE P.[Report] = V.[Report]) AS F
       INNER JOIN @Prints AS L ON L.[No] = F.[FirstNo] AND L.[Kind] = 'Layout'
       INNER JOIN @Prints AS G ON G.[No] = F.[FirstNo] + 1 AND G.[Kind] = 'Page'
WHERE  NOT EXISTS (SELECT 1 FROM @Prints AS P
                   WHERE  P.[Report] = V.[Report]
                   AND    P.[Kind] NOT IN ('Layout', 'Page', 'Break')
                   AND    NOT EXISTS (SELECT 1 FROM OPENJSON(L.[Cells], '$.Styles') AS S
                                      WHERE  S.[key] = P.[Kind] COLLATE Latin1_General_BIN2))
GROUP BY V.[Report];
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT V.[Test], V.[Expected], A.[Actual], IIF(A.[Actual] = V.[Expected], 1, 0)
FROM  (VALUES (30003, 'Total', N'Daily plan: the total has the adults and children of the day',
               CONCAT(N'["Total","4","1","","","","","","","","","4","1","1","5"]; ',
                      N'["Total","4","1","","","","","","","","","4","1","1","5"]; ',
                      N'["Total","4","1","","","","","","","","","4","1","1","5"]')),
              (30005, 'Total', N'Flight name list: the total of each flight', N'["",3,1,0,""]; ["",1,0,1,""]'),
              (30006, 'Guest', N'Departure list: one row per booking, with a masked name',
               N'T062-A, Tr*** Ad**, Adult: 2, Child: 1, Infant: 0'),
              (30006, 'Flight', N'Departure list: the flight and the pick-up time',
               CONCAT(N'DUS, ', @Code, N', 02:00, 05:00, 23:30')))
           AS V ([Report], [Kind], [Test], [Expected])
       OUTER APPLY (SELECT CONVERT(nvarchar(400), STRING_AGG(T.[Text], N'; ')
                                                      WITHIN GROUP (ORDER BY P.[No])) AS [Actual]
                    FROM   @Prints AS P
                           CROSS APPLY (SELECT CASE P.[Kind]
                                                    WHEN 'Guest' THEN CONCAT_WS(N', ',
                                                         JSON_VALUE(P.[Cells], '$[0]'), JSON_VALUE(P.[Cells], '$[1]'),
                                                         JSON_VALUE(P.[Cells], '$[2]'), JSON_VALUE(P.[Cells], '$[3]'),
                                                         JSON_VALUE(P.[Cells], '$[4]'))
                                                    WHEN 'Flight' THEN CONCAT_WS(N', ',
                                                         JSON_VALUE(P.[Cells], '$[0]'), JSON_VALUE(P.[Cells], '$[2]'),
                                                         JSON_VALUE(P.[Cells], '$[4]'), JSON_VALUE(P.[Cells], '$[5]'),
                                                         JSON_VALUE(P.[Cells], '$[6]'))
                                                    ELSE P.[Cells] END AS [Text]) AS T
                    WHERE  P.[Report] = V.[Report]
                    AND    P.[Kind] = V.[Kind]) AS A;

-- Satır türleri ve uçuş kolonlarıyla A, C, I, T; adlar kurulumdan kuruluma değişir.
WITH Plans AS
(
    SELECT P.[No], P.[Kind], SUM(IIF(P.[Kind] = 'Page', 1, 0)) OVER (ORDER BY P.[No]) AS [Page], P.[Cells]
    FROM   @Prints AS P
    WHERE  P.[Report] = 1
),
Pages AS
(
    SELECT P.[Page], STRING_AGG(CASE WHEN P.[Kind] IN ('Total', 'Operator')
                                     THEN CONCAT(P.[Kind], N' ', C.[Counts]) ELSE P.[Kind] END, N' | ')
                         WITHIN GROUP (ORDER BY P.[No]) AS [Text]
    FROM   Plans AS P
           CROSS APPLY (SELECT STRING_AGG(CONVERT(nvarchar(20), J.[value]), N',')
                                   WITHIN GROUP (ORDER BY CONVERT(int, J.[key])) AS [Counts]
                        FROM   OPENJSON(P.[Cells]) AS J
                        WHERE  CONVERT(int, J.[key]) > 0) AS C
    WHERE  P.[Kind] IN ('Gap', 'Space', 'Total', 'Operator')
    GROUP BY P.[Page]
)
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT V.[Test], V.[Expected], P.[Text], IIF(P.[Text] = V.[Expected], 1, 0)
FROM  (VALUES (1, N'Daily plan: a page that is not the last has only its own totals',
               CONVERT(nvarchar(400), N'Gap | Total 1,1,1,1,1,1,1,1,1,1,10,0,0,10 | '
                                      + N'Operator 1,1,1,1,1,1,1,1,1,1,10,0,0,10')),
              (2, N'Daily plan: the last page ends with the operators and the vehicle types of all pages',
               CONCAT(N'Gap | Total 2,,,,,,,,,,2,0,1,2 | Operator 2,,,,,,,,,,2,0,1,2 | ',
                      N'Gap | Total 3,1,1,1,1,1,1,1,1,1,12,0,1,12 | Operator 3,1,1,1,1,1,1,1,1,1,12,0,1,12 | ',
                      N'Space | Total 3,1,1,1,1,1,1,1,1,1,12,0,1,12 | ',
                      IIF(@IsCarFirst = 1, N'Operator 3,,,,,,,,,,3,0,1,3 | Operator ,1,,,,,,,,,1,0,0,1',
                                           N'Operator ,1,,,,,,,,,1,0,0,1 | Operator 3,,,,,,,,,,3,0,1,3'),
                      N' | Operator ,,1,1,1,1,1,1,1,1,8,0,0,8')),
              (3, N'Daily plan: the other direction has its own totals, and nobody has a vehicle',
               N'Gap | Total 1,,,,,,,,,,1,0,0,1 | Operator 1,,,,,,,,,,1,0,0,1 | '
               + N'Gap | Total 1,,,,,,,,,,1,0,0,1 | Operator 1,,,,,,,,,,1,0,0,1 | '
               + N'Space | Total 1,,,,,,,,,,1,0,0,1 | Operator 1,,,,,,,,,,1,0,0,1'))
           AS V ([Page], [Test], [Expected])
       LEFT JOIN Pages AS P
              ON P.[Page] = V.[Page];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Daily plan: the last row is the passengers without a vehicle', N'No Vehicle', X.[Name],
       IIF(X.[Name] = N'No Vehicle', 1, 0)
FROM  (SELECT TOP (1) JSON_VALUE(P.[Cells], '$[0]') AS [Name]
       FROM   @Prints AS P
       WHERE  P.[Report] = 30003
       ORDER BY P.[No] DESC) AS X;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], IIF(R.[Passed] = 1, 'PASS', 'FAIL') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

SELECT COUNT(*) AS [Tests], SUM(IIF(R.[Passed] = 1, 1, 0)) AS [Passed], SUM(IIF(R.[Passed] = 0, 1, 0)) AS [Failed]
FROM   @Results AS R;

IF EXISTS (SELECT 1 FROM @Results AS R WHERE R.[Passed] = 0)
    THROW 50001, N'T062 failed.', 1;
GO
