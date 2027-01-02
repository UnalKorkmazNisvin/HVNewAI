/* ============================================================================
   HappyVerse - Tur transfer planının eski sistemden aktarımı (HAPPYBOOKS.operation.Tasks ve excursion.Paxes ->
                [excursion]; 31.12.2026)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 154 çalışmış, biletler de
   aktarılmış ([excursion].[ImportOldTicketSales] @Apply = 1) olmalıdır.

   Kullanım : EXECUTE [excursion].[ImportOldTransferPlans];               -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [excursion].[ImportOldTransferPlans] @Apply = 1;    -- aktarır
              Eski veritabanı aynı sunucudadır; çalıştıran kullanıcının HAPPYBOOKS'ta okuma yetkisi olmalıdır.
   Yön      : tek yön, istendiği kadar yinelenir; her bilet aktarımından sonra yeniden çalıştırılır. Yalnızca değişen
              satır yazılır; eskide silinen görev burada da Active = 9 olur, kaldırılan plan boşalır.
   Kapsam   : turu bu sistemde olan günlük tur (15804), toplama (15805) ve dağıtma (15806) görevleri ve geçerli
              biletlerin planı. Havaalanı transferleri tur işi değildir. Gün kilitlerini bilet aktarımı (153) taşır.
   Yolcu    : eski görevde saklanan sayı taşınmaz; sayı biletlerden hesaplanır. Farklar uyarılardadır.
   Saat     : eski görevde boş bırakılan saat 00:00 durur; ilk alış 01:00 değilse boş aktarılır. Başlangıç günü tur
              gününden farklı olan görevin yalnızca saati taşınır (uyarı).
   Koruma   : 'TicketEntryOpen' = 1 ise çalışmaz (422); kaynakta görev yoksa ya da biletler aktarılmadıysa durur.
              Yalnızca eski numaralı kayıtlara (< 1.000.001) dokunur.
   Taşınmayan: kilometre, maliyet, sınıf ve ücretsiz / iptal işaretleri (tur görevlerinde hep boştur).
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) aktarılmayan planlar, nedeniyle
              3) gözden geçirilecek kayıtlar.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [excursion].[ImportOldTransferPlans]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID int         = 1000001;   -- yeni numaraların başlangıcı (152 ve 154, sequence'ler)
    DECLARE @Terminal   varchar(60) = 'IMPORT';
    DECLARE @Result     int;

    -- Tablo değişkenleri ROLLBACK'ten etkilenmez: denemede de sayılar raporlanır.
    DECLARE @Counts   TABLE ([No] int IDENTITY(1, 1), [Table] varchar(40), [Action] varchar(12), [Rows] int);
    DECLARE @Skipped  TABLE ([TicketSaleID] int, [OldPickupID] int, [OldDropID] int, [Reason] varchar(40));
    DECLARE @Warnings TABLE ([Kind] varchar(40), [ID] int, [Detail] nvarchar(200));

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'TicketEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Tour transfers are planned in this system now; the import is closed.';
    IF NOT EXISTS (SELECT 1 FROM [excursion].[TicketSales] AS S
                   WHERE S.[TicketSaleID] < @FirstNewID AND S.[Active] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Import the tour tickets first.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'excursion.tickets', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        /* ---------- Biletlerin planı (yolcu satırlarında durur; bir satışın yolcuları aynı plandadır) ---------- */
        SELECT S.[TicketSaleID], S.[ExcursionID], S.[TourDate], S.[Adult], S.[Child], S.[PickupTime],
               X.[PickupID] AS [OldPickupID], X.[DropID] AS [OldDropID], X.[IsMixed],
               X.[PickupID] AS [PickupTaskID], X.[DropID] AS [DropTaskID],
               NULLIF(X.[PlanTime], CONVERT(time(0), '00:00')) AS [PlanTime], CONVERT(varchar(40), NULL) AS [Reason]
        INTO   #Plans
        FROM   [excursion].[TicketSales] AS S
               INNER JOIN (SELECT P.[ExcursionsID], NULLIF(MAX(P.[PlanID]), 0) AS [PickupID],
                                  NULLIF(MAX(P.[DistID]), 0) AS [DropID],
                                  MIN(TRY_CONVERT(time(0), NULLIF(P.[PlanTime], ''))) AS [PlanTime],
                                  IIF(MIN(P.[PlanID]) <> MAX(P.[PlanID]) OR MIN(P.[DistID]) <> MAX(P.[DistID]), 1, 0)
                                      AS [IsMixed]
                           FROM   [HAPPYBOOKS].[excursion].[Paxes] AS P
                           WHERE  P.[Active] = 1
                           AND    P.[Status] = 1
                           GROUP BY P.[ExcursionsID]) AS X
                       ON X.[ExcursionsID] = S.[TicketSaleID]
        WHERE  S.[TicketSaleID] < @FirstNewID
        AND    S.[Active] = 1
        AND    S.[Status] = 1
        AND    ISNULL(X.[PickupID], X.[DropID]) IS NOT NULL;
        CREATE UNIQUE CLUSTERED INDEX [IX_Plans] ON #Plans ([TicketSaleID]);

        /* ---------- Görevler ---------- */
        SELECT O.[TaskID] AS [TransferTaskID], O.[TypeID], O.[ExcursionID], O.[Date] AS [TourDate],
               UPPER(LTRIM(RTRIM(ISNULL(O.[PlanCode], '')))) COLLATE DATABASE_DEFAULT AS [PlanCode],
               CONVERT(int, O.[TaskOrder]) AS [TaskNo],
               NULLIF(NULLIF(O.[MainTaskID], O.[TaskID]), 0) AS [MainTaskID],
               CONVERT(time(0), O.[TimePlanned]) AS [StartTime], CONVERT(time(0), O.[TimeFinished]) AS [EndTime],
               CONVERT(time(0), NULL) AS [FirstTime], CONVERT(int, NULL) AS [SuggestedTypeID],
               NULLIF(O.[VehicleTypeID], 0) AS [VehicleTypeID], NULLIF(O.[VehicleID], 0) AS [VehicleID],
               NULLIF(O.[CarrierID], 0) AS [CarrierID],
               ISNULL(O.[PlateCode], '') COLLATE DATABASE_DEFAULT AS [Plate], NULLIF(O.[DriverID], 0) AS [DriverID],
               NULLIF(O.[GuideID], 0) AS [GuideID], NULLIF(O.[TransferistID], 0) AS [TransferistID],
               ISNULL(O.[MeetingPoint], N'') COLLATE DATABASE_DEFAULT AS [MeetingPoint],
               ISNULL(O.[ReturnPoint], N'') COLLATE DATABASE_DEFAULT AS [ReturnPoint],
               -- Eski ekran notu bazen {"TransferNotes": "...", "TransferExtra": "..."} olarak saklar.
               ISNULL(IIF(ISJSON(O.[TransferNotes]) = 1 AND LEFT(LTRIM(O.[TransferNotes]), 1) = N'{',
                          CONVERT(nvarchar(540), JSON_VALUE(O.[TransferNotes], '$.TransferNotes')),
                          O.[TransferNotes]), N'') COLLATE DATABASE_DEFAULT AS [TransferNotes],
               ISNULL(O.[InternalNotes], N'') COLLATE DATABASE_DEFAULT AS [InternalNotes],
               CONVERT(bit, IIF(O.[Approved] = 1, 1, 0)) AS [IsApproved],
               CONVERT(bit, IIF(O.[Finished] = 1, 1, 0)) AS [IsFinished],
               IIF(CONVERT(date, O.[TimePlanned]) NOT BETWEEN DATEADD(DAY, -1, O.[Date]) AND O.[Date], 1, 0)
                   AS [OtherDay], CONVERT(int, O.[Adult]) + O.[Child] AS [OldPax], 0 AS [Pax]
        INTO   #Tasks
        FROM   [HAPPYBOOKS].[operation].[Tasks] AS O
               INNER JOIN [common].[Excursions] AS E
                       ON E.[ExcursionID] = O.[ExcursionID]
        WHERE  O.[TypeID] IN (15804, 15805, 15806)
        AND    O.[Active] = 1
        AND    O.[TaskID] < @FirstNewID;
        CREATE UNIQUE CLUSTERED INDEX [IX_Tasks] ON #Tasks ([TransferTaskID]);

        IF NOT EXISTS (SELECT 1 FROM #Tasks)
            EXECUTE [system].[RaiseError] 422, 0, N'The old system has no tour transfers. Nothing was imported.';

        UPDATE T
        SET    [MainTaskID] = NULL
        FROM   #Tasks AS T
        WHERE  T.[MainTaskID] IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM #Tasks AS M WHERE M.[TransferTaskID] = T.[MainTaskID]);

        /* ---------- Görevi silinmiş ya da turu, günü satışınkinden farklı olan plan taşınmaz ---------- */
        UPDATE P
        SET    [PickupTaskID] = A.[TransferTaskID], [DropTaskID] = D.[TransferTaskID],
               [Reason] = CASE WHEN (P.[OldPickupID] IS NULL OR A.[TransferTaskID] IS NOT NULL)
                                    AND (P.[OldDropID] IS NULL OR D.[TransferTaskID] IS NOT NULL) THEN NULL
                               WHEN EXISTS (SELECT 1 FROM #Tasks AS T
                                            WHERE T.[TransferTaskID] IN (P.[OldPickupID], P.[OldDropID])
                                            AND  (T.[ExcursionID] <> P.[ExcursionID] OR T.[TourDate] <> P.[TourDate]))
                                    THEN 'TaskOfAnotherTourOrDay'
                               ELSE 'TaskDeleted' END
        FROM   #Plans AS P
               LEFT JOIN #Tasks AS A
                      ON  A.[TransferTaskID] = P.[OldPickupID]
                      AND A.[ExcursionID] = P.[ExcursionID]
                      AND A.[TourDate] = P.[TourDate]
               LEFT JOIN #Tasks AS D
                      ON  D.[TransferTaskID] = P.[OldDropID]
                      AND D.[ExcursionID] = P.[ExcursionID]
                      AND D.[TourDate] = P.[TourDate];

        INSERT INTO @Skipped ([TicketSaleID], [OldPickupID], [OldDropID], [Reason])
        SELECT P.[TicketSaleID], P.[OldPickupID], P.[OldDropID], P.[Reason] FROM #Plans AS P
        WHERE  P.[Reason] IS NOT NULL;

        INSERT INTO @Warnings ([Kind], [ID], [Detail])
        SELECT 'MixedPlan', P.[TicketSaleID], N'The passengers of the ticket have different plans; one was imported.'
        FROM   #Plans AS P
        WHERE  P.[IsMixed] = 1;

        DELETE FROM #Plans WHERE ISNULL([PickupTaskID], [DropTaskID]) IS NULL;

        /* ---------- Görevin yolcusu, ilk alışı ve bunların gösterdiği araç tipi ---------- */
        UPDATE T
        SET    [Pax] = X.[Pax], [FirstTime] = X.[FirstTime],
               [SuggestedTypeID] = (SELECT TOP (1) O.[OperationID]
                                    FROM   [operation].[Operations] AS O
                                    WHERE  O.[Types] = 1633
                                    AND    O.[Level] = 1
                                    AND    O.[Status] = 1
                                    AND    O.[Active] = 1
                                    AND    X.[Pax] BETWEEN O.[Lines] AND O.[Order]
                                    ORDER BY O.[Order], O.[OperationID])
        FROM   #Tasks AS T
               INNER JOIN (SELECT V.[ID], SUM(CONVERT(int, P.[Adult]) + P.[Child]) AS [Pax],
                                  MIN(ISNULL(P.[PlanTime], P.[PickupTime])) AS [FirstTime]
                           FROM   #Plans AS P
                                  CROSS APPLY (SELECT P.[PickupTaskID] AS [ID]
                                               UNION
                                               SELECT P.[DropTaskID]) AS V
                           WHERE  V.[ID] IS NOT NULL
                           GROUP BY V.[ID]) AS X
                       ON X.[ID] = T.[TransferTaskID];

        UPDATE #Tasks
        SET    [StartTime] = NULL, [EndTime] = NULLIF([EndTime], '00:00')
        WHERE  [StartTime] = '00:00'
        AND    ISNULL([FirstTime], '00:00') <> '01:00';

        /* ---------- Silinen görevler ve değişenler (plan, göreve bağlı olduğundan görevlerden sonra yazılır) ------ */
        UPDATE T
        SET    [TypeID] = S.[TypeID], [ExcursionID] = S.[ExcursionID], [TourDate] = S.[TourDate],
               [PlanCode] = S.[PlanCode], [TaskNo] = S.[TaskNo], [MainTaskID] = S.[MainTaskID],
               [StartTime] = S.[StartTime], [EndTime] = S.[EndTime], [FirstTime] = S.[FirstTime],
               [SuggestedTypeID] = S.[SuggestedTypeID], [VehicleTypeID] = S.[VehicleTypeID],
               [VehicleID] = S.[VehicleID], [CarrierID] = S.[CarrierID], [Plate] = S.[Plate],
               [DriverID] = S.[DriverID], [GuideID] = S.[GuideID], [TransferistID] = S.[TransferistID],
               [MeetingPoint] = S.[MeetingPoint], [ReturnPoint] = S.[ReturnPoint],
               [TransferNotes] = S.[TransferNotes], [InternalNotes] = S.[InternalNotes],
               [IsApproved] = S.[IsApproved], [IsFinished] = S.[IsFinished], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TransferTasks] AS T
               INNER JOIN #Tasks AS S
                       ON S.[TransferTaskID] = T.[TransferTaskID]
        WHERE  NOT EXISTS (SELECT T.[TypeID], T.[ExcursionID], T.[TourDate], T.[PlanCode], T.[TaskNo],
                                  T.[MainTaskID], T.[StartTime], T.[EndTime], T.[FirstTime], T.[SuggestedTypeID],
                                  T.[VehicleTypeID], T.[VehicleID], T.[CarrierID], T.[Plate], T.[DriverID],
                                  T.[GuideID], T.[TransferistID], T.[MeetingPoint], T.[ReturnPoint],
                                  T.[TransferNotes], T.[InternalNotes], T.[IsApproved], T.[IsFinished], T.[Active]
                           INTERSECT
                           SELECT S.[TypeID], S.[ExcursionID], S.[TourDate], S.[PlanCode], S.[TaskNo],
                                  S.[MainTaskID], S.[StartTime], S.[EndTime], S.[FirstTime], S.[SuggestedTypeID],
                                  S.[VehicleTypeID], S.[VehicleID], S.[CarrierID], S.[Plate], S.[DriverID],
                                  S.[GuideID], S.[TransferistID], S.[MeetingPoint], S.[ReturnPoint],
                                  S.[TransferNotes], S.[InternalNotes], S.[IsApproved], S.[IsFinished], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TransferTasks', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TransferTasks]
               ([TransferTaskID], [TypeID], [ExcursionID], [TourDate], [PlanCode], [TaskNo], [MainTaskID],
                [StartTime], [EndTime], [FirstTime], [SuggestedTypeID], [VehicleTypeID], [VehicleID], [CarrierID],
                [Plate], [DriverID], [GuideID], [TransferistID], [MeetingPoint], [ReturnPoint], [TransferNotes],
                [InternalNotes], [IsApproved], [IsFinished], [CreatedTerminal])
        SELECT S.[TransferTaskID], S.[TypeID], S.[ExcursionID], S.[TourDate], S.[PlanCode], S.[TaskNo],
               S.[MainTaskID], S.[StartTime], S.[EndTime], S.[FirstTime], S.[SuggestedTypeID], S.[VehicleTypeID],
               S.[VehicleID], S.[CarrierID], S.[Plate], S.[DriverID], S.[GuideID], S.[TransferistID],
               S.[MeetingPoint], S.[ReturnPoint], S.[TransferNotes], S.[InternalNotes], S.[IsApproved],
               S.[IsFinished], @Terminal
        FROM   #Tasks AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TransferTasks] AS T
                           WHERE T.[TransferTaskID] = S.[TransferTaskID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TransferTasks', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [PickupTaskID] = S.[PickupTaskID], [DropTaskID] = S.[DropTaskID], [PlanTime] = S.[PlanTime],
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketPlans] AS T
               INNER JOIN #Plans AS S
                       ON S.[TicketSaleID] = T.[TicketSaleID]
        WHERE  NOT EXISTS (SELECT T.[PickupTaskID], T.[DropTaskID], T.[PlanTime]
                           INTERSECT
                           SELECT S.[PickupTaskID], S.[DropTaskID], S.[PlanTime]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketPlans', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TicketPlans]
               ([TicketSaleID], [PickupTaskID], [DropTaskID], [PlanTime], [CreatedTerminal])
        SELECT S.[TicketSaleID], S.[PickupTaskID], S.[DropTaskID], S.[PlanTime], @Terminal
        FROM   #Plans AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TicketPlans] AS T
                           WHERE T.[TicketSaleID] = S.[TicketSaleID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketPlans', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [PickupTaskID] = NULL, [DropTaskID] = NULL, [PlanTime] = NULL, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketPlans] AS T
        WHERE  T.[TicketSaleID] < @FirstNewID
        AND    ISNULL(T.[PickupTaskID], T.[DropTaskID]) IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM #Plans AS S WHERE S.[TicketSaleID] = T.[TicketSaleID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketPlans', 'Cleared', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TransferTasks] AS T
        WHERE  T.[Active] = 1
        AND    T.[TransferTaskID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Tasks AS S WHERE S.[TransferTaskID] = T.[TransferTaskID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TransferTasks', 'Deleted', @@ROWCOUNT);

        /* ---------- Gözden geçirilecekler ---------- */
        INSERT INTO @Warnings ([Kind], [ID], [Detail])
        SELECT 'NoPassengers', T.[TransferTaskID],
               CONCAT(N'The task has no valid ticket; the old system shows ', T.[OldPax], N' passengers.')
        FROM   #Tasks AS T
        WHERE  T.[Pax] = 0
        UNION ALL
        SELECT 'PassengersDiffer', T.[TransferTaskID],
               CONCAT(N'The old system shows ', T.[OldPax], N' passengers, the tickets have ', T.[Pax], N'.')
        FROM   #Tasks AS T
        WHERE  T.[Pax] > 0
        AND    T.[Pax] <> T.[OldPax]
        UNION ALL
        SELECT 'OtherStartDay', T.[TransferTaskID],
               N'The old start date is not the tour date; only the time was imported.'
        FROM   #Tasks AS T
        WHERE  T.[OtherDay] = 1
        UNION ALL
        SELECT 'NoPlanCode', T.[TransferTaskID], N'The task has no plan code.'
        FROM   #Tasks AS T
        WHERE  T.[PlanCode] = ''
        UNION ALL
        SELECT 'RepeatedPlanCode', MIN(T.[TransferTaskID]),
               CONCAT(COUNT(*), N' tasks of the tour have the plan code ', T.[PlanCode], N' on ',
                      CONVERT(varchar(10), T.[TourDate], 23), N'.')
        FROM   #Tasks AS T
        WHERE  T.[PlanCode] <> ''
        GROUP BY T.[ExcursionID], T.[TourDate], T.[TypeID], T.[PlanCode]
        HAVING COUNT(*) > 1
        UNION ALL
        SELECT 'TourMissing', 0, CONCAT(X.[Rows], N' task(s) not imported: their tour is not in this system (',
                                        CONVERT(varchar(10), X.[First], 23), N' - ', CONVERT(varchar(10), X.[Last], 23),
                                        N').')
        FROM  (SELECT COUNT(*) AS [Rows], MIN(O.[Date]) AS [First], MAX(O.[Date]) AS [Last]
               FROM   [HAPPYBOOKS].[operation].[Tasks] AS O
               WHERE  O.[TypeID] IN (15804, 15805, 15806)
               AND    O.[Active] = 1
               AND    NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                                  WHERE E.[ExcursionID] = O.[ExcursionID])) AS X
        WHERE  X.[Rows] > 0;

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT S.[TicketSaleID], S.[OldPickupID], S.[OldDropID], S.[Reason]
        FROM   @Skipped AS S
        ORDER BY S.[Reason], S.[TicketSaleID];

        SELECT W.[Kind], W.[ID], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[ID];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
