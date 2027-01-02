/* ============================================================================
   HappyVerse - SQL kabul testi T058: Tur transfer planı (Sql\154)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Giriş yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Deneme günü 15.06.2099'dur.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T058_transfer_plans.sql
   Kapsam:
     - Yetki : varlıklar Transferler formuna (10319) bağlıdır; bilinmeyen kullanıcı 403; giriş kapalıyken kayıt 422
     - Plan  : aynı kod günlük tur, farklı kod toplama + dağıtma; otelin bütün biletleri; yalnız saat; planı kaldırma
     - Görev : saat ve araç tipi yolcudan; elle verilen araç korunur; boşalan görev silinir, kilitli günde silinmez;
               araç seçilince taşıyıcı ve plaka; silinen görevin bileti plansız kalır
     - Kural : onaylı görev 422; başka günün bileti 400; iptal edilen bilet görevden düşer; gün kilidi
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
DECLARE @PlanTasks TABLE
(
    [TransferTaskID] nvarchar(400), [TypeID] nvarchar(400), [TypeName] nvarchar(400), [ExcursionID] nvarchar(400),
    [ExcursionName] nvarchar(400), [TourDate] nvarchar(400), [PlanCode] nvarchar(400), [TaskNo] nvarchar(400),
    [MainTaskNo] nvarchar(400), [StartTime] nvarchar(400), [EndTime] nvarchar(400), [VehicleTypeID] nvarchar(400),
    [VehicleTypeName] nvarchar(400), [VehicleID] nvarchar(400), [VehicleCode] nvarchar(400), [Plate] nvarchar(400),
    [CarrierID] nvarchar(400), [CarrierName] nvarchar(400), [DriverID] nvarchar(400), [DriverName] nvarchar(400),
    [GuideID] nvarchar(400), [GuideName] nvarchar(400), [TransferistID] nvarchar(400),
    [TransferistName] nvarchar(400), [Tickets] nvarchar(400), [Hotels] nvarchar(400), [Adult] nvarchar(400),
    [Child] nvarchar(400), [Infant] nvarchar(400), [TotalPax] nvarchar(400), [Seats] nvarchar(400),
    [FreeSeats] nvarchar(400), [HotelName] nvarchar(400), [RegionName] nvarchar(400), [MeetingPoint] nvarchar(400),
    [ReturnPoint] nvarchar(400), [TransferNotes] nvarchar(400), [InternalNotes] nvarchar(400),
    [IsApproved] nvarchar(400), [IsFinished] nvarchar(400), [RowVersion] nvarchar(400)
);
DECLARE @PlanDay TABLE
(
    [ExcursionID] nvarchar(400), [ExcursionName] nvarchar(400), [TourDate] nvarchar(400), [Tickets] nvarchar(400),
    [Unplanned] nvarchar(400), [Adult] nvarchar(400), [Child] nvarchar(400), [Infant] nvarchar(400),
    [TotalPax] nvarchar(400), [Tasks] nvarchar(400), [TourDayLockID] nvarchar(400), [IsLocked] nvarchar(400),
    [RowVersion] nvarchar(400), [EntryOpen] nvarchar(400)
);
DECLARE @PlanTickets TABLE
(
    [TicketSaleID] nvarchar(400), [TicketCode] nvarchar(400), [ExcursionID] nvarchar(400),
    [ExcursionName] nvarchar(400), [TourDate] nvarchar(400), [SoldDate] nvarchar(400), [HotelID] nvarchar(400),
    [HotelName] nvarchar(400), [RegionName] nvarchar(400), [SubRegionName] nvarchar(400),
    [OperatorCode] nvarchar(400), [Voucher] nvarchar(400), [RoomNumber] nvarchar(400), [ClientName] nvarchar(400),
    [Adult] nvarchar(400), [Child] nvarchar(400), [Infant] nvarchar(400), [TotalPax] nvarchar(400),
    [PickupTime] nvarchar(400), [PlanTime] nvarchar(400), [PickupCode] nvarchar(400), [DropCode] nvarchar(400),
    [PickupTaskID] nvarchar(400), [DropTaskID] nvarchar(400), [Notes] nvarchar(400)
);
DECLARE @PlanHotels TABLE
(
    [TicketSaleID] nvarchar(400), [TicketSaleIDs] nvarchar(400), [ExcursionID] nvarchar(400),
    [HotelID] nvarchar(400), [ExcursionName] nvarchar(400), [HotelName] nvarchar(400), [RegionName] nvarchar(400),
    [SubRegionName] nvarchar(400), [Tickets] nvarchar(400), [Adult] nvarchar(400), [Child] nvarchar(400),
    [Infant] nvarchar(400), [TotalPax] nvarchar(400), [PickupTime] nvarchar(400), [PlanTime] nvarchar(400),
    [PickupCode] nvarchar(400), [DropCode] nvarchar(400)
);
DECLARE @Error    int = 0;
DECLARE @WasOpen  int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                WHERE P.[Code] = 'TicketEntryOpen'), 0);
DECLARE @User     int;
DECLARE @Tour     int = (SELECT MIN(E.[ExcursionID]) FROM [common].[Excursions] AS E
                         WHERE E.[CategoryID] = 10402 AND E.[Active] = 1);
DECLARE @HotelID  int = (SELECT MIN(H.[HotelID]) FROM [common].[Hotels] AS H WHERE H.[Active] = 1);
DECLARE @Day      date = '20990615';
DECLARE @S1       int;
DECLARE @S2       int;
DECLARE @S3       int;
DECLARE @Task     int;
DECLARE @Others   varchar(100);
DECLARE @Type3    int = (SELECT TOP (1) O.[OperationID] FROM [operation].[Operations] AS O
                         WHERE  O.[Types] = 1633 AND O.[Level] = 1 AND O.[Status] = 1 AND O.[Active] = 1
                         AND    3 BETWEEN O.[Lines] AND O.[Order] ORDER BY O.[Order], O.[OperationID]);
DECLARE @Type8    int = (SELECT TOP (1) O.[OperationID] FROM [operation].[Operations] AS O
                         WHERE  O.[Types] = 1633 AND O.[Level] = 1 AND O.[Status] = 1 AND O.[Active] = 1
                         AND    8 BETWEEN O.[Lines] AND O.[Order] ORDER BY O.[Order], O.[OperationID]);
DECLARE @Vehicle  int = (SELECT TOP (1) V.[VehiclesID] FROM [operation].[Vehicles] AS V
                         WHERE V.[Active] = 1 AND V.[ProviderID] > 0 AND V.[Plate] <> '' ORDER BY V.[VehiclesID] DESC);
DECLARE @GuideID  int = (SELECT MIN(P.[PersonID]) FROM [operation].[Persons] AS P
                         WHERE P.[TypeID] = 10345 AND P.[Active] = 1);

SELECT TOP (1) @User = U.[UsersID]
FROM   [system].[Users] AS U
WHERE  U.[Active] = 1
AND    U.[Status] = 1
AND   ([system].[IsSuperUser](U.[UsersID]) = 1
       OR EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                  WHERE G.[Form] = 10319 AND G.[Grants] BETWEEN 10439 AND 10441))
ORDER BY U.[UsersID];
INSERT @Results VALUES (N'A user who may delete transfer tasks exists', N'user', @User, IIF(@User IS NULL, 0, 1));
INSERT @Results VALUES (N'A tour, a hotel, vehicle types and a vehicle exist', N'5 records',
                        CONCAT(@Tour, N' ', @HotelID, N' ', @Type3, N' ', @Type8, N' ', @Vehicle),
                        IIF(@Tour + @HotelID + @Type3 + @Type8 + @Vehicle > 0, 1, 0));

/* ---------- Eşleme, metinler, tutarlılık ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(', V.[Entity], N')'), N'10319', [system].[EntityFormID](V.[Entity], 0),
       IIF([system].[EntityFormID](V.[Entity], 0) = 10319, 1, 0)
FROM  (VALUES ('TransferTasks'), ('TicketPlans'), ('TourDayLocks')) AS V ([Entity]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES (N'Set Plan'), (N'Clear Plan'), (N'Lock Day'), (N'Unplanned')) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Tasks whose main task is deleted', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM   [excursion].[TransferTasks] AS T
WHERE  T.[Active] = 1
AND    T.[MainTaskID] IS NOT NULL
AND    NOT EXISTS (SELECT 1 FROM [excursion].[TransferTasks] AS M
                   WHERE M.[TransferTaskID] = T.[MainTaskID] AND M.[Active] = 1);

/* ---------- Yetki, giriş anahtarı, hatalı istek ---------- */
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTransferTasksList] @UserId = -1, @View = 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the tasks', N'50403', @Error,
                        IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTicketPlansList] @UserId = -1, @DateFrom = @Day;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the plans', N'50403', @Error,
                        IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourDayLocksList] @UserId = -1, @TourDate = @Day;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the tours of the day', N'50403', @Error,
                        IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTransferTasksList] @UserId = @User;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A task list without a date', N'50400', @Error,
                        IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = 0, @UserId = @User, @UserTerminal = 'T058',
                                          @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Invalid Request', N'50400', @Error,
                        IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = 0, @PickupCode = 'A', @UserId = @User,
                                          @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Saving is refused while the entry is closed', IIF(@WasOpen = 1, 50404, 50422), @Error,
                        IIF(@Error = IIF(@WasOpen = 1, 50404, 50422), 1, 0));

/* ---------- Plan ve görev ---------- */
/* Planning a hotel, its vehicle and its times */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @OtherSales = @Others, @PickupCode = 'a', @DropCode = '',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'One code makes one daily task', N'15804 A 6001 07:30 12:30', X.[V],
           IIF(X.[V] = N'15804 A 6001 07:30 12:30', 1, 0)
    FROM  (SELECT STRING_AGG(CONCAT(T.[TypeID], N' ', T.[PlanCode], N' ', T.[TaskNo], N' ', CONVERT(varchar(5),
           T.[StartTime]),
                          N' ', CONVERT(varchar(5), T.[EndTime])), N' | ') WITHIN GROUP (ORDER BY T.[TypeID],
                                 T.[PlanCode]) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    INSERT INTO @PlanTasks   EXECUTE [excursion].[GetTransferTasksList] @UserId = @User, @TourDate = @Day;
    INSERT INTO @PlanDay     EXECUTE [excursion].[GetTourDayLocksList] @UserId = @User, @TourDate = @Day;
    INSERT INTO @PlanTickets EXECUTE [excursion].[GetTicketPlansList] @UserId = @User, @DateFrom = @Day;
    INSERT INTO @PlanHotels  EXECUTE [excursion].[GetTicketPlansList] @UserId = @User, @DateFrom = @Day, @View = 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The infant is not in the totals: day, hotels, tickets, task', N'8 8 8 8', X.[V],
           IIF(X.[V] = N'8 8 8 8', 1, 0)
    FROM  (SELECT CONCAT((SELECT SUM(CONVERT(int, R.[TotalPax])) FROM @PlanDay AS R), N' ',
                         (SELECT SUM(CONVERT(int, R.[TotalPax])) FROM @PlanHotels AS R), N' ',
                         (SELECT SUM(CONVERT(int, R.[TotalPax])) FROM @PlanTickets AS R), N' ',
                         (SELECT SUM(CONVERT(int, R.[TotalPax])) FROM @PlanTasks AS R)) AS [V]) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'8 passengers choose the vehicle type', @Type8, X.[V], IIF(X.[V] = @Type8, 1, 0)
    FROM  (SELECT MAX(T.[VehicleTypeID]) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @StartTime = '06:00', @GuideID = @GuideID,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PlanTime = '08:45',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A later pick up keeps the start entered by hand', N'06:00', X.[V], IIF(X.[V] = N'06:00', 1, 0)
    FROM  (SELECT CONVERT(nvarchar(5), MAX(T.[StartTime])) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PlanTime = '08:00',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An earlier first pick up moves the start', N'07:00', X.[V], IIF(X.[V] = N'07:00', 1, 0)
    FROM  (SELECT CONVERT(nvarchar(5), MAX(T.[StartTime])) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @VehicleID = @Vehicle,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Choosing a vehicle fills its company and plate', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TransferTasks] AS T
                  INNER JOIN [operation].[Vehicles] AS V
                          ON  V.[VehiclesID] = T.[VehicleID]
                          AND V.[ProviderID] = T.[CarrierID]
                          AND V.[Plate] = T.[Plate]
                          AND V.[TypeID] = T.[VehicleTypeID]
           WHERE  T.[TransferTaskID] = @Task AND V.[VehiclesID] = @Vehicle) AS X;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PlanTime = '08:10',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A time change keeps the chosen vehicle', @Vehicle, X.[V], IIF(X.[V] = @Vehicle, 1, 0)
    FROM  (SELECT MAX(T.[VehicleID]) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S3, 
        @UserId = @User, @UserTerminal = 'T058', @Request = 'DELETE';
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S2, 
        @UserId = @User, @UserTerminal = 'T058', @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'3 passengers choose a smaller vehicle type', @Type3, X.[V], IIF(X.[V] = @Type3, 1, 0)
    FROM  (SELECT MAX(T.[VehicleTypeID]) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The guide stays on the task', @GuideID, X.[V], IIF(X.[V] = @GuideID, 1, 0)
    FROM  (SELECT MAX(T.[GuideID]) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, 
        @UserId = @User, @UserTerminal = 'T058', @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A task without passengers is deleted', 0, X.[V], IIF(X.[V] = 0, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Planning a hotel, its vehicle and its times', N'0', @Error, IIF(@Error = 0, 1, 0));
/* Different codes and moving a ticket */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @OtherSales = @Others, @PickupCode = 'A',
           @DropCode = 'B',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Two codes make a collection and a distribution task', N'15805 A | 15806 B', X.[V],
           IIF(X.[V] = N'15805 A | 15806 B', 1, 0)
    FROM  (SELECT STRING_AGG(CONCAT(T.[TypeID], N' ', T.[PlanCode]), N' | ') WITHIN GROUP (ORDER BY T.[TypeID],
           T.[PlanCode]) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The distribution belongs to the collection', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TransferTasks] AS T
                  INNER JOIN [excursion].[TransferTasks] AS M
                          ON M.[TransferTaskID] = T.[MainTaskID]
           WHERE  T.[TourDate] = @Day AND T.[TypeID] = 15806 AND M.[TypeID] = 15805) AS X;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S2, @DropCode = '',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An empty code removes one direction', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TicketPlanRows]() AS P
           WHERE  P.[TicketSaleID] = @S2 AND P.[PickupCode] = 'A' AND P.[DropTaskID] IS NULL) AS X;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S3, @PickupCode = 'C', @DropCode = 'C',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A ticket moved to another code opens its task', N'15804 C | 15805 A | 15806 B', X.[V],
           IIF(X.[V] = N'15804 C | 15805 A | 15806 B', 1, 0)
    FROM  (SELECT STRING_AGG(CONCAT(T.[TypeID], N' ', T.[PlanCode]), N' | ') WITHIN GROUP (ORDER BY T.[TypeID],
           T.[PlanCode]) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    UPDATE [excursion].[TicketSales] SET [Status] = 3 WHERE [TicketSaleID] = @S2;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A cancelled ticket leaves its task', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TicketPlanRows]() AS P
           WHERE  P.[TourDate] = @Day AND P.[PickupCode] = 'A') AS X;
    UPDATE [excursion].[TicketSales] SET [TourDate] = DATEADD(DAY, 1, @Day) WHERE [TicketSaleID] = @S1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A ticket moved to another day is unplanned', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TicketPlanRows]() AS P
           WHERE  P.[TicketSaleID] = @S1 AND P.[PickupTaskID] IS NULL AND P.[DropTaskID] IS NULL) AS X;
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[PlanCode] = 'C' AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Deleting a task leaves its ticket unplanned', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TicketPlans] AS P
           WHERE  P.[TicketSaleID] = @S3 AND P.[PickupTaskID] IS NULL AND P.[DropTaskID] IS NULL) AS X;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Different codes and moving a ticket', N'0', @Error, IIF(@Error = 0, 1, 0));
/* Locking the day */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    EXECUTE [excursion].[CrudTourDayLocks] @TourDayLockID = 0, @ExcursionID = @Tour, @TourDate = @Day, @IsLocked = 1,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'CREATE';
    EXECUTE [excursion].[CrudTourDayLocks] @TourDayLockID = 0, @ExcursionID = @Tour, @TourDate = @Day, @IsLocked = 1,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'CREATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The day has one lock', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TourDayLocks] AS L
           WHERE  L.[TourDate] = @Day AND L.[IsLocked] = 1 AND L.[Active] = 1) AS X;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, 
        @UserId = @User, @UserTerminal = 'T058', @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An empty task stays on a locked day', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    EXECUTE [excursion].[CrudTourDayLocks] @TourDayLockID = 0, @ExcursionID = @Tour, @TourDate = @Day, @IsLocked = 0,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'CREATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The lock can be removed', 0, X.[V], IIF(X.[V] = 0, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TourDayLocks] AS L
           WHERE  L.[TourDate] = @Day AND L.[IsLocked] = 1 AND L.[Active] = 1) AS X;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Locking the day', N'0', @Error, IIF(@Error = 0, 1, 0));
/* A task opened by hand is found by its code */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = 0, @TypeID = 15804, @ExcursionID = @Tour,
           @TourDate = @Day, @PlanCode = 'z',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'CREATE';
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'Z',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'No second task is opened', 1, X.[V], IIF(X.[V] = 1, 1, 0)
    FROM  (SELECT COUNT(*) AS [V]
           FROM   [excursion].[TransferTasks] AS T
           WHERE  T.[TourDate] = @Day AND T.[Active] = 1) AS X;
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A task opened by hand is found by its code', N'0', @Error, IIF(@Error = 0, 1, 0));

/* ---------- Reddedilenler ---------- */
/* Changing the plan of an approved task */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @IsApproved = 1,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S2, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Changing the plan of an approved task', N'50422', @Error, IIF(@Error = 50422 AND @Task > 0,
       1, 0));
/* Changing the fields of an approved task */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @IsApproved = 1,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @StartTime = '05:00',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Changing the fields of an approved task', N'50422', @Error,
       IIF(@Error = 50422 AND @Task > 0, 1, 0));
/* Deleting an approved task */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @IsApproved = 1,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'DELETE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Deleting an approved task', N'50422', @Error, IIF(@Error = 50422 AND @Task > 0, 1, 0));
/* An approval can be removed */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @IsApproved = 1,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @IsApproved = 0, @StartTime = '05:00',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An approval can be removed', N'0', @Error, IIF(@Error = 0, 1, 0));
/* Tickets of different days in one plan */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    UPDATE [excursion].[TicketSales] SET [TourDate] = DATEADD(DAY, 1, @Day) WHERE [TicketSaleID] = @S2;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @OtherSales = @Others, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Tickets of different days in one plan', N'50400', @Error, IIF(@Error = 50400, 1, 0));
/* A plan code longer than 6 characters */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'ABCDEFG',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A plan code longer than 6 characters', N'50400', @Error, IIF(@Error = 50400, 1, 0));
/* A time without a plan code */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PlanTime = '08:00',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A time without a plan code', N'50400', @Error, IIF(@Error = 50400, 1, 0));
/* A second task with the same code */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = 0, @TypeID = 15804, @ExcursionID = @Tour,
           @TourDate = @Day, @PlanCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A second task with the same code', N'50409', @Error, IIF(@Error = 50409 AND @Task > 0, 1, 0));
/* An old version of a task */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
    SELECT @Task = MIN(T.[TransferTaskID]) FROM [excursion].[TransferTasks] AS T
    WHERE  T.[TourDate] = @Day AND T.[Active] = 1;
    EXECUTE [excursion].[CrudTransferTasks] @TransferTaskID = @Task, @StartTime = '05:00', @RowVersion = 1,
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An old version of a task', N'50409', @Error, IIF(@Error = 50409 AND @Task > 0, 1, 0));
/* Planning a cancelled ticket */
SET @Error = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    -- İlk iki bilet 08:30'da (3 + 2 kişi ve bir bebek), üçüncüsü 09:00'da (3 kişi) alınır.
    INSERT INTO [excursion].[TicketSales]
           ([GuideID], [ExcursionID], [HotelID], [SoldDate], [TourDate], [SellingID], [PaymentID], [Adult], [Child],
            [Infant], [PickupTime])
    VALUES (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 1, 0, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 2, 0, 1, '08:30'),
           (@GuideID, @Tour, @HotelID, @Day, @Day, 14186, 16418, 3, 0, 0, '09:00');
    SELECT @S1 = MIN(S.[TicketSaleID]), @S3 = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S
    WHERE  S.[TourDate] = @Day;
    SELECT @S2 = @S1 + 1, @Others = CONCAT(@S1 + 1, ',', @S3);
    UPDATE [excursion].[TicketSales] SET [Status] = 3 WHERE [TicketSaleID] = @S1;
    EXECUTE [excursion].[CrudTicketPlans] @TicketSaleID = @S1, @PickupCode = 'A',
        @UserId = @User, @UserTerminal = 'T058', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Planning a cancelled ticket', N'50404', @Error, IIF(@Error = 50404, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], IIF(R.[Passed] = 1, 'PASS', 'FAIL') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

SELECT COUNT(*) AS [Tests], SUM(IIF(R.[Passed] = 1, 1, 0)) AS [Passed], SUM(IIF(R.[Passed] = 0, 1, 0)) AS [Failed]
FROM   @Results AS R;

IF EXISTS (SELECT 1 FROM @Results AS R WHERE R.[Passed] = 0)
    THROW 50001, N'T058 failed.', 1;
GO
