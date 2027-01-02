/* ============================================================================
   HappyVerse - Tur transfer planı (Operasyon > Turlar > Transferler, FormID 10319; 31.12.2026)
   Tekrar çalıştırılabilir. Önce 000-153 çalışmış olmalıdır; ardından R001 ve R002 yeniden çalışır.

   Tablolar: [excursion].[TransferTasks] tur gününün araç görevi: saat, araç, taşıyıcı, sürücü, rehber, transferist
             [excursion].[TicketPlans]   satışın planı: toplayan görev, dağıtan görev, alış saati. Satış başına tek
                                         satırdır; plan kaldırılınca iki görev de boşalır.
   Görev türü: 15804 günlük tur : aynı araç toplar ve dağıtır (toplama ve dağıtma kodu aynı)
               15805 toplama, 15806 dağıtma : kodlar farklıysa her biri için ayrı görev açılır
   Kurallar : - Kod girilince o günün, turun ve türün aynı kodlu görevi bulunur; yoksa açılır (numara günde 6001'den).
              - Plan, görevin turu ve günü satışınkiyle aynı olduğu ve satış geçerli kaldığı sürece sayılır
                ([TicketPlanRows]): başka güne alınan ya da iptal edilen bilet kendiliğinden plansız kalır.
              - Görevin yolcu sayısı saklanmaz, biletlerinden sayılır.
              - Planı değişen görevde ilk alış saati değiştiyse başlangıç bundan 60 dakika öncesine, bitiş 5 saat
                sonrasına alınır; yolcu sayısı başka araç tipine geçtiyse o tipin ilk aracı seçilir. İkisi de
                değişmediyse elle verilen saat ve araç korunur. Kilitli günde seçilmiş araç değişmez.
              - Yolcusu kalmayan görev silinir; kilitli günde silinmez.
              - Onaylı ya da bitmiş görevin biletleri ve alanları değişmez (422); önce onayı kaldırılır.
              - Gün kilidi ([TourDayLocks], 152) bilet satışını durdurur, planlamayı durdurmaz.
   Kayıt    : biletlerle aynı anahtar: 'TicketEntryOpen' = 0 iken Crud yordamları 422 döner (plan eski sistemde
              yapılır, aktarım 155); 1 olunca aktarım çalışmaz.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TransferTaskID]'))
    CREATE SEQUENCE [excursion].[TransferTaskID] AS int START WITH 1000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[excursion].[TransferTasks]', N'U') IS NULL
    CREATE TABLE [excursion].[TransferTasks]
    (
        [TransferTaskID]   int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TransferTaskID]),
        [TypeID]           int            NOT NULL,
        [ExcursionID]      int            NOT NULL,
        [TourDate]         date           NOT NULL,
        [PlanCode]         varchar(6)     NOT NULL DEFAULT (''),
        [TaskNo]           int            NOT NULL,
        [MainTaskID]       int            NULL,          -- bağlı olduğu ana görev; boşsa kendisi
        [StartTime]        time(0)        NULL,          -- gece yarısından sonra biten görevde bitiş daha küçüktür
        [EndTime]          time(0)        NULL,
        [FirstTime]        time(0)        NULL,          -- son hesaptaki ilk alış saati
        [SuggestedTypeID]  int            NULL,          -- yolcu sayısının son hesapta gösterdiği araç tipi
        [VehicleTypeID]    int            NULL,
        [VehicleID]        int            NULL,
        [CarrierID]        int            NULL,
        [Plate]            varchar(16)    NOT NULL DEFAULT (''),
        [DriverID]         int            NULL,
        [GuideID]          int            NULL,
        [TransferistID]    int            NULL,
        [MeetingPoint]     nvarchar(80)   NOT NULL DEFAULT (N''),
        [ReturnPoint]      nvarchar(80)   NOT NULL DEFAULT (N''),
        [TransferNotes]    nvarchar(540)  NOT NULL DEFAULT (N''),
        [InternalNotes]    nvarchar(180)  NOT NULL DEFAULT (N''),
        [IsApproved]       bit            NOT NULL DEFAULT ((0)),
        [IsFinished]       bit            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_excursion_TransferTasks] PRIMARY KEY CLUSTERED ([TransferTaskID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_excursion_TransferTasks_Tours] FOREIGN KEY ([ExcursionID])
            REFERENCES [common].[Excursions] ([ExcursionID]),
        CONSTRAINT [CK_excursion_TransferTasks_Type] CHECK ([TypeID] IN (15804, 15805, 15806)),
        INDEX [IX_excursion_TransferTasks_TourDate] ([TourDate], [ExcursionID])
            INCLUDE ([TypeID], [PlanCode], [Active]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TransferTasksHistory]));
GO

IF OBJECT_ID(N'[excursion].[TicketPlans]', N'U') IS NULL
    CREATE TABLE [excursion].[TicketPlans]
    (
        [TicketSaleID]     int            NOT NULL,
        [PickupTaskID]     int            NULL,
        [DropTaskID]       int            NULL,
        [PlanTime]         time(0)        NULL,          -- boşsa satışın alış saati geçerlidir
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_excursion_TicketPlans] PRIMARY KEY CLUSTERED ([TicketSaleID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_excursion_TicketPlans_Sales] FOREIGN KEY ([TicketSaleID])
            REFERENCES [excursion].[TicketSales] ([TicketSaleID]),
        CONSTRAINT [FK_excursion_TicketPlans_Pickup] FOREIGN KEY ([PickupTaskID])
            REFERENCES [excursion].[TransferTasks] ([TransferTaskID]),
        CONSTRAINT [FK_excursion_TicketPlans_Drop] FOREIGN KEY ([DropTaskID])
            REFERENCES [excursion].[TransferTasks] ([TransferTaskID]),
        INDEX [IX_excursion_TicketPlans_Pickup] ([PickupTaskID]) WHERE [PickupTaskID] IS NOT NULL,
        INDEX [IX_excursion_TicketPlans_Drop] ([DropTaskID]) WHERE [DropTaskID] IS NOT NULL,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TicketPlansHistory]));
GO

/* Geçerli satışlar ve geçerli planları. Görevi silinmiş, turu ya da günü satışınkinden farklı olan plan yok sayılır.
   PlannedTime: planın saati, yoksa satışın alış saati. */
CREATE OR ALTER FUNCTION [excursion].[TicketPlanRows] ()
RETURNS TABLE
AS
RETURN
    SELECT S.[TicketSaleID], S.[ExcursionID], S.[TourDate], S.[HotelID], S.[Adult], S.[Child], S.[Infant],
           S.[PickupTime], A.[TransferTaskID] AS [PickupTaskID], D.[TransferTaskID] AS [DropTaskID],
           A.[PlanCode] AS [PickupCode], D.[PlanCode] AS [DropCode],
           IIF(ISNULL(A.[TransferTaskID], D.[TransferTaskID]) IS NULL, NULL, P.[PlanTime]) AS [PlanTime],
           COALESCE(IIF(ISNULL(A.[TransferTaskID], D.[TransferTaskID]) IS NULL, NULL, P.[PlanTime]), S.[PickupTime])
               AS [PlannedTime]
    FROM   [excursion].[TicketSales] AS S
           LEFT JOIN [excursion].[TicketPlans] AS P
                  ON P.[TicketSaleID] = S.[TicketSaleID]
           LEFT JOIN [excursion].[TransferTasks] AS A
                  ON  A.[TransferTaskID] = P.[PickupTaskID]
                  AND A.[ExcursionID] = S.[ExcursionID]
                  AND A.[TourDate] = S.[TourDate]
                  AND A.[Active] = 1
           LEFT JOIN [excursion].[TransferTasks] AS D
                  ON  D.[TransferTaskID] = P.[DropTaskID]
                  AND D.[ExcursionID] = S.[ExcursionID]
                  AND D.[TourDate] = S.[TourDate]
                  AND D.[Active] = 1
    WHERE  S.[Active] = 1
    AND    S.[Status] = 1;
GO

/* Turların günü. Yetki: Transferler (10319) Read.
   Günün satışı ya da görevi olan turları; yolcu sayısı, plansız bilet sayısı, görev sayısı ve gün kilidiyle.
   EntryOpen 1 ise plan bu sistemde yapılır. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourDayLocksList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @TourDate date       = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID    int = [system].[EntityFormID]('TourDayLocks', 0);
    DECLARE @EntryOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                     WHERE P.[Code] = 'TicketEntryOpen'), 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @TourDate IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The tour date is required.';

    SELECT X.[ExcursionID], COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), E.[ExcursionCode], N'')
               AS [ExcursionName],
           CONVERT(varchar(10), @TourDate, 23) AS [TourDate], X.[Tickets], X.[Unplanned], X.[Adult], X.[Child],
           X.[Infant], X.[Adult] + X.[Child] AS [TotalPax], X.[Tasks],
           ISNULL(L.[TourDayLockID], 0) AS [TourDayLockID], CONVERT(int, ISNULL(L.[IsLocked], 0)) AS [IsLocked],
           ISNULL(CONVERT(bigint, L.[Version]), 0) AS [RowVersion], @EntryOpen AS [EntryOpen]
    FROM  (SELECT R.[ExcursionID], SUM(R.[Tickets]) AS [Tickets], SUM(R.[Unplanned]) AS [Unplanned],
                  SUM(R.[Adult]) AS [Adult], SUM(R.[Child]) AS [Child], SUM(R.[Infant]) AS [Infant],
                  SUM(R.[Tasks]) AS [Tasks]
           FROM  (SELECT P.[ExcursionID], 1 AS [Tickets],
                         IIF(P.[PickupTaskID] IS NULL AND P.[DropTaskID] IS NULL, 1, 0) AS [Unplanned],
                         CONVERT(int, P.[Adult]) AS [Adult], CONVERT(int, P.[Child]) AS [Child],
                         CONVERT(int, P.[Infant]) AS [Infant], 0 AS [Tasks]
                  FROM   [excursion].[TicketPlanRows]() AS P
                  WHERE  P.[TourDate] = @TourDate
                  UNION ALL
                  SELECT T.[ExcursionID], 0, 0, 0, 0, 0, 1
                  FROM   [excursion].[TransferTasks] AS T
                  WHERE  T.[TourDate] = @TourDate
                  AND    T.[Active] = 1) AS R
           GROUP BY R.[ExcursionID]) AS X
           INNER JOIN [common].[Excursions] AS E
                   ON E.[ExcursionID] = X.[ExcursionID]
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS N
           LEFT JOIN [excursion].[TourDayLocks] AS L
                  ON  L.[ExcursionID] = X.[ExcursionID]
                  AND L.[TourDate] = @TourDate
                  AND L.[Active] = 1
    ORDER BY [ExcursionName], X.[ExcursionID]
    OPTION (RECOMPILE);
END
GO

/* Tek gün kilidi. Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourDayLocksItem]
(
    @TourDayLockID int,
    @UserId        int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TourDayLocks', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT L.[TourDayLockID], L.[ExcursionID], CONVERT(varchar(10), L.[TourDate], 23) AS [TourDate],
           CONVERT(int, L.[IsLocked]) AS [IsLocked], CONVERT(bigint, L.[Version]) AS [RowVersion]
    FROM   [excursion].[TourDayLocks] AS L
    WHERE  L.[TourDayLockID] = @TourDayLockID
    AND    L.[Active] = 1;
END
GO

/* Biletlerin planı. Yetki: Transferler (10319) Read.
   @View = 0: biletler. @DateFrom - @DateTo tur günleri (en çok 400 gün); @TransferTaskID verilirse o görevin
              biletleri (tarih gerekmez). @Unplanned 1 yalnızca plansızlar
   @View = 1: @DateFrom gününün otelleri: aynı otelin aynı kodlu ve saatli biletleri tek satırdır; TicketSaleIDs satırın
              biletleridir (kayıtta OtherSales olarak geri verilir) */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketPlansList]
(
    @UserId         int,
    @Language       varchar(3) = 'EN',
    @View           tinyint    = 0,
    @DateFrom       date       = NULL,
    @DateTo         date       = NULL,
    @ExcursionID    int        = NULL,
    @TransferTaskID int        = NULL,
    @Unplanned      bit        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TicketPlans', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SET @DateTo = IIF(@View = 1, @DateFrom, ISNULL(@DateTo, @DateFrom));

    IF ISNULL(@TransferTaskID, 0) = 0 AND (@DateFrom IS NULL OR DATEDIFF(DAY, @DateFrom, @DateTo) NOT BETWEEN 0 AND 400)
        EXECUTE [system].[RaiseError] 400, 0, N'The date range is not valid.';

    SELECT P.[TicketSaleID], P.[ExcursionID], P.[TourDate], P.[HotelID], P.[Adult], P.[Child], P.[Infant],
           P.[PickupTime], P.[PickupTaskID], P.[DropTaskID], P.[PickupCode], P.[DropCode], P.[PlannedTime]
    INTO   #Plans
    FROM   [excursion].[TicketPlanRows]() AS P
    WHERE (@DateFrom IS NULL OR P.[TourDate] BETWEEN @DateFrom AND @DateTo)
    AND   (ISNULL(@ExcursionID, 0) = 0 OR P.[ExcursionID] = @ExcursionID)
    AND   (ISNULL(@TransferTaskID, 0) = 0 OR P.[PickupTaskID] = @TransferTaskID OR P.[DropTaskID] = @TransferTaskID)
    AND   (ISNULL(@Unplanned, 0) = 0 OR (P.[PickupTaskID] IS NULL AND P.[DropTaskID] IS NULL))
    OPTION (RECOMPILE);

    IF @View = 1
    BEGIN
        SELECT X.[TicketSaleID], X.[TicketSaleIDs], X.[ExcursionID], X.[HotelID],
               ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ExcursionName],
               COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode], N'') AS [HotelName],
               ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N'')) AS [RegionName],
               ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [SubRegionName], X.[Tickets], X.[Adult],
               X.[Child], X.[Infant], X.[Adult] + X.[Child] AS [TotalPax],
               ISNULL(CONVERT(varchar(5), X.[PickupTime]), '') AS [PickupTime],
               ISNULL(CONVERT(varchar(5), X.[PlannedTime]), '') AS [PlanTime], X.[PickupCode], X.[DropCode]
        FROM  (SELECT MIN(P.[TicketSaleID]) AS [TicketSaleID],
                      STRING_AGG(CONVERT(varchar(max), P.[TicketSaleID]), ',') WITHIN GROUP (ORDER BY P.[TicketSaleID])
                          AS [TicketSaleIDs],
                      P.[ExcursionID], P.[HotelID], P.[PickupTime], P.[PlannedTime],
                      ISNULL(P.[PickupCode], '') AS [PickupCode], ISNULL(P.[DropCode], '') AS [DropCode],
                      COUNT(*) AS [Tickets], SUM(CONVERT(int, P.[Adult])) AS [Adult],
                      SUM(CONVERT(int, P.[Child])) AS [Child], SUM(CONVERT(int, P.[Infant])) AS [Infant]
               FROM   #Plans AS P
               GROUP BY P.[ExcursionID], P.[HotelID], P.[PickupTime], P.[PlannedTime], P.[PickupTaskID],
                        P.[DropTaskID], P.[PickupCode], P.[DropCode]) AS X
               INNER JOIN [common].[Excursions] AS E
                       ON E.[ExcursionID] = X.[ExcursionID]
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
               INNER JOIN [common].[Hotels] AS H
                       ON H.[HotelID] = X.[HotelID]
               OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = H.[SubRegionID]
               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
               LEFT JOIN [system].[Geographics] AS U
                      ON U.[GeographicID] = G.[UpperID]
               OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS RN
        ORDER BY [ExcursionName], ISNULL(U.[TransferOrder], 0), ISNULL(G.[TransferOrder], 0), X.[PlannedTime],
                 [HotelName], X.[TicketSaleID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT P.[TicketSaleID], ISNULL(T.[TicketCode], '') AS [TicketCode], P.[ExcursionID],
           ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ExcursionName],
           CONVERT(varchar(10), P.[TourDate], 23) AS [TourDate], CONVERT(varchar(10), S.[SoldDate], 23) AS [SoldDate],
           P.[HotelID], COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode], N'') AS [HotelName],
           ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N'')) AS [RegionName],
           ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [SubRegionName],
           ISNULL(O.[OperatorCode], '') AS [OperatorCode], S.[Voucher], S.[RoomNumber],
           ISNULL(X.[FullName], N'') AS [ClientName], P.[Adult], P.[Child], P.[Infant],
           P.[Adult] + P.[Child] AS [TotalPax],
           ISNULL(CONVERT(varchar(5), P.[PickupTime]), '') AS [PickupTime],
           ISNULL(CONVERT(varchar(5), P.[PlannedTime]), '') AS [PlanTime], ISNULL(P.[PickupCode], '') AS [PickupCode],
           ISNULL(P.[DropCode], '') AS [DropCode], ISNULL(P.[PickupTaskID], 0) AS [PickupTaskID],
           ISNULL(P.[DropTaskID], 0) AS [DropTaskID], S.[Notes]
    FROM   #Plans AS P
           INNER JOIN [excursion].[TicketSales] AS S
                   ON S.[TicketSaleID] = P.[TicketSaleID]
           LEFT JOIN [excursion].[Tickets] AS T
                  ON T.[TicketID] = S.[TicketID]
           INNER JOIN [common].[Excursions] AS E
                   ON E.[ExcursionID] = P.[ExcursionID]
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = P.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
           LEFT JOIN [system].[Geographics] AS U
                  ON U.[GeographicID] = G.[UpperID]
           OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS RN
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = S.[OperatorID]
           OUTER APPLY (SELECT TOP (1) M.[FullName]
                        FROM   [excursion].[TicketPaxes] AS M
                        WHERE  M.[TicketSaleID] = P.[TicketSaleID]
                        AND    M.[Active] = 1
                        ORDER BY IIF(M.[FullName] = N'', 1, 0), M.[PaxNo]) AS X
    ORDER BY P.[TourDate], [ExcursionName], ISNULL(U.[TransferOrder], 0), ISNULL(G.[TransferOrder], 0),
             P.[PlannedTime], [HotelName], T.[TicketCode], P.[TicketSaleID]
    OPTION (RECOMPILE);
END
GO

/* Tek biletin planı. Satış geçerli değilse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketPlansItem]
(
    @TicketSaleID int,
    @UserId       int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TicketPlans', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT P.[TicketSaleID], P.[ExcursionID], CONVERT(varchar(10), P.[TourDate], 23) AS [TourDate],
           ISNULL(P.[PickupCode], '') AS [PickupCode], ISNULL(P.[DropCode], '') AS [DropCode],
           ISNULL(CONVERT(varchar(5), P.[PlannedTime]), '') AS [PlanTime],
           ISNULL(P.[PickupTaskID], 0) AS [PickupTaskID], ISNULL(P.[DropTaskID], 0) AS [DropTaskID]
    FROM   [excursion].[TicketPlanRows]() AS P
    WHERE  P.[TicketSaleID] = @TicketSaleID;
END
GO

/* Araç görevleri. Yetki: Transferler (10319) Read.
   @View = 0: @TourDate gününün görevleri (@ExcursionID verilirse o turun). Yolcu sayıları biletlerden gelir; otel ve
              bölge, ilk alınan otelinkidir. TotalPax ve
              FreeSeats bebekleri saymaz
   @View = 1: seçim listeleri (Kind, ID, Name, ParentID); araçta ParentID tipidir. EntryOpen satırının ID'si 1 ise plan
              bu sistemde yapılır */
CREATE OR ALTER PROCEDURE [excursion].[GetTransferTasksList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @View        tinyint    = 0,
    @TourDate    date       = NULL,
    @ExcursionID int        = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TransferTasks', 0);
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
               SELECT 'Tour', E.[ExcursionID],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), E.[ExcursionCode], N''), 0, 0
               FROM   [common].[Excursions] AS E
                      CROSS APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS N
               WHERE  E.[CategoryID] = 10402
               AND    E.[Active] = 1
               AND    E.[Status] = 1
               UNION ALL
               SELECT 'Type', C.[CaptionID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')), 0, C.[CaptionID]
               FROM   [system].[Captions] AS C
                      CROSS APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
               WHERE  C.[CaptionID] IN (15804, 15805, 15806)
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
                      CONCAT(V.[Code], IIF(ISNULL(V.[Plate], '') = '', '', ' - ' + V.[Plate])),
                      V.[TypeID], 0
               FROM   [operation].[Vehicles] AS V
               WHERE  V.[Active] = 1
               UNION ALL
               SELECT 'Carrier', C.[CompanyID], C.[CompanyName], 0, 0
               FROM   [common].[Company] AS C
               WHERE  C.[Category] = 5
               AND    C.[Active] = 1
               UNION ALL
               SELECT 'EntryOpen', ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                           WHERE  P.[Code] = 'TicketEntryOpen'), 0), N'', 0, 0) AS L
        ORDER BY L.[Kind], L.[Order], L.[Name], L.[ID];

        RETURN;
    END;

    IF @TourDate IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The tour date is required.';

    -- Aynı aracın topladığı ve dağıttığı bilet görevinde bir kez sayılır.
    SELECT V.[TransferTaskID], P.[HotelID], P.[Adult], P.[Child], P.[Infant],
           ROW_NUMBER() OVER (PARTITION BY V.[TransferTaskID]
                              ORDER BY IIF(P.[PlannedTime] IS NULL, 1, 0), P.[PlannedTime], P.[HotelID]) AS [No]
    INTO   #Paxes
    FROM   [excursion].[TicketPlanRows]() AS P
           CROSS APPLY (SELECT P.[PickupTaskID] AS [TransferTaskID]
                        UNION
                        SELECT P.[DropTaskID]) AS V
    WHERE  P.[TourDate] = @TourDate
    AND    V.[TransferTaskID] IS NOT NULL;

    SELECT T.[TransferTaskID], T.[TypeID], ISNULL(NULLIF(CN.TextUser, N''), ISNULL(CN.TextEN, N'')) AS [TypeName],
           T.[ExcursionID], ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ExcursionName],
           CONVERT(varchar(10), T.[TourDate], 23) AS [TourDate], T.[PlanCode], T.[TaskNo],
           ISNULL(M.[TaskNo], T.[TaskNo]) AS [MainTaskNo],
           ISNULL(CONVERT(varchar(5), T.[StartTime]), '') AS [StartTime],
           ISNULL(CONVERT(varchar(5), T.[EndTime]), '') AS [EndTime], ISNULL(T.[VehicleTypeID], 0) AS [VehicleTypeID],
           ISNULL(NULLIF(ON1.TextUser, N''), ISNULL(ON1.TextEN, N'')) AS [VehicleTypeName],
           ISNULL(T.[VehicleID], 0) AS [VehicleID], ISNULL(V.[Code], '') AS [VehicleCode], T.[Plate],
           ISNULL(T.[CarrierID], 0) AS [CarrierID], ISNULL(C.[CompanyName], N'') AS [CarrierName],
           ISNULL(T.[DriverID], 0) AS [DriverID], ISNULL(PD.[Name], N'') AS [DriverName],
           ISNULL(T.[GuideID], 0) AS [GuideID], ISNULL(PG.[Name], N'') AS [GuideName],
           ISNULL(T.[TransferistID], 0) AS [TransferistID], ISNULL(PT.[Name], N'') AS [TransferistName],
           ISNULL(X.[Tickets], 0) AS [Tickets], ISNULL(X.[Hotels], 0) AS [Hotels], ISNULL(X.[Adult], 0) AS [Adult],
           ISNULL(X.[Child], 0) AS [Child], ISNULL(X.[Infant], 0) AS [Infant],
           ISNULL(X.[Adult] + X.[Child], 0) AS [TotalPax], ISNULL(O.[Order], 0) AS [Seats],
           IIF(ISNULL(O.[Order], 0) = 0, 0, O.[Order] - ISNULL(X.[Adult] + X.[Child], 0)) AS [FreeSeats],
           ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName],
           ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N'')) AS [RegionName], T.[MeetingPoint], T.[ReturnPoint],
           T.[TransferNotes], T.[InternalNotes], CONVERT(int, T.[IsApproved]) AS [IsApproved],
           CONVERT(int, T.[IsFinished]) AS [IsFinished], CONVERT(bigint, T.[Version]) AS [RowVersion]
    FROM   [excursion].[TransferTasks] AS T
           LEFT JOIN [excursion].[TransferTasks] AS M
                  ON  M.[TransferTaskID] = T.[MainTaskID]
                  AND M.[Active] = 1
           INNER JOIN [common].[Excursions] AS E
                   ON E.[ExcursionID] = T.[ExcursionID]
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
           LEFT JOIN [system].[Captions] AS TC
                  ON TC.[CaptionID] = T.[TypeID]
           OUTER APPLY [system].[CaptionTexts](TC.[CaptionName], @Language) AS CN
           LEFT JOIN [operation].[Operations] AS O
                  ON O.[OperationID] = T.[VehicleTypeID]
           OUTER APPLY [system].[CaptionTexts](O.[Name], @Language) AS ON1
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
           LEFT JOIN (SELECT P.[TransferTaskID], COUNT(*) AS [Tickets], COUNT(DISTINCT P.[HotelID]) AS [Hotels],
                             SUM(CONVERT(int, P.[Adult])) AS [Adult], SUM(CONVERT(int, P.[Child])) AS [Child],
                             SUM(CONVERT(int, P.[Infant])) AS [Infant],
                             MAX(IIF(P.[No] = 1, P.[HotelID], NULL)) AS [HotelID]
                      FROM   #Paxes AS P
                      GROUP BY P.[TransferTaskID]) AS X
                  ON X.[TransferTaskID] = T.[TransferTaskID]
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = X.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           LEFT JOIN [system].[Geographics] AS U
                  ON U.[GeographicID] = G.[UpperID]
           OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS RN
    WHERE  T.[TourDate] = @TourDate
    AND    T.[Active] = 1
    AND   (ISNULL(@ExcursionID, 0) = 0 OR T.[ExcursionID] = @ExcursionID)
    ORDER BY [ExcursionName], T.[TypeID], T.[PlanCode], T.[TaskNo]
    OPTION (RECOMPILE);
END
GO

/* Tek görev. Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTransferTasksItem]
(
    @TransferTaskID int,
    @UserId         int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TransferTasks', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT T.[TransferTaskID], T.[TypeID], T.[ExcursionID], CONVERT(varchar(10), T.[TourDate], 23) AS [TourDate],
           T.[PlanCode], T.[TaskNo], T.[MainTaskID], ISNULL(CONVERT(varchar(5), T.[StartTime]), '') AS [StartTime],
           ISNULL(CONVERT(varchar(5), T.[EndTime]), '') AS [EndTime], T.[VehicleTypeID], T.[VehicleID], T.[CarrierID],
           T.[Plate], T.[DriverID], T.[GuideID], T.[TransferistID], T.[MeetingPoint], T.[ReturnPoint],
           T.[TransferNotes], T.[InternalNotes], CONVERT(int, T.[IsApproved]) AS [IsApproved],
           CONVERT(int, T.[IsFinished]) AS [IsFinished], CONVERT(bigint, T.[Version]) AS [RowVersion]
    FROM   [excursion].[TransferTasks] AS T
    WHERE  T.[TransferTaskID] = @TransferTaskID
    AND    T.[Active] = 1;
END
GO

/* Planı değişen görevlerin saatini ve aracını yolcularına göre yeniler; yolcusu kalmayanı siler (başlıktaki kurallar).
   Çağıranın transaction'ı içinde çalışır. @TaskIDs: virgülle ayrılmış görev numaraları. */
CREATE OR ALTER PROCEDURE [excursion].[RefreshTransferTasks]
(
    @TaskIDs      varchar(max),
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @LeadMinutes int = 60;    -- araç, ilk alıştan bu kadar önce yola çıkar
    DECLARE @TaskHours   int = 5;     -- görevin varsayılan süresi

    SELECT T.[TransferTaskID], COUNT(P.[TicketSaleID]) AS [Tickets], MIN(P.[PlannedTime]) AS [FirstTime],
           ISNULL(SUM(CONVERT(int, P.[Adult]) + P.[Child]), 0) AS [Pax],
           MAX(IIF(L.[TourDayLockID] IS NULL, 0, 1)) AS [IsLocked]
    INTO   #Tasks
    FROM   [excursion].[TransferTasks] AS T
           INNER JOIN (SELECT DISTINCT TRY_CONVERT(int, V.[value]) AS [ID]
                       FROM STRING_SPLIT(@TaskIDs, ',') AS V) AS I
                   ON I.[ID] = T.[TransferTaskID]
           LEFT JOIN [excursion].[TicketPlanRows]() AS P
                  ON  P.[TourDate] = T.[TourDate]
                  AND P.[ExcursionID] = T.[ExcursionID]
                  AND (P.[PickupTaskID] = T.[TransferTaskID] OR P.[DropTaskID] = T.[TransferTaskID])
           LEFT JOIN [excursion].[TourDayLocks] AS L
                  ON  L.[ExcursionID] = T.[ExcursionID]
                  AND L.[TourDate] = T.[TourDate]
                  AND L.[IsLocked] = 1
                  AND L.[Active] = 1
    WHERE  T.[Active] = 1
    GROUP BY T.[TransferTaskID];

    UPDATE T
    SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    FROM   [excursion].[TransferTasks] AS T
           INNER JOIN #Tasks AS X
                   ON X.[TransferTaskID] = T.[TransferTaskID]
    WHERE  X.[Tickets] = 0
    AND    X.[IsLocked] = 0;

    -- Ana görevi silinen görev kendi başına kalır.
    UPDATE T
    SET    [MainTaskID] = NULL, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt] = SYSUTCDATETIME()
    FROM   [excursion].[TransferTasks] AS T
           INNER JOIN #Tasks AS X
                   ON X.[TransferTaskID] = T.[MainTaskID]
    WHERE  X.[Tickets] = 0
    AND    X.[IsLocked] = 0
    AND    T.[Active] = 1;

    UPDATE T
    SET    [StartTime]       = IIF(C.[NewTime] = 1, DATEADD(MINUTE, -@LeadMinutes, X.[FirstTime]), T.[StartTime]),
           [EndTime]         = IIF(C.[NewTime] = 1, DATEADD(MINUTE, @TaskHours * 60 - @LeadMinutes, X.[FirstTime]),
                                   T.[EndTime]),
           [FirstTime]       = X.[FirstTime],
           [SuggestedTypeID] = S.[OperationID],
           [VehicleTypeID]   = IIF(C.[NewVehicle] = 1, S.[OperationID], T.[VehicleTypeID]),
           [VehicleID]       = IIF(C.[NewVehicle] = 1, V.[VehiclesID], T.[VehicleID]),
           [CarrierID]       = IIF(C.[NewVehicle] = 1, NULLIF(V.[ProviderID], 0), T.[CarrierID]),
           [Plate]           = IIF(C.[NewVehicle] = 1, ISNULL(V.[Plate], ''), T.[Plate]),
           [DriverID]        = IIF(C.[NewVehicle] = 1, NULLIF(V.[DriverID], 0), T.[DriverID]),
           [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    FROM   [excursion].[TransferTasks] AS T
           INNER JOIN #Tasks AS X
                   ON X.[TransferTaskID] = T.[TransferTaskID]
           OUTER APPLY (SELECT TOP (1) O.[OperationID]
                        FROM   [operation].[Operations] AS O
                        WHERE  O.[Types] = 1633
                        AND    O.[Level] = 1
                        AND    O.[Status] = 1
                        AND    O.[Active] = 1
                        AND    X.[Pax] BETWEEN O.[Lines] AND O.[Order]
                        ORDER BY O.[Order], O.[OperationID]) AS S
           OUTER APPLY (SELECT TOP (1) W.[VehiclesID], W.[ProviderID], W.[Plate], W.[DriverID]
                        FROM   [operation].[Vehicles] AS W
                        WHERE  W.[TypeID] = S.[OperationID]
                        AND    W.[Active] = 1
                        ORDER BY W.[Code], W.[VehiclesID]) AS V
           CROSS APPLY (SELECT IIF(X.[FirstTime] <> T.[FirstTime] OR (X.[FirstTime] IS NOT NULL
                                                                       AND T.[FirstTime] IS NULL), 1, 0) AS [NewTime],
                               IIF(ISNULL(S.[OperationID], 0) <> ISNULL(T.[SuggestedTypeID], 0)
                                   AND NOT (X.[IsLocked] = 1 AND T.[VehicleID] IS NOT NULL), 1, 0) AS [NewVehicle])
                       AS C
    WHERE  T.[Active] = 1
    AND    X.[Tickets] > 0;
END
GO

/* Biletlerin planı. @TicketSaleID ile birlikte @OtherSales'teki (virgülle) satışlara da aynı plan verilir; hepsi aynı
   turun ve günün geçerli satışı olmalıdır. UPDATE: NULL parametre eskisini korur; ilk kez planlanan bilette kodlardan
   biri boşsa ikisi de aynı olur (planlı bilette boş kod o yönü kaldırır). Kodların ikisi de boşsa plan kalkar.
   DELETE planı kaldırır. CREATE yoktur. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTicketPlans]
(
    @TicketSaleID int,
    @OtherSales   varchar(max) = NULL,
    @PickupCode   varchar(40)  = NULL,
    @DropCode     varchar(40)  = NULL,
    @PlanTime     varchar(8)   = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID      int = [system].[EntityFormID]('TicketPlans', 0);
    DECLARE @Time        time(0);
    DECLARE @ExcursionID int;
    DECLARE @TourDate    date;
    DECLARE @LastNo      int;
    DECLARE @TaskIDs     varchar(max);

    IF ISNULL(@Request, '') NOT IN ('UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    IF @Request = 'DELETE'
        SELECT @PickupCode = '', @DropCode = '', @PlanTime = NULL;

    SELECT @PickupCode = UPPER(LTRIM(RTRIM(@PickupCode))), @DropCode = UPPER(LTRIM(RTRIM(@DropCode))),
           @Time = TRY_CONVERT(time(0), NULLIF(@PlanTime, ''));

    IF LEN(@PickupCode) > 6 OR LEN(@DropCode) > 6
        EXECUTE [system].[RaiseError] 400, 0, N'A plan code can have at most 6 characters.';
    IF NULLIF(@PlanTime, '') IS NOT NULL AND @Time IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The time is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTicketWrite];

        SELECT I.[ID] AS [TicketSaleID], P.[ExcursionID], P.[TourDate], P.[PickupTaskID] AS [OldPickup],
               P.[DropTaskID] AS [OldDrop], P.[PlanTime] AS [OldTime],
               COALESCE(IIF(N.[IsNew] = 1, NULLIF(@PickupCode, ''), @PickupCode), P.[PickupCode],
                        IIF(N.[IsNew] = 1, @DropCode, NULL), '') AS [PickupCode],
               COALESCE(IIF(N.[IsNew] = 1, NULLIF(@DropCode, ''), @DropCode), P.[DropCode],
                        IIF(N.[IsNew] = 1, @PickupCode, NULL), '') AS [DropCode],
               P.[PickupTaskID], P.[DropTaskID],
               CASE WHEN @PlanTime IS NULL THEN P.[PlanTime] ELSE @Time END AS [PlanTime]
        INTO   #Plans
        FROM  (SELECT @TicketSaleID AS [ID]
               UNION
               SELECT TRY_CONVERT(int, V.[value]) FROM STRING_SPLIT(ISNULL(@OtherSales, ''), ',') AS V
               WHERE  V.[value] <> '') AS I
               LEFT JOIN [excursion].[TicketPlanRows]() AS P
                      ON P.[TicketSaleID] = I.[ID]
               CROSS APPLY (SELECT IIF(P.[PickupTaskID] IS NULL AND P.[DropTaskID] IS NULL, 1, 0) AS [IsNew]) AS N;

        IF EXISTS (SELECT 1 FROM #Plans AS P WHERE P.[ExcursionID] IS NULL)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        IF (SELECT COUNT(*) FROM (SELECT DISTINCT P.[ExcursionID], P.[TourDate] FROM #Plans AS P) AS D) > 1
            EXECUTE [system].[RaiseError] 400, 0, N'The tickets must be of the same tour and day.';
        IF @Time IS NOT NULL AND @PickupCode IS NULL AND @DropCode IS NULL
           AND EXISTS (SELECT 1 FROM #Plans AS P WHERE P.[PickupCode] = '' AND P.[DropCode] = '')
            EXECUTE [system].[RaiseError] 400, 0, N'Enter the plan code of the ticket first.';

        SELECT TOP (1) @ExcursionID = P.[ExcursionID], @TourDate = P.[TourDate] FROM #Plans AS P;

        -- Yalnızca saat değişiyorsa görevler aynen kalır.
        IF @PickupCode IS NOT NULL OR @DropCode IS NOT NULL
        BEGIN
            SELECT DISTINCT V.[TypeID], V.[PlanCode]
            INTO   #Needed
            FROM   #Plans AS P
                   CROSS APPLY (VALUES (IIF(P.[PickupCode] = P.[DropCode], 15804, 15805), P.[PickupCode]),
                                       (IIF(P.[PickupCode] = P.[DropCode], 15804, 15806), P.[DropCode]))
                               AS V ([TypeID], [PlanCode])
            WHERE  V.[PlanCode] <> '';

            SELECT @LastNo = ISNULL(MAX(T.[TaskNo]), 6000)
            FROM   [excursion].[TransferTasks] AS T
            WHERE  T.[TourDate] = @TourDate
            AND    T.[Active] = 1;

            INSERT INTO [excursion].[TransferTasks]
                   ([TypeID], [ExcursionID], [TourDate], [PlanCode], [TaskNo], [CreatedBy], [CreatedTerminal])
            SELECT N.[TypeID], @ExcursionID, @TourDate, N.[PlanCode],
                   @LastNo + ROW_NUMBER() OVER (ORDER BY N.[TypeID], N.[PlanCode]), @UserId, @UserTerminal
            FROM   #Needed AS N
            WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TransferTasks] AS T
                               WHERE  T.[TourDate] = @TourDate
                               AND    T.[ExcursionID] = @ExcursionID
                               AND    T.[TypeID] = N.[TypeID]
                               AND    T.[PlanCode] = N.[PlanCode]
                               AND    T.[Active] = 1);

            UPDATE P
            SET    [PickupTaskID] = A.[ID], [DropTaskID] = D.[ID]
            FROM   #Plans AS P
                   OUTER APPLY (SELECT MIN(T.[TransferTaskID]) AS [ID]
                                FROM   [excursion].[TransferTasks] AS T
                                WHERE  T.[TourDate] = @TourDate
                                AND    T.[ExcursionID] = @ExcursionID
                                AND    T.[TypeID] = IIF(P.[PickupCode] = P.[DropCode], 15804, 15805)
                                AND    T.[PlanCode] = P.[PickupCode]
                                AND    P.[PickupCode] <> ''
                                AND    T.[Active] = 1) AS A
                   OUTER APPLY (SELECT MIN(T.[TransferTaskID]) AS [ID]
                                FROM   [excursion].[TransferTasks] AS T
                                WHERE  T.[TourDate] = @TourDate
                                AND    T.[ExcursionID] = @ExcursionID
                                AND    T.[TypeID] = IIF(P.[PickupCode] = P.[DropCode], 15804, 15806)
                                AND    T.[PlanCode] = P.[DropCode]
                                AND    P.[DropCode] <> ''
                                AND    T.[Active] = 1) AS D;

            -- Ana görev: aynı kodlu günlük tur; yoksa dağıtma, yolcusunu toplayan göreve bağlanır.
            UPDATE T
            SET    [MainTaskID] = COALESCE(M.[ID], IIF(T.[TypeID] = 15806, K.[ID], NULL))
            FROM   [excursion].[TransferTasks] AS T
                   OUTER APPLY (SELECT MIN(D.[TransferTaskID]) AS [ID]
                                FROM   [excursion].[TransferTasks] AS D
                                WHERE  D.[TourDate] = T.[TourDate]
                                AND    D.[ExcursionID] = T.[ExcursionID]
                                AND    D.[TypeID] = 15804
                                AND    D.[PlanCode] = T.[PlanCode]
                                AND    D.[Active] = 1) AS M
                   OUTER APPLY (SELECT MIN(P.[PickupTaskID]) AS [ID]
                                FROM   #Plans AS P
                                WHERE  P.[DropTaskID] = T.[TransferTaskID]) AS K
            WHERE  T.[TransferTaskID] IN (SELECT P.[PickupTaskID] FROM #Plans AS P
                                          UNION ALL SELECT P.[DropTaskID] FROM #Plans AS P)
            AND    T.[TypeID] <> 15804
            AND    T.[MainTaskID] IS NULL
            AND    COALESCE(M.[ID], IIF(T.[TypeID] = 15806, K.[ID], NULL)) IS NOT NULL;
        END;

        -- Değişmeyen biletin görevi etkilenmez.
        DELETE P
        FROM   #Plans AS P
        WHERE  EXISTS (SELECT P.[OldPickup], P.[OldDrop], P.[OldTime]
                       INTERSECT
                       SELECT P.[PickupTaskID], P.[DropTaskID], P.[PlanTime]);

        SELECT DISTINCT V.[ID]
        INTO   #Changed
        FROM   #Plans AS P
               CROSS APPLY (VALUES (P.[OldPickup]), (P.[OldDrop]), (P.[PickupTaskID]), (P.[DropTaskID])) AS V ([ID])
        WHERE  V.[ID] IS NOT NULL;

        IF EXISTS (SELECT 1
                   FROM   #Changed AS C
                          INNER JOIN [excursion].[TransferTasks] AS T
                                  ON T.[TransferTaskID] = C.[ID]
                   WHERE  T.[IsApproved] = 1 OR T.[IsFinished] = 1)
            EXECUTE [system].[RaiseError] 422, 21521, N'The task is approved or finished. It cannot be changed.';

        UPDATE T
        SET    [PickupTaskID] = P.[PickupTaskID], [DropTaskID] = P.[DropTaskID],
               [PlanTime] = IIF(ISNULL(P.[PickupTaskID], P.[DropTaskID]) IS NULL, NULL, P.[PlanTime]),
               [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketPlans] AS T
               INNER JOIN #Plans AS P
                       ON P.[TicketSaleID] = T.[TicketSaleID];

        INSERT INTO [excursion].[TicketPlans]
               ([TicketSaleID], [PickupTaskID], [DropTaskID], [PlanTime], [CreatedBy], [CreatedTerminal])
        SELECT P.[TicketSaleID], P.[PickupTaskID], P.[DropTaskID], P.[PlanTime], @UserId, @UserTerminal
        FROM   #Plans AS P
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TicketPlans] AS T WHERE T.[TicketSaleID] = P.[TicketSaleID]);

        SELECT @TaskIDs = STRING_AGG(CONVERT(varchar(max), C.[ID]), ',') FROM #Changed AS C;
        IF @TaskIDs IS NOT NULL
            EXECUTE [excursion].[RefreshTransferTasks] @TaskIDs, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @TicketSaleID AS ItemID, 1 AS RequestResult;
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

/* Araç görevi. CREATE boş görev açar (tür, tur, gün ve plan kodu gerekir); biletler kodla bağlanır. UPDATE: NULL
   parametre eskisini korur, 0 kişi / araç alanını, '' saati boşaltır. Yalnızca araç değiştirilirse tipi, taşıyıcısı,
   plakası ve sürücüsü araçtan gelir. Onaylı ya da bitmiş görevde yalnızca bu iki işaret değişir. DELETE görevi siler,
   biletlerini plansız bırakır. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTransferTasks]
(
    @TransferTaskID int,
    @TypeID         int           = NULL,
    @ExcursionID    int           = NULL,
    @TourDate       date          = NULL,
    @PlanCode       varchar(40)   = NULL,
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

    DECLARE @FormID       int = [system].[EntityFormID]('TransferTasks', 0);
    DECLARE @Level        int = CASE @Request WHEN 'CREATE' THEN 10443 WHEN 'DELETE' THEN 10441 ELSE 10442 END;
    DECLARE @RowVer       bigint;
    DECLARE @OldVehicle   int;
    DECLARE @OldType      int;
    DECLARE @OldCarrier   int;
    DECLARE @OldDriver    int;
    DECLARE @OldPlate     varchar(16);
    DECLARE @WasClosed    bit;
    DECLARE @StaysClosed  bit;

    IF ISNULL(@Request, '') NOT IN ('CREATE', 'UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;

    IF (NULLIF(@StartTime, '') IS NOT NULL AND TRY_CONVERT(time(0), @StartTime) IS NULL)
       OR (NULLIF(@EndTime, '') IS NOT NULL AND TRY_CONVERT(time(0), @EndTime) IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'The time is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTicketWrite];

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer      = CONVERT(bigint, T.[Version]),
                   @OldVehicle  = ISNULL(T.[VehicleID], 0),
                   @OldType     = ISNULL(T.[VehicleTypeID], 0),
                   @OldCarrier  = ISNULL(T.[CarrierID], 0),
                   @OldDriver   = ISNULL(T.[DriverID], 0),
                   @OldPlate    = T.[Plate],
                   @WasClosed   = T.[IsApproved] | T.[IsFinished],
                   @StaysClosed = ISNULL(@IsApproved, T.[IsApproved]) | ISNULL(@IsFinished, T.[IsFinished])
            FROM   [excursion].[TransferTasks] AS T WITH (UPDLOCK, HOLDLOCK)
            WHERE  T.[TransferTaskID] = @TransferTaskID
            AND    T.[Active] = 1;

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
        END;

        IF @Request <> 'DELETE'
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
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @PlanCode = UPPER(LTRIM(RTRIM(@PlanCode)));
            IF ISNULL(@TypeID, 0) NOT IN (15804, 15805, 15806) OR @TourDate IS NULL OR ISNULL(@PlanCode, '') = ''
               OR LEN(@PlanCode) > 6
               OR NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E WHERE E.[ExcursionID] = @ExcursionID)
                EXECUTE [system].[RaiseError] 400, 0, N'The type, the tour, the date and a plan code are required.';
            IF EXISTS (SELECT 1 FROM [excursion].[TransferTasks] AS T
                       WHERE  T.[TourDate] = @TourDate
                       AND    T.[ExcursionID] = @ExcursionID
                       AND    T.[TypeID] = @TypeID
                       AND    T.[PlanCode] = @PlanCode
                       AND    T.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The tour already has a task with this plan code.';

            SET @TransferTaskID = NEXT VALUE FOR [excursion].[TransferTaskID];

            INSERT INTO [excursion].[TransferTasks]
                   ([TransferTaskID], [TypeID], [ExcursionID], [TourDate], [PlanCode], [TaskNo], [StartTime], [EndTime],
                    [VehicleTypeID], [VehicleID], [CarrierID], [Plate], [DriverID], [GuideID], [TransferistID],
                    [MeetingPoint], [ReturnPoint], [TransferNotes], [InternalNotes], [IsApproved], [IsFinished],
                    [CreatedBy], [CreatedTerminal])
            SELECT @TransferTaskID, @TypeID, @ExcursionID, @TourDate, @PlanCode,
                   (SELECT ISNULL(MAX(T.[TaskNo]), 6000) + 1 FROM [excursion].[TransferTasks] AS T
                    WHERE T.[TourDate] = @TourDate AND T.[Active] = 1),
                   TRY_CONVERT(time(0), NULLIF(@StartTime, '')), TRY_CONVERT(time(0), NULLIF(@EndTime, '')),
                   NULLIF(@VehicleTypeID, 0), NULLIF(@VehicleID, 0), NULLIF(@CarrierID, 0), ISNULL(@Plate, ''),
                   NULLIF(@DriverID, 0), NULLIF(@GuideID, 0), NULLIF(@TransferistID, 0), ISNULL(@MeetingPoint, N''),
                   ISNULL(@ReturnPoint, N''), ISNULL(@TransferNotes, N''), ISNULL(@InternalNotes, N''),
                   ISNULL(@IsApproved, 0), ISNULL(@IsFinished, 0), @UserId, @UserTerminal;
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [excursion].[TransferTasks]
            SET    [StartTime] = IIF(@StartTime IS NULL, [StartTime], TRY_CONVERT(time(0), NULLIF(@StartTime, ''))),
                   [EndTime] = IIF(@EndTime IS NULL, [EndTime], TRY_CONVERT(time(0), NULLIF(@EndTime, ''))),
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
        ELSE
        BEGIN
            UPDATE [excursion].[TicketPlans]
            SET    [PickupTaskID] = NULLIF([PickupTaskID], @TransferTaskID),
                   [DropTaskID] = NULLIF([DropTaskID], @TransferTaskID), [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [PickupTaskID] = @TransferTaskID
            OR     [DropTaskID] = @TransferTaskID;

            UPDATE [excursion].[TransferTasks]
            SET    [Active] = IIF([TransferTaskID] = @TransferTaskID, 9, [Active]),
                   [MainTaskID] = NULLIF([MainTaskID], @TransferTaskID), [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TransferTaskID] = @TransferTaskID
            OR    ([MainTaskID] = @TransferTaskID AND [Active] = 1);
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

/* Tur gününün kilidi (tablo 152'de). Tur ve gün başına tek kayıt vardır: CREATE, kaydı varsa onu değiştirir. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTourDayLocks]
(
    @TourDayLockID int,
    @ExcursionID   int         = NULL,
    @TourDate      date        = NULL,
    @IsLocked      bit         = NULL,
    @RowVersion    bigint      = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TourDayLocks', 0);
    DECLARE @RowVer bigint;

    IF ISNULL(@Request, '') NOT IN ('CREATE', 'UPDATE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE or UPDATE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTicketWrite];

        IF @Request = 'CREATE'
        BEGIN
            IF @TourDate IS NULL
               OR NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E WHERE E.[ExcursionID] = @ExcursionID)
                EXECUTE [system].[RaiseError] 400, 0, N'The tour and the date are required.';

            SET @TourDayLockID = (SELECT L.[TourDayLockID] FROM [excursion].[TourDayLocks] AS L
                                  WHERE  L.[ExcursionID] = @ExcursionID
                                  AND    L.[TourDate] = @TourDate
                                  AND    L.[Active] = 1);
        END;

        IF @TourDayLockID IS NULL
        BEGIN
            SET @TourDayLockID = NEXT VALUE FOR [excursion].[TourDayLockID];

            INSERT INTO [excursion].[TourDayLocks]
                   ([TourDayLockID], [ExcursionID], [TourDate], [IsLocked], [CreatedBy], [CreatedTerminal])
            VALUES (@TourDayLockID, @ExcursionID, @TourDate, ISNULL(@IsLocked, 1), @UserId, @UserTerminal);
        END
        ELSE
        BEGIN
            SELECT @RowVer = CONVERT(bigint, L.[Version])
            FROM   [excursion].[TourDayLocks] AS L WITH (UPDLOCK, HOLDLOCK)
            WHERE  L.[TourDayLockID] = @TourDayLockID
            AND    L.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            UPDATE [excursion].[TourDayLocks]
            SET    [IsLocked] = COALESCE(@IsLocked, IIF(@Request = 'CREATE', 1, [IsLocked])), [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TourDayLockID] = @TourDayLockID;
        END;

        COMMIT TRANSACTION;

        SELECT @TourDayLockID AS ItemID, 1 AS RequestResult;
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

/* Ekran metinleri (label, 1003). Web metinleri İngilizcesiyle eşler; numara koda yazılmaz. Masaüstünün aynı
   metinleri tr.json'dadır. Yalnızca İngilizcesi label'larda olmayan metin eklenir. */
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
                (1940, N'Set Plan', N'Planla'),
                (1941, N'Clear Plan', N'Planı Kaldır'),
                (1942, N'Lock Day', N'Günü Kilitle'),
                (1943, N'Unlock Day', N'Kilidi Aç'),
                (1944, N'New Task', N'Yeni Görev'),
                (1945, N'Finished', N'Bitti'),
                (1946, N'Remove Approval', N'Onayı Kaldır'),
                (1947, N'Reopen Task', N'Görevi Yeniden Aç'),
                (1948, N'Unplanned', N'Plansız'),
                (1949, N'Set as Finished', N'Bitti İşaretle'),
                (1950, N'Tour transfers are still planned in the old system. This screen is view only.',
                 N'Tur transferleri hâlâ eski sistemde planlanıyor. Bu ekran yalnızca görüntüler.')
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
    AND    [Order] BETWEEN 1940 AND 1950
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: Transferler. */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"', V.[Entity], N'","type":', V.[EntityType],
                                  N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 154',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10319, N'transfertasks', 0))
                  AS V ([FormID], [Entity], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> V.[Entity]
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: menü kaydı ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G
        WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [GrantRows]
FROM   [system].[System] AS S
WHERE  S.[SystemID] = 10319;
GO
