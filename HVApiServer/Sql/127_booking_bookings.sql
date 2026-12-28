/* ============================================================================
   HappyVerse - Rezervasyon, 1. aşama: kapak, odalar, geceler, tutarlar, misafirler, uçuşlar
   (formlar 10290, 10292 - 10301; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 093, 096 ve 126 çalışmış olmalıdır. Bu script yalnızca tabloları kurar: kayıt
   yordamları 2. aşamadadır, eski rezervasyonlar 128 ile gelir.

   Tablolar: [booking].[Bookings]            kapak: operatör ya da firma, voucher, satış tarihi, kanal, durum
             [booking].[BookingRooms]        satır başına BİR oda: otel, oda, pansiyon, tarihler, kişi sayısı
             [booking].[BookingRoomNights]   konaklanan gece başına alış ve satış
             [booking].[BookingAmounts]      tutarlar; satış gününün kuru satırda durur
             [booking].[BookingGuests]       misafirler. KİŞİSEL VERİ yalnızca bu tablodadır
             [booking].[BookingRoomGuests]   odada kalan misafirler
             [booking].[BookingFlights]      uçuşlar
             [booking].[BookingFlightGuests] uçuştaki misafirler
   Müşteri : OperatorID ile CompanyID'den tam biri doludur. CompanyID yalnızca başka bir transfer firmasından alınan
             transferlerdedir (ServiceID 100546, Pas Transfer); firmanın kartı [common].[Company]'dedir.
   Status  : 1 kesin, 2 istek, 3 iptal, 4 test, 5 opsiyon (OptionUntil zorunlu)
   Channel : ChannelID 10018 elle, 10019 dosya aktarımı, 10020 online, 23283 Labor, 23284 Truva
   TypeID  : tutarın türü, eski Keeps.Type: 101 alış, 201 satış, 999 operatörün gönderdiği satış, 530 transfer,
             590 handling. 310, 320, 330, 340, 401, 531 ve 533 eskiden geldiği gibi durur (anlamları doğrulanmadı).
   Kur     : ExchangeRate tutarın dövizinin, EuroRate euronun satış gününde geçerli döviz alış kurudur (126). İkisi
             tutarla birlikte yazılır ve değişmez; AmountEUR bunlardan hesaplanır. Invoice* alanları faturanındır.
   Oda     : yalnızca transferli rezervasyonda otel satırı vardır ama oda, pansiyon ve gece yoktur (RoomID NULL).
   Numaralar: eskiden gelen kayıt numarasını korur; yeniler 2.000.000.001'den başlar (eski sayaçlar 1,56 milyarda).
   Silme   : kapak, oda, tutar, misafir ve uçuşta Active = 9. Gece ve bağ satırları silinir, geçmişi temporal
             tablodadır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF SCHEMA_ID(N'booking') IS NULL
    EXECUTE (N'CREATE SCHEMA [booking] AUTHORIZATION [dbo]');
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[booking].[BookingID]'))
    CREATE SEQUENCE [booking].[BookingID] AS int START WITH 2000000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[booking].[BookingRoomID]'))
    CREATE SEQUENCE [booking].[BookingRoomID] AS int START WITH 2000000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[booking].[BookingAmountID]'))
    CREATE SEQUENCE [booking].[BookingAmountID] AS int START WITH 2000000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[booking].[BookingGuestID]'))
    CREATE SEQUENCE [booking].[BookingGuestID] AS int START WITH 2000000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[booking].[BookingFlightID]'))
    CREATE SEQUENCE [booking].[BookingFlightID] AS int START WITH 2000000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[booking].[Bookings]', N'U') IS NULL
    CREATE TABLE [booking].[Bookings]
    (
        [BookingID]        int            NOT NULL DEFAULT (NEXT VALUE FOR [booking].[BookingID]),
        [OperatorID]       int            NULL,
        [CompanyID]        int            NULL,          -- Pas Transfer'i gönderen firma; o zaman OperatorID NULL
        [AgentID]          int            NOT NULL DEFAULT ((0)),
        [Voucher]          varchar(40)    NOT NULL DEFAULT (''),
        [SoldDate]         date           NOT NULL,
        [ArrivalDate]      date           NOT NULL,      -- odaların ve uçuşların en erkeni
        [DepartureDate]    date           NOT NULL,
        [MarketID]         int            NULL,
        [CountryID]        int            NULL,
        [ServiceID]        int            NOT NULL,      -- 100536 Full Service, 100541 Hotel Only ...
        [ChannelID]        int            NOT NULL DEFAULT ((10018)),
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [OptionUntil]      datetime2(0)   NULL,          -- UTC
        [CancelledOn]      date           NULL,
        [RequestID]        uniqueidentifier NULL,        -- kaydı açan isteğin numarası; yinelenen istek onu bulur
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
        CONSTRAINT [PK_booking_Bookings] PRIMARY KEY CLUSTERED ([BookingID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_Bookings_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [FK_booking_Bookings_Company] FOREIGN KEY ([CompanyID])
            REFERENCES [common].[Company] ([CompanyID]),
        CONSTRAINT [FK_booking_Bookings_Market] FOREIGN KEY ([MarketID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [FK_booking_Bookings_Country] FOREIGN KEY ([CountryID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [FK_booking_Bookings_Service] FOREIGN KEY ([ServiceID])
            REFERENCES [system].[Commons] ([CommonID]),
        CONSTRAINT [FK_booking_Bookings_Channel] FOREIGN KEY ([ChannelID])
            REFERENCES [system].[Captions] ([CaptionID]),
        CONSTRAINT [CK_booking_Bookings_Customer]
            CHECK (([OperatorID] IS NOT NULL AND [CompanyID] IS NULL)
                   OR ([OperatorID] IS NULL AND [CompanyID] IS NOT NULL)),
        CONSTRAINT [CK_booking_Bookings_Dates] CHECK ([ArrivalDate] <= [DepartureDate]),
        CONSTRAINT [CK_booking_Bookings_Status]
            CHECK ([Status] BETWEEN 1 AND 5 AND ([Status] <> 5 OR [OptionUntil] IS NOT NULL)),
        INDEX [IX_booking_Bookings_Voucher] ([Voucher], [OperatorID]) INCLUDE ([Status], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_Bookings_Arrival] ([ArrivalDate], [OperatorID]) INCLUDE ([Status], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_Bookings_Sold] ([SoldDate], [OperatorID]) INCLUDE ([Status], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_Bookings_Company] ([CompanyID], [ArrivalDate]) WHERE [CompanyID] IS NOT NULL,
        INDEX [IX_booking_Bookings_Option] ([OptionUntil]) WHERE [Status] = 5 AND [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingsHistory]));
GO

-- İstek numarası 28.12.2026'da eklendi; geçmiş tablosuna da kendiliğinden eklenir.
IF COL_LENGTH(N'[booking].[Bookings]', N'RequestID') IS NULL
    ALTER TABLE [booking].[Bookings] ADD [RequestID] uniqueidentifier NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[booking].[Bookings]') AND [name] = N'UX_booking_Bookings_Request')
    CREATE UNIQUE INDEX [UX_booking_Bookings_Request] ON [booking].[Bookings] ([RequestID])
        WHERE [RequestID] IS NOT NULL;
GO

IF OBJECT_ID(N'[booking].[BookingRooms]', N'U') IS NULL
    CREATE TABLE [booking].[BookingRooms]
    (
        [BookingRoomID]    int            NOT NULL DEFAULT (NEXT VALUE FOR [booking].[BookingRoomID]),
        [BookingID]        int            NOT NULL,
        [HotelID]          int            NOT NULL,
        [RoomID]           int            NULL,
        [BoardID]          int            NULL,
        [RevisionID]       int            NULL,          -- satışın kontrat revizyonu
        [OldRevisionID]    int            NOT NULL DEFAULT ((0)),   -- eskinin kontratı; bu sistemde olmayabilir
        [SoldDate]         date           NOT NULL,
        [ArrivalDate]      date           NOT NULL,
        [DepartureDate]    date           NOT NULL,
        [Nights]           AS (DATEDIFF(DAY, [ArrivalDate], [DepartureDate])) PERSISTED,
        [Adult]            smallint       NOT NULL DEFAULT ((0)),
        [Child]            smallint       NOT NULL DEFAULT ((0)),
        [Infant]           smallint       NOT NULL DEFAULT ((0)),
        [IsSpecialPrice]   tinyint        NOT NULL DEFAULT ((0)),   -- 1: elle fiyat, yeniden hesaplanmaz
        [IsDirectPayment]  tinyint        NOT NULL DEFAULT ((0)),   -- 1: ödeme otele, alış ve satış 0
        [SpecialID]        int            NOT NULL DEFAULT ((15140)),   -- 15140 normal, 15141 balon
        [InvoicingID]      int            NULL,          -- 15404 - 15406: otel değişince faturanın kaynağı
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [CancelledOn]      date           NULL,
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
        CONSTRAINT [PK_booking_BookingRooms] PRIMARY KEY CLUSTERED ([BookingRoomID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingRooms_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [FK_booking_BookingRooms_Hotels] FOREIGN KEY ([HotelID]) REFERENCES [common].[Hotels] ([HotelID]),
        CONSTRAINT [FK_booking_BookingRooms_Rooms] FOREIGN KEY ([RoomID]) REFERENCES [common].[Rooms] ([RoomID]),
        CONSTRAINT [FK_booking_BookingRooms_Board] FOREIGN KEY ([BoardID]) REFERENCES [system].[Commons] ([CommonID]),
        CONSTRAINT [FK_booking_BookingRooms_Revisions] FOREIGN KEY ([RevisionID])
            REFERENCES [contract].[ContractRevisions] ([RevisionID]),
        CONSTRAINT [FK_booking_BookingRooms_Special] FOREIGN KEY ([SpecialID])
            REFERENCES [system].[Captions] ([CaptionID]),
        CONSTRAINT [FK_booking_BookingRooms_Invoicing] FOREIGN KEY ([InvoicingID])
            REFERENCES [system].[Captions] ([CaptionID]),
        CONSTRAINT [CK_booking_BookingRooms_Dates] CHECK ([ArrivalDate] <= [DepartureDate]),
        CONSTRAINT [CK_booking_BookingRooms_Values]
            CHECK ([Adult] >= 0 AND [Child] >= 0 AND [Infant] >= 0 AND [IsSpecialPrice] <= 1
                   AND [IsDirectPayment] <= 1 AND [Status] BETWEEN 1 AND 5),
        INDEX [IX_booking_BookingRooms_Booking] ([BookingID]) INCLUDE ([Status], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_BookingRooms_Hotel] ([HotelID], [ArrivalDate], [DepartureDate])
            INCLUDE ([BookingID], [RoomID], [Status], [Active]) WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_BookingRooms_Revision] ([RevisionID]) INCLUDE ([RoomID], [Status], [Active])
            WHERE [RevisionID] IS NOT NULL WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingRoomsHistory]));
GO

IF OBJECT_ID(N'[booking].[BookingRoomNights]', N'U') IS NULL
    CREATE TABLE [booking].[BookingRoomNights]
    (
        [BookingRoomID]     int            NOT NULL,
        [StayDate]          date           NOT NULL,
        [BuyingRevisionID]  int            NULL,
        [BuyingCurrencyID]  int            NULL,
        [BuyingAmount]      decimal(15, 2) NULL,         -- NULL: gecenin fiyatı yok (elle fiyat, hesaplanmamış)
        [SellingRevisionID] int            NULL,
        [SellingCurrencyID] int            NULL,
        [SellingAmount]     decimal(15, 2) NULL,
        [OldBuyingRevisionID]  int         NULL,         -- eskinin kontratları; bu sistemde olmayabilir
        [OldSellingRevisionID] int         NULL,
        [ValidFrom]         datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]           datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_booking_BookingRoomNights] PRIMARY KEY CLUSTERED ([BookingRoomID], [StayDate])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingRoomNights_Rooms] FOREIGN KEY ([BookingRoomID])
            REFERENCES [booking].[BookingRooms] ([BookingRoomID]),
        CONSTRAINT [FK_booking_BookingRoomNights_BuyingRevision] FOREIGN KEY ([BuyingRevisionID])
            REFERENCES [contract].[ContractRevisions] ([RevisionID]),
        CONSTRAINT [FK_booking_BookingRoomNights_SellingRevision] FOREIGN KEY ([SellingRevisionID])
            REFERENCES [contract].[ContractRevisions] ([RevisionID]),
        CONSTRAINT [FK_booking_BookingRoomNights_BuyingCurrency] FOREIGN KEY ([BuyingCurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [FK_booking_BookingRoomNights_SellingCurrency] FOREIGN KEY ([SellingCurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [CK_booking_BookingRoomNights_Currency]
            CHECK (([BuyingAmount] IS NULL OR [BuyingCurrencyID] IS NOT NULL)
                   AND ([SellingAmount] IS NULL OR [SellingCurrencyID] IS NOT NULL)),
        INDEX [IX_booking_BookingRoomNights_Date] ([StayDate]) WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingRoomNightsHistory]));
GO

-- Tablo bu script'in ilk hâliyle kurulduysa iki alan sonradan eklenir (geçmiş tablosuna da eklenir).
IF COL_LENGTH(N'booking.BookingRoomNights', N'OldBuyingRevisionID') IS NULL
    ALTER TABLE [booking].[BookingRoomNights] ADD [OldBuyingRevisionID] int NULL, [OldSellingRevisionID] int NULL;
GO

IF OBJECT_ID(N'[booking].[BookingAmounts]', N'U') IS NULL
    CREATE TABLE [booking].[BookingAmounts]
    (
        [BookingAmountID]  int            NOT NULL DEFAULT (NEXT VALUE FOR [booking].[BookingAmountID]),
        [BookingID]        int            NOT NULL,
        [BookingRoomID]    int            NULL,          -- NULL: rezervasyonun bütünü (transfer, handling)
        [TypeID]           smallint       NOT NULL,
        [LineNo]           smallint       NOT NULL DEFAULT ((1)),
        [ReferenceID]      int            NOT NULL DEFAULT ((0)),   -- transfer ve handling'de eski ServiceID
        [CurrencyID]       int            NOT NULL,
        [NetAmount]        decimal(17, 4) NOT NULL DEFAULT ((0)),
        [VATRate]          decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [VATAmount]        decimal(17, 4) NOT NULL DEFAULT ((0)),
        [StayTaxRate]      decimal(5, 2)  NOT NULL DEFAULT ((0)),   -- konaklama vergisi (eski ACT)
        [StayTaxAmount]    decimal(17, 4) NOT NULL DEFAULT ((0)),
        [Amount]           decimal(17, 4) NOT NULL,      -- vergiler dahil
        [RateDate]         date           NULL,          -- kullanılan bültenin günü
        [ExchangeRate]     decimal(18, 8) NULL,
        [EuroRate]         decimal(18, 8) NULL,
        [AmountEUR]        AS (CONVERT(decimal(17, 2), ROUND([Amount] * [ExchangeRate] / [EuroRate], 2))) PERSISTED,
        [InvoiceAmount]    decimal(17, 4) NULL,
        [InvoiceRate]      decimal(18, 8) NULL,
        [InvoiceDate]      date           NULL,
        [AccountingID]     int            NOT NULL DEFAULT ((0)),   -- > 0: muhasebeleşmiş, değişmez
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
        CONSTRAINT [PK_booking_BookingAmounts] PRIMARY KEY CLUSTERED ([BookingAmountID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingAmounts_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [FK_booking_BookingAmounts_Rooms] FOREIGN KEY ([BookingRoomID])
            REFERENCES [booking].[BookingRooms] ([BookingRoomID]),
        CONSTRAINT [FK_booking_BookingAmounts_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [CK_booking_BookingAmounts_Rates]
            CHECK (([ExchangeRate] IS NULL AND [EuroRate] IS NULL AND [RateDate] IS NULL)
                   OR ([ExchangeRate] > 0 AND [EuroRate] > 0 AND [RateDate] IS NOT NULL)),
        INDEX [IX_booking_BookingAmounts_Booking] ([BookingID], [BookingRoomID], [TypeID])
            INCLUDE ([Amount], [AmountEUR], [CurrencyID], [AccountingID], [Active]) WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_BookingAmounts_Room] ([BookingRoomID], [TypeID])
            INCLUDE ([Amount], [AmountEUR], [CurrencyID], [AccountingID], [Active])
            WHERE [BookingRoomID] IS NOT NULL WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingAmountsHistory]));
GO

IF OBJECT_ID(N'[booking].[BookingGuests]', N'U') IS NULL
    CREATE TABLE [booking].[BookingGuests]
    (
        [BookingGuestID]   int            NOT NULL DEFAULT (NEXT VALUE FOR [booking].[BookingGuestID]),
        [BookingID]        int            NOT NULL,
        [GuestNo]          smallint       NOT NULL DEFAULT ((1)),
        [GuestType]        tinyint        NOT NULL DEFAULT ((1)),   -- 1 yetişkin, 2 çocuk, 3 bebek
        [TitleID]          int            NOT NULL DEFAULT ((13078)),   -- 13078 Mr., 13079 Mrs., 13080 Chd., 13081 Inf.
        [NationalityID]    int            NULL,
        [FirstName]        nvarchar(40)   NOT NULL DEFAULT (N''),
        [LastName]         nvarchar(120)  NOT NULL DEFAULT (N''),
        [BirthDate]        date           NULL,
        [Age]              smallint       NULL,          -- doğum tarihi bilinmiyorsa bildirilen yaş
        [Passport]         varchar(20)    NOT NULL DEFAULT (''),
        [Email]            varchar(80)    NOT NULL DEFAULT (''),
        [Phone]            varchar(20)    NOT NULL DEFAULT (''),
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
        CONSTRAINT [PK_booking_BookingGuests] PRIMARY KEY CLUSTERED ([BookingGuestID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingGuests_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [FK_booking_BookingGuests_Title] FOREIGN KEY ([TitleID])
            REFERENCES [system].[Captions] ([CaptionID]),
        CONSTRAINT [FK_booking_BookingGuests_Nationality] FOREIGN KEY ([NationalityID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [CK_booking_BookingGuests_Type] CHECK ([GuestType] BETWEEN 1 AND 3),
        INDEX [IX_booking_BookingGuests_Booking] ([BookingID], [GuestNo]) INCLUDE ([GuestType], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_BookingGuests_Name] ([LastName], [FirstName]) INCLUDE ([BookingID], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingGuestsHistory]));
GO

IF OBJECT_ID(N'[booking].[BookingRoomGuests]', N'U') IS NULL
    CREATE TABLE [booking].[BookingRoomGuests]
    (
        [BookingRoomID]    int            NOT NULL,
        [BookingGuestID]   int            NOT NULL,
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_booking_BookingRoomGuests] PRIMARY KEY CLUSTERED ([BookingRoomID], [BookingGuestID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingRoomGuests_Rooms] FOREIGN KEY ([BookingRoomID])
            REFERENCES [booking].[BookingRooms] ([BookingRoomID]),
        CONSTRAINT [FK_booking_BookingRoomGuests_Guests] FOREIGN KEY ([BookingGuestID])
            REFERENCES [booking].[BookingGuests] ([BookingGuestID]),
        INDEX [IX_booking_BookingRoomGuests_Guest] ([BookingGuestID]) WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingRoomGuestsHistory]));
GO

IF OBJECT_ID(N'[booking].[BookingFlights]', N'U') IS NULL
    CREATE TABLE [booking].[BookingFlights]
    (
        [BookingFlightID]  int            NOT NULL DEFAULT (NEXT VALUE FOR [booking].[BookingFlightID]),
        [BookingID]        int            NOT NULL,
        [Direction]        tinyint        NOT NULL,      -- 1 geliş, 2 dönüş
        [FlightDate]       date           NULL,
        [FlightCode]       varchar(12)    NOT NULL DEFAULT (''),
        [PortFrom]         varchar(4)     NOT NULL DEFAULT (''),
        [PortTo]           varchar(4)     NOT NULL DEFAULT (''),
        [TakeOff]          time(0)        NULL,
        [Landing]          time(0)        NULL,
        [IsNextDay]        tinyint        NOT NULL DEFAULT ((0)),   -- 1: iniş ertesi gün
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [CancelledOn]      date           NULL,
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
        CONSTRAINT [PK_booking_BookingFlights] PRIMARY KEY CLUSTERED ([BookingFlightID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingFlights_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [CK_booking_BookingFlights_Values]
            CHECK ([Direction] IN (1, 2) AND [IsNextDay] <= 1 AND [Status] BETWEEN 1 AND 5),
        INDEX [IX_booking_BookingFlights_Booking] ([BookingID], [Direction]) INCLUDE ([Status], [Active])
            WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_BookingFlights_Date] ([FlightDate], [Direction], [FlightCode])
            INCLUDE ([BookingID], [Status], [Active]) WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingFlightsHistory]));
GO

IF OBJECT_ID(N'[booking].[BookingFlightGuests]', N'U') IS NULL
    CREATE TABLE [booking].[BookingFlightGuests]
    (
        [BookingFlightID]  int            NOT NULL,
        [BookingGuestID]   int            NOT NULL,
        [Status]           tinyint        NOT NULL DEFAULT ((1)),   -- 1 uçuyor, 3 koltuğu iptal
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_booking_BookingFlightGuests] PRIMARY KEY CLUSTERED ([BookingFlightID], [BookingGuestID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingFlightGuests_Flights] FOREIGN KEY ([BookingFlightID])
            REFERENCES [booking].[BookingFlights] ([BookingFlightID]),
        CONSTRAINT [FK_booking_BookingFlightGuests_Guests] FOREIGN KEY ([BookingGuestID])
            REFERENCES [booking].[BookingGuests] ([BookingGuestID]),
        CONSTRAINT [CK_booking_BookingFlightGuests_Status] CHECK ([Status] IN (1, 3)),
        INDEX [IX_booking_BookingFlightGuests_Guest] ([BookingGuestID]) WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingFlightGuestsHistory]));
GO

-- Eksikse eklenir; var olan değer korunur (giriş açıldıktan sonra script yeniden çalışırsa kapanmaz).
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'BookingEntryOpen', 0, N'0: bookings are entered in the old system and imported; 1: bookings are entered here'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'BookingEntryOpen');
GO
