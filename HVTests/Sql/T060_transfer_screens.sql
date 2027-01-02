/* ============================================================================
   HappyVerse - SQL kabul testi T060: Transfer operasyonunun izleme ekranları (Sql\157)
   Kalıcı değişiklik bırakmaz: deneme kayıtları transaction içinde açılır ve ROLLBACK ile geri alınır (yalnızca
   sequence'lar ilerler). Deneme günü 15.06.2099'dur.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T060_transfer_screens.sql
   Kapsam:
     - Yetki  : beş ekran kendi formuna bağlıdır; bilinmeyen kullanıcı 403; geçersiz ekran ve tarih aralığı 400
     - Uçuşlar: aynı uçak tek satırdır; planlı ve plansız yolcu sayısı; iptal koltuk ve rezervasyon sayılmaz
     - Yolcular: rezervasyon ve otel satırları; uçağa, göreve ve plansızlara göre süzme
     - Görevler: kişi sayısı yolculardan; gece yarısını aşan saat; uçuş kodu ve voucher ile arama; tur görevi
                 yalnızca Operasyon Monitör'de; yönü uymayan ya da silinen görevin yolcusu plansızdır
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
DECLARE @Flights TABLE
(
    [FlightID] int, [FlightDate] varchar(10), [Direction] tinyint, [DirectionName] nvarchar(200),
    [FlightKey] varchar(60), [FlightCode] varchar(12), [PortFrom] varchar(4), [PortTo] varchar(4),
    [TakeOff] varchar(8), [Landing] varchar(8), [Adult] int, [Child] int, [Infant] int, [TotalPax] int, [Planned] int,
    [Unplanned] int, [UnplannedInfant] int, [Bookings] int, [Hotels] int, [Tasks] int
);
DECLARE @Guests TABLE
(
    [GuestTransferID] int, [BookingID] int, [FlightDate] varchar(10), [Direction] tinyint,
    [DirectionName] nvarchar(200), [FlightCode] varchar(12), [PortFrom] varchar(4), [PortTo] varchar(4),
    [Port] varchar(4), [FlightTime] varchar(8),
    [Voucher] varchar(40), [OperatorCode] nvarchar(200), [GuestNames] nvarchar(max), [Adult] int, [Child] int,
    [Infant] int, [TotalPax] int, [Bookings] int, [HotelID] int, [HotelName] nvarchar(400), [RegionName] nvarchar(400),
    [SubRegionName] nvarchar(400), [ClassName] nvarchar(400), [TransferTaskID] int, [PlanCode] varchar(6), [TaskNo] int,
    [PlanTime] varchar(5), [VehicleTypeName] nvarchar(400), [VehicleCode] nvarchar(40), [Plate] varchar(40),
    [Notes] nvarchar(1200)
);
DECLARE @Hotels TABLE
(
    [GuestTransferID] int, [BookingID] int, [FlightDate] varchar(10), [Direction] tinyint,
    [DirectionName] nvarchar(200), [FlightCode] varchar(12), [PortFrom] varchar(4), [PortTo] varchar(4),
    [Port] varchar(4), [FlightTime] varchar(8),
    [Voucher] varchar(40), [OperatorCode] nvarchar(200), [GuestNames] nvarchar(max), [Adult] int, [Child] int,
    [Infant] int, [TotalPax] int, [Bookings] int, [HotelID] int, [HotelName] nvarchar(400), [RegionName] nvarchar(400),
    [SubRegionName] nvarchar(400), [ClassName] nvarchar(400), [TransferTaskID] int, [PlanCode] varchar(6), [TaskNo] int,
    [PlanTime] varchar(5), [VehicleTypeName] nvarchar(400), [VehicleCode] nvarchar(40), [Plate] varchar(40),
    [Notes] nvarchar(1200)
);
DECLARE @OneTask TABLE
(
    [GuestTransferID] int, [BookingID] int, [FlightDate] varchar(10), [Direction] tinyint,
    [DirectionName] nvarchar(200), [FlightCode] varchar(12), [PortFrom] varchar(4), [PortTo] varchar(4),
    [Port] varchar(4), [FlightTime] varchar(8),
    [Voucher] varchar(40), [OperatorCode] nvarchar(200), [GuestNames] nvarchar(max), [Adult] int, [Child] int,
    [Infant] int, [TotalPax] int, [Bookings] int, [HotelID] int, [HotelName] nvarchar(400), [RegionName] nvarchar(400),
    [SubRegionName] nvarchar(400), [ClassName] nvarchar(400), [TransferTaskID] int, [PlanCode] varchar(6), [TaskNo] int,
    [PlanTime] varchar(5), [VehicleTypeName] nvarchar(400), [VehicleCode] nvarchar(40), [Plate] varchar(40),
    [Notes] nvarchar(1200)
);
DECLARE @Unplanned TABLE
(
    [GuestTransferID] int, [BookingID] int, [FlightDate] varchar(10), [Direction] tinyint,
    [DirectionName] nvarchar(200), [FlightCode] varchar(12), [PortFrom] varchar(4), [PortTo] varchar(4),
    [Port] varchar(4), [FlightTime] varchar(8),
    [Voucher] varchar(40), [OperatorCode] nvarchar(200), [GuestNames] nvarchar(max), [Adult] int, [Child] int,
    [Infant] int, [TotalPax] int, [Bookings] int, [HotelID] int, [HotelName] nvarchar(400), [RegionName] nvarchar(400),
    [SubRegionName] nvarchar(400), [ClassName] nvarchar(400), [TransferTaskID] int, [PlanCode] varchar(6), [TaskNo] int,
    [PlanTime] varchar(5), [VehicleTypeName] nvarchar(400), [VehicleCode] nvarchar(40), [Plate] varchar(40),
    [Notes] nvarchar(1200)
);
DECLARE @Tasks TABLE
(
    [TransferTaskID] int, [TypeID] int, [TypeName] nvarchar(400), [TaskDate] varchar(10), [PlanCode] varchar(6),
    [TaskNo] int, [MainTaskNo] int, [StartTime] varchar(10), [EndTime] varchar(10), [AirportCode] nvarchar(40),
    [TerminalName] nvarchar(400), [RouteName] nvarchar(400), [RegionName] nvarchar(400), [ClassName] nvarchar(400),
    [ExcursionName] nvarchar(400), [FlightCodes] varchar(max), [VehicleTypeName] nvarchar(400),
    [VehicleCode] nvarchar(40), [Plate] varchar(40), [CarrierName] nvarchar(400), [DriverName] nvarchar(200),
    [GuideName] nvarchar(200), [TransferistName] nvarchar(200), [Adult] int, [Child] int, [Infant] int, [TotalPax] int,
    [Bookings] int, [Hotels] int, [Flights] int, [Seats] int, [FreeSeats] int, [Kilometer] decimal(9, 2),
    [MeetingPoint] nvarchar(80), [ReturnPoint] nvarchar(80), [TransferNotes] nvarchar(540),
    [InternalNotes] nvarchar(180), [IsApproved] int, [IsFinished] int
);
DECLARE @Transfers TABLE
(
    [TransferTaskID] int, [TypeID] int, [TypeName] nvarchar(400), [TaskDate] varchar(10), [PlanCode] varchar(6),
    [TaskNo] int, [MainTaskNo] int, [StartTime] varchar(10), [EndTime] varchar(10), [AirportCode] nvarchar(40),
    [TerminalName] nvarchar(400), [RouteName] nvarchar(400), [RegionName] nvarchar(400), [ClassName] nvarchar(400),
    [ExcursionName] nvarchar(400), [FlightCodes] varchar(max), [VehicleTypeName] nvarchar(400),
    [VehicleCode] nvarchar(40), [Plate] varchar(40), [CarrierName] nvarchar(400), [DriverName] nvarchar(200),
    [GuideName] nvarchar(200), [TransferistName] nvarchar(200), [Adult] int, [Child] int, [Infant] int, [TotalPax] int,
    [Bookings] int, [Hotels] int, [Flights] int, [Seats] int, [FreeSeats] int, [Kilometer] decimal(9, 2),
    [MeetingPoint] nvarchar(80), [ReturnPoint] nvarchar(80), [TransferNotes] nvarchar(540),
    [InternalNotes] nvarchar(180), [IsApproved] int, [IsFinished] int
);
DECLARE @Found TABLE
(
    [TransferTaskID] int, [TypeID] int, [TypeName] nvarchar(400), [TaskDate] varchar(10), [PlanCode] varchar(6),
    [TaskNo] int, [MainTaskNo] int, [StartTime] varchar(10), [EndTime] varchar(10), [AirportCode] nvarchar(40),
    [TerminalName] nvarchar(400), [RouteName] nvarchar(400), [RegionName] nvarchar(400), [ClassName] nvarchar(400),
    [ExcursionName] nvarchar(400), [FlightCodes] varchar(max), [VehicleTypeName] nvarchar(400),
    [VehicleCode] nvarchar(40), [Plate] varchar(40), [CarrierName] nvarchar(400), [DriverName] nvarchar(200),
    [GuideName] nvarchar(200), [TransferistName] nvarchar(200), [Adult] int, [Child] int, [Infant] int, [TotalPax] int,
    [Bookings] int, [Hotels] int, [Flights] int, [Seats] int, [FreeSeats] int, [Kilometer] decimal(9, 2),
    [MeetingPoint] nvarchar(80), [ReturnPoint] nvarchar(80), [TransferNotes] nvarchar(540),
    [InternalNotes] nvarchar(180), [IsApproved] int, [IsFinished] int
);
DECLARE @Error    int  = 0;
DECLARE @Message  nvarchar(400) = N'';
DECLARE @Expected nvarchar(400);
DECLARE @Day      date = '20990615';
DECLARE @User     int;
DECLARE @HotelA   int  = (SELECT MIN(H.[HotelID]) FROM [common].[Hotels] AS H WHERE H.[Active] = 1);
DECLARE @HotelB   int  = (SELECT MAX(H.[HotelID]) FROM [common].[Hotels] AS H WHERE H.[Active] = 1);
DECLARE @Operator int  = (SELECT MIN(O.[OperatorID]) FROM [common].[Operators] AS O WHERE O.[Active] = 1);
DECLARE @Service  int  = (SELECT MIN(B.[ServiceID]) FROM [booking].[Bookings] AS B WHERE B.[OperatorID] IS NOT NULL);
DECLARE @Tour     int  = (SELECT MIN(E.[ExcursionID]) FROM [common].[Excursions] AS E
                          WHERE E.[CategoryID] = 10402 AND E.[Active] = 1);
DECLARE @CarType  int  = (SELECT TOP (1) O.[OperationID] FROM [operation].[Operations] AS O
                          WHERE  O.[Types] = 1633 AND O.[Active] = 1 AND O.[Order] > 4
                          ORDER BY O.[Order], O.[OperationID]);
DECLARE @BookingA int;
DECLARE @BookingB int;
DECLARE @TaskIn   int;
DECLARE @TaskOut  int;
DECLARE @TaskTour int;
DECLARE @Key      varchar(60) = 'T060|DUS|AYT|20:10|00:35|1';

SELECT TOP (1) @User = U.[UsersID]
FROM   [system].[Users] AS U
WHERE  U.[Active] = 1
AND    U.[Status] = 1
AND   ([system].[IsSuperUser](U.[UsersID]) = 1
       OR (SELECT COUNT(DISTINCT G.[Form]) FROM [system].[UserGrantRows](U.[UsersID]) AS G
           WHERE  G.[Form] IN (10327, 10328, 10329, 12250, 12251) AND G.[Grants] BETWEEN 10439 AND 10444) = 5)
ORDER BY U.[UsersID];
INSERT @Results VALUES (N'A user who may read the five screens exists', N'user', @User, IIF(@User IS NULL, 0, 1));

/* ---------- Eşleme, menü, metin ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'The form of screen ', V.[Type]), V.[FormID],
       CONCAT([system].[EntityFormID]('OperationTasks', V.[Type]), N' ', JSON_VALUE(S.[Details], '$.screen.entity'),
              N' ', JSON_VALUE(S.[Details], '$.screen.type')),
       IIF([system].[EntityFormID]('OperationTasks', V.[Type]) = V.[FormID]
           AND JSON_VALUE(S.[Details], '$.screen.entity') = N'operationtasks'
           AND JSON_VALUE(S.[Details], '$.screen.type') = CONVERT(nvarchar(10), V.[Type]), 1, 0)
FROM  (VALUES (1, 10327), (2, 10328), (3, 10329), (4, 12250), (5, 12251)) AS V ([Type], [FormID])
       LEFT JOIN [system].[System] AS S
              ON S.[SystemID] = V.[FormID];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The view only text has both languages', N'1', COUNT(*), IIF(COUNT(*) >= 1, 1, 0)
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
WHERE  C.[CaptionType] = 1003
AND    C.[Active] = 1
AND    T.TextEN = N'Transfers are still planned in the old system. This screen is view only.'
AND    ISNULL(T.TextTR, N'') NOT IN (N'', T.TextEN);

/* ---------- Yetki ve hatalı istek ---------- */
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationTasksList] @UserId = -1, @Type = 1, @DateFrom = @Day;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the tasks', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationFlightsList] @UserId = -1, @Type = 1, @DateFrom = @Day;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the flights', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationGuestsList] @UserId = -1, @Type = 1, @DateFrom = @Day;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the passengers', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationTasksList] @UserId = @User, @Type = 9, @DateFrom = @Day;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A screen that does not exist', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationTasksList] @UserId = @User, @Type = 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A task list without a date', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationFlightsList] @UserId = @User, @DateFrom = '20990101', @DateTo = '20990601';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Flights of more than 92 days', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationGuestsList] @UserId = @User, @DateFrom = '20990101', @DateTo = '20990201';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Passengers of more than 31 days', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [operation].[GetOperationFlightsList] @UserId = @User, @DateFrom = @Day, @DateTo = '20990601';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A range that ends before it starts', N'50400', @Error, IIF(@Error = 50400, 1, 0));

/* ---------- Deneme günü: A rezervasyonu 2 yetişkin + 1 çocuk, B rezervasyonu 1 yetişkin + 1 bebek ---------- */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    INSERT INTO [booking].[Bookings] ([OperatorID], [Voucher], [SoldDate], [ArrivalDate], [DepartureDate], [ServiceID])
    VALUES (@Operator, 'T060-A', @Day, @Day, '20990622', @Service),
           (@Operator, 'T060-B', @Day, @Day, '20990622', @Service),
           (@Operator, 'T060-C', @Day, @Day, '20990622', @Service);
    SELECT @BookingA = MAX(IIF(B.[Voucher] = 'T060-A', B.[BookingID], NULL)),
           @BookingB = MAX(IIF(B.[Voucher] = 'T060-B', B.[BookingID], NULL))
    FROM   [booking].[Bookings] AS B
    WHERE  B.[Voucher] IN ('T060-A', 'T060-B')
    AND    B.[ArrivalDate] = @Day;

    INSERT INTO [booking].[BookingGuests] ([BookingID], [GuestNo], [GuestType], [FirstName], [LastName])
    SELECT B.[BookingID], V.[No], V.[GuestType], V.[FirstName], N'T060'
    FROM  (VALUES ('T060-A', 1, 1, N'Anna'), ('T060-A', 2, 1, N'Bert'), ('T060-A', 3, 2, N'Cem'),
                  ('T060-B', 1, 1, N'Dora'), ('T060-B', 2, 3, N'Efe'), ('T060-C', 1, 1, N'Cancelled'))
              AS V ([Voucher], [No], [GuestType], [FirstName])
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[Voucher] = V.[Voucher] AND B.[ArrivalDate] = @Day;

    INSERT INTO [booking].[BookingFlights]
           ([BookingID], [Direction], [FlightDate], [FlightCode], [PortFrom], [PortTo], [TakeOff], [Landing],
            [IsNextDay])
    SELECT B.[BookingID], V.[Direction], @Day, V.[FlightCode], V.[PortFrom], V.[PortTo], V.[TakeOff], V.[Landing],
           V.[IsNextDay]
    FROM   [booking].[Bookings] AS B
           CROSS JOIN (VALUES (1, 'T060', 'DUS', 'AYT', '20:10', '00:35', 1),
                              (2, 'T061', 'AYT', 'DUS', '06:00', '09:00', 0))
               AS V ([Direction], [FlightCode], [PortFrom], [PortTo], [TakeOff], [Landing], [IsNextDay])
    WHERE  B.[Voucher] IN ('T060-A', 'T060-B', 'T060-C')
    AND    B.[ArrivalDate] = @Day
    AND   (V.[Direction] = 1 OR B.[Voucher] = 'T060-A');
    INSERT INTO [booking].[BookingFlightGuests] ([BookingFlightID], [BookingGuestID], [Status])
    SELECT F.[BookingFlightID], G.[BookingGuestID], IIF(F.[Direction] = 2 AND G.[GuestNo] = 3, 3, 1)
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = F.[BookingID]
    WHERE  F.[FlightCode] IN ('T060', 'T061')
    AND    F.[FlightDate] = @Day;
    UPDATE [booking].[Bookings] SET [Status] = 3 WHERE [Voucher] = 'T060-C' AND [ArrivalDate] = @Day;

    INSERT INTO [operation].[TransferTasks]
           ([TypeID], [TaskDate], [PlanCode], [TaskNo], [StartAt], [EndAt], [VehicleTypeID], [Plate])
    VALUES (15801, @Day, 'A1', 1, '20990616 00:50', '20990616 03:00', @CarType, '07 T 060'),
           (15802, @Day, 'D1', 2, '20990614 23:30', '20990615 03:00', @CarType, '');
    SELECT @TaskIn = MIN(T.[TransferTaskID]), @TaskOut = MAX(T.[TransferTaskID])
    FROM   [operation].[TransferTasks] AS T
    WHERE  T.[TaskDate] = @Day;
    INSERT INTO [excursion].[TransferTasks] ([TypeID], [ExcursionID], [TourDate], [PlanCode], [TaskNo], [StartTime])
    VALUES (15804, @Tour, @Day, 'T1', 3, '07:30');
    SELECT @TaskTour = MAX(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T WHERE T.[TourDate] = @Day;

    -- Dönüşte Bert'in planı gelişin görevini gösterir: yönü uymadığı için plansız sayılmalıdır.
    INSERT INTO [operation].[GuestTransfers]
           ([BookingID], [BookingGuestID], [BookingFlightID], [HotelID], [ClassID], [TransferTaskID], [PlanTime])
    SELECT F.[BookingID], G.[BookingGuestID], F.[BookingFlightID], IIF(F.[BookingID] = @BookingA, @HotelA, @HotelB),
           15823, CASE WHEN F.[BookingID] <> @BookingA THEN NULL
                       WHEN F.[Direction] = 1 OR G.[GuestNo] = 2 THEN @TaskIn
                       ELSE @TaskOut END,
           IIF(F.[Direction] = 2, '02:15', NULL)
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = F.[BookingID]
    WHERE  F.[FlightCode] IN ('T060', 'T061')
    AND    F.[FlightDate] = @Day;

    INSERT INTO @Flights   EXECUTE [operation].[GetOperationFlightsList] @User, 'EN', 4, @Day, @Day;
    INSERT INTO @Guests    EXECUTE [operation].[GetOperationGuestsList] @User, 'EN', 1, 0, @Day, @Day;
    INSERT INTO @Hotels    EXECUTE [operation].[GetOperationGuestsList] @User, 'EN', 4, 1, @Day, @Day, 1, @Key;
    INSERT INTO @OneTask   EXECUTE [operation].[GetOperationGuestsList] @User, 'EN', 2, 0, @Day, @Day, 0, '', @TaskOut;
    INSERT INTO @Unplanned EXECUTE [operation].[GetOperationGuestsList] @User, 'EN', 1, 0, @Day, @Day, 0, '', 0, 1;
    INSERT INTO @Tasks     EXECUTE [operation].[GetOperationTasksList] @User, 'EN', 1, @Day, @Day;
    INSERT INTO @Transfers EXECUTE [operation].[GetOperationTasksList] @User, 'EN', 2, @Day, @Day;
    INSERT INTO @Found     EXECUTE [operation].[GetOperationTasksList] @User, 'EN', 5, @Day, @Day, 0, N'T060-A';
    INSERT INTO @Found     EXECUTE [operation].[GetOperationTasksList] @User, 'EN', 5, @Day, @Day, 0, N'T060';
    INSERT INTO @Found     EXECUTE [operation].[GetOperationTasksList] @User, 'EN', 5, @Day, @Day, 0, N'T 06';
    -- Silinen görevin yolcusu plansız kalır.
    UPDATE [operation].[TransferTasks] SET [Active] = 9 WHERE [TransferTaskID] = @TaskIn;
    INSERT INTO @Flights   EXECUTE [operation].[GetOperationFlightsList] @User, 'EN', 3, @Day, @Day, 1, N'T060';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'The trial day was prepared and read', N'0', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 0, 1, 0));

SET @Expected = N'4: 3 1 1, 3 planned, 1 + 1 open; 4: 3 1 1, 0 planned, 4 + 1 open';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The arrival is one row; the cancelled booking is not counted',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT STRING_AGG(CONCAT(R.[TotalPax], N': ', R.[Adult], N' ', R.[Child], N' ', R.[Infant], N', ', R.[Planned],
              N' planned, ', R.[Unplanned], N' + ',
              R.[UnplannedInfant], N' open'), N'; ') WITHIN GROUP (ORDER BY R.[Planned] DESC) AS [Actual]
       FROM   @Flights AS R
       WHERE  R.[FlightKey] = @Key) AS X;
SET @Expected = N'2 pax 1 planned 06:00';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The departure has no cancelled seat; a task of the other direction is no plan',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT MAX(CONCAT(R.[TotalPax], N' pax ', R.[Planned], N' planned ', R.[TakeOff])) AS [Actual]
       FROM   @Flights AS R
       WHERE  R.[Direction] = 2) AS X;
SET @Expected = N'00:35 +1';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The landing of the next day is marked',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT MAX(R.[Landing]) AS [Actual]
       FROM   @Flights AS R
       WHERE  R.[Direction] = 1) AS X;
SET @Expected = N'4';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Passengers are listed per booking, flight and task',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT CONVERT(nvarchar(10), COUNT(*)) AS [Actual]
       FROM   @Guests AS R
       WHERE  1 = 1) AS X;
SET @Expected = N'T060 Anna, T060 Bert, T060 Cem';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The names of the booking are in one row',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT MAX(R.[GuestNames]) AS [Actual]
       FROM   @Guests AS R
       WHERE  R.[Direction] = 1 AND R.[BookingID] = @BookingA) AS X;
SET @Expected = N'A 3, B 1';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The hotels of a flight',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT STRING_AGG(CONCAT(IIF(R.[BookingID] = 0 AND R.[HotelID] = @HotelA, N'A ', N'B '), R.[TotalPax]), N', ')
              WITHIN GROUP (ORDER BY R.[TotalPax] DESC) AS [Actual]
       FROM   @Hotels AS R
       WHERE  1 = 1) AS X;
SET @Expected = N'T060 Anna 02:15 D1';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The passengers of a task',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT MAX(CONCAT(R.[GuestNames], N' ', R.[PlanTime], N' ', R.[PlanCode])) AS [Actual]
       FROM   @OneTask AS R
       WHERE  1 = 1) AS X;
SET @Expected = N'T060 Bert; T060 Dora, T060 Efe';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The passengers without a task',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT STRING_AGG(R.[GuestNames], N'; ') WITHIN GROUP (ORDER BY R.[GuestNames]) AS [Actual]
       FROM   @Unplanned AS R
       WHERE  1 = 1) AS X;
SET @Expected = N'A1 3 pax, D1 1 pax, T1 0 pax';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The operation monitor shows transfers and tours',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT STRING_AGG(CONCAT(R.[PlanCode], N' ', R.[TotalPax], N' pax'), N', ')
              WITHIN GROUP (ORDER BY R.[PlanCode]) AS [Actual]
       FROM   @Tasks AS R
       WHERE  1 = 1) AS X;
SET @Expected = N'A1, D1';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The transfer monitor has no tours',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT STRING_AGG(CONVERT(nvarchar(max), R.[PlanCode]), N', ') WITHIN GROUP (ORDER BY R.[PlanCode]) AS [Actual]
       FROM   @Transfers AS R
       WHERE  1 = 1) AS X;
SET @Expected = N'A1 00:50 +1 03:00 +1; D1 23:30 -1 03:00';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The times of a task show the other day',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT STRING_AGG(CONCAT(R.[PlanCode], N' ', R.[StartTime], N' ', R.[EndTime]), N'; ')
              WITHIN GROUP (ORDER BY R.[PlanCode]) AS [Actual]
       FROM   @Transfers AS R
       WHERE  1 = 1) AS X;
SET @Expected = N'1';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The free seats leave out the passengers',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT CONVERT(nvarchar(10), COUNT(*)) AS [Actual]
       FROM   @Transfers AS R
       WHERE  R.[PlanCode] = 'A1' AND R.[Seats] > 4 AND R.[FreeSeats] = R.[Seats] - 3) AS X;
SET @Expected = N'A1, A1, A1, D1';
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Tasks are found by voucher, flight code and plate',
       @Expected, X.[Actual], IIF(X.[Actual] = @Expected, 1, 0)
FROM  (SELECT STRING_AGG(CONVERT(nvarchar(max), R.[PlanCode]), N', ') WITHIN GROUP (ORDER BY R.[PlanCode]) AS [Actual]
       FROM   @Found AS R
       WHERE  1 = 1) AS X;

/* ---------- Aktarılan veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Tasks whose main task is deleted', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[TransferTasks] AS T
WHERE  T.[Active] = 1
AND    T.[MainTaskID] IS NOT NULL
AND    NOT EXISTS (SELECT 1 FROM [operation].[TransferTasks] AS M
                   WHERE M.[TransferTaskID] = T.[MainTaskID] AND M.[Active] = 1);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Passengers of another booking on a flight', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[GuestTransfers] AS G
       INNER JOIN [booking].[BookingFlights] AS F
               ON F.[BookingFlightID] = G.[BookingFlightID]
       INNER JOIN [booking].[BookingGuests] AS P
               ON P.[BookingGuestID] = G.[BookingGuestID]
WHERE  G.[Active] = 1
AND   (F.[BookingID] <> G.[BookingID] OR P.[BookingID] <> G.[BookingID]);

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], IIF(R.[Passed] = 1, 'PASS', 'FAIL') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

SELECT COUNT(*) AS [Tests], SUM(IIF(R.[Passed] = 1, 1, 0)) AS [Passed], SUM(IIF(R.[Passed] = 0, 1, 0)) AS [Failed]
FROM   @Results AS R;

IF EXISTS (SELECT 1 FROM @Results AS R WHERE R.[Passed] = 0)
    THROW 50001, N'T060 failed.', 1;
GO
