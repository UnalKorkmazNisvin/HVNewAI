/* ============================================================================
   HappyVerse - Transfer operasyonu, 1. aşama: uçuşlar ve izleme (Operasyon > Transfer Operasyon; 01.01.2027)
   Tekrar çalıştırılabilir. Önce 127-131 ve 154 çalışmış olmalıdır; ardından R001 ve R002 yeniden çalışır.

   Tablolar: [operation].[TransferTasks]  havaalanı transferinin araç görevi: saat, araç, taşıyıcı, sürücü, transferist
             [operation].[GuestTransfers] yolcunun transferi: uçuş, otel, sınıf (Shuttle, Private ...), bindiği görev
   Görev türü: 15801 geliş, 15802 dönüş, 15803 ara transfer. Tur görevleri (15804 - 15806) [excursion].[TransferTasks]
               tablosunda kalır; Operasyon Monitör ikisini birlikte gösterir.
   Kurallar : - Uçuşlu transferde gün, uçuş kodu ve saat rezervasyonun uçuşundan okunur, burada saklanmaz. Uçuşsuz ara
                transferde gün TransferDate'tedir ve TargetHotelID gidilen oteldir.
              - Yolcu, rezervasyonu ve uçuşu kesin, koltuğu geçerli olduğu sürece sayılır ([TransferRows]). Görevi
                silinmiş, günü ya da yönü uçuşunkinden farklı olan plan yok sayılır: yolcu görevsiz görünür.
              - Transfer satırı olmayan yolcu da (yeni rezervasyon) görevsiz görünür; yalnızca otel rezervasyonu
                (ServiceID 100541) ve transferi silinmiş (Active = 9) yolcu görünmez.
              - Dünden sonraki uçuşta otel rezervasyonun odasından okunur; geçmişte saklanan otel geçerlidir.
              - Görevin yolcu sayısı saklanmaz, yolcularından sayılır.
              - Görevin başlangıcı gece yarısını aşabilir; bu yüzden tarihle birlikte tutulur.
   Ekranlar : @Type = ekran: 1 Operasyon Monitör, 2 Transfer Monitor, 3 Uçak İşlemleri, 4 Uçuşlar, 5 Transfer Detayı,
              6 Diğer Transferler (Transfer Detayı'nın aynısı; eskide de o ekranı açar).
              Hepsi salt okunurdur; planlama 159'dadır. Eski plan 158 ile gelir.
   Kişisel veri: listelerde yalnızca yolcunun adı vardır; pasaport, doğum tarihi ve telefon okunmaz.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[operation].[TransferTaskID]'))
    CREATE SEQUENCE [operation].[TransferTaskID] AS int START WITH 2000000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[operation].[GuestTransferID]'))
    CREATE SEQUENCE [operation].[GuestTransferID] AS int START WITH 2000000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[operation].[TransferTasks]', N'U') IS NULL
    CREATE TABLE [operation].[TransferTasks]
    (
        [TransferTaskID]   int            NOT NULL DEFAULT (NEXT VALUE FOR [operation].[TransferTaskID]),
        [TypeID]           int            NOT NULL,
        [TaskDate]         date           NOT NULL,      -- uçuş günü; araç bir gün önce ya da sonra çıkabilir
        [PlanCode]         varchar(6)     NOT NULL DEFAULT (''),
        [TaskNo]           int            NOT NULL,
        [MainTaskID]       int            NULL,          -- bağlı olduğu ana görev; boşsa kendisi
        [StartAt]          datetime2(0)   NULL,          -- yerel saat
        [EndAt]            datetime2(0)   NULL,
        [AirportID]        int            NULL,
        [TerminalID]       int            NULL,
        [RouteID]          int            NULL,
        [RegionID]         int            NULL,
        [SubRegionID]      int            NULL,
        [ClassID]          int            NULL,          -- 15823 Shuttle, 15824 Private, 15825 VIP, 23242 Speedy
        [VehicleTypeID]    int            NULL,
        [VehicleID]        int            NULL,
        [CarrierID]        int            NULL,
        [Plate]            varchar(16)    NOT NULL DEFAULT (''),
        [DriverID]         int            NULL,
        [GuideID]          int            NULL,
        [TransferistID]    int            NULL,
        [Kilometer]        decimal(9, 2)  NULL,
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
        CONSTRAINT [PK_operation_TransferTasks] PRIMARY KEY CLUSTERED ([TransferTaskID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [CK_operation_TransferTasks_Type] CHECK ([TypeID] IN (15801, 15802, 15803)),
        INDEX [IX_operation_TransferTasks_Date] ([TaskDate], [TypeID]) INCLUDE ([PlanCode], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [operation].[TransferTasksHistory]));
GO

IF OBJECT_ID(N'[operation].[GuestTransfers]', N'U') IS NULL
    CREATE TABLE [operation].[GuestTransfers]
    (
        [GuestTransferID]  int            NOT NULL DEFAULT (NEXT VALUE FOR [operation].[GuestTransferID]),
        [BookingID]        int            NOT NULL,
        [BookingGuestID]   int            NOT NULL,
        [BookingFlightID]  int            NULL,          -- boşsa ara transferdir
        [TransferDate]     date           NULL,          -- yalnızca ara transferde
        [HotelID]          int            NULL,          -- gelişte gidilen, dönüşte ve ara transferde alınan otel
        [TargetHotelID]    int            NULL,          -- yalnızca ara transferde
        [ClassID]          int            NULL,
        [TransferTaskID]   int            NULL,          -- boşsa görevsiz
        [PlanTime]         time(0)        NULL,          -- otelden alış saati
        [Notes]            nvarchar(1200) NOT NULL DEFAULT (N''),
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
        CONSTRAINT [PK_operation_GuestTransfers] PRIMARY KEY CLUSTERED ([GuestTransferID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_operation_GuestTransfers_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [FK_operation_GuestTransfers_Guests] FOREIGN KEY ([BookingGuestID])
            REFERENCES [booking].[BookingGuests] ([BookingGuestID]),
        CONSTRAINT [FK_operation_GuestTransfers_Flights] FOREIGN KEY ([BookingFlightID])
            REFERENCES [booking].[BookingFlights] ([BookingFlightID]),
        CONSTRAINT [FK_operation_GuestTransfers_Hotels] FOREIGN KEY ([HotelID])
            REFERENCES [common].[Hotels] ([HotelID]),
        CONSTRAINT [FK_operation_GuestTransfers_Targets] FOREIGN KEY ([TargetHotelID])
            REFERENCES [common].[Hotels] ([HotelID]),
        CONSTRAINT [FK_operation_GuestTransfers_Tasks] FOREIGN KEY ([TransferTaskID])
            REFERENCES [operation].[TransferTasks] ([TransferTaskID]),
        CONSTRAINT [CK_operation_GuestTransfers_Kind]
            CHECK (([BookingFlightID] IS NOT NULL AND [TransferDate] IS NULL AND [TargetHotelID] IS NULL)
                   OR ([BookingFlightID] IS NULL AND [TransferDate] IS NOT NULL AND [TargetHotelID] IS NOT NULL)),
        INDEX [IX_operation_GuestTransfers_Booking] ([BookingID]) WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_operation_GuestTransfers_Guest] ([BookingGuestID]) WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_operation_GuestTransfers_Task] ([TransferTaskID]) WHERE [TransferTaskID] IS NOT NULL,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [operation].[GuestTransfersHistory]));
GO

-- Planlama (159): önerilen araç tipi elle seçileni ezmemek için, UETDS numarası bildirimin sonucu için tutulur.
IF COL_LENGTH(N'[operation].[TransferTasks]', N'SuggestedTypeID') IS NULL
    ALTER TABLE [operation].[TransferTasks] ADD [SuggestedTypeID] int NULL, [UetdsNo] varchar(20) NULL;
GO

-- Bir yolcunun bir uçuşta tek transferi olur; uçuştan yolculara da bu indeksle gidilir.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE [object_id] = OBJECT_ID(N'[operation].[GuestTransfers]')
               AND [name] = N'UX_operation_GuestTransfers_Flight')
    CREATE UNIQUE INDEX [UX_operation_GuestTransfers_Flight]
        ON [operation].[GuestTransfers] ([BookingFlightID], [BookingGuestID])
        INCLUDE ([HotelID], [ClassID], [TransferTaskID], [PlanTime])
        WHERE [BookingFlightID] IS NOT NULL AND [Active] = 1;

-- Silinmiş transferler: kaydı olmayan yolcunun silinmiş kaydı var mı diye her okumada bakılır.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE [object_id] = OBJECT_ID(N'[operation].[GuestTransfers]')
               AND [name] = N'IX_operation_GuestTransfers_Deleted')
    CREATE INDEX [IX_operation_GuestTransfers_Deleted]
        ON [operation].[GuestTransfers] ([BookingFlightID], [BookingGuestID])
        WHERE [BookingFlightID] IS NOT NULL AND [Active] = 9;

-- Ara transferde yolcu aynı gün aynı otelden bir kez alınır.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE [object_id] = OBJECT_ID(N'[operation].[GuestTransfers]')
               AND [name] = N'UX_operation_GuestTransfers_Sub')
    CREATE UNIQUE INDEX [UX_operation_GuestTransfers_Sub]
        ON [operation].[GuestTransfers] ([BookingGuestID], [TransferDate], [HotelID])
        WHERE [BookingFlightID] IS NULL AND [Active] = 1;
GO

/* Uçuşlu transferlerin geçerli yolcuları, yolcu başına bir satır. FlightKey uçağı tanımlar: kod, limanlar, saatler.
   Görev ancak uçuşun gününde ve yönündeyse geçerlidir. Transfer satırı yoksa GuestTransferID NULL, sınıf
   Shuttle'dır. */
CREATE OR ALTER FUNCTION [operation].[TransferRows] ()
RETURNS TABLE
AS
RETURN
    SELECT G.[GuestTransferID], F.[BookingID], S.[BookingGuestID], F.[BookingFlightID], F.[FlightDate], F.[Direction],
           F.[FlightCode], F.[PortFrom], F.[PortTo], F.[TakeOff], F.[Landing], F.[IsNextDay],
           CONCAT(F.[FlightCode], '|', F.[PortFrom], '|', F.[PortTo], '|', CONVERT(varchar(5), F.[TakeOff]), '|',
                  CONVERT(varchar(5), F.[Landing]), '|', F.[IsNextDay]) AS [FlightKey],
           B.[OperatorID], B.[CompanyID], B.[Voucher], ISNULL(H.[HotelID], G.[HotelID]) AS [HotelID],
           IIF(G.[GuestTransferID] IS NULL, 15823, G.[ClassID]) AS [ClassID], T.[TransferTaskID], G.[PlanTime],
           ISNULL(G.[Notes], N'') AS [Notes], IIF(P.[GuestType] = 1, 1, 0) AS [Adult],
           IIF(P.[GuestType] = 2, 1, 0) AS [Child], IIF(P.[GuestType] = 3, 1, 0) AS [Infant]
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingFlightGuests] AS S
                   ON  S.[BookingFlightID] = F.[BookingFlightID]
                   AND S.[Status] = 1
           INNER JOIN [booking].[Bookings] AS B
                   ON  B.[BookingID] = F.[BookingID]
                   AND B.[Active] = 1
                   AND B.[Status] = 1
           INNER JOIN [booking].[BookingGuests] AS P
                   ON  P.[BookingGuestID] = S.[BookingGuestID]
                   AND P.[Active] = 1
           LEFT JOIN [operation].[GuestTransfers] AS G
                  ON  G.[BookingFlightID] = S.[BookingFlightID]
                  AND G.[BookingGuestID] = S.[BookingGuestID]
                  AND G.[Active] = 1
           LEFT JOIN [operation].[TransferTasks] AS T
                  ON  T.[TransferTaskID] = G.[TransferTaskID]
                  AND T.[TaskDate] = F.[FlightDate]
                  AND T.[TypeID] = 15800 + F.[Direction]
                  AND T.[Active] = 1
           OUTER APPLY (SELECT TOP (1) R.[HotelID]
                        FROM   [booking].[BookingRooms] AS R
                        WHERE  R.[BookingID] = F.[BookingID]
                        AND    R.[Active] = 1
                        AND    R.[Status] = 1
                        ORDER BY IIF(F.[Direction] = 1, R.[ArrivalDate], NULL),
                                 IIF(F.[Direction] = 1, NULL, R.[DepartureDate]) DESC, R.[BookingRoomID]) AS H
    WHERE  F.[FlightDate] >= CONVERT(date, DATEADD(DAY, -1, SYSDATETIME()))
    AND    F.[Active] = 1
    AND    F.[Status] = 1
    AND    F.[Direction] IN (1, 2)
    AND   (G.[GuestTransferID] IS NOT NULL
           OR (B.[ServiceID] <> 100541
               AND NOT EXISTS (SELECT 1 FROM [operation].[GuestTransfers] AS D
                               WHERE  D.[BookingGuestID] = S.[BookingGuestID]
                               AND    D.[BookingFlightID] = S.[BookingFlightID]
                               AND    D.[Active] = 9)))
    UNION ALL
    -- Geçmiş uçuşlar. Ayrı okunur: otel aramasını yüz binlerce satır için denemek bile yıllık raporları yavaşlatıyordu.
    SELECT G.[GuestTransferID], F.[BookingID], S.[BookingGuestID], F.[BookingFlightID], F.[FlightDate], F.[Direction],
           F.[FlightCode], F.[PortFrom], F.[PortTo], F.[TakeOff], F.[Landing], F.[IsNextDay],
           CONCAT(F.[FlightCode], '|', F.[PortFrom], '|', F.[PortTo], '|', CONVERT(varchar(5), F.[TakeOff]), '|',
                  CONVERT(varchar(5), F.[Landing]), '|', F.[IsNextDay]) AS [FlightKey],
           B.[OperatorID], B.[CompanyID], B.[Voucher], G.[HotelID],
           IIF(G.[GuestTransferID] IS NULL, 15823, G.[ClassID]) AS [ClassID], T.[TransferTaskID], G.[PlanTime],
           ISNULL(G.[Notes], N'') AS [Notes], IIF(P.[GuestType] = 1, 1, 0) AS [Adult],
           IIF(P.[GuestType] = 2, 1, 0) AS [Child], IIF(P.[GuestType] = 3, 1, 0) AS [Infant]
    FROM   [booking].[BookingFlights] AS F
           INNER JOIN [booking].[BookingFlightGuests] AS S
                   ON  S.[BookingFlightID] = F.[BookingFlightID]
                   AND S.[Status] = 1
           INNER JOIN [booking].[Bookings] AS B
                   ON  B.[BookingID] = F.[BookingID]
                   AND B.[Active] = 1
                   AND B.[Status] = 1
           INNER JOIN [booking].[BookingGuests] AS P
                   ON  P.[BookingGuestID] = S.[BookingGuestID]
                   AND P.[Active] = 1
           LEFT JOIN [operation].[GuestTransfers] AS G
                  ON  G.[BookingFlightID] = S.[BookingFlightID]
                  AND G.[BookingGuestID] = S.[BookingGuestID]
                  AND G.[Active] = 1
           LEFT JOIN [operation].[TransferTasks] AS T
                  ON  T.[TransferTaskID] = G.[TransferTaskID]
                  AND T.[TaskDate] = F.[FlightDate]
                  AND T.[TypeID] = 15800 + F.[Direction]
                  AND T.[Active] = 1
    WHERE  F.[FlightDate] < CONVERT(date, DATEADD(DAY, -1, SYSDATETIME()))
    AND    F.[Active] = 1
    AND    F.[Status] = 1
    AND    F.[Direction] IN (1, 2)
    AND   (G.[GuestTransferID] IS NOT NULL
           OR (B.[ServiceID] <> 100541
               AND NOT EXISTS (SELECT 1 FROM [operation].[GuestTransfers] AS D
                               WHERE  D.[BookingGuestID] = S.[BookingGuestID]
                               AND    D.[BookingFlightID] = S.[BookingFlightID]
                               AND    D.[Active] = 9)));
GO

/* Ara transferler (otelden otele), yolcu başına bir satır. Kayıt yoksa rezervasyonun art arda iki konaklamasından
   çıkar: birinden ayrıldığı gün başka otele giren yolcu görevsiz görünür (yalnızca otel rezervasyonu dışında). Bu
   sistemde açılan kayıt, konaklamalar değişirse düşer; eskiden gelen kayıt olduğu gibi kalır. */
CREATE OR ALTER FUNCTION [operation].[SubTransferRows] ()
RETURNS TABLE
AS
RETURN
    WITH Stays AS
    (
        SELECT N.[BookingID], GN.[BookingGuestID], N.[ArrivalDate] AS [TransferDate], O.[HotelID],
               MIN(N.[HotelID]) AS [TargetHotelID]
        FROM   [booking].[BookingRooms] AS N
               INNER JOIN [booking].[BookingRooms] AS O
                       ON  O.[BookingID] = N.[BookingID]
                       AND O.[DepartureDate] = N.[ArrivalDate]
                       AND O.[HotelID] <> N.[HotelID]
                       AND O.[Status] = 1
                       AND O.[Active] = 1
               INNER JOIN [booking].[BookingRoomGuests] AS GN
                       ON GN.[BookingRoomID] = N.[BookingRoomID]
               INNER JOIN [booking].[BookingRoomGuests] AS GO1
                       ON  GO1.[BookingRoomID] = O.[BookingRoomID]
                       AND GO1.[BookingGuestID] = GN.[BookingGuestID]
        WHERE  N.[Status] = 1
        AND    N.[Active] = 1
        GROUP BY N.[BookingID], GN.[BookingGuestID], N.[ArrivalDate], O.[HotelID]
    ),
    Moves AS
    (
        SELECT G.[GuestTransferID], G.[BookingID], G.[BookingGuestID], G.[TransferDate], G.[HotelID],
               G.[TargetHotelID], G.[ClassID], G.[TransferTaskID], G.[PlanTime], G.[Notes]
        FROM   [operation].[GuestTransfers] AS G
        WHERE  G.[BookingFlightID] IS NULL
        AND    G.[Active] = 1
        AND   (G.[GuestTransferID] < 2000000001
               OR EXISTS (SELECT 1 FROM Stays AS S
                          WHERE  S.[BookingGuestID] = G.[BookingGuestID]
                          AND    S.[TransferDate] = G.[TransferDate]
                          AND    S.[HotelID] = G.[HotelID]
                          AND    S.[TargetHotelID] = G.[TargetHotelID]))
        UNION ALL
        SELECT NULL, S.[BookingID], S.[BookingGuestID], S.[TransferDate], S.[HotelID], S.[TargetHotelID], 15823, NULL,
               NULL, N''
        FROM   Stays AS S
               INNER JOIN [booking].[Bookings] AS B
                       ON  B.[BookingID] = S.[BookingID]
                       AND B.[ServiceID] <> 100541
        WHERE  NOT EXISTS (SELECT 1 FROM [operation].[GuestTransfers] AS G
                           WHERE  G.[BookingFlightID] IS NULL
                           AND    G.[BookingGuestID] = S.[BookingGuestID]
                           AND    G.[TransferDate] = S.[TransferDate]
                           AND    G.[HotelID] = S.[HotelID]
                           AND   (G.[Active] = 9 OR G.[GuestTransferID] < 2000000001
                                  OR G.[TargetHotelID] = S.[TargetHotelID]))
    )
    SELECT M.[GuestTransferID], M.[BookingID], M.[BookingGuestID], M.[TransferDate], M.[HotelID], M.[TargetHotelID],
           B.[OperatorID], B.[CompanyID], B.[Voucher], M.[ClassID], T.[TransferTaskID], M.[PlanTime], M.[Notes],
           IIF(P.[GuestType] = 1, 1, 0) AS [Adult], IIF(P.[GuestType] = 2, 1, 0) AS [Child],
           IIF(P.[GuestType] = 3, 1, 0) AS [Infant]
    FROM   Moves AS M
           INNER JOIN [booking].[Bookings] AS B
                   ON  B.[BookingID] = M.[BookingID]
                   AND B.[Active] = 1
                   AND B.[Status] = 1
           INNER JOIN [booking].[BookingGuests] AS P
                   ON  P.[BookingGuestID] = M.[BookingGuestID]
                   AND P.[Active] = 1
           LEFT JOIN [operation].[TransferTasks] AS T
                  ON  T.[TransferTaskID] = M.[TransferTaskID]
                  AND T.[TaskDate] = M.[TransferDate]
                  AND T.[TypeID] = 15803
                  AND T.[Active] = 1;
GO

/* Saat metni: gün @Day değilse farkı da yazılır ("00:35 +1"). */
CREATE OR ALTER FUNCTION [operation].[TaskTimeText] (@At datetime2(0), @Day date)
RETURNS TABLE
AS
RETURN
    SELECT ISNULL(CONCAT(CONVERT(varchar(5), CONVERT(time(0), @At)),
                         CASE DATEDIFF(DAY, @Day, @At) WHEN 0 THEN '' WHEN 1 THEN ' +1' WHEN -1 THEN ' -1' END),
                  '') AS [Text]
    WHERE  @At IS NOT NULL
    UNION ALL
    SELECT ''
    WHERE  @At IS NULL;
GO

/* Ekranın formunda Read yetkisi ister; tarih aralığını denetler. Ekran 1 - 6 değilse 400. */
CREATE OR ALTER PROCEDURE [operation].[RequireTransferScreen]
(
    @UserId   int,
    @Type     int,
    @DateFrom date,
    @DateTo   date,
    @MaxDays  int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@Type, 0) NOT BETWEEN 1 AND 6
        EXECUTE [system].[RaiseError] 400, 0, N'The screen is not valid.';

    DECLARE @FormID int = [system].[EntityFormID]('OperationTasks', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @DateFrom IS NULL OR @DateTo IS NULL OR DATEDIFF(DAY, @DateFrom, @DateTo) NOT BETWEEN 0 AND @MaxDays - 1
        EXECUTE [system].[RaiseError] 400, 0, N'The date range is not valid.';
END
GO

/* Günün uçakları, yolcu ve görev sayılarıyla. Aynı kodlu, limanlı ve saatli uçuşlar tek satırdır.
     @Direction: 0 ikisi, 1 geliş, 2 dönüş    @Search: uçuş kodunun ya da limanın içinde arar
   En çok 92 gün. FlightID yalnızca satır numarasıdır; uçak FlightDate, Direction ve FlightKey ile bulunur.
   Bebek koltuk tutmaz: TotalPax, Planned ve Unplanned yetişkin ve çocuktur. Görevsiz bebekler UnplannedInfant'tadır. */
CREATE OR ALTER PROCEDURE [operation].[GetOperationFlightsList]
(
    @UserId    int,
    @Language  varchar(3)   = 'EN',
    @Type      int          = 4,
    @DateFrom  date         = NULL,
    @DateTo    date         = NULL,
    @Direction tinyint      = 0,
    @Search    nvarchar(40) = N''
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @DateTo = ISNULL(@DateTo, @DateFrom);
    SET @Search = UPPER(LTRIM(RTRIM(ISNULL(@Search, N''))));
    EXECUTE [operation].[RequireTransferScreen] @UserId, @Type, @DateFrom, @DateTo, 92;

    -- Önce rezervasyon, otel ve görev başına toplanır: uzun aralıkta tekil sayımlar yolcu satırlarında yapılmaz.
    SELECT R.[FlightDate], R.[Direction], R.[FlightKey], R.[FlightCode], R.[PortFrom], R.[PortTo], R.[TakeOff],
           R.[Landing], R.[IsNextDay], R.[BookingID], R.[HotelID], R.[TransferTaskID], SUM(R.[Adult]) AS [Adult],
           SUM(R.[Child]) AS [Child], SUM(R.[Infant]) AS [Infant],
           SUM(R.[Adult] + R.[Child]) AS [TotalPax],
           SUM(IIF(R.[TransferTaskID] IS NULL, 0, R.[Adult] + R.[Child])) AS [Planned],
           SUM(IIF(R.[TransferTaskID] IS NULL, R.[Infant], 0)) AS [UnplannedInfant]
    INTO   #Parts
    FROM   [operation].[TransferRows]() AS R
    WHERE  R.[FlightDate] BETWEEN @DateFrom AND @DateTo
    AND   (ISNULL(@Direction, 0) = 0 OR R.[Direction] = @Direction)
    AND   (@Search = N'' OR CHARINDEX(@Search, R.[FlightCode]) > 0 OR R.[PortFrom] = @Search OR R.[PortTo] = @Search)
    GROUP BY R.[FlightDate], R.[Direction], R.[FlightKey], R.[FlightCode], R.[PortFrom], R.[PortTo], R.[TakeOff],
             R.[Landing], R.[IsNextDay], R.[BookingID], R.[HotelID], R.[TransferTaskID]
    OPTION (RECOMPILE);

    SELECT R.[FlightDate], R.[Direction], R.[FlightKey], R.[FlightCode], R.[PortFrom], R.[PortTo], R.[TakeOff],
           R.[Landing], R.[IsNextDay], SUM(R.[Adult]) AS [Adult], SUM(R.[Child]) AS [Child],
           SUM(R.[Infant]) AS [Infant], SUM(R.[TotalPax]) AS [TotalPax], SUM(R.[Planned]) AS [Planned],
           SUM(R.[UnplannedInfant]) AS [UnplannedInfant],
           COUNT(DISTINCT R.[BookingID]) AS [Bookings], COUNT(DISTINCT R.[HotelID]) AS [Hotels],
           COUNT(DISTINCT R.[TransferTaskID]) AS [Tasks]
    INTO   #Flights
    FROM   #Parts AS R
    GROUP BY R.[FlightDate], R.[Direction], R.[FlightKey], R.[FlightCode], R.[PortFrom], R.[PortTo], R.[TakeOff],
             R.[Landing], R.[IsNextDay];

    SELECT CONVERT(int, ROW_NUMBER() OVER (ORDER BY F.[FlightDate], F.[Direction], V.[Time], F.[FlightKey]))
               AS [FlightID],
           CONVERT(varchar(10), F.[FlightDate], 23) AS [FlightDate], F.[Direction],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [DirectionName], F.[FlightKey], F.[FlightCode],
           F.[PortFrom], F.[PortTo], ISNULL(CONVERT(varchar(5), F.[TakeOff]), '') AS [TakeOff],
           ISNULL(CONVERT(varchar(5), F.[Landing]) + IIF(F.[IsNextDay] = 1, ' +1', ''), '') AS [Landing], F.[Adult],
           F.[Child], F.[Infant], F.[TotalPax], F.[Planned], F.[TotalPax] - F.[Planned] AS [Unplanned],
           F.[UnplannedInfant], F.[Bookings], F.[Hotels], F.[Tasks]
    FROM   #Flights AS F
           CROSS APPLY (SELECT IIF(F.[Direction] = 1, F.[Landing], F.[TakeOff]) AS [Time]) AS V
           LEFT JOIN [system].[Captions] AS C
                  ON C.[CaptionID] = 15800 + F.[Direction]
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    ORDER BY [FlightID];
END
GO

/* Transfer yolcuları.
     @View = 0: rezervasyon satırları (aynı rezervasyonun aynı uçuş, otel, sınıf ve görevdeki yolcuları tek satır)
     @View = 1: oteller (aynı uçuş, otel, sınıf ve görevdeki yolcular tek satır)
     @TransferTaskID : o görevin yolcuları; tur göreviyse biletlerinin yolcuları
     @FlightKey      : @DateFrom gününün tek uçağı (@Direction ile)
     @Unplanned      : 1 yalnızca görevsizler
     @Search         : voucher'ın başı, yolcu adının ya da uçuş kodunun içi (yalnızca @View = 0)
   En çok 31 gün. */
CREATE OR ALTER PROCEDURE [operation].[GetOperationGuestsList]
(
    @UserId         int,
    @Language       varchar(3)   = 'EN',
    @Type           int          = 1,
    @View           tinyint      = 0,
    @DateFrom       date         = NULL,
    @DateTo         date         = NULL,
    @Direction      tinyint      = 0,
    @FlightKey      varchar(60)  = '',
    @TransferTaskID int          = 0,
    @Unplanned      bit          = 0,
    @Search         nvarchar(40) = N''
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @IsTour bit = 0;

    SET @DateTo = ISNULL(@DateTo, @DateFrom);
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    EXECUTE [operation].[RequireTransferScreen] @UserId, @Type, @DateFrom, @DateTo, 31;

    CREATE TABLE #Rows
    (
        [RowID]          int            NOT NULL,
        [BookingID]      int            NOT NULL,
        [GuestName]      nvarchar(170)  NOT NULL,
        [FlightDate]     date           NOT NULL,
        [Direction]      tinyint        NOT NULL,
        [FlightCode]     varchar(12)    NOT NULL,
        [PortFrom]       varchar(4)     NOT NULL,
        [PortTo]         varchar(4)     NOT NULL,
        [FlightTime]     varchar(8)     NOT NULL,
        [OperatorID]     int            NULL,
        [CompanyID]      int            NULL,
        [Voucher]        varchar(40)    NOT NULL,
        [HotelID]        int            NULL,
        [ClassID]        int            NULL,
        [TransferTaskID] int            NULL,
        [PlanTime]       time(0)        NULL,
        [Notes]          nvarchar(1200) NOT NULL,
        [Adult]          int            NOT NULL,
        [Child]          int            NOT NULL,
        [Infant]         int            NOT NULL
    );

    IF ISNULL(@TransferTaskID, 0) <> 0
       AND EXISTS (SELECT 1 FROM [excursion].[TransferTasks] AS T WHERE T.[TransferTaskID] = @TransferTaskID)
       AND NOT EXISTS (SELECT 1 FROM [operation].[TransferTasks] AS T WHERE T.[TransferTaskID] = @TransferTaskID)
        SET @IsTour = 1;

    IF @IsTour = 1
        -- Tur görevleri yalnızca Operasyon Monitör'de listelenir; biletin numarası rezervasyon yerine geçer.
        INSERT INTO #Rows
        SELECT P.[TicketSaleID], P.[TicketSaleID], ISNULL(X.[FullName], N''), P.[TourDate], 0, '', '', '', '',
               S.[OperatorID], NULL, S.[Voucher], P.[HotelID], NULL, @TransferTaskID, P.[PlannedTime],
               CONVERT(nvarchar(1200), S.[Notes]), P.[Adult], P.[Child], P.[Infant]
        FROM   [excursion].[TicketPlanRows]() AS P
               INNER JOIN [excursion].[TicketSales] AS S
                       ON S.[TicketSaleID] = P.[TicketSaleID]
               OUTER APPLY (SELECT TOP (1) M.[FullName]
                            FROM   [excursion].[TicketPaxes] AS M
                            WHERE  M.[TicketSaleID] = P.[TicketSaleID]
                            AND    M.[Active] = 1
                            ORDER BY IIF(M.[FullName] = N'', 1, 0), M.[PaxNo]) AS X
        WHERE  @Type = 1
        AND    P.[TourDate] BETWEEN @DateFrom AND @DateTo
        AND   (P.[PickupTaskID] = @TransferTaskID OR P.[DropTaskID] = @TransferTaskID)
        OPTION (RECOMPILE);
    ELSE
        INSERT INTO #Rows
        -- Transfer satırı olmayan yolcunun numarası uçuşunun eksilisidir.
        SELECT ISNULL(R.[GuestTransferID], -R.[BookingFlightID]), R.[BookingID],
               LTRIM(CONCAT(P.[LastName], N' ', P.[FirstName])), R.[FlightDate], R.[Direction], R.[FlightCode],
               R.[PortFrom], R.[PortTo],
               ISNULL(CASE WHEN R.[Direction] = 2 THEN CONVERT(varchar(5), R.[TakeOff])
                           ELSE CONVERT(varchar(5), R.[Landing]) + IIF(R.[IsNextDay] = 1, ' +1', '') END, ''),
               R.[OperatorID], R.[CompanyID], R.[Voucher], R.[HotelID], R.[ClassID], R.[TransferTaskID],
               R.[PlanTime], R.[Notes], R.[Adult], R.[Child], R.[Infant]
        FROM   [operation].[TransferRows]() AS R
               INNER JOIN [booking].[BookingGuests] AS P
                       ON P.[BookingGuestID] = R.[BookingGuestID]
        WHERE  R.[FlightDate] BETWEEN @DateFrom AND @DateTo
        AND   (ISNULL(@Direction, 0) = 0 OR R.[Direction] = @Direction)
        AND   (ISNULL(@FlightKey, '') = '' OR (R.[FlightKey] = @FlightKey AND R.[FlightDate] = @DateFrom))
        AND   (ISNULL(@TransferTaskID, 0) = 0 OR R.[TransferTaskID] = @TransferTaskID)
        AND   (ISNULL(@Unplanned, 0) = 0 OR R.[TransferTaskID] IS NULL)
        OPTION (RECOMPILE);

    -- Ara transfer: uçağı yoktur; otel, yolcunun alındığı oteldir.
    IF @IsTour = 0 AND ISNULL(@Direction, 0) IN (0, 3) AND ISNULL(@FlightKey, '') = ''
        INSERT INTO #Rows
        SELECT ISNULL(R.[GuestTransferID], -R.[BookingGuestID]), R.[BookingID],
               LTRIM(CONCAT(P.[LastName], N' ', P.[FirstName])), R.[TransferDate], 3, '', '', '', '', R.[OperatorID],
               R.[CompanyID], R.[Voucher], R.[HotelID], R.[ClassID], R.[TransferTaskID], R.[PlanTime], R.[Notes],
               R.[Adult], R.[Child], R.[Infant]
        FROM   [operation].[SubTransferRows]() AS R
               INNER JOIN [booking].[BookingGuests] AS P
                       ON P.[BookingGuestID] = R.[BookingGuestID]
        WHERE  R.[TransferDate] BETWEEN @DateFrom AND @DateTo
        AND   (ISNULL(@TransferTaskID, 0) = 0 OR R.[TransferTaskID] = @TransferTaskID)
        AND   (ISNULL(@Unplanned, 0) = 0 OR R.[TransferTaskID] IS NULL)
        OPTION (RECOMPILE);

    -- Adlar tabloda bir kez okunur: aynı otel ve sınıf günde yüzlerce satırda geçer.
    SELECT H.[HotelID], COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode], N'') AS [HotelName],
           ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N'')) AS [RegionName],
           ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [SubRegionName]
    INTO   #Hotels
    FROM   [common].[Hotels] AS H
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
           LEFT JOIN [system].[Geographics] AS U
                  ON U.[GeographicID] = G.[UpperID]
           OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS RN
    WHERE  H.[HotelID] IN (SELECT R.[HotelID] FROM #Rows AS R);

    SELECT C.[CaptionID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [Name]
    INTO   #Names
    FROM   [system].[Captions] AS C
           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    WHERE  C.[CaptionID] IN (SELECT R.[ClassID] FROM #Rows AS R)
    OR     C.[CaptionID] IN (15801, 15802, 15803);

    SELECT T.[TransferTaskID], T.[PlanCode], T.[TaskNo], T.[VehicleTypeID], T.[VehicleID], T.[Plate]
    INTO   #Tasks
    FROM   [operation].[TransferTasks] AS T
    WHERE  @IsTour = 0
    AND    T.[TransferTaskID] IN (SELECT R.[TransferTaskID] FROM #Rows AS R)
    UNION ALL
    SELECT T.[TransferTaskID], T.[PlanCode], T.[TaskNo], T.[VehicleTypeID], T.[VehicleID], T.[Plate]
    FROM   [excursion].[TransferTasks] AS T
    WHERE  @IsTour = 1
    AND    T.[TransferTaskID] = @TransferTaskID;

    WITH Lines AS
    (
        SELECT MIN(R.[RowID]) AS [GuestTransferID], IIF(@View = 1, 0, R.[BookingID]) AS [BookingID],
               IIF(@View = 1, N'', STRING_AGG(CONVERT(nvarchar(max), R.[GuestName]), N', ')
                                       WITHIN GROUP (ORDER BY R.[RowID])) AS [GuestNames],
               R.[FlightDate], R.[Direction], R.[FlightCode], R.[PortFrom], R.[PortTo], R.[FlightTime], R.[HotelID],
               R.[ClassID], R.[TransferTaskID], R.[PlanTime], COUNT(DISTINCT R.[BookingID]) AS [Bookings],
               MAX(IIF(@View = 1, '', R.[Voucher])) AS [Voucher], MAX(IIF(@View = 1, NULL, R.[OperatorID]))
                   AS [OperatorID], MAX(IIF(@View = 1, NULL, R.[CompanyID])) AS [CompanyID],
               MAX(IIF(@View = 1, N'', R.[Notes])) AS [Notes], SUM(R.[Adult]) AS [Adult], SUM(R.[Child]) AS [Child],
               SUM(R.[Infant]) AS [Infant]
        FROM   #Rows AS R
        GROUP BY IIF(@View = 1, 0, R.[BookingID]), R.[FlightDate], R.[Direction], R.[FlightCode], R.[PortFrom],
                 R.[PortTo], R.[FlightTime], R.[HotelID], R.[ClassID], R.[TransferTaskID], R.[PlanTime]
    )
    SELECT L.[GuestTransferID], L.[BookingID], CONVERT(varchar(10), L.[FlightDate], 23) AS [FlightDate],
           L.[Direction], ISNULL(D.[Name], N'') AS [DirectionName], L.[FlightCode], L.[PortFrom], L.[PortTo],
           IIF(L.[Direction] = 2, L.[PortTo], L.[PortFrom]) AS [Port], L.[FlightTime], L.[Voucher],
           COALESCE(O.[OperatorCode], CO.[CompanyName], N'') AS [OperatorCode], L.[GuestNames], L.[Adult], L.[Child],
           L.[Infant], L.[Adult] + L.[Child] AS [TotalPax], L.[Bookings],
           ISNULL(L.[HotelID], 0) AS [HotelID], ISNULL(H.[HotelName], N'') AS [HotelName],
           ISNULL(H.[RegionName], N'') AS [RegionName], ISNULL(H.[SubRegionName], N'') AS [SubRegionName],
           ISNULL(C.[Name], N'') AS [ClassName], ISNULL(L.[TransferTaskID], 0) AS [TransferTaskID],
           ISNULL(T.[PlanCode], '') AS [PlanCode], ISNULL(T.[TaskNo], 0) AS [TaskNo],
           ISNULL(CONVERT(varchar(5), L.[PlanTime]), '') AS [PlanTime],
           ISNULL(NULLIF(VN.TextUser, N''), ISNULL(VN.TextEN, N'')) AS [VehicleTypeName],
           ISNULL(V.[Code], '') AS [VehicleCode], ISNULL(T.[Plate], '') AS [Plate], L.[Notes]
    FROM   Lines AS L
           LEFT JOIN #Hotels AS H
                  ON H.[HotelID] = L.[HotelID]
           LEFT JOIN #Names AS D
                  ON D.[CaptionID] = 15800 + L.[Direction]
           LEFT JOIN #Names AS C
                  ON C.[CaptionID] = L.[ClassID]
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = L.[OperatorID]
           LEFT JOIN [common].[Company] AS CO
                  ON CO.[CompanyID] = L.[CompanyID]
           LEFT JOIN #Tasks AS T
                  ON T.[TransferTaskID] = L.[TransferTaskID]
           LEFT JOIN [operation].[Operations] AS VT
                  ON VT.[OperationID] = T.[VehicleTypeID]
           OUTER APPLY [system].[CaptionTexts](VT.[Name], @Language) AS VN
           LEFT JOIN [operation].[Vehicles] AS V
                  ON V.[VehiclesID] = T.[VehicleID]
    WHERE  @Search = N''
    OR     @View = 1
    OR     LEFT(L.[Voucher], LEN(@Search)) = @Search
    OR     CHARINDEX(@Search, L.[GuestNames]) > 0
    OR     CHARINDEX(@Search, L.[FlightCode]) > 0
    ORDER BY L.[FlightDate], L.[Direction], L.[FlightTime], L.[FlightCode], [HotelName], L.[Voucher],
             L.[GuestTransferID]
    OPTION (RECOMPILE);
END
GO

/* Araç görevleri, yolcularından sayılan kişi sayısıyla. Operasyon Monitör (@Type = 1) tur görevlerini de getirir.
     @Direction: 0 hepsi, 1 geliş, 2 dönüş, 4 tur (yalnızca @Type = 1)
     @Search   : görev no, plan kodu ya da araç kodu (tam); plakanın içi; yolcularının uçuş kodu ya da voucher'ı (tam)
   En çok 92 gün. */
CREATE OR ALTER PROCEDURE [operation].[GetOperationTasksList]
(
    @UserId         int,
    @Language       varchar(3)   = 'EN',
    @Type           int          = 2,
    @DateFrom       date         = NULL,
    @DateTo         date         = NULL,
    @Direction      tinyint      = 0,
    @Search         nvarchar(40) = N''
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @DateTo    = ISNULL(@DateTo, @DateFrom);
    SET @Direction = ISNULL(@Direction, 0);
    SET @Search    = LTRIM(RTRIM(ISNULL(@Search, N'')));
    EXECUTE [operation].[RequireTransferScreen] @UserId, @Type, @DateFrom, @DateTo, 92;

    SELECT R.[TransferTaskID], R.[BookingID], R.[HotelID], R.[FlightKey], R.[FlightCode], R.[Voucher], R.[Adult],
           R.[Child], R.[Infant]
    INTO   #Paxes
    FROM   [operation].[TransferRows]() AS R
    WHERE  R.[FlightDate] BETWEEN @DateFrom AND @DateTo
    AND    R.[TransferTaskID] IS NOT NULL
    OPTION (RECOMPILE);

    INSERT INTO #Paxes
    SELECT R.[TransferTaskID], R.[BookingID], R.[HotelID], '', '', R.[Voucher], R.[Adult], R.[Child], R.[Infant]
    FROM   [operation].[SubTransferRows]() AS R
    WHERE  R.[TransferDate] BETWEEN @DateFrom AND @DateTo
    AND    R.[TransferTaskID] IS NOT NULL
    OPTION (RECOMPILE);

    -- Aynı aracın topladığı ve dağıttığı bilet görevinde bir kez sayılır.
    IF @Type = 1
        INSERT INTO #Paxes
        SELECT V.[TransferTaskID], P.[TicketSaleID], P.[HotelID], '', '', S.[Voucher], P.[Adult], P.[Child],
               P.[Infant]
        FROM   [excursion].[TicketPlanRows]() AS P
               INNER JOIN [excursion].[TicketSales] AS S
                       ON S.[TicketSaleID] = P.[TicketSaleID]
               CROSS APPLY (SELECT P.[PickupTaskID] AS [TransferTaskID]
                            UNION
                            SELECT P.[DropTaskID]) AS V
        WHERE  P.[TourDate] BETWEEN @DateFrom AND @DateTo
        AND    V.[TransferTaskID] IS NOT NULL
        OPTION (RECOMPILE);

    -- Toplamlar ve adlar tabloda bir kez hesaplanır: aralıkta binlerce görev aynı araç, bölge ve sınıfı taşır.
    SELECT P.[TransferTaskID], SUM(P.[Adult]) AS [Adult], SUM(P.[Child]) AS [Child], SUM(P.[Infant]) AS [Infant],
           COUNT(DISTINCT P.[BookingID]) AS [Bookings], COUNT(DISTINCT P.[HotelID]) AS [Hotels],
           COUNT(DISTINCT NULLIF(P.[FlightKey], '')) AS [Flights]
    INTO   #Totals
    FROM   #Paxes AS P
    GROUP BY P.[TransferTaskID];
    CREATE UNIQUE CLUSTERED INDEX [IX_Totals] ON #Totals ([TransferTaskID]);

    SELECT F.[TransferTaskID], STRING_AGG(F.[FlightCode], ', ') WITHIN GROUP (ORDER BY F.[FlightCode])
               AS [FlightCodes]
    INTO   #Codes
    FROM  (SELECT DISTINCT P.[TransferTaskID], P.[FlightCode] FROM #Paxes AS P WHERE P.[FlightCode] <> '') AS F
    GROUP BY F.[TransferTaskID];
    CREATE UNIQUE CLUSTERED INDEX [IX_Codes] ON #Codes ([TransferTaskID]);

    SELECT T.[TransferTaskID], T.[TypeID], T.[TaskDate], T.[PlanCode], T.[TaskNo], T.[MainTaskID], T.[StartAt],
           T.[EndAt], T.[AirportID], T.[TerminalID], T.[RouteID], T.[RegionID], T.[ClassID], T.[VehicleTypeID],
           T.[VehicleID], T.[CarrierID], T.[Plate], T.[DriverID], T.[GuideID], T.[TransferistID], T.[Kilometer],
           T.[MeetingPoint], T.[ReturnPoint], T.[TransferNotes], T.[InternalNotes], T.[IsApproved],
           T.[IsFinished], CONVERT(int, NULL) AS [ExcursionID]
    INTO   #Tasks
    FROM   [operation].[TransferTasks] AS T
    WHERE  T.[TaskDate] BETWEEN @DateFrom AND @DateTo
    AND    T.[Active] = 1
    AND   (@Direction = 0 OR T.[TypeID] = 15800 + @Direction)
    UNION ALL
    SELECT T.[TransferTaskID], T.[TypeID], T.[TourDate], T.[PlanCode], T.[TaskNo], T.[MainTaskID],
           DATEADD(MINUTE, DATEDIFF(MINUTE, '00:00', T.[StartTime]), CONVERT(datetime2(0), T.[TourDate])),
           DATEADD(MINUTE, DATEDIFF(MINUTE, '00:00', T.[EndTime])
                           + IIF(T.[EndTime] < T.[StartTime], 1440, 0), CONVERT(datetime2(0), T.[TourDate])),
           NULL, NULL, NULL, NULL, NULL, T.[VehicleTypeID], T.[VehicleID], T.[CarrierID], T.[Plate],
           T.[DriverID], T.[GuideID], T.[TransferistID], NULL, T.[MeetingPoint], T.[ReturnPoint],
           T.[TransferNotes], T.[InternalNotes], T.[IsApproved], T.[IsFinished], T.[ExcursionID]
    FROM   [excursion].[TransferTasks] AS T
    WHERE  @Type = 1
    AND    @Direction IN (0, 4)
    AND    T.[TourDate] BETWEEN @DateFrom AND @DateTo
    AND    T.[Active] = 1
    OPTION (RECOMPILE);

    SELECT X.[Kind], X.[ID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [Name]
    INTO   #Names
    FROM  (SELECT 'C' AS [Kind], C.[CaptionID] AS [ID], C.[CaptionName] AS [Json]
           FROM   [system].[Captions] AS C
           WHERE  C.[CaptionID] IN (SELECT T.[TypeID] FROM #Tasks AS T UNION SELECT T.[ClassID] FROM #Tasks AS T)
           UNION ALL
           SELECT 'G', G.[GeographicID], G.[GeographicName]
           FROM   [system].[Geographics] AS G
           WHERE  G.[GeographicID] IN (SELECT T.[TerminalID] FROM #Tasks AS T UNION SELECT T.[RouteID] FROM #Tasks AS T
                                       UNION SELECT T.[RegionID] FROM #Tasks AS T)
           UNION ALL
           SELECT 'E', E.[ExcursionID], E.[ExcursionName]
           FROM   [common].[Excursions] AS E
           WHERE  E.[ExcursionID] IN (SELECT T.[ExcursionID] FROM #Tasks AS T)
           UNION ALL
           SELECT 'V', O.[OperationID], O.[Name]
           FROM   [operation].[Operations] AS O
           WHERE  O.[OperationID] IN (SELECT T.[VehicleTypeID] FROM #Tasks AS T)) AS X
           OUTER APPLY [system].[CaptionTexts](X.[Json], @Language) AS N;
    CREATE UNIQUE CLUSTERED INDEX [IX_Names] ON #Names ([Kind], [ID]);

    SELECT T.[TransferTaskID], T.[TypeID], ISNULL(TN.[Name], N'') AS [TypeName],
           CONVERT(varchar(10), T.[TaskDate], 23) AS [TaskDate], T.[PlanCode], T.[TaskNo],
           COALESCE(M.[TaskNo], ME.[TaskNo], T.[TaskNo]) AS [MainTaskNo], S1.[Text] AS [StartTime],
           S2.[Text] AS [EndTime], ISNULL(A.[GeographicCode], N'') AS [AirportCode],
           ISNULL(KN.[Name], N'') AS [TerminalName],
           ISNULL(RN.[Name], N'') AS [RouteName],
           ISNULL(GN.[Name], N'') AS [RegionName],
           ISNULL(CN.[Name], N'') AS [ClassName],
           ISNULL(EN.[Name], N'') AS [ExcursionName],
           ISNULL(Q.[FlightCodes], '') AS [FlightCodes],
           ISNULL(VN.[Name], N'') AS [VehicleTypeName],
           ISNULL(V.[Code], '') AS [VehicleCode], T.[Plate], ISNULL(C.[CompanyName], N'') AS [CarrierName],
           ISNULL(PD.[Name], N'') AS [DriverName], ISNULL(PG.[Name], N'') AS [GuideName],
           ISNULL(PT.[Name], N'') AS [TransferistName], ISNULL(X.[Adult], 0) AS [Adult],
           ISNULL(X.[Child], 0) AS [Child],
           ISNULL(X.[Infant], 0) AS [Infant], ISNULL(X.[Adult] + X.[Child], 0) AS [TotalPax],
           ISNULL(X.[Bookings], 0) AS [Bookings], ISNULL(X.[Hotels], 0) AS [Hotels],
           ISNULL(X.[Flights], 0) AS [Flights], ISNULL(O.[Order], 0) AS [Seats],
           IIF(ISNULL(O.[Order], 0) = 0, 0, O.[Order] - ISNULL(X.[Adult] + X.[Child], 0)) AS [FreeSeats],
           CONVERT(float, T.[Kilometer]) AS [Kilometer], T.[MeetingPoint], T.[ReturnPoint],
           T.[TransferNotes], T.[InternalNotes],
           CONVERT(int, T.[IsApproved]) AS [IsApproved], CONVERT(int, T.[IsFinished]) AS [IsFinished]
    FROM   #Tasks AS T
           LEFT JOIN [operation].[TransferTasks] AS M
                  ON  M.[TransferTaskID] = T.[MainTaskID]
                  AND M.[Active] = 1
                  AND T.[ExcursionID] IS NULL
           LEFT JOIN [excursion].[TransferTasks] AS ME
                  ON  ME.[TransferTaskID] = T.[MainTaskID]
                  AND ME.[Active] = 1
                  AND T.[ExcursionID] IS NOT NULL
           OUTER APPLY [operation].[TaskTimeText](T.[StartAt], T.[TaskDate]) AS S1
           OUTER APPLY [operation].[TaskTimeText](T.[EndAt], T.[TaskDate]) AS S2
           LEFT JOIN #Totals AS X
                  ON X.[TransferTaskID] = T.[TransferTaskID]
           LEFT JOIN #Codes AS Q
                  ON Q.[TransferTaskID] = T.[TransferTaskID]
           LEFT JOIN #Names AS TN
                  ON TN.[Kind] = 'C' AND TN.[ID] = T.[TypeID]
           LEFT JOIN #Names AS CN
                  ON CN.[Kind] = 'C' AND CN.[ID] = T.[ClassID]
           LEFT JOIN [system].[Geographics] AS A
                  ON A.[GeographicID] = T.[AirportID]
           LEFT JOIN #Names AS KN
                  ON KN.[Kind] = 'G' AND KN.[ID] = T.[TerminalID]
           LEFT JOIN #Names AS RN
                  ON RN.[Kind] = 'G' AND RN.[ID] = T.[RouteID]
           LEFT JOIN #Names AS GN
                  ON GN.[Kind] = 'G' AND GN.[ID] = T.[RegionID]
           LEFT JOIN #Names AS EN
                  ON EN.[Kind] = 'E' AND EN.[ID] = T.[ExcursionID]
           LEFT JOIN [operation].[Operations] AS O
                  ON O.[OperationID] = T.[VehicleTypeID]
           LEFT JOIN #Names AS VN
                  ON VN.[Kind] = 'V' AND VN.[ID] = T.[VehicleTypeID]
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
    WHERE  @Search = N''
    OR     T.[PlanCode] = @Search
    OR     CONVERT(nvarchar(12), T.[TaskNo]) = @Search
    OR     V.[Code] = @Search
    OR     CHARINDEX(@Search, T.[Plate]) > 0
    OR     T.[TransferTaskID] IN (SELECT P.[TransferTaskID] FROM #Paxes AS P
                                  WHERE  P.[FlightCode] = @Search OR P.[Voucher] = @Search)
    ORDER BY T.[TaskDate], ISNULL(T.[StartAt], T.[TaskDate]), T.[TypeID], T.[TaskNo], T.[TransferTaskID]
    OPTION (RECOMPILE);
END
GO

/* Metin: ekranların tek yeni metni. Ötekiler var olan caption'lardır. */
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
                (1951, N'Transfers are still planned in the old system. This screen is view only.',
                 N'Transferler hâlâ eski sistemde planlanıyor. Bu ekran yalnızca görüntüler.')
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
    AND    [Order] = 1951
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: Transfer Operasyon'un izleme ekranları. */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"operationtasks","type":', V.[EntityType],
                                  N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 157',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10327, 1), (10328, 2), (10329, 3), (12250, 4), (12251, 5),
                          (10331, 6)) AS V ([FormID], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'operationtasks'
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: menü kayıtları ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G
        WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [GrantRows]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10327, 10328, 10329, 10331, 12250, 12251)
ORDER BY S.[SystemID];
GO
