/* ============================================================================
   HappyVerse - Transfer operasyonu, 2. aşama: planlama (Operasyon > Transfer Operasyon; 01.01.2027)
   Tekrar çalıştırılabilir. Önce 157 (güncel hâli) çalışmış olmalıdır; ardından R001 yeniden çalışır.

   Ekranlar : @Type = ekran: 1 Transfer Planlama (12247; otel x uçak), 2 İkili Planlama (12249; dönüş ve geliş yan
              yana), 3 Ara Transferler (12252; otelden otele). Üçü de aynı yordamlarla okur ve yazar.
   Kayıt    : 'TransferEntryOpen' = 0 iken kayıt yordamları 422 döner (plan eski sistemde, aktarım 158); 1 olunca
              planlama burada yapılır ve 158 çalışmaz. Değeri bu script açmaz.
   Anahtar  : yolcu satırı RowKey ile seçilir: uçuşta "misafir-uçuş", ara transferde "misafir-yyyymmdd-otel".
   Kod      : aynı gün, aynı yön ve aynı kod tek araçtır. Otomatik kod havaalanının operasyon ayarındaki ön ekten
              (Shuttle CodeArr / CodeDep, Private, VIP) ve sıradaki numaradan oluşur; ayar isterse Private'ta
              operatörün grup kodu kullanılır. Ara transferde ST01, ST02 ...
   Kurallar : plan günü bugünden en çok 45 gün uzaktadır; farklı sınıf aynı araca binmez (Shuttle ile Speedy hariç);
              dolu Private araca başka rezervasyon eklenmez; otellerin ortak güzergahı olmalıdır; otel ve uçak sayısı
              ile uçakların saat farkı havaalanının ayarını aşamaz. Yolcu tek tek seçilerek planlanırken (@SkipLimits)
              bu sınırlar aranmaz. Onaylı ya da bitmiş görev değişmez.
   Saatler  : gelişte ilk uçağın inişinden karşılama süresi kadar önce başlar, bekleme süresinden sonra en yakın
              otelden uzağa doğru bırakır. Dönüşte ilk uçağın kalkışından karşılama süresi kadar önce havaalanındadır,
              alışlar en yakın otelden geriye sayılır. Yolcusu değişen görevin saatleri yeniden hesaplanır.
   Araç     : tip yolcu sayısından (bebek hariç) önerilir; ayar isterse tipin ilk aracı da gelir. Öneri değişmedikçe
              elle seçilen araç korunur. Yolcusu kalmayan görev silinir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'TransferEntryOpen', 0, N'1: airport transfers are planned in this system; the import (158) stops. 0: old system'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'TransferEntryOpen');
GO

/* Plan yazan her transaction'ın ilk adımı: giriş açık mı, sonra tek yazıcı kilidi (kodlar ve görev numaraları). */
CREATE OR ALTER PROCEDURE [operation].[BeginTransferWrite]
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Result int;

    IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'TransferEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Transfers are still planned in the old system.';

    EXECUTE @Result = sys.sp_getapplock @Resource = N'operation.transfers', @LockMode = 'Exclusive',
                                        @LockOwner = 'Transaction', @LockTimeout = 15000;
    IF @Result < 0
        EXECUTE [system].[RaiseError] 409, 0, N'Another user is saving a transfer plan. Please try again.';
END
GO

/* Günün planlanacak yolcuları, üç ekran için tek biçimde. Direction: 1 geliş, 2 dönüş, 3 ara transfer. FlightAt uçağın
   havaalanındaki anıdır (gelişte iniş, dönüşte kalkış). */
CREATE OR ALTER FUNCTION [operation].[PlanRows] (@Day date, @IsSub bit)
RETURNS TABLE
AS
RETURN
    SELECT CONCAT(R.[BookingGuestID], '-', R.[BookingFlightID]) AS [RowKey], R.[GuestTransferID], R.[BookingID],
           R.[BookingGuestID], R.[BookingFlightID], R.[Direction], R.[FlightKey], R.[FlightCode],
           IIF(R.[Direction] = 1, R.[PortTo], R.[PortFrom]) AS [AirportCode],
           IIF(R.[Direction] = 1, R.[PortFrom], R.[PortTo]) AS [Port],
           DATEADD(MINUTE, IIF(R.[Direction] = 1, DATEDIFF(MINUTE, '00:00', R.[Landing])
                                                  + IIF(R.[IsNextDay] = 1, 1440, 0),
                               DATEDIFF(MINUTE, '00:00', R.[TakeOff])), CONVERT(datetime2(0), @Day)) AS [FlightAt],
           R.[OperatorID], R.[CompanyID], R.[Voucher], R.[HotelID], CONVERT(int, NULL) AS [TargetHotelID],
           ISNULL(R.[ClassID], 15823) AS [ClassID], R.[TransferTaskID], R.[PlanTime], R.[Notes], R.[Adult],
           R.[Child], R.[Infant]
    FROM   [operation].[TransferRows]() AS R
    WHERE  R.[FlightDate] = @Day
    AND    @IsSub = 0
    UNION ALL
    SELECT CONCAT(R.[BookingGuestID], '-', CONVERT(char(8), R.[TransferDate], 112), '-', R.[HotelID]),
           R.[GuestTransferID], R.[BookingID], R.[BookingGuestID], NULL, 3, '', '', '', '', NULL, R.[OperatorID],
           R.[CompanyID], R.[Voucher], R.[HotelID], R.[TargetHotelID], ISNULL(R.[ClassID], 15823),
           R.[TransferTaskID], R.[PlanTime], R.[Notes], R.[Adult], R.[Child], R.[Infant]
    FROM   [operation].[SubTransferRows]() AS R
    WHERE  R.[TransferDate] = @Day
    AND    @IsSub = 1;
GO

/* Planlama listesi.
     @View = 0: günün satırları; aynı uçak, otel, sınıf, operatör, görev ve saatteki yolcular tek satırdır. RowKeys
                satırın yolcularıdır. Transfer Planlama bunu otel x uçak tablosuna ekranda çevirir.
     @View = 1: seçenekler (havaalanı, güzergah, araç, taşıyıcı, kişi) ve EntryOpen
     @View = 2: yolcular, yolcu başına bir satır; @Direction, @FlightKey, @HotelID ve @TransferTaskID ile süzülür
     @View = 3: araç görevleri, yolcularından sayılan kişi sayısıyla */
CREATE OR ALTER PROCEDURE [operation].[GetOperationPlansList]
(
    @UserId         int,
    @Language       varchar(3)  = 'EN',
    @Type           int         = 1,
    @View           tinyint     = 0,
    @PlanDate       date        = NULL,
    @Direction      tinyint     = 0,
    @FlightKey      varchar(60) = '',
    @HotelID        int         = 0,
    @TransferTaskID int         = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@Type, 0) NOT BETWEEN 1 AND 3
        EXECUTE [system].[RaiseError] 400, 0, N'The screen is not valid.';

    DECLARE @FormID int = [system].[EntityFormID]('OperationPlans', @Type);
    DECLARE @IsSub  bit = IIF(@Type = 3, 1, 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT L.[Kind], L.[ID], L.[Name], L.[ParentID]
        FROM  (SELECT CASE P.[TypeID] WHEN 10345 THEN 'Guide' WHEN 10347 THEN 'Transferist' ELSE 'Driver' END AS [Kind],
                      P.[PersonID] AS [ID], P.[Name], 0 AS [ParentID], 0 AS [Order]
               FROM   [operation].[Persons] AS P
               WHERE  P.[Active] = 1
               AND    P.[TypeID] IN (10345, 10347, 10348)
               UNION ALL
               SELECT 'Airport', G.[GeographicID], CONVERT(nvarchar(80), G.[GeographicCode]), 0, MIN(S.[ParametersID])
               FROM   [operation].[Parameters] AS S
                      INNER JOIN [system].[Geographics] AS G
                              ON G.[GeographicID] = S.[AirportID]
               WHERE  S.[Active] = 1
               GROUP BY G.[GeographicID], G.[GeographicCode]
               UNION ALL
               SELECT 'Route', G.[GeographicID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')),
                      R.[AirportID], 0
               FROM  (SELECT DISTINCT H.[RouteID], H.[AirportID] FROM [operation].[RouteHotels] AS H
                      WHERE  H.[Type] = 101 AND H.[Active] = 1 AND H.[RouteID] > 0) AS R
                      INNER JOIN [system].[Geographics] AS G
                              ON G.[GeographicID] = R.[RouteID]
                      OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N
               UNION ALL
               SELECT 'VehicleType', O.[OperationID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')), 0,
                      IIF(O.[Order] = 0, 999, O.[Order])
               FROM   [operation].[Operations] AS O
                      CROSS APPLY [system].[CaptionTexts](O.[Name], @Language) AS N
               WHERE  O.[Types] = 1633
               AND    O.[Active] = 1
               AND    O.[Status] = 1
               UNION ALL
               SELECT 'Vehicle', V.[VehiclesID],
                      CONCAT(V.[Code], IIF(ISNULL(V.[Plate], '') = '', '', ' - ' + V.[Plate])), V.[TypeID], 0
               FROM   [operation].[Vehicles] AS V
               WHERE  V.[Active] = 1
               UNION ALL
               SELECT 'Carrier', C.[CompanyID], C.[CompanyName], 0, 0
               FROM   [common].[Company] AS C
               WHERE  C.[Category] = 5
               AND    C.[Active] = 1
               UNION ALL
               SELECT 'EntryOpen', ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                           WHERE  P.[Code] = 'TransferEntryOpen'), 0), N'', 0, 0) AS L
        ORDER BY L.[Kind], L.[Order], L.[Name], L.[ID];

        RETURN;
    END;

    IF @PlanDate IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The plan date is required.';

    SELECT R.*
    INTO   #Rows
    FROM   [operation].[PlanRows](@PlanDate, @IsSub) AS R
    WHERE (ISNULL(@Direction, 0) = 0 OR R.[Direction] = @Direction)
    AND   (ISNULL(@FlightKey, '') = '' OR R.[FlightKey] = @FlightKey)
    AND   (ISNULL(@HotelID, 0) = 0 OR R.[HotelID] = @HotelID)
    AND   (ISNULL(@TransferTaskID, 0) = 0 OR R.[TransferTaskID] = @TransferTaskID)
    OPTION (RECOMPILE);

    SELECT X.[Kind], X.[ID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [Name]
    INTO   #Names
    FROM  (SELECT 'C' AS [Kind], C.[CaptionID] AS [ID], C.[CaptionName] AS [Json]
           FROM   [system].[Captions] AS C
           WHERE  C.[CaptionID] IN (15801, 15802, 15803, 15823, 15824, 15825, 22515, 23242)
           UNION ALL
           SELECT 'V', O.[OperationID], O.[Name]
           FROM   [operation].[Operations] AS O
           WHERE  O.[Types] = 1633) AS X
           OUTER APPLY [system].[CaptionTexts](X.[Json], @Language) AS N;

    IF @View = 3
    BEGIN
        SELECT T.[TransferTaskID], T.[TypeID] - 15800 AS [Direction], ISNULL(TN.[Name], N'') AS [DirectionName],
               CONVERT(varchar(10), T.[TaskDate], 23) AS [TaskDate], T.[PlanCode], T.[TaskNo], S1.[Text] AS [StartTime],
               S2.[Text] AS [EndTime], ISNULL(T.[AirportID], 0) AS [AirportID],
               ISNULL(A.[GeographicCode], N'') AS [AirportCode], ISNULL(F.[FlightCodes], '') AS [FlightCodes],
               ISNULL(CN.[Name], N'') AS [ClassName], ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N''))
                   AS [RegionName], ISNULL(X.[Adult], 0) AS [Adult], ISNULL(X.[Child], 0) AS [Child],
               ISNULL(X.[Infant], 0) AS [Infant], ISNULL(X.[Adult] + X.[Child], 0) AS [TotalPax],
               ISNULL(X.[Hotels], 0) AS [Hotels], ISNULL(O.[Order], 0) AS [Seats],
               IIF(ISNULL(O.[Order], 0) = 0, 0, O.[Order] - ISNULL(X.[Adult] + X.[Child], 0)) AS [FreeSeats],
               ISNULL(T.[VehicleTypeID], 0) AS [VehicleTypeID], ISNULL(VN.[Name], N'') AS [VehicleTypeName],
               ISNULL(T.[VehicleID], 0) AS [VehicleID], ISNULL(V.[Code], '') AS [VehicleCode], T.[Plate],
               ISNULL(T.[CarrierID], 0) AS [CarrierID], ISNULL(C.[CompanyName], N'') AS [CarrierName],
               ISNULL(T.[DriverID], 0) AS [DriverID], ISNULL(PD.[Name], N'') AS [DriverName],
               ISNULL(T.[GuideID], 0) AS [GuideID], ISNULL(PG.[Name], N'') AS [GuideName],
               ISNULL(T.[TransferistID], 0) AS [TransferistID], ISNULL(PT.[Name], N'') AS [TransferistName],
               T.[MeetingPoint], T.[ReturnPoint], T.[TransferNotes], T.[InternalNotes],
               ISNULL(T.[UetdsNo], '') AS [UetdsNo], CONVERT(int, T.[IsApproved]) AS [IsApproved],
               CONVERT(int, T.[IsFinished]) AS [IsFinished], CONVERT(bigint, T.[Version]) AS [RowVersion]
        FROM   [operation].[TransferTasks] AS T
               OUTER APPLY [operation].[TaskTimeText](T.[StartAt], T.[TaskDate]) AS S1
               OUTER APPLY [operation].[TaskTimeText](T.[EndAt], T.[TaskDate]) AS S2
               LEFT JOIN (SELECT R.[TransferTaskID], SUM(R.[Adult]) AS [Adult], SUM(R.[Child]) AS [Child],
                                 SUM(R.[Infant]) AS [Infant], COUNT(DISTINCT R.[HotelID]) AS [Hotels]
                          FROM   #Rows AS R
                          GROUP BY R.[TransferTaskID]) AS X
                      ON X.[TransferTaskID] = T.[TransferTaskID]
               LEFT JOIN (SELECT D.[TransferTaskID], STRING_AGG(D.[FlightCode], ', ')
                                     WITHIN GROUP (ORDER BY D.[FlightCode]) AS [FlightCodes]
                          FROM  (SELECT DISTINCT R.[TransferTaskID], R.[FlightCode] FROM #Rows AS R
                                 WHERE R.[FlightCode] <> '') AS D
                          GROUP BY D.[TransferTaskID]) AS F
                      ON F.[TransferTaskID] = T.[TransferTaskID]
               LEFT JOIN #Names AS TN
                      ON TN.[Kind] = 'C' AND TN.[ID] = T.[TypeID]
               LEFT JOIN #Names AS CN
                      ON CN.[Kind] = 'C' AND CN.[ID] = T.[ClassID]
               LEFT JOIN #Names AS VN
                      ON VN.[Kind] = 'V' AND VN.[ID] = T.[VehicleTypeID]
               LEFT JOIN [system].[Geographics] AS A
                      ON A.[GeographicID] = T.[AirportID]
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = T.[RegionID]
               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS RN
               LEFT JOIN [operation].[Operations] AS O
                      ON O.[OperationID] = T.[VehicleTypeID]
               LEFT JOIN [operation].[Vehicles] AS V
                      ON V.[VehiclesID] = T.[VehicleID]
               LEFT JOIN [common].[Company] AS C
                      ON C.[CompanyID] = T.[CarrierID]
               LEFT JOIN [operation].[Persons] AS PD
                      ON PD.[PersonID] = T.[DriverID]
               LEFT JOIN [operation].[Persons] AS PG
                      ON PG.[PersonID] = T.[GuideID]
               LEFT JOIN [operation].[Persons] AS PT
                      ON PT.[PersonID] = T.[TransferistID]
        WHERE  T.[TaskDate] = @PlanDate
        AND    T.[Active] = 1
        AND   ((@IsSub = 1 AND T.[TypeID] = 15803) OR (@IsSub = 0 AND T.[TypeID] IN (15801, 15802)))
        AND   (ISNULL(@Direction, 0) = 0 OR T.[TypeID] = 15800 + @Direction)
        AND   (ISNULL(@TransferTaskID, 0) = 0 OR T.[TransferTaskID] = @TransferTaskID)
        ORDER BY T.[TypeID], T.[TaskNo], T.[TransferTaskID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT H.[HotelID], COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode], N'') AS [HotelName],
           ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [SubRegionName],
           ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N'')) AS [RegionName]
    INTO   #Hotels
    FROM   [common].[Hotels] AS H
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
           LEFT JOIN [system].[Geographics] AS U
                  ON U.[GeographicID] = G.[UpperID]
           OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS RN
    WHERE  H.[HotelID] IN (SELECT R.[HotelID] FROM #Rows AS R UNION SELECT R.[TargetHotelID] FROM #Rows AS R);

    WITH Lines AS
    (
        SELECT MIN(R.[RowKey]) AS [FirstKey],
               STRING_AGG(CONVERT(varchar(max), R.[RowKey]), ',') WITHIN GROUP (ORDER BY R.[RowKey]) AS [RowKeys],
               MAX(IIF(@View = 2, LTRIM(CONCAT(P.[LastName], N' ', P.[FirstName])), N'')) AS [GuestName],
               MAX(IIF(@View = 2, R.[Voucher], '')) AS [Voucher], R.[Direction], R.[FlightKey], R.[FlightCode],
               R.[AirportCode], R.[Port], R.[FlightAt], R.[OperatorID], R.[CompanyID], R.[HotelID],
               R.[TargetHotelID], R.[ClassID], R.[TransferTaskID], R.[PlanTime], MAX(R.[Notes]) AS [Notes],
               COUNT(DISTINCT R.[BookingID]) AS [Bookings], SUM(R.[Adult]) AS [Adult], SUM(R.[Child]) AS [Child],
               SUM(R.[Infant]) AS [Infant]
        FROM   #Rows AS R
               INNER JOIN [booking].[BookingGuests] AS P
                       ON P.[BookingGuestID] = R.[BookingGuestID]
        GROUP BY IIF(@View = 2, R.[RowKey], ''), R.[Direction], R.[FlightKey], R.[FlightCode], R.[AirportCode],
                 R.[Port], R.[FlightAt], R.[OperatorID], R.[CompanyID], R.[HotelID], R.[TargetHotelID], R.[ClassID],
                 R.[TransferTaskID], R.[PlanTime]
    )
    SELECT CONVERT(int, ROW_NUMBER() OVER (ORDER BY L.[Direction], L.[FlightAt], L.[FlightKey], H.[RegionName],
                                                    H.[SubRegionName], H.[HotelName], L.[ClassID], L.[Voucher],
                                                    L.[FirstKey])) AS [LineNo],
           L.[RowKeys], L.[GuestName], L.[Voucher], L.[Direction], ISNULL(DN.[Name], N'') AS [DirectionName],
           L.[FlightKey], L.[FlightCode], ISNULL(A.[AirportID], 0) AS [AirportID], L.[AirportCode], L.[Port],
           ISNULL(FT.[Text], '') AS [FlightTime], ISNULL(DATEDIFF(MINUTE, CONVERT(datetime2(0), @PlanDate),
               L.[FlightAt]), 0) AS [FlightMinute], ISNULL(L.[OperatorID], 0) AS [OperatorID],
           COALESCE(O.[OperatorCode], CO.[CompanyName], N'') AS [OperatorCode], ISNULL(L.[HotelID], 0) AS [HotelID],
           ISNULL(H.[HotelName], N'') AS [HotelName], ISNULL(H.[RegionName], N'') AS [RegionName],
           ISNULL(H.[SubRegionName], N'') AS [SubRegionName], ISNULL(TH.[HotelName], N'') AS [TargetHotelName],
           ISNULL(TH.[RegionName], N'') AS [TargetRegionName], L.[ClassID], ISNULL(CN.[Name], N'') AS [ClassName],
           ISNULL(L.[TransferTaskID], 0) AS [TransferTaskID], ISNULL(T.[PlanCode], '') AS [PlanCode],
           ISNULL(T.[TaskNo], 0) AS [TaskNo], ISNULL(CONVERT(varchar(5), L.[PlanTime]), '') AS [PlanTime],
           ISNULL(VN.[Name], N'') AS [VehicleTypeName], ISNULL(V.[Code], '') AS [VehicleCode],
           CONVERT(int, ISNULL(T.[IsApproved], 0)) AS [IsApproved], CONVERT(int, ISNULL(T.[IsFinished], 0))
               AS [IsFinished], L.[Adult], L.[Child], L.[Infant], L.[Adult] + L.[Child] AS [TotalPax],
           L.[Bookings], L.[Notes]
    FROM   Lines AS L
           OUTER APPLY (SELECT MIN(G.[GeographicID]) AS [AirportID]
                        FROM   [operation].[Parameters] AS S
                               INNER JOIN [system].[Geographics] AS G
                                       ON G.[GeographicID] = S.[AirportID]
                        WHERE  S.[Active] = 1
                        AND    G.[GeographicCode] = L.[AirportCode]) AS A
           OUTER APPLY [operation].[TaskTimeText](L.[FlightAt], @PlanDate) AS FT
           LEFT JOIN #Hotels AS H
                  ON H.[HotelID] = L.[HotelID]
           LEFT JOIN #Hotels AS TH
                  ON TH.[HotelID] = L.[TargetHotelID]
           LEFT JOIN #Names AS DN
                  ON DN.[Kind] = 'C' AND DN.[ID] = 15800 + L.[Direction]
           LEFT JOIN #Names AS CN
                  ON CN.[Kind] = 'C' AND CN.[ID] = L.[ClassID]
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = L.[OperatorID]
           LEFT JOIN [common].[Company] AS CO
                  ON CO.[CompanyID] = L.[CompanyID]
           LEFT JOIN [operation].[TransferTasks] AS T
                  ON T.[TransferTaskID] = L.[TransferTaskID]
           LEFT JOIN #Names AS VN
                  ON VN.[Kind] = 'V' AND VN.[ID] = T.[VehicleTypeID]
           LEFT JOIN [operation].[Vehicles] AS V
                  ON V.[VehiclesID] = T.[VehicleID]
    ORDER BY [LineNo]
    OPTION (RECOMPILE);
END
GO

/* Yolcusu değişen görevleri yeniler: boşalan silinir; saatler, uzak otel, araç önerisi yeniden hesaplanır.
     @NewTimes = 1: saatler güzergahtan hesaplanır ve yolculara yazılır
     @NewTimes = 0: elle verilen saatler korunur, görevin başı (dönüş) ya da sonu (geliş) onlara uyar
   Çağıranın transaction'ında çalışır; görevlerin hepsi aynı gündedir. */
CREATE OR ALTER PROCEDURE [operation].[RefreshPlanTasks]
(
    @TaskIDs      varchar(max),
    @PlanDate     date,
    @NewTimes     bit,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Midnight     datetime2(0) = @PlanDate;
    DECLARE @EndMinutes   int = 15;       -- geliş, son otelden bu kadar sonra biter
    DECLARE @SubStart     int = 690;      -- ara transfer 11:30'da başlar
    DECLARE @SubLead      int = 5;        -- ilk alış, başlangıçtan bu kadar sonra
    DECLARE @SubHours     int = 5;
    DECLARE @Transferist  int = 10124;    -- gelişlerin sabit transferisti (eski kural)
    DECLARE @MainTerminal int = 10932;    -- havayolunun terminali tanımlı değilse

    SELECT T.[TransferTaskID], T.[TypeID] - 15800 AS [Direction], T.[AirportID], ISNULL(T.[RouteID], 0) AS [RouteID],
           ISNULL(IIF(T.[TypeID] = 15801, S.[MeetMinuteArrival], S.[MeetMinuteDeparture]), 0) AS [MeetMinutes],
           ISNULL(NULLIF(IIF(T.[TypeID] = 15801, S.[HotelMinuteArrival], S.[HotelMinuteDeparture]), 0), 5)
               AS [HotelMinutes],
           ISNULL(TRY_CONVERT(int, JSON_VALUE(J.[Json], IIF(T.[TypeID] = 15801, '$.WaitMinArr', '$.WaitMinDep'))), 0)
               AS [WaitMinutes],
           ISNULL(TRY_CONVERT(int, JSON_VALUE(J.[Json], IIF(T.[TypeID] = 15802, '$.VehicleNumD', '$.VehicleNumA'))),
                  0) AS [PicksVehicle]
    INTO   #Tasks
    FROM   [operation].[TransferTasks] AS T
           INNER JOIN (SELECT DISTINCT TRY_CONVERT(int, V.[value]) AS [ID]
                       FROM STRING_SPLIT(@TaskIDs, ',') AS V) AS I
                   ON I.[ID] = T.[TransferTaskID]
           OUTER APPLY (SELECT TOP (1) P.*
                        FROM   [operation].[Parameters] AS P
                        WHERE  P.[AirportID] = T.[AirportID]
                        AND    P.[Active] = 1
                        ORDER BY P.[ParametersID]) AS S
           CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
    WHERE  T.[Active] = 1;

    SELECT R.[TransferTaskID], R.[GuestTransferID], R.[BookingID], R.[HotelID], R.[ClassID], R.[FlightCode],
           R.[FlightAt], R.[PlanTime], R.[Adult] + R.[Child] AS [Seats]
    INTO   #Members
    FROM   [operation].[PlanRows](@PlanDate, 0) AS R
    WHERE  R.[TransferTaskID] IN (SELECT T.[TransferTaskID] FROM #Tasks AS T WHERE T.[Direction] < 3)
    OPTION (RECOMPILE);

    INSERT INTO #Members
    SELECT R.[TransferTaskID], R.[GuestTransferID], R.[BookingID], R.[HotelID], R.[ClassID], R.[FlightCode],
           R.[FlightAt], R.[PlanTime], R.[Adult] + R.[Child]
    FROM   [operation].[PlanRows](@PlanDate, 1) AS R
    WHERE  R.[TransferTaskID] IN (SELECT T.[TransferTaskID] FROM #Tasks AS T WHERE T.[Direction] = 3)
    OPTION (RECOMPILE);

    /* ---------- Boşalan görevler ---------- */
    UPDATE T
    SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    FROM   [operation].[TransferTasks] AS T
    WHERE  T.[TransferTaskID] IN (SELECT X.[TransferTaskID] FROM #Tasks AS X)
    AND    NOT EXISTS (SELECT 1 FROM #Members AS M WHERE M.[TransferTaskID] = T.[TransferTaskID]);

    DELETE X FROM #Tasks AS X
    WHERE  NOT EXISTS (SELECT 1 FROM #Members AS M WHERE M.[TransferTaskID] = X.[TransferTaskID]);

    UPDATE T
    SET    [MainTaskID] = NULL, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt] = SYSUTCDATETIME()
    FROM   [operation].[TransferTasks] AS T
           INNER JOIN [operation].[TransferTasks] AS M
                   ON  M.[TransferTaskID] = T.[MainTaskID]
                   AND M.[Active] = 9
    WHERE  T.[TaskDate] = @PlanDate
    AND    T.[Active] = 1;

    /* ---------- Oteller: güzergah sırasıyla en yakından en uzağa; No = 1 havaalanına en yakın otel ---------- */
    SELECT X.[TransferTaskID], X.[HotelID], X.[RegionID], X.[SubRegionID], X.[RegionKilometer],
           ROW_NUMBER() OVER (PARTITION BY X.[TransferTaskID]
                              ORDER BY X.[RegionOrder] DESC, X.[SubRegionOrder] DESC, X.[HotelOrder] DESC,
                                       X.[HotelID]) AS [No],
           X.[FirstMinutes], X.[NextMinutes]
    INTO   #Hotels
    FROM  (SELECT D.[TransferTaskID], D.[HotelID], ISNULL(RS.[RegionID], G.[UpperID]) AS [RegionID],
                  H.[SubRegionID], RR.[Kilometer] AS [RegionKilometer], ISNULL(RR.[Order], 0) AS [RegionOrder],
                  ISNULL(RS.[Order], 0) AS [SubRegionOrder], ISNULL(RH.[Order], 0) AS [HotelOrder],
                  ISNULL(RS.[Minutes], K.[HotelMinutes]) AS [FirstMinutes],
                  ISNULL(NULLIF(RH.[Minutes], 0), K.[HotelMinutes]) AS [NextMinutes]
           FROM  (SELECT DISTINCT M.[TransferTaskID], M.[HotelID] FROM #Members AS M) AS D
                  INNER JOIN #Tasks AS K
                          ON K.[TransferTaskID] = D.[TransferTaskID]
                  LEFT JOIN [common].[Hotels] AS H
                         ON H.[HotelID] = D.[HotelID]
                  LEFT JOIN [system].[Geographics] AS G
                         ON G.[GeographicID] = H.[SubRegionID]
                  OUTER APPLY (SELECT TOP (1) W.[Type], W.[RouteID], W.[Order], W.[Minutes]
                               FROM   [operation].[RouteHotels] AS W
                               WHERE  W.[HotelID] = D.[HotelID]
                               AND    W.[AirportID] = K.[AirportID]
                               AND    W.[Active] = 1
                               AND   (W.[Type] = 103 OR (W.[Type] = 101 AND W.[RouteID] = K.[RouteID]))
                               ORDER BY W.[Type], W.[RouteHotelsID]) AS RH
                  OUTER APPLY (SELECT TOP (1) W.[RegionID], W.[Order], W.[Minutes]
                               FROM   [operation].[RouteSubRegions] AS W
                               WHERE  W.[Type] = RH.[Type]
                               AND    W.[RouteID] = RH.[RouteID]
                               AND    W.[AirportID] = K.[AirportID]
                               AND    W.[SubRegionID] = H.[SubRegionID]
                               AND    W.[Active] = 1
                               ORDER BY W.[RouteSubRegionsID]) AS RS
                  OUTER APPLY (SELECT TOP (1) W.[Order], W.[Kilometer]
                               FROM   [operation].[RouteRegions] AS W
                               WHERE  W.[Type] = RH.[Type]
                               AND    W.[RouteID] = RH.[RouteID]
                               AND    W.[AirportID] = K.[AirportID]
                               AND    W.[RegionID] = RS.[RegionID]
                               AND    W.[Active] = 1
                               ORDER BY W.[RouteRegionsID]) AS RR) AS X;

    /* ---------- Saatler: geliş ve ara transferde ileri, dönüşte geri sayılır ---------- */
    SELECT M.[TransferTaskID], MIN(M.[FlightAt]) AS [FlightAt], SUM(M.[Seats]) AS [Seats],
           MIN(M.[ClassID]) AS [MinClassID], MAX(IIF(M.[ClassID] IN (15824, 15825), M.[ClassID], 0)) AS [PrivateID],
           MAX(IIF(M.[ClassID] = 23242, 23242, 0)) AS [SpeedyID]
    INTO   #Totals
    FROM   #Members AS M
    GROUP BY M.[TransferTaskID];

    SELECT S.[TransferTaskID], S.[HotelID],
           SUM(S.[Step]) OVER (PARTITION BY S.[TransferTaskID] ORDER BY S.[No] ROWS UNBOUNDED PRECEDING) AS [Minutes]
    INTO   #Steps
    FROM  (SELECT H.[TransferTaskID], H.[HotelID], H.[No],
                  CASE WHEN H.[No] = 1 THEN H.[FirstMinutes]
                       WHEN ISNULL(P.[SubRegionID], 0) <> ISNULL(H.[SubRegionID], 0)
                         OR ISNULL(P.[RegionID], 0) <> ISNULL(H.[RegionID], 0)
                       THEN ISNULL(B.[Minutes], H.[NextMinutes])
                       ELSE H.[NextMinutes] END AS [Step]
           FROM   #Hotels AS H
                  LEFT JOIN #Hotels AS P
                         ON  P.[TransferTaskID] = H.[TransferTaskID]
                         AND P.[No] = H.[No] - 1
                  OUTER APPLY (SELECT TOP (1) W.[Minutes]
                               FROM   [operation].[SubRegions] AS W
                               WHERE  W.[Active] = 1
                               AND   ((W.[SubRegionFrom] = H.[SubRegionID] AND W.[SubRegionTo] = P.[SubRegionID])
                                      OR (W.[SubRegionFrom] = P.[SubRegionID] AND W.[SubRegionTo] = H.[SubRegionID]))
                               ORDER BY W.[SubRegionsID]) AS B) AS S;

    SELECT K.[TransferTaskID],
           CASE K.[Direction] WHEN 1 THEN DATEADD(MINUTE, -K.[MeetMinutes], X.[FlightAt])
                              WHEN 3 THEN DATEADD(MINUTE, @SubStart, @Midnight) END AS [StartAt],
           CASE K.[Direction] WHEN 2 THEN DATEADD(MINUTE, -K.[MeetMinutes], X.[FlightAt])
                              WHEN 3 THEN DATEADD(MINUTE, @SubStart + @SubHours * 60, @Midnight) END AS [EndAt]
    INTO   #Times
    FROM   #Tasks AS K
           INNER JOIN #Totals AS X
                   ON X.[TransferTaskID] = K.[TransferTaskID];

    IF @NewTimes = 1
        UPDATE G
        SET    [PlanTime] = CONVERT(time(0), A.[PickAt]), [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [operation].[GuestTransfers] AS G
               INNER JOIN #Members AS M
                       ON M.[GuestTransferID] = G.[GuestTransferID]
               INNER JOIN #Tasks AS K
                       ON K.[TransferTaskID] = M.[TransferTaskID]
               INNER JOIN #Times AS I
                       ON I.[TransferTaskID] = M.[TransferTaskID]
               INNER JOIN #Steps AS S
                       ON  S.[TransferTaskID] = M.[TransferTaskID]
                       AND S.[HotelID] = M.[HotelID]
               CROSS APPLY (SELECT CASE K.[Direction]
                                       WHEN 1 THEN DATEADD(MINUTE, K.[WaitMinutes] + S.[Minutes], I.[StartAt])
                                       WHEN 2 THEN DATEADD(MINUTE, -S.[Minutes], I.[EndAt])
                                       ELSE DATEADD(MINUTE, @SubLead, I.[StartAt]) END AS [PickAt]) AS A
        WHERE  G.[PlanTime] IS NULL
        OR     G.[PlanTime] <> CONVERT(time(0), A.[PickAt]);

    -- Saat tarihsiz saklanır: dönüşte uçaktan geç görünen saat bir gün önce, gelişte başlangıçtan erken olan sonradır.
    SELECT M.[TransferTaskID], MIN(A.[PickAt]) AS [FirstAt], MAX(A.[PickAt]) AS [LastAt]
    INTO   #Ends
    FROM   #Members AS M
           INNER JOIN [operation].[GuestTransfers] AS G
                   ON G.[GuestTransferID] = M.[GuestTransferID]
           INNER JOIN #Tasks AS K
                   ON K.[TransferTaskID] = M.[TransferTaskID]
           INNER JOIN #Times AS I
                   ON I.[TransferTaskID] = M.[TransferTaskID]
           CROSS APPLY (SELECT DATEADD(MINUTE, DATEDIFF(MINUTE, '00:00', G.[PlanTime]), @Midnight) AS [At]) AS B
           CROSS APPLY (SELECT CASE K.[Direction]
                                   WHEN 1 THEN DATEADD(DAY, IIF(B.[At] < I.[StartAt], 1, 0), B.[At])
                                   WHEN 2 THEN DATEADD(DAY, IIF(B.[At] > I.[EndAt], -1, 0), B.[At])
                                   ELSE B.[At] END AS [PickAt]) AS A
    WHERE  G.[PlanTime] IS NOT NULL
    GROUP BY M.[TransferTaskID];

    UPDATE T
    SET    [StartAt] = CASE K.[Direction] WHEN 1 THEN I.[StartAt]
                                          WHEN 2 THEN DATEADD(MINUTE, -K.[WaitMinutes], ISNULL(E.[FirstAt], I.[EndAt]))
                                          ELSE ISNULL(DATEADD(MINUTE, -@SubLead, E.[FirstAt]), I.[StartAt]) END,
           [EndAt] = CASE K.[Direction] WHEN 1 THEN DATEADD(MINUTE, @EndMinutes, ISNULL(E.[LastAt], I.[StartAt]))
                                        WHEN 2 THEN I.[EndAt]
                                        ELSE DATEADD(MINUTE, @SubHours * 60 - @SubLead, ISNULL(E.[FirstAt],
                                             I.[StartAt])) END,
           [ClassID] = COALESCE(NULLIF(X.[PrivateID], 0), NULLIF(X.[SpeedyID], 0), X.[MinClassID]),
           [RegionID] = F.[RegionID], [SubRegionID] = F.[SubRegionID],
           [Kilometer] = NULLIF(F.[RegionKilometer], 0),
           [TerminalID] = IIF(K.[Direction] = 3, NULL, ISNULL(TR.[TerminalID], @MainTerminal)),
           [TransferistID] = IIF(@NewTimes = 1 AND (T.[StartAt] IS NULL
                                                    OR ISNULL(T.[SubRegionID], 0) <> ISNULL(F.[SubRegionID], 0)),
                                 PT.[PersonID], T.[TransferistID]),
           [MeetingPoint] = IIF(@NewTimes = 1, LEFT(COALESCE(NULLIF(MN.TextEN, N''), MN.TextUser, N''), 80),
                                T.[MeetingPoint]),
           [SuggestedTypeID] = S.[OperationID],
           [VehicleTypeID] = IIF(C.[NewVehicle] = 1, S.[OperationID], T.[VehicleTypeID]),
           [VehicleID]     = IIF(C.[NewVehicle] = 1, V.[VehiclesID], T.[VehicleID]),
           [CarrierID]     = IIF(C.[NewVehicle] = 1, NULLIF(V.[ProviderID], 0), T.[CarrierID]),
           [Plate]         = IIF(C.[NewVehicle] = 1, ISNULL(V.[Plate], ''), T.[Plate]),
           [DriverID]      = IIF(C.[NewVehicle] = 1, NULLIF(V.[DriverID], 0), T.[DriverID]),
           [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    FROM   [operation].[TransferTasks] AS T
           INNER JOIN #Tasks AS K
                   ON K.[TransferTaskID] = T.[TransferTaskID]
           INNER JOIN #Totals AS X
                   ON X.[TransferTaskID] = T.[TransferTaskID]
           INNER JOIN #Times AS I
                   ON I.[TransferTaskID] = T.[TransferTaskID]
           LEFT JOIN #Ends AS E
                  ON E.[TransferTaskID] = T.[TransferTaskID]
           OUTER APPLY (SELECT TOP (1) H.[HotelID], H.[RegionID], H.[SubRegionID], H.[RegionKilometer]
                        FROM   #Hotels AS H
                        WHERE  H.[TransferTaskID] = T.[TransferTaskID]
                        ORDER BY H.[No] DESC) AS F
           OUTER APPLY (SELECT TOP (1) C1.[ReferenceID] AS [TerminalID]
                        FROM   #Members AS M
                               INNER JOIN [common].[Company] AS C1
                                       ON  C1.[Category] = 6
                                       AND C1.[Active] = 1
                                       AND C1.[CompanyCode] IN (RTRIM(LEFT(M.[FlightCode], 3)), LEFT(M.[FlightCode], 2))
                               INNER JOIN [system].[Geographics] AS G1
                                       ON  G1.[GeographicID] = C1.[ReferenceID]
                                       AND G1.[GeographicType] = 1120
                        WHERE  M.[TransferTaskID] = T.[TransferTaskID]
                        ORDER BY M.[FlightAt], LEN(C1.[CompanyCode]) DESC, C1.[CompanyID]) AS TR
           LEFT JOIN [system].[Geographics] AS SG
                  ON SG.[GeographicID] = F.[SubRegionID]
           LEFT JOIN [operation].[Persons] AS PT
                  ON PT.[PersonID] = CASE K.[Direction] WHEN 1 THEN @Transferist WHEN 2 THEN SG.[AlterID] END
           LEFT JOIN [system].[Geographics] AS AG
                  ON AG.[GeographicID] = T.[AirportID]
           LEFT JOIN [common].[Hotels] AS FH
                  ON FH.[HotelID] = F.[HotelID]
           OUTER APPLY [system].[CaptionTexts](IIF(K.[Direction] = 1, AG.[GeographicName], FH.[HotelName]), 'EN') AS MN
           OUTER APPLY (SELECT TOP (1) O.[OperationID]
                        FROM   [operation].[Operations] AS O
                        WHERE  O.[Types] = 1633
                        AND    O.[Level] = 1
                        AND    O.[Status] = 1
                        AND    O.[Active] = 1
                        AND    X.[Seats] BETWEEN O.[Lines] AND O.[Order]
                        ORDER BY O.[Lines], O.[OperationID]) AS S
           OUTER APPLY (SELECT TOP (1) W.[VehiclesID], W.[ProviderID], W.[Plate], W.[DriverID]
                        FROM   [operation].[Vehicles] AS W
                        WHERE  K.[PicksVehicle] = 1
                        AND    W.[TypeID] = S.[OperationID]
                        AND    W.[OperationID] >= 10
                        AND    W.[Status] = 1
                        AND    W.[Active] = 1
                        ORDER BY W.[OperationID], W.[Code], W.[VehiclesID]) AS V
           CROSS APPLY (SELECT IIF(ISNULL(S.[OperationID], 0) <> ISNULL(T.[SuggestedTypeID], 0), 1, 0)
                                   AS [NewVehicle]) AS C;
END
GO

/* Yolcuların planı. @PlanDay plan gününün yyyymmdd sayısıdır, @RowKeys seçilen yolculardır (virgülle; aynı yön).
     UPDATE  @PlanCode : NULL planı değiştirmez, '' kaldırır, başka metin yolcuları o koda yazar. 0, AUTO, SELF, A, D,
                         P, S, V ve Ö yeni otomatik koddur; + (son) ve - (ilk), aynı uçağın ya da yarım saat içindeki
                         uçakların aynı sınıftaki var olan kodudur, yoksa yeni kod açılır.
             @PlanTime : planlı yolcuların otel saati ("05:30")
             @RouteID  : yeni görevin güzergahı; 0 havaalanının genel sıralaması
     DELETE  planı kaldırır. CREATE yoktur. Görevler koda göre açılır, boşalınca silinir. */
CREATE OR ALTER PROCEDURE [operation].[CrudOperationPlans]
(
    @PlanDay      int,
    @Type         int          = 1,
    @RowKeys      varchar(max) = NULL,
    @PlanCode     varchar(40)  = NULL,
    @PlanTime     varchar(8)   = NULL,
    @RouteID      int          = 0,
    @SkipLimits   bit          = 0,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID      int  = [system].[EntityFormID]('OperationPlans', @Type);
    DECLARE @PlanDate    date = TRY_CONVERT(date, CONVERT(char(8), @PlanDay), 112);
    DECLARE @Today       date = CONVERT(date, SYSDATETIMEOFFSET() AT TIME ZONE 'Turkey Standard Time');
    DECLARE @IsSub       bit  = IIF(@Type = 3, 1, 0);
    DECLARE @Time        time(0);
    DECLARE @Direction   int;
    DECLARE @ClassID     int;
    DECLARE @AirportID   int;
    DECLARE @TaskID      int;
    DECLARE @FlightMax   int;       -- uçakların saat farkı, uçak ve otel sayısı sınırları
    DECLARE @FlightCount int;
    DECLARE @HotelCount  int;
    DECLARE @Prefix      nvarchar(20);
    DECLARE @GroupCode   nvarchar(20);
    DECLARE @Letters     nvarchar(20);
    DECLARE @Digits      int;
    DECLARE @Number      int;
    DECLARE @TaskIDs     varchar(max);

    IF ISNULL(@Request, '') NOT IN ('UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be UPDATE or DELETE.';
    IF ISNULL(@Type, 0) NOT BETWEEN 1 AND 3
        EXECUTE [system].[RaiseError] 400, 0, N'The screen is not valid.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    IF @Request = 'DELETE'
        SELECT @PlanCode = '', @PlanTime = NULL;

    -- Türkçe harf kuralında 'i' büyüyünce 'İ' olur; kodlar 'I' ile yazılır (VIP1).
    SELECT @PlanCode = UPPER(REPLACE(LTRIM(RTRIM(@PlanCode)) COLLATE Latin1_General_BIN2, 'i', 'I')
                             COLLATE DATABASE_DEFAULT),
           @Time = TRY_CONVERT(time(0), NULLIF(@PlanTime, ''));

    IF @PlanDate IS NULL OR ISNULL(@RowKeys, '') = ''
        EXECUTE [system].[RaiseError] 400, 0, N'The plan date and the passengers are required.';
    IF NULLIF(@PlanTime, '') IS NOT NULL AND @Time IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The time is not valid.';
    IF @PlanCode IS NULL AND @Time IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Enter a plan code or a time.';
    IF LEN(@PlanCode) > 6
        EXECUTE [system].[RaiseError] 400, 0, N'A plan code can have at most 6 characters.';
    IF ABS(DATEDIFF(DAY, @Today, @PlanDate)) > 45
        EXECUTE [system].[RaiseError] 422, 23263, N'The date of the plan is out of range.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [operation].[BeginTransferWrite];

        SELECT R.[RowKey], R.[GuestTransferID], R.[BookingID], R.[BookingGuestID], R.[BookingFlightID], R.[Direction],
               R.[FlightKey], R.[FlightCode], R.[AirportCode], R.[FlightAt], R.[OperatorID], R.[HotelID],
               R.[TargetHotelID], R.[ClassID], R.[TransferTaskID], CONVERT(bit, 0) AS [IsSelected]
        INTO   #Day
        FROM   [operation].[PlanRows](@PlanDate, @IsSub) AS R
        OPTION (RECOMPILE);
        CREATE UNIQUE CLUSTERED INDEX [IX_Day] ON #Day ([RowKey]);

        SELECT DISTINCT CONVERT(varchar(40), LTRIM(RTRIM(V.[value]))) AS [RowKey]
        INTO   #Keys
        FROM   STRING_SPLIT(@RowKeys, ',') AS V
        WHERE  V.[value] <> '';

        UPDATE D
        SET    [IsSelected] = 1
        FROM   #Day AS D
               INNER JOIN #Keys AS K
                       ON K.[RowKey] = D.[RowKey];

        IF @@ROWCOUNT <> (SELECT COUNT(*) FROM #Keys)
            EXECUTE [system].[RaiseError] 404, 0, N'A passenger is no longer in the list of the day. Refresh the list.';
        IF (SELECT COUNT(DISTINCT D.[Direction]) FROM #Day AS D WHERE D.[IsSelected] = 1) > 1
            EXECUTE [system].[RaiseError] 400, 0, N'Plan the arrivals and the departures separately.';

        SELECT @Direction = MAX(D.[Direction]), @ClassID = MAX(D.[ClassID]) FROM #Day AS D WHERE D.[IsSelected] = 1;

        -- Onaylı görevden yolcu alınmaz, yolcusunun saati değişmez.
        IF EXISTS (SELECT 1
                   FROM   #Day AS D
                          INNER JOIN [operation].[TransferTasks] AS T
                                  ON T.[TransferTaskID] = D.[TransferTaskID]
                   WHERE  D.[IsSelected] = 1
                   AND   (T.[IsApproved] = 1 OR T.[IsFinished] = 1))
            EXECUTE [system].[RaiseError] 422, 21521, N'The task is approved or finished. It cannot be changed.';

        IF ISNULL(@PlanCode, '') <> ''
        BEGIN
            IF EXISTS (SELECT 1 FROM #Day AS D WHERE D.[IsSelected] = 1 AND D.[HotelID] IS NULL)
                EXECUTE [system].[RaiseError] 422, 0, N'A passenger has no hotel. Complete the booking first.';
            IF @IsSub = 0 AND EXISTS (SELECT 1 FROM #Day AS D
                                      WHERE  D.[IsSelected] = 1
                                      AND   (D.[FlightAt] IS NULL OR D.[FlightCode] = 'FLXX 0000'))
                EXECUTE [system].[RaiseError] 422, 23279, N'The flight of a passenger is not valid.';
            IF (SELECT COUNT(DISTINCT D.[AirportCode]) FROM #Day AS D WHERE D.[IsSelected] = 1) > 1
                EXECUTE [system].[RaiseError] 400, 0, N'The flights must be of the same airport.';

            IF @IsSub = 1
                SET @Prefix = N'ST01';
            ELSE
                SELECT TOP (1) @AirportID = S.[AirportID],
                       @FlightMax   = IIF(@Direction = 1, S.[FlightMinuteArrival], S.[FlightMinuteDeparture]),
                       @FlightCount = IIF(@Direction = 1, S.[FlightCountArrival], S.[FlightCountDeparture]),
                       @HotelCount  = IIF(@Direction = 1, S.[HotelCountArrival], S.[HotelCountDeparture]),
                       @Prefix = JSON_VALUE(J.[Json], CONCAT('$.', CASE @ClassID WHEN 15824 THEN 'Private'
                                                                                 WHEN 15825 THEN 'Vip'
                                                                                 ELSE 'Code' END,
                                                             IIF(@Direction = 1, 'Arr', 'Dep'))),
                       @GroupCode = IIF(@ClassID = 15824 AND JSON_VALUE(J.[Json], IIF(@Direction = 1, '$.PrivateAOpr',
                                                                                      '$.PrivateDOpr')) = '1', '', NULL)
                FROM   [operation].[Parameters] AS S
                       INNER JOIN [system].[Geographics] AS G
                               ON G.[GeographicID] = S.[AirportID]
                       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
                WHERE  S.[Active] = 1
                AND    G.[GeographicCode] = (SELECT MAX(D.[AirportCode]) FROM #Day AS D WHERE D.[IsSelected] = 1)
                ORDER BY S.[ParametersID];

            IF @IsSub = 0 AND @AirportID IS NULL
                EXECUTE [system].[RaiseError] 422, 0, N'The airport has no operational settings.';

            /* ---------- + ve -: aynı ya da yakın uçağın var olan kodu ---------- */
            IF @PlanCode IN ('+', '-')
            BEGIN
                SELECT TOP (1) @PlanCode = X.[PlanCode]
                FROM  (SELECT T.[PlanCode], T.[TaskNo],
                              MAX(IIF(M.[FlightKey] = S.[FlightKey], 1, 0)) AS [IsSame]
                       FROM   [operation].[TransferTasks] AS T
                              INNER JOIN #Day AS M
                                      ON M.[TransferTaskID] = T.[TransferTaskID]
                              INNER JOIN (SELECT DISTINCT D.[FlightKey], D.[FlightAt], D.[AirportCode] FROM #Day AS D
                                          WHERE D.[IsSelected] = 1) AS S
                                      ON  S.[AirportCode] = M.[AirportCode]
                                      AND (S.[FlightKey] = M.[FlightKey]
                                           OR ABS(DATEDIFF(MINUTE, S.[FlightAt], M.[FlightAt])) <= 30)
                       WHERE  T.[TypeID] = 15800 + @Direction
                       AND    T.[IsApproved] = 0
                       AND    T.[IsFinished] = 0
                       AND    IIF(T.[ClassID] = 23242, 15823, T.[ClassID]) = IIF(@ClassID = 23242, 15823, @ClassID)
                       GROUP BY T.[PlanCode], T.[TaskNo]) AS X
                ORDER BY X.[IsSame] DESC, IIF(@PlanCode = '+', -1, 1) * X.[TaskNo];

                SET @PlanCode = IIF(@PlanCode IN ('+', '-'), 'AUTO', @PlanCode);
            END;

            /* ---------- Otomatik kod: ön ekin harfleri + o gün ve yönde sıradaki numara ---------- */
            IF @PlanCode IN ('0', 'AUTO', 'SELF', 'A', 'D', 'P', 'S', 'V', N'Ö')
            BEGIN
                IF @GroupCode IS NOT NULL
                    SELECT @GroupCode = UPPER(MAX(ISNULL(O.[GroupCode], '')))
                    FROM   [common].[Operators] AS O
                    WHERE  O.[OperatorID] IN (SELECT D.[OperatorID] FROM #Day AS D WHERE D.[IsSelected] = 1);

                SET @Prefix = UPPER(ISNULL(NULLIF(@Prefix, N''), IIF(@Direction = 1, N'A001', N'D001')));
                IF ISNULL(@GroupCode, N'') <> N''
                    SELECT @Letters = @GroupCode, @Digits = IIF(LEN(@GroupCode) = 2, 2, 1);
                ELSE
                    SELECT @Letters = LEFT(@Prefix, PATINDEX('%[0-9]%', @Prefix + N'0') - 1),
                           @Digits  = IIF(LEN(@Prefix) > LEN(@Letters), LEN(@Prefix) - LEN(@Letters), 1);

                SELECT @Number = ISNULL(MAX(TRY_CONVERT(int, X.[Rest])), 0) + 1
                FROM   [operation].[TransferTasks] AS T
                       CROSS APPLY (SELECT SUBSTRING(T.[PlanCode], LEN(@Letters) + 1, 6) AS [Rest]) AS X
                WHERE  T.[TaskDate] = @PlanDate
                AND    T.[TypeID] = 15800 + @Direction
                AND    T.[Active] = 1
                AND    LEFT(T.[PlanCode], LEN(@Letters)) = @Letters
                AND    X.[Rest] <> ''
                AND    X.[Rest] NOT LIKE '%[^0-9]%';

                SET @PlanCode = CONCAT(@Letters, IIF(LEN(@Number) < @Digits,
                                                     RIGHT(REPLICATE('0', @Digits) + CONVERT(varchar(6), @Number),
                                                           @Digits), CONVERT(varchar(6), @Number)));
                IF LEN(@PlanCode) > 6
                    EXECUTE [system].[RaiseError] 422, 0, N'The automatic code is too long. Enter a plan code.';
            END;

            SELECT TOP (1) @TaskID = T.[TransferTaskID]
            FROM   [operation].[TransferTasks] AS T
            WHERE  T.[TaskDate] = @PlanDate
            AND    T.[TypeID] = 15800 + @Direction
            AND    T.[PlanCode] = @PlanCode
            AND    T.[Active] = 1
            ORDER BY T.[TransferTaskID];

            IF EXISTS (SELECT 1 FROM [operation].[TransferTasks] AS T
                       WHERE  T.[TransferTaskID] = @TaskID AND (T.[IsApproved] = 1 OR T.[IsFinished] = 1))
                EXECUTE [system].[RaiseError] 422, 21521, N'The task is approved or finished. It cannot be changed.';
            IF EXISTS (SELECT 1 FROM [operation].[TransferTasks] AS T
                       WHERE  T.[TransferTaskID] = @TaskID AND T.[AirportID] <> @AirportID)
                EXECUTE [system].[RaiseError] 422, 0, N'The plan code is used for another airport on that day.';

            /* ---------- Sınırlar: aracın bütün yolcularına bakılır ---------- */
            IF ISNULL(@SkipLimits, 0) = 0
            BEGIN
                -- RefreshPlanTasks'ın #Members tablosuyla aynı ad kullanılmaz: iç yordam dıştakinin sütunlarını görür.
                SELECT D.[BookingID], D.[HotelID], D.[ClassID], D.[FlightCode], D.[FlightAt], D.[IsSelected]
                INTO   #Load
                FROM   #Day AS D
                WHERE  D.[IsSelected] = 1
                OR     D.[TransferTaskID] = @TaskID;

                IF (SELECT COUNT(DISTINCT IIF(M.[ClassID] = 23242, 15823, M.[ClassID])) FROM #Load AS M) > 1
                    EXECUTE [system].[RaiseError] 422, 23289, N'The transfer type is different.';
                IF EXISTS (SELECT 1 FROM #Load AS M
                           WHERE  M.[IsSelected] = 0
                           AND    M.[ClassID] = 15824
                           AND    M.[BookingID] NOT IN (SELECT S.[BookingID] FROM #Load AS S
                                                        WHERE S.[IsSelected] = 1))
                    EXECUTE [system].[RaiseError] 422, 23301, N'The private vehicle belongs to another booking.';

                IF @IsSub = 0
                BEGIN
                    IF (SELECT COUNT(DISTINCT M.[HotelID]) FROM #Load AS M) > 1
                       AND NOT EXISTS (SELECT 1
                                       FROM   [operation].[RouteHotels] AS R
                                       WHERE  R.[Type] = 101
                                       AND    R.[Active] = 1
                                       AND    R.[HotelID] IN (SELECT M.[HotelID] FROM #Load AS M)
                                       GROUP BY R.[RouteID]
                                       HAVING COUNT(DISTINCT R.[HotelID]) = (SELECT COUNT(DISTINCT M.[HotelID])
                                                                             FROM #Load AS M))
                        EXECUTE [system].[RaiseError] 422, 23393, N'The hotels have no common route.';
                    IF (SELECT COUNT(DISTINCT M.[HotelID]) FROM #Load AS M) > @HotelCount
                        EXECUTE [system].[RaiseError] 422, 23248, N'The task has too many hotels.';
                    IF (SELECT COUNT(DISTINCT M.[FlightCode]) FROM #Load AS M) > @FlightCount
                        EXECUTE [system].[RaiseError] 422, 23249, N'The task has too many flights.';
                    IF (SELECT DATEDIFF(MINUTE, MIN(M.[FlightAt]), MAX(M.[FlightAt])) FROM #Load AS M) > @FlightMax
                        EXECUTE [system].[RaiseError] 422, 23252, N'The flight times are too far apart.';
                END;
            END;

            IF @TaskID IS NULL
            BEGIN
                SET @TaskID = NEXT VALUE FOR [operation].[TransferTaskID];

                INSERT INTO [operation].[TransferTasks]
                       ([TransferTaskID], [TypeID], [TaskDate], [PlanCode], [TaskNo], [AirportID], [RouteID], [ClassID],
                        [CreatedBy], [CreatedTerminal])
                SELECT @TaskID, 15800 + @Direction, @PlanDate, @PlanCode,
                       (SELECT ISNULL(MAX(T.[TaskNo]), CHOOSE(@Direction, 1000, 5000, 8000)) + 1
                        FROM   [operation].[TransferTasks] AS T
                        WHERE  T.[TaskDate] = @PlanDate AND T.[TypeID] = 15800 + @Direction AND T.[Active] = 1),
                       @AirportID, NULLIF(@RouteID, 0), @ClassID, @UserId, @UserTerminal;
            END;
        END
        ELSE IF @PlanCode IS NULL AND EXISTS (SELECT 1 FROM #Day AS D
                                              WHERE D.[IsSelected] = 1 AND D.[TransferTaskID] IS NULL)
            EXECUTE [system].[RaiseError] 422, 0, N'Plan the passenger before entering a time.';

        -- Gidilen oteli sonradan değişen ara transfer listede yeni görünür; kaydı yenilenir, ikincisi açılmaz.
        IF @IsSub = 1
        BEGIN
            UPDATE D
            SET    [GuestTransferID] = G.[GuestTransferID], [TransferTaskID] = T.[TransferTaskID]
            FROM   #Day AS D
                   INNER JOIN [operation].[GuestTransfers] AS G
                           ON  G.[BookingGuestID] = D.[BookingGuestID]
                           AND G.[TransferDate] = @PlanDate
                           AND G.[HotelID] = D.[HotelID]
                           AND G.[BookingFlightID] IS NULL
                           AND G.[Active] = 1
                   LEFT JOIN [operation].[TransferTasks] AS T
                          ON  T.[TransferTaskID] = G.[TransferTaskID]
                          AND T.[IsApproved] = 0
                          AND T.[IsFinished] = 0
            WHERE  D.[IsSelected] = 1
            AND    D.[GuestTransferID] IS NULL;

            UPDATE G
            SET    [TargetHotelID] = D.[TargetHotelID]
            FROM   [operation].[GuestTransfers] AS G
                   INNER JOIN #Day AS D
                           ON D.[GuestTransferID] = G.[GuestTransferID]
            WHERE  D.[IsSelected] = 1
            AND    G.[TargetHotelID] <> D.[TargetHotelID];
        END;

        SELECT DISTINCT V.[ID]
        INTO   #Changed
        FROM   #Day AS D
               CROSS APPLY (VALUES (D.[TransferTaskID]), (IIF(@PlanCode IS NULL, NULL, @TaskID))) AS V ([ID])
        WHERE  D.[IsSelected] = 1
        AND    V.[ID] IS NOT NULL;

        -- Otel, plan yapıldığı andaki konaklamadır; planı kalkanın saati de kalkar.
        UPDATE G
        SET    [TransferTaskID] = IIF(@PlanCode IS NULL, G.[TransferTaskID], @TaskID),
               [HotelID] = D.[HotelID],
               [ClassID] = D.[ClassID],
               [PlanTime] = CASE WHEN @PlanCode IS NOT NULL THEN NULL ELSE @Time END,
               [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [operation].[GuestTransfers] AS G
               INNER JOIN #Day AS D
                       ON D.[GuestTransferID] = G.[GuestTransferID]
        WHERE  D.[IsSelected] = 1;

        IF @TaskID IS NOT NULL
            INSERT INTO [operation].[GuestTransfers]
                   ([BookingID], [BookingGuestID], [BookingFlightID], [TransferDate], [HotelID], [TargetHotelID],
                    [ClassID], [TransferTaskID], [CreatedBy], [CreatedTerminal])
            SELECT D.[BookingID], D.[BookingGuestID], D.[BookingFlightID], IIF(@IsSub = 1, @PlanDate, NULL),
                   D.[HotelID], D.[TargetHotelID], D.[ClassID], @TaskID, @UserId, @UserTerminal
            FROM   #Day AS D
            WHERE  D.[IsSelected] = 1
            AND    D.[GuestTransferID] IS NULL;

        SELECT @TaskIDs = STRING_AGG(CONVERT(varchar(max), C.[ID]), ',') FROM #Changed AS C;
        DECLARE @NewTimes bit = IIF(@PlanCode IS NULL, 0, 1);
        IF @TaskIDs IS NOT NULL
            EXECUTE [operation].[RefreshPlanTasks] @TaskIDs, @PlanDate, @NewTimes, @UserId, @UserTerminal;

        -- Kodla birlikte verilen saat hesaplananın yerine geçer.
        IF @Time IS NOT NULL AND @TaskID IS NOT NULL
        BEGIN
            UPDATE G
            SET    [PlanTime] = @Time
            FROM   [operation].[GuestTransfers] AS G
                   INNER JOIN #Day AS D
                           ON  D.[BookingGuestID] = G.[BookingGuestID]
                           AND D.[IsSelected] = 1
            WHERE  G.[TransferTaskID] = @TaskID
            AND    G.[Active] = 1;

            EXECUTE [operation].[RefreshPlanTasks] @TaskIDs, @PlanDate, 0, @UserId, @UserTerminal;
        END;

        COMMIT TRANSACTION;

        SELECT ISNULL(@TaskID, @PlanDay) AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* Araç görevi. UPDATE: NULL parametre eskisini korur, 0 kişi / araç alanını boşaltır. Yalnızca araç değiştirilirse
   tipi, taşıyıcısı, plakası ve sürücüsü araçtan gelir. Başlangıç saati eskisine en yakın güne, bitiş
   başlangıçtan sonraki ilk saate yazılır. Onaylı ya da bitmiş görevde yalnızca bu iki işaret değişir. DELETE görevi
   siler, yolcularını plansız bırakır. Görev planla açılır: CREATE yoktur. */
CREATE OR ALTER PROCEDURE [operation].[CrudOperationPlanTasks]
(
    @TransferTaskID int,
    @Type           int           = NULL,
    @StartTime      varchar(8)    = NULL,
    @EndTime        varchar(8)    = NULL,
    @VehicleTypeID  int           = NULL,
    @VehicleID      int           = NULL,
    @CarrierID      int           = NULL,
    @Plate          varchar(16)   = NULL,
    @DriverID       int           = NULL,
    @GuideID        int           = NULL,
    @TransferistID  int           = NULL,
    @MeetingPoint   nvarchar(80)  = NULL,
    @ReturnPoint    nvarchar(80)  = NULL,
    @TransferNotes  nvarchar(540) = NULL,
    @InternalNotes  nvarchar(180) = NULL,
    @IsApproved     bit           = NULL,
    @IsFinished     bit           = NULL,
    @RowVersion     bigint        = NULL,
    @UserId         int,
    @UserTerminal   varchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID      int;
    DECLARE @Grant       int = IIF(@Request = 'DELETE', 10441, 10442);
    DECLARE @RowVer      bigint;
    DECLARE @TaskDate    date;
    DECLARE @StartAt     datetime2(0);
    DECLARE @EndAt       datetime2(0);
    DECLARE @WasClosed   bit;
    DECLARE @StaysClosed bit;
    DECLARE @OldVehicle  int;
    DECLARE @OldType     int;
    DECLARE @OldCarrier  int;
    DECLARE @OldDriver   int;
    DECLARE @OldPlate    varchar(16);
    DECLARE @Start       time(0) = TRY_CONVERT(time(0), NULLIF(LEFT(@StartTime, 5), ''));
    DECLARE @End         time(0) = TRY_CONVERT(time(0), NULLIF(LEFT(@EndTime, 5), ''));

    IF ISNULL(@Request, '') NOT IN ('UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be UPDATE or DELETE.';

    -- Silme isteği ekranı söylemez: ara transfer kendi ekranının, diğerleri yetkinin bulunduğu ekranın formundandır.
    IF @Type IS NULL
        SELECT @Type = CASE WHEN EXISTS (SELECT 1 FROM [operation].[TransferTasks] AS T
                                         WHERE  T.[TransferTaskID] = @TransferTaskID AND T.[TypeID] = 15803) THEN 3
                            WHEN EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                                         WHERE  G.[Form] = [system].[EntityFormID]('OperationPlans', 2)
                                         AND    G.[Grants] BETWEEN 10439 AND @Grant) THEN 2
                            ELSE 1 END;
    IF @Type NOT BETWEEN 1 AND 3
        EXECUTE [system].[RaiseError] 400, 0, N'The screen is not valid.';

    SET @FormID = [system].[EntityFormID]('OperationPlans', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Grant;

    IF (@StartTime IS NOT NULL AND @Start IS NULL) OR (@EndTime IS NOT NULL AND @End IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'The time is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [operation].[BeginTransferWrite];

        SELECT @RowVer = CONVERT(bigint, T.[Version]), @TaskDate = T.[TaskDate], @StartAt = T.[StartAt],
               @EndAt = T.[EndAt], @WasClosed = IIF(T.[IsApproved] = 1 OR T.[IsFinished] = 1, 1, 0),
               @StaysClosed = IIF(ISNULL(@IsApproved, T.[IsApproved]) = 1 OR ISNULL(@IsFinished, T.[IsFinished]) = 1,
                                  1, 0),
               @OldVehicle = T.[VehicleID], @OldType = T.[VehicleTypeID], @OldCarrier = T.[CarrierID],
               @OldDriver = T.[DriverID], @OldPlate = T.[Plate]
        FROM   [operation].[TransferTasks] AS T WITH (UPDLOCK, HOLDLOCK)
        WHERE  T.[TransferTaskID] = @TransferTaskID
        AND    T.[Active] = 1
        AND   ((@Type = 3 AND T.[TypeID] = 15803) OR (@Type < 3 AND T.[TypeID] IN (15801, 15802)));

        IF @RowVer IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        IF @WasClosed = 1
           AND (@Request = 'DELETE'
                OR (@StaysClosed = 1
                    AND COALESCE(@StartTime, @EndTime, @Plate, @MeetingPoint, @ReturnPoint, @TransferNotes,
                                 @InternalNotes, CONVERT(nvarchar(12), COALESCE(@VehicleTypeID, @VehicleID,
                                 @CarrierID, @DriverID, @GuideID, @TransferistID))) IS NOT NULL))
            EXECUTE [system].[RaiseError] 422, 21521, N'The task is approved or finished. It cannot be changed.';

        IF @Request = 'UPDATE'
        BEGIN
            -- Ekran bütün alanları gönderir: araç değişti, ona bağlı alan olduğu gibi geldiyse aracınki alınır.
            IF @VehicleID > 0 AND @VehicleID <> ISNULL(@OldVehicle, 0)
                SELECT @VehicleTypeID = IIF(ISNULL(@VehicleTypeID, 0) = ISNULL(@OldType, 0), V.[TypeID],
                                            ISNULL(@VehicleTypeID, V.[TypeID])),
                       @CarrierID     = IIF(ISNULL(@CarrierID, 0) = ISNULL(@OldCarrier, 0), V.[ProviderID],
                                            ISNULL(@CarrierID, V.[ProviderID])),
                       @DriverID      = IIF(ISNULL(@DriverID, 0) = ISNULL(@OldDriver, 0), V.[DriverID],
                                            ISNULL(@DriverID, V.[DriverID])),
                       @Plate         = IIF(ISNULL(@Plate, '') = ISNULL(@OldPlate, ''), ISNULL(V.[Plate], ''),
                                            ISNULL(@Plate, ISNULL(V.[Plate], '')))
                FROM   [operation].[Vehicles] AS V
                WHERE  V.[VehiclesID] = @VehicleID;

            IF (@VehicleID > 0 AND NOT EXISTS (SELECT 1 FROM [operation].[Vehicles] AS V
                                               WHERE V.[VehiclesID] = @VehicleID))
               OR (@VehicleTypeID > 0 AND NOT EXISTS (SELECT 1 FROM [operation].[Operations] AS O
                                                      WHERE O.[OperationID] = @VehicleTypeID AND O.[Types] = 1633))
               OR (@CarrierID > 0 AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS C
                                                  WHERE C.[CompanyID] = @CarrierID))
                EXECUTE [system].[RaiseError] 400, 0, N'The vehicle or the transfer company is not valid.';
            IF EXISTS (SELECT 1 FROM (VALUES (@DriverID), (@GuideID), (@TransferistID)) AS I ([ID])
                       WHERE  I.[ID] > 0
                       AND    NOT EXISTS (SELECT 1 FROM [operation].[Persons] AS P WHERE P.[PersonID] = I.[ID]))
                EXECUTE [system].[RaiseError] 400, 0, N'The guide, the transferist or the driver is not valid.';

            IF @Start IS NOT NULL
                SELECT TOP (1) @StartAt = X.[At]
                FROM  (VALUES (-1), (0), (1)) AS D ([Days])
                       CROSS APPLY (SELECT DATEADD(MINUTE, DATEDIFF(MINUTE, '00:00', @Start), DATEADD(DAY, D.[Days],
                                                   CONVERT(datetime2(0), @TaskDate))) AS [At]) AS X
                ORDER BY ABS(DATEDIFF(MINUTE, X.[At], ISNULL(@StartAt, DATEADD(HOUR, 12,
                                                                              CONVERT(datetime2(0), @TaskDate)))));
            IF @End IS NOT NULL
                SET @EndAt = DATEADD(MINUTE, DATEDIFF(MINUTE, '00:00', @End),
                                     CONVERT(datetime2(0), CONVERT(date, ISNULL(@StartAt, @TaskDate))));
            IF @EndAt < @StartAt
                SET @EndAt = DATEADD(DAY, 1, @EndAt);

            UPDATE [operation].[TransferTasks]
            SET    [StartAt] = @StartAt, [EndAt] = @EndAt,
                   [VehicleTypeID] = IIF(@VehicleTypeID IS NULL, [VehicleTypeID], NULLIF(@VehicleTypeID, 0)),
                   [VehicleID] = IIF(@VehicleID IS NULL, [VehicleID], NULLIF(@VehicleID, 0)),
                   [CarrierID] = IIF(@CarrierID IS NULL, [CarrierID], NULLIF(@CarrierID, 0)),
                   [Plate] = ISNULL(@Plate, [Plate]),
                   [DriverID] = IIF(@DriverID IS NULL, [DriverID], NULLIF(@DriverID, 0)),
                   [GuideID] = IIF(@GuideID IS NULL, [GuideID], NULLIF(@GuideID, 0)),
                   [TransferistID] = IIF(@TransferistID IS NULL, [TransferistID], NULLIF(@TransferistID, 0)),
                   [MeetingPoint] = ISNULL(@MeetingPoint, [MeetingPoint]),
                   [ReturnPoint] = ISNULL(@ReturnPoint, [ReturnPoint]),
                   [TransferNotes] = ISNULL(@TransferNotes, [TransferNotes]),
                   [InternalNotes] = ISNULL(@InternalNotes, [InternalNotes]),
                   [IsApproved] = ISNULL(@IsApproved, [IsApproved]), [IsFinished] = ISNULL(@IsFinished, [IsFinished]),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TransferTaskID] = @TransferTaskID;
        END
        ELSE
        BEGIN
            UPDATE [operation].[GuestTransfers]
            SET    [TransferTaskID] = NULL, [PlanTime] = NULL, [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TransferTaskID] = @TransferTaskID;

            UPDATE [operation].[TransferTasks]
            SET    [Active] = IIF([TransferTaskID] = @TransferTaskID, 9, [Active]),
                   [MainTaskID] = NULLIF([MainTaskID], @TransferTaskID), [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TransferTaskID] = @TransferTaskID
            OR    ([TaskDate] = @TaskDate AND [MainTaskID] = @TransferTaskID AND [Active] = 1);
        END;

        COMMIT TRANSACTION;

        SELECT @TransferTaskID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* Metinler: ekranların yeni metinleri. Ötekiler var olan caption'lardır. */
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
                (1952, N'Unplanned Only', N'Yalnızca Plansızlar'),
                (1953, N'Plan Date', N'Plan Tarihi'),
                (1954, N'Target Hotel', N'Gidilen Otel'),
                (1955, N'Automatic Code', N'Otomatik Kod'),
                (1956, N'UETDS No', N'UETDS No')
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
    AND    [Order] BETWEEN 1952 AND 1956
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: Transfer Planlama, İkili Planlama, Ara Transferler. */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"operationplans","type":', V.[EntityType],
                                  N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 159',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (12247, 1), (12249, 2), (12252, 3)) AS V ([FormID], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'operationplans'
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: menü kayıtları, yetki satırları ve girişin durumu. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G
        WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [GrantRows],
       (SELECT P.[IntValue] FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'TransferEntryOpen') AS [EntryOpen]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (12247, 12249, 12252)
ORDER BY S.[SystemID];
GO
