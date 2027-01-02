/* ============================================================================
   HappyVerse - Transfer planının eski sistemden aktarımı (HAPPYBOOKS.operation.Tasks ve books.Moves ->
                [operation].[TransferTasks] ve [operation].[GuestTransfers]; 01.01.2027)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 157 çalışmış, rezervasyonlar da
   aktarılmış ([booking].[ImportOldBookings] @Apply = 1, 128) olmalıdır.

   Kullanım : EXECUTE [operation].[ImportOldTransfers];               -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [operation].[ImportOldTransfers] @Apply = 1;    -- aktarır
              Eski veritabanı aynı sunucudadır; çalıştıran kullanıcının HAPPYBOOKS'ta okuma yetkisi olmalıdır.
   Yön      : tek yön, istendiği kadar yinelenir; her rezervasyon aktarımından sonra yeniden çalıştırılır. Yalnızca
              değişen satır yazılır; eskide silinen kayıt burada da Active = 9 olur.
   Kapsam   : @FirstDate'ten (rezervasyonlarla aynı: 01.01.2025) sonraki geliş, dönüş ve ara transfer görevleri ile
              yolcu transferleri. Tur görevlerini 155 taşır.
   Yolcu    : eski satır (Moves) uçuş ve yolcu başına birdir; 2025'teki birkaç yüz yinelenmiş satırdan planlı olan,
              sonra en yenisi alınır. Görevde saklanan kişi sayısı taşınmaz, yolculardan sayılır.
   Saat     : görevin başlangıcı ve bitişi uçuş gününden bir günden fazla uzaksa boş bırakılır (2025'te 50 görev).
   Alış saati: eskide saat girilmemişse '00:00' yazar; gece yarısını kapsayan bir görevde değilse boş alınır.
   Alt bölge: görevin otelinin alt bölgesidir, yoksa görevde yazılı olan (UETDS bildiriminin il ve ilçesi bundandır).
   Koruma   : 'TransferEntryOpen' = 1 ise çalışmaz (422); kaynakta görev yoksa ya da rezervasyonlar aktarılmadıysa
              durur. Yalnızca eski numaralı kayıtlara (< 2.000.000.001) dokunur.
   Silinmiş : eskide transferi silinmiş ya da geçersiz yolcu Active = 9 satırıyla gelir; planlamada görünmez.
   Taşınmayan: ek transfer hizmetleri (eski tanım numaraları bu sistemde yok), maliyet ve satış tutarları, alındı /
              bırakıldı işaretleri (2026'da kullanılmamış).
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) gözden geçirilecekler, yıl başına sayıyla
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [operation].[ImportOldTransfers]
(
    @Apply     bit  = 0,
    @FirstDate date = '20250101'
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID int         = 2000000001;   -- yeni numaraların başlangıcı (127 ve 157, sequence'ler)
    DECLARE @Terminal   varchar(60) = 'IMPORT';
    DECLARE @Result     int;

    -- Tablo değişkenleri ROLLBACK'ten etkilenmez: denemede de sayılar raporlanır.
    DECLARE @Counts   TABLE ([No] int IDENTITY(1, 1), [Table] varchar(40), [Action] varchar(12), [Rows] int);
    DECLARE @Warnings TABLE ([Kind] varchar(40), [Year] int, [Rows] int, [Example] int, [Detail] nvarchar(200));

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'TransferEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Transfers are planned in this system now; the import is closed.';
    IF NOT EXISTS (SELECT 1 FROM [booking].[BookingFlights] AS F
                   WHERE F.[BookingFlightID] < @FirstNewID AND F.[Active] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Import the bookings first.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'operation.transfers', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        /* ---------- Görevler ---------- */
        SELECT O.[TaskID] AS [TransferTaskID], O.[TypeID], O.[Date] AS [TaskDate],
               UPPER(LTRIM(RTRIM(ISNULL(O.[PlanCode], '')))) COLLATE DATABASE_DEFAULT AS [PlanCode],
               CONVERT(int, O.[TaskOrder]) AS [TaskNo],
               NULLIF(NULLIF(O.[MainTaskID], O.[TaskID]), 0) AS [MainTaskID],
               IIF(DATEDIFF(DAY, O.[Date], O.[TimePlanned]) BETWEEN -1 AND 1, CONVERT(datetime2(0), O.[TimePlanned]),
                   NULL) AS [StartAt],
               IIF(DATEDIFF(DAY, O.[Date], O.[TimeFinished]) BETWEEN -1 AND 1, CONVERT(datetime2(0), O.[TimeFinished]),
                   NULL) AS [EndAt],
               IIF(O.[AirportID] > 0, O.[AirportID], NULL) AS [AirportID],
               IIF(O.[TerminalID] > 0, O.[TerminalID], NULL) AS [TerminalID],
               IIF(O.[RouteID] > 0, O.[RouteID], NULL) AS [RouteID],
               IIF(O.[RegionID] > 0, O.[RegionID], NULL) AS [RegionID],
               COALESCE(HG.[GeographicID], IIF(O.[SubRegionID] > 0, O.[SubRegionID], NULL)) AS [SubRegionID],
               IIF(O.[ClassID] > 0, O.[ClassID], NULL) AS [ClassID],
               IIF(O.[VehicleTypeID] > 0, O.[VehicleTypeID], NULL) AS [VehicleTypeID],
               IIF(O.[VehicleID] > 0, O.[VehicleID], NULL) AS [VehicleID],
               IIF(O.[CarrierID] > 0, O.[CarrierID], NULL) AS [CarrierID],
               ISNULL(O.[PlateCode], '') COLLATE DATABASE_DEFAULT AS [Plate],
               IIF(O.[DriverID] > 0, O.[DriverID], NULL) AS [DriverID],
               IIF(O.[GuideID] > 0, O.[GuideID], NULL) AS [GuideID],
               IIF(O.[TransferistID] > 0, O.[TransferistID], NULL) AS [TransferistID],
               CONVERT(decimal(9, 2), NULLIF(O.[Kilometer], 0)) AS [Kilometer],
               ISNULL(O.[MeetingPoint], N'') COLLATE DATABASE_DEFAULT AS [MeetingPoint],
               ISNULL(O.[ReturnPoint], N'') COLLATE DATABASE_DEFAULT AS [ReturnPoint],
               -- Eski ekran notu bazen {"TransferNotes": "...", "TransferExtra": "..."} olarak saklar.
               ISNULL(IIF(ISJSON(O.[TransferNotes]) = 1 AND LEFT(LTRIM(O.[TransferNotes]), 1) = N'{',
                          CONVERT(nvarchar(540), CONCAT_WS(N' / ',
                              NULLIF(JSON_VALUE(O.[TransferNotes], '$.TransferNotes'), N''),
                              NULLIF(JSON_VALUE(O.[TransferNotes], '$.TransferExtra'), N''))),
                          O.[TransferNotes]), N'') COLLATE DATABASE_DEFAULT AS [TransferNotes],
               ISNULL(O.[InternalNotes], N'') COLLATE DATABASE_DEFAULT AS [InternalNotes],
               CONVERT(bit, IIF(O.[Approved] = 1, 1, 0)) AS [IsApproved],
               CONVERT(bit, IIF(O.[Finished] = 1, 1, 0)) AS [IsFinished],
               NULLIF(LEFT(LTRIM(RTRIM(O.[ReferenceCode])), 20), '') COLLATE DATABASE_DEFAULT AS [UetdsNo],
               IIF(DATEDIFF(DAY, O.[Date], O.[TimePlanned]) BETWEEN -1 AND 1
                   AND DATEDIFF(DAY, O.[Date], O.[TimeFinished]) BETWEEN -1 AND 1, 0, 1) AS [OtherDay],
               CONVERT(int, O.[Adult]) + O.[Child] + O.[Infant] AS [OldPax]
        INTO   #Tasks
        FROM   [HAPPYBOOKS].[operation].[Tasks] AS O
               LEFT JOIN [common].[Hotels] AS TH
                      ON TH.[HotelID] = O.[HotelID]
               LEFT JOIN [system].[Geographics] AS HG
                      ON HG.[GeographicID] = TH.[SubRegionID]
        WHERE  O.[TypeID] IN (15801, 15802, 15803)
        AND    O.[Active] = 1
        AND    O.[Date] >= @FirstDate
        AND    O.[TaskID] < @FirstNewID;
        CREATE UNIQUE CLUSTERED INDEX [IX_Tasks] ON #Tasks ([TransferTaskID]);

        IF NOT EXISTS (SELECT 1 FROM #Tasks)
            EXECUTE [system].[RaiseError] 422, 0, N'The old system has no transfers. Nothing was imported.';

        UPDATE T
        SET    [MainTaskID] = NULL
        FROM   #Tasks AS T
        WHERE  T.[MainTaskID] IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM #Tasks AS M WHERE M.[TransferTaskID] = T.[MainTaskID]);

        /* ---------- Yolcular: uçuşu ve kendisi bu sistemde olanlar ---------- */
        SELECT M.[MovesID] AS [GuestTransferID], F.[BookingID], G.[BookingGuestID], F.[BookingFlightID], M.[Date],
               H.[HotelID], M.[HotelID] AS [OldHotelID], IIF(M.[ClassID] > 0, M.[ClassID], NULL) AS [ClassID],
               T.[TransferTaskID], IIF(M.[PlanID] > 0, M.[PlanID], NULL) AS [OldTaskID],
               TRY_CONVERT(time(0), NULLIF(LTRIM(RTRIM(M.[PlanTime])), '')) AS [PlanTime],
               ISNULL(M.[Notes], N'') COLLATE DATABASE_DEFAULT AS [Notes],
               IIF(F.[BookingFlightID] IS NULL OR G.[BookingGuestID] IS NULL, 1, 0) AS [IsMissing],
               ROW_NUMBER() OVER (PARTITION BY M.[FlightsID], M.[ClientID]
                                  ORDER BY IIF(T.[TransferTaskID] IS NULL, 1, 0), M.[MovesID] DESC) AS [No]
        INTO   #Guests
        FROM   [HAPPYBOOKS].[books].[Moves] AS M
               LEFT JOIN [booking].[BookingFlights] AS F
                      ON  F.[BookingFlightID] = M.[FlightsID]
                      AND F.[Active] = 1
               LEFT JOIN [booking].[BookingGuests] AS G
                      ON  G.[BookingGuestID] = M.[ClientID]
                      AND G.[BookingID] = F.[BookingID]
                      AND G.[Active] = 1
               LEFT JOIN [common].[Hotels] AS H
                      ON H.[HotelID] = M.[HotelID]
               LEFT JOIN #Tasks AS T
                      ON T.[TransferTaskID] = M.[PlanID]
        WHERE  M.[IsActive] = 1
        AND    M.[Status] = 1
        AND    M.[Direction] IN (1, 2)
        AND    M.[Date] >= @FirstDate
        AND    M.[MovesID] < @FirstNewID;

        -- Eskide girilmemiş saat '00:00'dır; gece yarısı yalnızca onu kapsayan görevde gerçek saattir.
        UPDATE S
        SET    [PlanTime] = NULL
        FROM   #Guests AS S
        WHERE  S.[PlanTime] = '00:00'
        AND    NOT EXISTS (SELECT 1 FROM #Tasks AS T
                           WHERE  T.[TransferTaskID] = S.[TransferTaskID]
                           AND   (CONVERT(date, T.[EndAt]) > CONVERT(date, T.[StartAt])
                                  OR CONVERT(time(0), T.[StartAt]) = '00:00'));

        /* ---------- Gözden geçirilecekler (silinmeden önce sayılır) ---------- */
        INSERT INTO @Warnings ([Kind], [Year], [Rows], [Example], [Detail])
        SELECT 'BookingMissing', YEAR(S.[Date]), COUNT(*), MAX(S.[GuestTransferID]),
               N'The flight or the passenger is not in this system; import the bookings again. Example: old move.'
        FROM   #Guests AS S
        WHERE  S.[IsMissing] = 1
        GROUP BY YEAR(S.[Date])
        UNION ALL
        SELECT 'RepeatedMove', YEAR(S.[Date]), COUNT(*), MAX(S.[GuestTransferID]),
               N'The passenger has more than one transfer for the flight; one was imported. Example: old move.'
        FROM   #Guests AS S
        WHERE  S.[IsMissing] = 0
        AND    S.[No] > 1
        GROUP BY YEAR(S.[Date])
        UNION ALL
        SELECT 'TaskDeleted', YEAR(S.[Date]), COUNT(*), MAX(S.[OldTaskID]),
               N'The task of the passenger no longer exists; the passenger is unplanned. Example: old task.'
        FROM   #Guests AS S
        WHERE  S.[IsMissing] = 0
        AND    S.[No] = 1
        AND    S.[OldTaskID] IS NOT NULL
        AND    S.[TransferTaskID] IS NULL
        GROUP BY YEAR(S.[Date])
        UNION ALL
        SELECT 'HotelMissing', YEAR(S.[Date]), COUNT(*), MAX(S.[OldHotelID]),
               N'The hotel has no card in this system; it was left empty. Example: old hotel.'
        FROM   #Guests AS S
        WHERE  S.[IsMissing] = 0
        AND    S.[No] = 1
        AND    S.[HotelID] IS NULL
        GROUP BY YEAR(S.[Date])
        UNION ALL
        SELECT 'OtherDay', YEAR(T.[TaskDate]), COUNT(*), MAX(T.[TransferTaskID]),
               N'The time of the task is more than one day away from its date; it was left empty. Example: task.'
        FROM   #Tasks AS T
        WHERE  T.[OtherDay] = 1
        GROUP BY YEAR(T.[TaskDate]);

        DELETE FROM #Guests WHERE [IsMissing] = 1 OR [No] > 1;

        /* ---------- Ara transferler: eskide FlightsID çıkılan, HotelsID gidilen konaklamadır ---------- */
        ALTER TABLE #Guests ADD [TransferDate] date NULL, [TargetHotelID] int NULL, [IsHidden] bit NULL;

        INSERT INTO #Guests
               ([GuestTransferID], [BookingID], [BookingGuestID], [Date], [HotelID], [OldHotelID], [ClassID],
                [TransferTaskID], [OldTaskID], [PlanTime], [Notes], [IsMissing], [No], [TransferDate],
                [TargetHotelID])
        SELECT X.[MovesID], X.[BookingID], X.[BookingGuestID], X.[Date], X.[HotelID], X.[HotelID], X.[ClassID],
               X.[TransferTaskID], X.[TransferTaskID], NULLIF(X.[PlanTime], '00:00'), X.[Notes], 0, 1, X.[Date],
               X.[TargetHotelID]
        FROM  (SELECT M.[MovesID], G.[BookingID], G.[BookingGuestID], M.[Date], HF.[HotelID],
                      HT.[HotelID] AS [TargetHotelID], IIF(M.[ClassID] > 0, M.[ClassID], NULL) AS [ClassID],
                      T.[TransferTaskID], TRY_CONVERT(time(0), NULLIF(LTRIM(RTRIM(M.[PlanTime])), '')) AS [PlanTime],
                      ISNULL(M.[Notes], N'') COLLATE DATABASE_DEFAULT AS [Notes],
                      ROW_NUMBER() OVER (PARTITION BY M.[ClientID], M.[Date], HF.[HotelID]
                                         ORDER BY IIF(T.[TransferTaskID] IS NULL, 1, 0), M.[MovesID] DESC) AS [No]
               FROM   [HAPPYBOOKS].[books].[Moves] AS M
                      INNER JOIN [booking].[BookingGuests] AS G
                              ON  G.[BookingGuestID] = M.[ClientID]
                              AND G.[BookingID] = M.[BookingID]
                              AND G.[Active] = 1
                      INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS OF1
                              ON  OF1.[HotelsID] = M.[FlightsID]
                              AND OF1.[BookingID] = M.[BookingID]
                      INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS OT1
                              ON  OT1.[HotelsID] = M.[HotelsID]
                              AND OT1.[BookingID] = M.[BookingID]
                      INNER JOIN [common].[Hotels] AS HF
                              ON HF.[HotelID] = OF1.[HotelID]
                      INNER JOIN [common].[Hotels] AS HT
                              ON HT.[HotelID] = OT1.[HotelID]
                      LEFT JOIN #Tasks AS T
                             ON T.[TransferTaskID] = M.[PlanID]
               WHERE  M.[IsActive] = 1
               AND    M.[Status] = 1
               AND    M.[Direction] = 3
               AND    M.[Date] >= @FirstDate
               AND    M.[MovesID] < @FirstNewID) AS X
        WHERE  X.[No] = 1;

        /* ---------- Transferi silinmiş yolcular: yalnızca geçerli transferi olmayanlar ---------- */
        INSERT INTO #Guests
               ([GuestTransferID], [BookingID], [BookingGuestID], [BookingFlightID], [Date], [HotelID], [OldHotelID],
                [ClassID], [Notes], [IsMissing], [No], [IsHidden])
        SELECT X.[MovesID], X.[BookingID], X.[BookingGuestID], X.[BookingFlightID], X.[Date], X.[HotelID],
               X.[OldHotelID], X.[ClassID], N'', 0, 1, 1
        FROM  (SELECT M.[MovesID], F.[BookingID], G.[BookingGuestID], F.[BookingFlightID], M.[Date], H.[HotelID],
                      M.[HotelID] AS [OldHotelID], IIF(M.[ClassID] > 0, M.[ClassID], NULL) AS [ClassID],
                      ROW_NUMBER() OVER (PARTITION BY M.[FlightsID], M.[ClientID] ORDER BY M.[MovesID] DESC) AS [No]
               FROM   [HAPPYBOOKS].[books].[Moves] AS M
                      INNER JOIN [booking].[BookingFlights] AS F
                              ON  F.[BookingFlightID] = M.[FlightsID]
                              AND F.[Active] = 1
                      INNER JOIN [booking].[BookingGuests] AS G
                              ON  G.[BookingGuestID] = M.[ClientID]
                              AND G.[BookingID] = F.[BookingID]
                              AND G.[Active] = 1
                      INNER JOIN [booking].[BookingFlightGuests] AS S
                              ON  S.[BookingFlightID] = F.[BookingFlightID]
                              AND S.[BookingGuestID] = G.[BookingGuestID]
                              AND S.[Status] = 1
                      LEFT JOIN [common].[Hotels] AS H
                             ON H.[HotelID] = M.[HotelID]
               WHERE (M.[IsActive] <> 1 OR M.[Status] <> 1)
               AND    M.[Direction] IN (1, 2)
               AND    M.[Date] >= @FirstDate
               AND    M.[MovesID] < @FirstNewID
               AND    NOT EXISTS (SELECT 1 FROM #Guests AS A
                                  WHERE  A.[BookingFlightID] = M.[FlightsID]
                                  AND    A.[BookingGuestID] = M.[ClientID])) AS X
        WHERE  X.[No] = 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_Guests] ON #Guests ([GuestTransferID]);

        /* ---------- Görevler yazılır (yolcu göreve bağlıdır, sonra gelir) ---------- */
        UPDATE T
        SET    [TypeID] = S.[TypeID], [TaskDate] = S.[TaskDate], [PlanCode] = S.[PlanCode], [TaskNo] = S.[TaskNo],
               [MainTaskID] = S.[MainTaskID], [StartAt] = S.[StartAt], [EndAt] = S.[EndAt],
               [AirportID] = S.[AirportID], [TerminalID] = S.[TerminalID], [RouteID] = S.[RouteID],
               [RegionID] = S.[RegionID], [SubRegionID] = S.[SubRegionID], [ClassID] = S.[ClassID],
               [VehicleTypeID] = S.[VehicleTypeID], [VehicleID] = S.[VehicleID], [CarrierID] = S.[CarrierID],
               [Plate] = S.[Plate], [DriverID] = S.[DriverID], [GuideID] = S.[GuideID],
               [TransferistID] = S.[TransferistID], [Kilometer] = S.[Kilometer], [MeetingPoint] = S.[MeetingPoint],
               [ReturnPoint] = S.[ReturnPoint], [TransferNotes] = S.[TransferNotes],
               [InternalNotes] = S.[InternalNotes], [IsApproved] = S.[IsApproved], [IsFinished] = S.[IsFinished],
               [UetdsNo] = S.[UetdsNo], [Active] = 1,
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [operation].[TransferTasks] AS T
               INNER JOIN #Tasks AS S
                       ON S.[TransferTaskID] = T.[TransferTaskID]
        WHERE  NOT EXISTS (SELECT T.[TypeID], T.[TaskDate], T.[PlanCode], T.[TaskNo], T.[MainTaskID], T.[StartAt],
                                  T.[EndAt], T.[AirportID], T.[TerminalID], T.[RouteID], T.[RegionID],
                                  T.[SubRegionID], T.[ClassID], T.[VehicleTypeID], T.[VehicleID], T.[CarrierID],
                                  T.[Plate], T.[DriverID], T.[GuideID], T.[TransferistID], T.[Kilometer],
                                  T.[MeetingPoint], T.[ReturnPoint], T.[TransferNotes], T.[InternalNotes],
                                  T.[IsApproved], T.[IsFinished], T.[UetdsNo], T.[Active]
                           INTERSECT
                           SELECT S.[TypeID], S.[TaskDate], S.[PlanCode], S.[TaskNo], S.[MainTaskID], S.[StartAt],
                                  S.[EndAt], S.[AirportID], S.[TerminalID], S.[RouteID], S.[RegionID],
                                  S.[SubRegionID], S.[ClassID], S.[VehicleTypeID], S.[VehicleID], S.[CarrierID],
                                  S.[Plate], S.[DriverID], S.[GuideID], S.[TransferistID], S.[Kilometer],
                                  S.[MeetingPoint], S.[ReturnPoint], S.[TransferNotes], S.[InternalNotes],
                                  S.[IsApproved], S.[IsFinished], S.[UetdsNo], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TransferTasks', 'Updated', @@ROWCOUNT);

        INSERT INTO [operation].[TransferTasks]
               ([TransferTaskID], [TypeID], [TaskDate], [PlanCode], [TaskNo], [MainTaskID], [StartAt], [EndAt],
                [AirportID], [TerminalID], [RouteID], [RegionID], [SubRegionID], [ClassID], [VehicleTypeID],
                [VehicleID], [CarrierID], [Plate], [DriverID], [GuideID], [TransferistID], [Kilometer],
                [MeetingPoint], [ReturnPoint], [TransferNotes], [InternalNotes], [IsApproved], [IsFinished],
                [UetdsNo], [CreatedTerminal])
        SELECT S.[TransferTaskID], S.[TypeID], S.[TaskDate], S.[PlanCode], S.[TaskNo], S.[MainTaskID], S.[StartAt],
               S.[EndAt], S.[AirportID], S.[TerminalID], S.[RouteID], S.[RegionID], S.[SubRegionID], S.[ClassID],
               S.[VehicleTypeID], S.[VehicleID], S.[CarrierID], S.[Plate], S.[DriverID], S.[GuideID],
               S.[TransferistID], S.[Kilometer], S.[MeetingPoint], S.[ReturnPoint], S.[TransferNotes],
               S.[InternalNotes], S.[IsApproved], S.[IsFinished], S.[UetdsNo], @Terminal
        FROM   #Tasks AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [operation].[TransferTasks] AS T
                           WHERE T.[TransferTaskID] = S.[TransferTaskID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TransferTasks', 'Inserted', @@ROWCOUNT);

        /* ---------- Yolcular: önce kalkanlar silinir ki aynı uçuş ve yolcunun yeni satırı indekse takılmasın ----- */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [operation].[GuestTransfers] AS T
        WHERE  T.[Active] = 1
        AND    T.[GuestTransferID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Guests AS S
                           WHERE  S.[GuestTransferID] = T.[GuestTransferID]
                           AND    S.[IsHidden] IS NULL
                           AND    EXISTS (SELECT S.[BookingFlightID], S.[BookingGuestID], S.[TransferDate],
                                                 IIF(S.[BookingFlightID] IS NULL, S.[HotelID], NULL)
                                          INTERSECT
                                          SELECT T.[BookingFlightID], T.[BookingGuestID], T.[TransferDate],
                                                 IIF(T.[BookingFlightID] IS NULL, T.[HotelID], NULL)));
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('GuestTransfers', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [BookingID] = S.[BookingID], [BookingGuestID] = S.[BookingGuestID],
               [BookingFlightID] = S.[BookingFlightID], [TransferDate] = S.[TransferDate], [HotelID] = S.[HotelID],
               [TargetHotelID] = S.[TargetHotelID], [ClassID] = S.[ClassID],
               [TransferTaskID] = S.[TransferTaskID], [PlanTime] = S.[PlanTime], [Notes] = S.[Notes], [Active] = 1,
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [operation].[GuestTransfers] AS T
               INNER JOIN #Guests AS S
                       ON S.[GuestTransferID] = T.[GuestTransferID]
        WHERE  S.[IsHidden] IS NULL
        AND    NOT EXISTS (SELECT T.[BookingID], T.[BookingGuestID], T.[BookingFlightID], T.[TransferDate],
                                  T.[HotelID], T.[TargetHotelID], T.[ClassID], T.[TransferTaskID], T.[PlanTime],
                                  T.[Notes], T.[Active]
                           INTERSECT
                           SELECT S.[BookingID], S.[BookingGuestID], S.[BookingFlightID], S.[TransferDate],
                                  S.[HotelID], S.[TargetHotelID], S.[ClassID], S.[TransferTaskID], S.[PlanTime],
                                  S.[Notes], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('GuestTransfers', 'Updated', @@ROWCOUNT);

        INSERT INTO [operation].[GuestTransfers]
               ([GuestTransferID], [BookingID], [BookingGuestID], [BookingFlightID], [TransferDate], [HotelID],
                [TargetHotelID], [ClassID], [TransferTaskID], [PlanTime], [Notes], [Active], [CreatedTerminal])
        SELECT S.[GuestTransferID], S.[BookingID], S.[BookingGuestID], S.[BookingFlightID], S.[TransferDate],
               S.[HotelID], S.[TargetHotelID], S.[ClassID], S.[TransferTaskID], S.[PlanTime], S.[Notes],
               IIF(S.[IsHidden] = 1, 9, 1), @Terminal
        FROM   #Guests AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [operation].[GuestTransfers] AS T
                           WHERE T.[GuestTransferID] = S.[GuestTransferID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('GuestTransfers', 'Inserted', @@ROWCOUNT);

        -- Başlangıç gününden önceki görevlere dokunulmaz: @FirstDate ileri alınarak çalıştırılabilir.
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [operation].[TransferTasks] AS T
        WHERE  T.[Active] = 1
        AND    T.[TransferTaskID] < @FirstNewID
        AND    T.[TaskDate] >= @FirstDate
        AND    NOT EXISTS (SELECT 1 FROM #Tasks AS S WHERE S.[TransferTaskID] = T.[TransferTaskID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TransferTasks', 'Deleted', @@ROWCOUNT);

        /* ---------- Aktarılan planın tutarlılığı ---------- */
        SELECT R.[TransferTaskID], COUNT(*) AS [Pax]
        INTO   #Paxes
        FROM   [operation].[TransferRows]() AS R
        WHERE  R.[TransferTaskID] IS NOT NULL
        GROUP BY R.[TransferTaskID];

        INSERT INTO @Warnings ([Kind], [Year], [Rows], [Example], [Detail])
        SELECT 'NoPassengers', YEAR(T.[TaskDate]), COUNT(*), MAX(T.[TransferTaskID]),
               N'The task has no valid passenger in this system. Example: task.'
        FROM   #Tasks AS T
        WHERE  NOT EXISTS (SELECT 1 FROM #Paxes AS P WHERE P.[TransferTaskID] = T.[TransferTaskID])
        GROUP BY YEAR(T.[TaskDate])
        UNION ALL
        SELECT 'PassengersDiffer', YEAR(T.[TaskDate]), COUNT(*), MAX(T.[TransferTaskID]),
               N'The old task shows another number of passengers. Example: task.'
        FROM   #Tasks AS T
               INNER JOIN #Paxes AS P
                       ON P.[TransferTaskID] = T.[TransferTaskID]
        WHERE  P.[Pax] <> T.[OldPax]
        GROUP BY YEAR(T.[TaskDate])
        UNION ALL
        SELECT 'NoTransfer', YEAR(F.[FlightDate]), COUNT(*), MAX(F.[BookingFlightID]),
               N'The passenger has no transfer in the old system and is listed as unplanned. Example: booking flight.'
        FROM   [booking].[BookingFlights] AS F
               INNER JOIN [booking].[Bookings] AS B
                       ON  B.[BookingID] = F.[BookingID]
                       AND B.[Active] = 1
                       AND B.[Status] = 1
               INNER JOIN [booking].[BookingFlightGuests] AS S
                       ON  S.[BookingFlightID] = F.[BookingFlightID]
                       AND S.[Status] = 1
        WHERE  F.[Active] = 1
        AND    F.[Status] = 1
        AND    F.[FlightDate] >= @FirstDate
        AND    NOT EXISTS (SELECT 1 FROM [operation].[GuestTransfers] AS G
                           WHERE  G.[BookingGuestID] = S.[BookingGuestID]
                           AND    G.[BookingFlightID] = S.[BookingFlightID])
        AND    B.[ServiceID] <> 100541
        GROUP BY YEAR(F.[FlightDate]);

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT W.[Kind], W.[Year], W.[Rows], W.[Example], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[Year];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
