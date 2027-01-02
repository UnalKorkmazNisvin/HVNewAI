/* ============================================================================
   HappyVerse - SQL kabul testi T061: Transfer planlama (Sql\159) ve UETDS verisi (Sql\160)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca
   sequence'lar ilerler). Giriş yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Deneme günü bugünden 40
          gün sonradır.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T061_transfer_planning.sql
   Kapsam:
     - Yetki   : üç ekran kendi formuna bağlıdır; bilinmeyen kullanıcı 403; giriş kapalıyken kayıt 422
     - Liste   : yeni rezervasyon plansız görünür; yalnızca otel rezervasyonu ve transferi silinmiş yolcu görünmez
     - Plan    : otomatik kod, + ile var olan kod, saatler güzergahtan, gece yarısını aşan dönüş, elle saat, plan
            kaldırma
     - Sınırlar: sınıf, Private, güzergah, uçak saati, plan günü, onaylı görev; yolcu tek tek planlanırken aranmaz
     - Ara     : art arda iki konaklamadan doğan transfer; ST01
     - Görev   : araç seçimi, gece yarısını aşan saat, silme; UETDS verisi ve numarası
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 5000;
GO

/* Deneme günü: 1 ve 2 aynı uçakla gelir, farklı otellere gider; 3 ve 4 Private; 5 üç saat sonraki uçak; 6 güzergahı
   ayrı otel; 7 yalnızca otel; 8 transferi silinmiş; 9 iki otel arasında yer değiştirir. 1 ve 2 aynı gün gece döner. */
CREATE OR ALTER PROCEDURE #T061Day (@Day date, @Port varchar(4), @HotelA int, @HotelB int, @HotelC int)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Operator int = (SELECT MIN(O.[OperatorID]) FROM [common].[Operators] AS O WHERE O.[Active] = 1);

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TransferEntryOpen';

    INSERT INTO [booking].[Bookings] ([OperatorID], [Voucher], [SoldDate], [ArrivalDate], [DepartureDate], [ServiceID])
    SELECT @Operator, CONCAT('T061-', V.[No]), @Day, @Day, DATEADD(DAY, 7, @Day), IIF(V.[No] = 7, 100541, 100536)
    FROM  (VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS V ([No]);

    INSERT INTO [booking].[BookingGuests] ([BookingID], [GuestNo], [GuestType], [FirstName], [LastName])
    SELECT B.[BookingID], V.[No], IIF(V.[No] = 3, 2, 1), CHOOSE(V.[No], N'Jürgen', N'', N'Çağla'),
           IIF(V.[No] = 2, N'Groß Anna', N'T061')
    FROM   [booking].[Bookings] AS B
           CROSS JOIN (VALUES (1), (2), (3)) AS V ([No])
    WHERE  B.[Voucher] LIKE 'T061-%'
    AND    B.[ArrivalDate] = @Day
    AND   (V.[No] < 3 OR B.[Voucher] = 'T061-1');

    INSERT INTO [booking].[BookingRooms] ([BookingID], [HotelID], [SoldDate], [ArrivalDate], [DepartureDate], [Adult])
    SELECT B.[BookingID], CASE WHEN V.[Part] = 2 OR B.[Voucher] = 'T061-2' THEN @HotelB
                               WHEN B.[Voucher] = 'T061-6' THEN @HotelC ELSE @HotelA END, @Day,
           IIF(B.[Voucher] = 'T061-9' AND V.[Part] = 1, DATEADD(DAY, -3, @Day), @Day),
           IIF(B.[Voucher] = 'T061-9' AND V.[Part] = 1, @Day, DATEADD(DAY, 7, @Day)), 2
    FROM   [booking].[Bookings] AS B
           CROSS JOIN (VALUES (1), (2)) AS V ([Part])
    WHERE  B.[Voucher] LIKE 'T061-%'
    AND    B.[ArrivalDate] = @Day
    AND   (V.[Part] = 1 OR B.[Voucher] = 'T061-9');
    INSERT INTO [booking].[BookingRoomGuests] ([BookingRoomID], [BookingGuestID])
    SELECT R.[BookingRoomID], G.[BookingGuestID]
    FROM   [booking].[BookingRooms] AS R
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = R.[BookingID]
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = R.[BookingID]
    WHERE  B.[Voucher] LIKE 'T061-%'
    AND    B.[ArrivalDate] = @Day;

    INSERT INTO [booking].[BookingFlights]
           ([BookingID], [Direction], [FlightDate], [FlightCode], [PortFrom], [PortTo], [TakeOff], [Landing],
            [IsNextDay])
    SELECT B.[BookingID], V.[Direction], @Day, V.[FlightCode], IIF(V.[Direction] = 1, 'DUS' COLLATE Turkish_CI_AS,
           @Port COLLATE Turkish_CI_AS),
           IIF(V.[Direction] = 1, @Port COLLATE Turkish_CI_AS, 'DUS' COLLATE Turkish_CI_AS), V.[TakeOff], V.[Landing], 0
    FROM   [booking].[Bookings] AS B
           INNER JOIN (VALUES (1, 'T611', '06:00', '10:00', '123478'), (1, 'T614', '09:00', '13:00', '5'),
                              (1, 'T611', '06:00', '10:00', '6'), (2, 'T612', '02:00', '05:00', '12'))
               AS V ([Direction], [FlightCode], [TakeOff], [Landing], [Nos])
                   ON CHARINDEX(RIGHT(B.[Voucher], 1), V.[Nos]) > 0
    WHERE  B.[Voucher] LIKE 'T061-%'
    AND    B.[ArrivalDate] = @Day;
    INSERT INTO [booking].[BookingFlightGuests] ([BookingFlightID], [BookingGuestID], [Status])
    SELECT F.[BookingFlightID], G.[BookingGuestID], 1
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingGuests] AS G
                   ON G.[BookingID] = F.[BookingID]
    WHERE  F.[FlightCode] IN ('T611', 'T612', 'T614')
    AND    F.[FlightDate] = @Day;

    INSERT INTO [operation].[GuestTransfers] ([BookingID], [BookingGuestID], [BookingFlightID], [HotelID], [ClassID],
                                              [Active])
    SELECT F.[BookingID], S.[BookingGuestID], F.[BookingFlightID], @HotelA, IIF(B.[Voucher] = 'T061-8', 15823, 15824),
           IIF(B.[Voucher] = 'T061-8', 9, 1)
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingFlightGuests] AS S
                   ON S.[BookingFlightID] = F.[BookingFlightID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = F.[BookingID]
    WHERE  B.[Voucher] IN ('T061-3', 'T061-4', 'T061-8')
    AND    F.[FlightDate] = @Day;
END
GO

/* Seçilen rezervasyonların yolcularını planlar. @Nos: rezervasyonların numaraları, örneğin '12'. */
CREATE OR ALTER PROCEDURE #T061Plan
(
    @User int, @Day date, @Nos varchar(9), @Direction int, @Code varchar(40) = NULL, @Time varchar(8) = NULL,
    @SkipLimits bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Type int = IIF(@Direction = 3, 3, 1);
    DECLARE @IsSub bit = IIF(@Direction = 3, 1, 0);
    DECLARE @PlanDay int = CONVERT(int, CONVERT(char(8), @Day, 112));
    DECLARE @Keys varchar(max) =
        (SELECT STRING_AGG(CONVERT(varchar(max), R.[RowKey]), ',') FROM [operation].[PlanRows](@Day, @IsSub) AS R
         WHERE  R.[Voucher] LIKE 'T061-%'
         AND    CHARINDEX(RIGHT(R.[Voucher], 1), @Nos) > 0
         AND   (@Direction = 0 OR R.[Direction] = @Direction));
    EXECUTE [operation].[CrudOperationPlans] @PlanDay = @PlanDay, @Type = @Type, @RowKeys = @Keys, @PlanCode = @Code,
            @PlanTime = @Time, @SkipLimits = @SkipLimits, @UserId = @User, @UserTerminal = 'T061',
            @Request = 'UPDATE';
END
GO

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);
DECLARE @Error    int  = 0;
DECLARE @Message  nvarchar(400) = N'';
DECLARE @WasOpen  int  = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                 WHERE P.[Code] = 'TransferEntryOpen'), 0);
DECLARE @Day      date = DATEADD(DAY, 40, CONVERT(date, SYSDATETIME()));
DECLARE @Midnight datetime2(0) = @Day;
DECLARE @PlanDay  int  = CONVERT(int, CONVERT(char(8), @Day, 112));
DECLARE @User     int;
DECLARE @Airport  int;
DECLARE @Port     varchar(4);
DECLARE @MeetArr  int;
DECLARE @MeetDep  int;
DECLARE @WaitArr  int;
DECLARE @WaitDep  int;
DECLARE @HotelA   int;
DECLARE @HotelB   int;
DECLARE @HotelC   int;
DECLARE @Task     int;
DECLARE @Code     varchar(6);
DECLARE @Vehicle  int = (SELECT TOP (1) V.[VehiclesID] FROM [operation].[Vehicles] AS V
                         WHERE V.[Active] = 1 AND V.[ProviderID] > 0 AND V.[Plate] <> '' ORDER BY V.[VehiclesID] DESC);
DECLARE @Type5    int = (SELECT TOP (1) O.[OperationID] FROM [operation].[Operations] AS O
                         WHERE  O.[Types] = 1633 AND O.[Level] = 1 AND O.[Status] = 1 AND O.[Active] = 1
                         AND    5 BETWEEN O.[Lines] AND O.[Order] ORDER BY O.[Lines], O.[OperationID]);
DECLARE @Json     nvarchar(max);
DECLARE @PlanLines TABLE
(
    [LineNo] nvarchar(400), [RowKeys] nvarchar(400), [GuestName] nvarchar(400), [Voucher] nvarchar(400),
    [Direction] nvarchar(400), [DirectionName] nvarchar(400), [FlightKey] nvarchar(400), [FlightCode] nvarchar(400),
    [AirportID] nvarchar(400), [AirportCode] nvarchar(400), [Port] nvarchar(400), [FlightTime] nvarchar(400),
    [FlightMinute] nvarchar(400), [OperatorID] nvarchar(400), [OperatorCode] nvarchar(400), [HotelID] nvarchar(400),
    [HotelName] nvarchar(400), [RegionName] nvarchar(400), [SubRegionName] nvarchar(400),
    [TargetHotelName] nvarchar(400), [TargetRegionName] nvarchar(400), [ClassID] nvarchar(400),
    [ClassName] nvarchar(400), [TransferTaskID] nvarchar(400), [PlanCode] nvarchar(400), [TaskNo] nvarchar(400),
    [PlanTime] nvarchar(400), [VehicleTypeName] nvarchar(400), [VehicleCode] nvarchar(400),
    [IsApproved] nvarchar(400), [IsFinished] nvarchar(400), [Adult] nvarchar(400), [Child] nvarchar(400),
    [Infant] nvarchar(400), [TotalPax] nvarchar(400), [Bookings] nvarchar(400), [Notes] nvarchar(400)
);
DECLARE @PlanTasks TABLE
(
    [TransferTaskID] nvarchar(400), [Direction] nvarchar(400), [DirectionName] nvarchar(400),
    [TaskDate] nvarchar(400), [PlanCode] nvarchar(400), [TaskNo] nvarchar(400), [StartTime] nvarchar(400),
    [EndTime] nvarchar(400), [AirportID] nvarchar(400), [AirportCode] nvarchar(400), [FlightCodes] nvarchar(400),
    [ClassName] nvarchar(400), [RegionName] nvarchar(400), [Adult] nvarchar(400), [Child] nvarchar(400),
    [Infant] nvarchar(400), [TotalPax] nvarchar(400), [Hotels] nvarchar(400), [Seats] nvarchar(400),
    [FreeSeats] nvarchar(400), [VehicleTypeID] nvarchar(400), [VehicleTypeName] nvarchar(400),
    [VehicleID] nvarchar(400), [VehicleCode] nvarchar(400), [Plate] nvarchar(400), [CarrierID] nvarchar(400),
    [CarrierName] nvarchar(400), [DriverID] nvarchar(400), [DriverName] nvarchar(400), [GuideID] nvarchar(400),
    [GuideName] nvarchar(400), [TransferistID] nvarchar(400), [TransferistName] nvarchar(400),
    [MeetingPoint] nvarchar(400), [ReturnPoint] nvarchar(400), [TransferNotes] nvarchar(400),
    [InternalNotes] nvarchar(400), [UetdsNo] nvarchar(400), [IsApproved] nvarchar(400), [IsFinished] nvarchar(400),
    [RowVersion] nvarchar(400)
);
DECLARE @Uetds TABLE
(
    [UetdsNo] varchar(20), [aracPlaka] varchar(20), [seferAciklama] nvarchar(400), [firmaSeferNo] int,
    [hareketTarihi] nvarchar(20), [hareketSaati] nvarchar(20), [seferBitisTarihi] nvarchar(20),
    [seferBitisSaati] nvarchar(20), [grupAdi] varchar(40), [grupAciklama] nvarchar(400), [baslangicUlke] varchar(2),
    [baslangicIl] varchar(10), [baslangicIlce] varchar(10), [bitisUlke] varchar(2), [bitisIl] varchar(10),
    [bitisIlce] varchar(10), [grupUcret] int, [yolcuEkle] nvarchar(max), [PersonelEkle] nvarchar(max)
);

SELECT TOP (1) @User = U.[UsersID]
FROM   [system].[Users] AS U
WHERE  U.[Active] = 1
AND    U.[Status] = 1
AND   ([system].[IsSuperUser](U.[UsersID]) = 1
       OR (SELECT COUNT(DISTINCT G.[Form]) FROM [system].[UserGrantRows](U.[UsersID]) AS G
           WHERE  G.[Form] IN (12247, 12249, 12252) AND G.[Grants] BETWEEN 10439 AND 10441) = 3)
ORDER BY U.[UsersID];
INSERT @Results VALUES (N'A user who may plan transfers exists', N'user', @User, IIF(@User IS NULL, 0, 1));

-- A uzak, B yakın ve ikisinin ortak güzergahı var; C'nin A ile ortak güzergahı yok.
SELECT TOP (1) @Airport = S.[AirportID], @Port = G.[GeographicCode], @MeetArr = S.[MeetMinuteArrival],
       @MeetDep = S.[MeetMinuteDeparture], @WaitArr = JSON_VALUE(S.[Details], '$.WaitMinArr'),
       @WaitDep = JSON_VALUE(S.[Details], '$.WaitMinDep')
FROM   [operation].[Parameters] AS S
       INNER JOIN [system].[Geographics] AS G
               ON G.[GeographicID] = S.[AirportID]
WHERE  S.[Active] = 1
AND    ISJSON(S.[Details]) = 1
ORDER BY S.[ParametersID];
SELECT TOP (1) @HotelA = RA.[HotelID], @HotelB = RB.[HotelID]
FROM   [operation].[RouteHotels] AS RA
       INNER JOIN [operation].[RouteHotels] AS RB
               ON RB.[AirportID] = RA.[AirportID] AND RB.[RouteID] = RA.[RouteID] AND RB.[Type] = 101
       INNER JOIN [operation].[RouteHotels] AS GA
               ON GA.[HotelID] = RA.[HotelID] AND GA.[AirportID] = RA.[AirportID] AND GA.[Type] = 103
       INNER JOIN [operation].[RouteHotels] AS GB
               ON GB.[HotelID] = RB.[HotelID] AND GB.[AirportID] = RA.[AirportID] AND GB.[Type] = 103
       INNER JOIN [common].[Hotels] AS HA
               ON HA.[HotelID] = RA.[HotelID] AND HA.[Active] = 1
       INNER JOIN [common].[Hotels] AS HB
               ON HB.[HotelID] = RB.[HotelID] AND HB.[Active] = 1
       INNER JOIN [operation].[RouteRegions] AS WA
               ON WA.[RegionID] = GA.[RegionID] AND WA.[AirportID] = RA.[AirportID] AND WA.[Type] = 103
       INNER JOIN [operation].[RouteRegions] AS WB
               ON WB.[RegionID] = GB.[RegionID] AND WB.[AirportID] = RA.[AirportID] AND WB.[Type] = 103
WHERE  RA.[Type] = 101 AND RA.[AirportID] = @Airport
AND    RA.[Active] = 1 AND RB.[Active] = 1 AND GA.[Active] = 1 AND GB.[Active] = 1 AND WA.[Active] = 1
AND    WB.[Active] = 1 AND WA.[Order] < WB.[Order]
ORDER BY RA.[HotelID], RB.[HotelID];
SELECT TOP (1) @HotelC = R.[HotelID]
FROM   [operation].[RouteHotels] AS R
       INNER JOIN [common].[Hotels] AS H
               ON H.[HotelID] = R.[HotelID] AND H.[Active] = 1
WHERE  R.[Active] = 1
AND    NOT EXISTS (SELECT 1 FROM [operation].[RouteHotels] AS X
                          INNER JOIN [operation].[RouteHotels] AS Y
                                  ON Y.[RouteID] = X.[RouteID] AND Y.[Type] = 101 AND Y.[Active] = 1
                   WHERE  X.[HotelID] = R.[HotelID] AND X.[Type] = 101 AND X.[Active] = 1 AND Y.[HotelID] = @HotelA)
ORDER BY R.[HotelID];
INSERT @Results VALUES (N'An airport with settings and three hotels exist', N'records',
                        CONCAT(@Port, N' ', @HotelA, N' ', @HotelB, N' ', @HotelC),
                        IIF(@Airport + @HotelA + @HotelB + @HotelC > 0, 1, 0));

/* ---------- Eşleme, menü, metin ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'The form of screen ', V.[Type]), V.[FormID],
       CONCAT([system].[EntityFormID]('OperationPlans', V.[Type]), N' ', JSON_VALUE(S.[Details], '$.screen.entity')),
       IIF([system].[EntityFormID]('OperationPlans', V.[Type]) = V.[FormID]
           AND JSON_VALUE(S.[Details], '$.screen.entity') = N'operationplans'
           AND JSON_VALUE(S.[Details], '$.screen.type') = CONVERT(nvarchar(10), V.[Type]), 1, 0)
FROM  (VALUES (1, 12247), (2, 12249), (3, 12252)) AS V ([Type], [FormID])
       LEFT JOIN [system].[System] AS S
              ON S.[SystemID] = V.[FormID];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'), IIF(C.[TextTR] <> N'', 1, 0)
FROM  (VALUES (N'Unplanned Only'), (N'Plan Date'), (N'Target Hotel'), (N'Automatic Code'), (N'UETDS No'))
           AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Yetki ve hatalı istek ---------- */

/* An unknown user cannot read the plans */
SELECT @Error = 0, @Message = N'';
BEGIN TRY
    EXECUTE [operation].[GetOperationPlansList] @UserId = -1, @PlanDate = @Day;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the plans', N'50403', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50403, 1, 0));

/* A screen that does not exist */
SELECT @Error = 0, @Message = N'';
BEGIN TRY
    EXECUTE [operation].[GetOperationPlansList] @UserId = @User, @Type = 9, @PlanDate = @Day;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
INSERT @Results VALUES (N'A screen that does not exist', N'50400', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50400, 1, 0));

/* A list without a date */
SELECT @Error = 0, @Message = N'';
BEGIN TRY
    EXECUTE [operation].[GetOperationPlansList] @UserId = @User;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
INSERT @Results VALUES (N'A list without a date', N'50400', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50400, 1, 0));

/* Saving is refused while the entry is closed */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'TransferEntryOpen';
    EXECUTE [operation].[CrudOperationPlans] @PlanDay = @PlanDay, @RowKeys = '1-1', @PlanCode = '0',
            @UserId = @User, @UserTerminal = 'T061', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Saving is refused while the entry is closed', N'50422', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422, 1, 0));

/* Infants have no seat: totals are adults and children */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    -- 1: iki yetişkin ve bir bebek; 2: iki yetişkin.
    UPDATE G
    SET    [GuestType] = 3
    FROM   [booking].[BookingGuests] AS G
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = G.[BookingID]
    WHERE  B.[Voucher] = 'T061-1' AND B.[ArrivalDate] = @Day AND G.[GuestNo] = 3;
    EXECUTE #T061Plan @User, @Day, '12', 1, '0';
    SELECT @Task = MAX(R.[TransferTaskID])
    FROM   [operation].[PlanRows](@Day, 0) AS R
    WHERE  R.[Voucher] = 'T061-1' AND R.[Direction] = 1;
    INSERT INTO @PlanLines EXECUTE [operation].[GetOperationPlansList] @UserId = @User, @PlanDate = @Day;
    INSERT INTO @PlanTasks EXECUTE [operation].[GetOperationPlansList] @UserId = @User, @PlanDate = @Day, @View = 3;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Infants are not in the total of the lines and of the task', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'4 1 | 4 1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(L.[Pax], N' ', L.[Infant], N' | ', T.[Pax], N' ',
                  T.[Infant])) AS [V]
            FROM  (SELECT SUM(CONVERT(int, R.[TotalPax])) AS [Pax], SUM(CONVERT(int, R.[Infant])) AS [Infant]
                   FROM   @PlanLines AS R
                   WHERE  R.[TransferTaskID] = CONVERT(nvarchar(20), @Task)) AS L
                   CROSS JOIN (SELECT MAX(R.[TotalPax]) AS [Pax], MAX(R.[Infant]) AS [Infant]
                               FROM   @PlanTasks AS R
                               WHERE  R.[TransferTaskID] = CONVERT(nvarchar(20), @Task)) AS T) AS X;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Infants have no seat: totals are adults and children', N'0', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 0, 1, 0));

/* Arrivals: list, code, times and vehicle */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'New bookings are unplanned; hotel only and deleted transfers are hidden', E.[V], X.[V], IIF(X.[V] =
           E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'1 2 3 4 5 6 | 0') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(STRING_AGG(Q.[No], ' ') WITHIN GROUP (ORDER BY Q.[No]),
                  N' | ', SUM(Q.[Planned]))) AS [V]
            FROM  (SELECT RIGHT(R.[Voucher], 1) AS [No], COUNT(R.[TransferTaskID]) AS [Planned]
                   FROM   [operation].[PlanRows](@Day, 0) AS R
                   WHERE  R.[Voucher] LIKE 'T061-%' AND R.[Direction] = 1
                   GROUP BY RIGHT(R.[Voucher], 1)) AS Q) AS X;
    EXECUTE #T061Plan @User, @Day, '12', 1, '0';
    SELECT @Task = MAX(R.[TransferTaskID])
    FROM   [operation].[PlanRows](@Day, 0) AS R
    WHERE  R.[Voucher] = 'T061-1' AND R.[Direction] = 1;
    SELECT @Code = T.[PlanCode] FROM [operation].[TransferTasks] AS T WHERE T.[TransferTaskID] = @Task;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Five passengers are in one vehicle', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'5 1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(COUNT(R.[TransferTaskID]), N' ', COUNT(DISTINCT
                  R.[TransferTaskID]))) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
            WHERE  R.[Voucher] LIKE 'T061-%' AND R.[Direction] = 1) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The code continues the prefix of the airport', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), IIF(T.[PlanCode] LIKE N'%[0-9]' AND T.[TaskNo] > 0, 1, 0)) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The vehicle is at the airport before the landing', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), CONCAT(600 - @MeetArr, N'')) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), DATEDIFF(MINUTE, @Midnight, T.[StartAt])) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The near hotel comes first, the task ends 15 minutes after the last', E.[V], X.[V], IIF(X.[V] = E.[V], 1,
           0)
    FROM  (SELECT CONVERT(nvarchar(400), N'1 1 15') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(IIF(MAX(IIF(R.[HotelID] = @HotelB, R.[PlanTime], NULL))
                                       < MIN(IIF(R.[HotelID] = @HotelA, R.[PlanTime], NULL)), 1, 0), N' ',
                       IIF(DATEDIFF(MINUTE, MIN(CONVERT(time(0), T.[StartAt])), MIN(R.[PlanTime])) >= @WaitArr, 1, 0),
                              N' ',
                       DATEDIFF(MINUTE, MAX(R.[PlanTime]), MAX(CONVERT(time(0), T.[EndAt]))))) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
                   INNER JOIN [operation].[TransferTasks] AS T
                           ON T.[TransferTaskID] = R.[TransferTaskID]
            WHERE  T.[TransferTaskID] = @Task) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Five seats choose the vehicle type', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), @Type5) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), MAX(T.[VehicleTypeID])) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
    EXECUTE #T061Plan @User, @Day, '2', 1, '';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Clearing a plan frees only its passengers', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'3 0') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(COUNT(IIF(R.[Voucher] = 'T061-1', R.[TransferTaskID],
                  NULL)), N' ',
                       COUNT(IIF(R.[Voucher] = 'T061-2', COALESCE(R.[TransferTaskID], DATEPART(HOUR, R.[PlanTime])),
                              NULL)))) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
            WHERE  R.[Voucher] LIKE 'T061-%' AND R.[Direction] = 1) AS X;
    EXECUTE #T061Plan @User, @Day, '2', 1, '+';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Plus joins the vehicle of the same flight', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), @Task) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), MAX(R.[TransferTaskID])) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
            WHERE  R.[Voucher] = 'T061-2' AND R.[Direction] = 1) AS X;
    EXECUTE #T061Plan @User, @Day, '5', 1, @Code, NULL, 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A passenger planned one by one has no limits', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'3') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), COUNT(DISTINCT R.[BookingID])) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
            WHERE  R.[TransferTaskID] = @Task) AS X;
    EXECUTE #T061Plan @User, @Day, '3', 1, '0';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A private booking has its own vehicle', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), IIF(MAX(R.[TransferTaskID]) <> @Task AND MAX(T.[ClassID]) =
                  15824, 1, 0)) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
                   INNER JOIN [operation].[TransferTasks] AS T
                           ON T.[TransferTaskID] = R.[TransferTaskID]
            WHERE  R.[Voucher] = 'T061-3') AS X;
    EXECUTE #T061Plan @User, @Day, '125', 1, '';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A task without passengers is deleted', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'9') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), MAX(T.[Active])) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(CONCAT(ERROR_LINE(), N' ', ERROR_MESSAGE()), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Arrivals: list, code, times and vehicle', N'0', CONCAT(@Error, N' ', @Message), IIF(@Error =
       0, 1, 0));

/* Departures over midnight and a time by hand */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '12', 2, 't61d';
    SELECT @Task = MAX(R.[TransferTaskID])
    FROM   [operation].[PlanRows](@Day, 0) AS R
    WHERE  R.[Voucher] = 'T061-1' AND R.[Direction] = 2;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A code entered by hand is kept in capitals', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'T61D') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), T.[PlanCode]) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The vehicle is back before the take off, the evening before', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), CONCAT(120 - @MeetDep, N'')) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), DATEDIFF(MINUTE, @Midnight, T.[EndAt])) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The far hotel is picked up first', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), IIF(MAX(IIF(R.[HotelID] = @HotelA, R.[PlanTime], NULL))
                       < MIN(IIF(R.[HotelID] = @HotelB, R.[PlanTime], NULL)), 1, 0)) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
            WHERE  R.[TransferTaskID] = @Task) AS X;
    EXECUTE #T061Plan @User, @Day, '1', 2, NULL, '19:00';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An earlier pick up moves the start', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), CONCAT(19 * 60 - 1440 - @WaitDep, N'')) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), DATEDIFF(MINUTE, @Midnight, T.[StartAt])) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
    EXECUTE [operation].[CrudOperationPlanTasks] @TransferTaskID = @Task, @StartTime = '23:30', @EndTime = '01:00',
            @VehicleID = @Vehicle, @UserId = @User, @UserTerminal = 'T061', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Times by hand find their day', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'-30 60') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(DATEDIFF(MINUTE, @Midnight, T.[StartAt]), N' ',
                  DATEDIFF(MINUTE, @Midnight, T.[EndAt]))) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TransferTaskID] = @Task) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Choosing a vehicle fills its company, type and plate', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), COUNT(*)) AS [V]
            FROM   [operation].[TransferTasks] AS T
                   INNER JOIN [operation].[Vehicles] AS V
                           ON  V.[VehiclesID] = T.[VehicleID] AND V.[ProviderID] = T.[CarrierID]
                           AND V.[Plate] = T.[Plate] AND V.[TypeID] = T.[VehicleTypeID]
            WHERE  T.[TransferTaskID] = @Task AND V.[VehiclesID] = @Vehicle) AS X;
    EXECUTE [operation].[SetUetdsNo] @Task, 'U-061';
    INSERT INTO @Uetds EXECUTE [operation].[GetUetdsTask] 'T61D', @Day, 2;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The UETDS data has the task, its number and the airport as target', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'U-061 1 7 2039 5') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(MAX(U.[UetdsNo]), N' ', COUNT(*), N' ', MAX(U.[bitisIl]),
                  N' ', MAX(U.[bitisIlce]), N' ',
                       (SELECT COUNT(*) FROM OPENJSON((SELECT MAX(Z.[yolcuEkle]) FROM @Uetds AS Z), '$.yolcuEkle'))))
                              AS [V]
            FROM   @Uetds AS U
            WHERE  U.[firmaSeferNo] = @Task) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'UETDS names are plain capitals; an empty first name comes from the last', E.[V], X.[V], IIF(X.[V] =
           E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'ANNA GROSS | CAGLA T061 | JURGEN T061') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), STRING_AGG(Q.[Name], N' | ') WITHIN GROUP (ORDER BY Q.[Name]
                  COLLATE Latin1_General_BIN2)) AS [V]
            FROM  (SELECT DISTINCT CONCAT(J.[adi], N' ', J.[soyadi]) AS [Name]
                   FROM   OPENJSON((SELECT MAX(Z.[yolcuEkle]) FROM @Uetds AS Z), '$.yolcuEkle')
                          WITH ([adi] nvarchar(60), [soyadi] nvarchar(60)) AS J) AS Q) AS X;
    EXECUTE [operation].[CrudOperationPlanTasks] @TransferTaskID = @Task, @UserId = @User, @UserTerminal = 'T061',
            @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Deleting a task leaves its passengers unplanned', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'0') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), COUNT(R.[TransferTaskID])) AS [V]
            FROM   [operation].[PlanRows](@Day, 0) AS R
            WHERE  R.[Voucher] LIKE 'T061-%' AND R.[Direction] = 2) AS X;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(CONCAT(ERROR_LINE(), N' ', ERROR_MESSAGE()), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Departures over midnight and a time by hand', N'0', CONCAT(@Error, N' ', @Message),
       IIF(@Error = 0, 1, 0));

/* Sub transfers */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Two stays make a transfer from the first hotel to the second', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), CONCAT(N'2 ', @HotelA, N' ', @HotelB)) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(COUNT(*), N' ', MAX(R.[HotelID]), N' ',
                  MAX(R.[TargetHotelID]))) AS [V]
            FROM   [operation].[PlanRows](@Day, 1) AS R
                   LEFT JOIN [operation].[TransferTasks] AS T
                          ON T.[TransferTaskID] = R.[TransferTaskID]
            WHERE  R.[Voucher] LIKE 'T061-%') AS X;
    EXECUTE #T061Plan @User, @Day, '9', 3, 'auto';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The sub transfer has its own code and hours', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'ST 1 11:30 16:30 11:35') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(LEFT(MAX(T.[PlanCode]), 2), N' ', IIF(MAX(T.[TaskNo]) > 0,
                  1, 0), N' ',
                       CONVERT(varchar(5), MAX(CONVERT(time(0), T.[StartAt]))), N' ',
                       CONVERT(varchar(5), MAX(CONVERT(time(0), T.[EndAt]))), N' ',
                       CONVERT(varchar(5), MAX(R.[PlanTime])))) AS [V]
            FROM   [operation].[PlanRows](@Day, 1) AS R
                   LEFT JOIN [operation].[TransferTasks] AS T
                          ON T.[TransferTaskID] = R.[TransferTaskID]
            WHERE  R.[Voucher] LIKE 'T061-%') AS X;
    UPDATE [booking].[BookingRooms] SET [HotelID] = @HotelC WHERE [HotelID] = @HotelB AND [BookingID] =
           (SELECT B.[BookingID] FROM [booking].[Bookings] AS B WHERE B.[Voucher] = 'T061-9' AND B.[ArrivalDate] =
                  @Day);
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A changed stay drops the old plan', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), CONCAT(N'2 0 ', @HotelC)) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(COUNT(*), N' ', COUNT(R.[TransferTaskID]), N' ',
                  MAX(R.[TargetHotelID]))) AS [V]
            FROM   [operation].[PlanRows](@Day, 1) AS R
                   LEFT JOIN [operation].[TransferTasks] AS T
                          ON T.[TransferTaskID] = R.[TransferTaskID]
            WHERE  R.[Voucher] LIKE 'T061-%') AS X;
    EXECUTE #T061Plan @User, @Day, '9', 3, 'vip1';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A changed stay is planned again on the same records', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), CONCAT(N'2 2 2 ', @HotelC)) AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(COUNT(*), N' ', COUNT(R.[TransferTaskID]), N' ',
                       (SELECT COUNT(*) FROM [operation].[GuestTransfers] AS G
                        WHERE  G.[BookingID] = MAX(R.[BookingID]) AND G.[BookingFlightID] IS NULL), N' ',
                               MAX(R.[TargetHotelID]))) AS [V]
            FROM   [operation].[PlanRows](@Day, 1) AS R
                   LEFT JOIN [operation].[TransferTasks] AS T
                          ON T.[TransferTaskID] = R.[TransferTaskID]
            WHERE  R.[Voucher] LIKE 'T061-%') AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A code typed in small letters has the plain I', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'VIP1 1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), CONCAT(MAX(T.[PlanCode]), N' ', IIF(MAX(T.[PlanCode]) COLLATE
                  Latin1_General_BIN2 = 'VIP1', 1, 0))) AS [V]
            FROM   [operation].[PlanRows](@Day, 1) AS R
                   LEFT JOIN [operation].[TransferTasks] AS T
                          ON T.[TransferTaskID] = R.[TransferTaskID]
            WHERE  R.[Voucher] LIKE 'T061-%') AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The emptied sub transfer task is removed', E.[V], X.[V], IIF(X.[V] = E.[V], 1, 0)
    FROM  (SELECT CONVERT(nvarchar(400), N'1') AS [V]) AS E
           CROSS JOIN (SELECT CONVERT(nvarchar(400), COUNT(*)) AS [V]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TaskDate] = @Day AND T.[TypeID] = 15803 AND T.[Active] = 1) AS X;
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(CONCAT(ERROR_LINE(), N' ', ERROR_MESSAGE()), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Sub transfers', N'0', CONCAT(@Error, N' ', @Message), IIF(@Error = 0, 1, 0));

/* ---------- Reddedilen planlar ---------- */

/* Shuttle and private in one vehicle */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '13', 1, '0';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Shuttle and private in one vehicle', N'50422 23289', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422 AND @Message LIKE N'23289|%', 1, 0));

/* Another booking in a private vehicle */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '3', 1, 'T61X';
    EXECUTE #T061Plan @User, @Day, '4', 1, 'T61X';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Another booking in a private vehicle', N'50422 23301', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422 AND @Message LIKE N'23301|%', 1, 0));

/* Flights three hours apart */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '15', 1, '0';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Flights three hours apart', N'50422 23252', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422 AND @Message LIKE N'23252|%', 1, 0));

/* Hotels without a common route */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '16', 1, '0';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Hotels without a common route', N'50422 23393', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422 AND @Message LIKE N'23393|%', 1, 0));

/* An approved task takes no passengers */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '1', 1, 'T61X';
    UPDATE [operation].[TransferTasks] SET [IsApproved] = 1 WHERE [TaskDate] = @Day AND [PlanCode] = 'T61X';
    EXECUTE #T061Plan @User, @Day, '2', 1, 'T61X';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An approved task takes no passengers', N'50422 21521', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422 AND @Message LIKE N'21521|%', 1, 0));

/* An approved task loses no passengers */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '1', 1, 'T61X';
    UPDATE [operation].[TransferTasks] SET [IsApproved] = 1 WHERE [TaskDate] = @Day AND [PlanCode] = 'T61X';
    EXECUTE #T061Plan @User, @Day, '1', 1, '';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An approved task loses no passengers', N'50422 21521', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422 AND @Message LIKE N'21521|%', 1, 0));

/* Arrivals and departures together */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '1', 0, 'T61X';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Arrivals and departures together', N'50400', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50400, 1, 0));

/* A time without a plan */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '1', 1, NULL, '10:00';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A time without a plan', N'50422', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422, 1, 0));

/* A passenger who is not in the list */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE [operation].[CrudOperationPlans] @PlanDay = @PlanDay, @RowKeys = '1-1', @PlanCode = '0',
            @UserId = @User, @UserTerminal = 'T061', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A passenger who is not in the list', N'50404', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50404, 1, 0));

/* A day more than 45 days away */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE [operation].[CrudOperationPlans] @PlanDay = 20990615, @RowKeys = '1-1', @PlanCode = '0',
            @UserId = @User, @UserTerminal = 'T061', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A day more than 45 days away', N'50422 23263', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50422 AND @Message LIKE N'23263|%', 1, 0));

/* A code of seven characters */
SELECT @Error = 0, @Message = N'';
BEGIN TRANSACTION;
BEGIN TRY
    EXECUTE #T061Day @Day, @Port, @HotelA, @HotelB, @HotelC;
    EXECUTE #T061Plan @User, @Day, '1', 1, 'ABCDEFG';
END TRY
BEGIN CATCH
    SELECT @Error = ERROR_NUMBER(), @Message = LEFT(ERROR_MESSAGE(), 300);
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A code of seven characters', N'50400', CONCAT(@Error, N' ', @Message),
                        IIF(@Error = 50400, 1, 0));

/* ---------- Sonuç ---------- */
INSERT @Results VALUES (N'The entry is as it was before the test', @WasOpen,
                        ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                WHERE P.[Code] = 'TransferEntryOpen'), 0),
                        IIF(@WasOpen = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                               WHERE P.[Code] = 'TransferEntryOpen'), 0), 1, 0));

SELECT R.[TestNo], IIF(R.[Passed] = 1, 'PASS', 'FAIL') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

SELECT COUNT(*) AS [Tests], SUM(IIF(R.[Passed] = 1, 1, 0)) AS [Passed], SUM(IIF(R.[Passed] = 0, 1, 0)) AS [Failed]
FROM   @Results AS R;

IF EXISTS (SELECT 1 FROM @Results AS R WHERE R.[Passed] = 0)
    THROW 50001, N'T061 failed.', 1;
GO
