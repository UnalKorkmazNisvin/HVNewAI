/* ============================================================================
   HappyVerse - Rezervasyon, 2. aşama: kayıt motorunun tabloları (27.12.2026)
   Tekrar çalıştırılabilir. Önce 127 çalışmış olmalıdır. Yordamlar 130'dadır; giriş ('BookingEntryOpen') kapalı kalır.

   Yeni tablolar: [booking].[BookingRoomActions]  odanın fiyatına uygulanan aksiyonlar (alış ve satış ayrı)
                  [booking].[BookingPenalties]    iptal cezası ve no-show; tutarlar tablosuna (BookingAmounts) girmez
                  [booking].[BookingChanges]      ne değişti, nedeni, kim, ne zaman. Misafir bilgisi YAZILMAZ
                  [booking].[OptionFailures]      süresi dolduğu hâlde bırakılamayan opsiyonlar; hata günde bir loglanır
   Elle kilit   : BookingRooms.LockedBy, LockedAt, LockNotes (eski books.Locks, tür 101); oda başınadır. Kilitli oda
                  değiştirilemez, iptal edilemez, geri açılamaz, no-show yapılamaz (130). Kilidi 131 koyar ve kaldırır.
   Yeni alanlar : BookingRooms.AdultAges, ChildAges   fiyatın hesaplandığı yaşlar, giriş günündeki; NULL: eskiden gelen
                  BookingRooms.IsHoneymoon, IsCompanyCard, IsExpedient   fiyatı etkileyen seçimler
                  BookingRoomNights.AllotmentContractID   gecenin kontenjanını düştüğü kontrat; NULL: kontenjan düşmedi
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF COL_LENGTH(N'booking.BookingRooms', N'AdultAges') IS NULL
    ALTER TABLE [booking].[BookingRooms]
        ADD [AdultAges]     varchar(100) NULL,
            [ChildAges]     varchar(100) NULL,
            [IsHoneymoon]   tinyint      NOT NULL CONSTRAINT [DF_booking_BookingRooms_IsHoneymoon] DEFAULT ((0)),
            [IsCompanyCard] tinyint      NOT NULL CONSTRAINT [DF_booking_BookingRooms_IsCompanyCard] DEFAULT ((0)),
            [IsExpedient]   tinyint      NOT NULL CONSTRAINT [DF_booking_BookingRooms_IsExpedient] DEFAULT ((0));
GO

IF COL_LENGTH(N'booking.BookingRooms', N'LockedBy') IS NULL
    ALTER TABLE [booking].[BookingRooms]
        ADD [LockedBy]  int           NULL,                  -- NULL: kilitli değil
            [LockedAt]  datetime2(0)  NULL,                  -- UTC
            [LockNotes] nvarchar(400) NOT NULL CONSTRAINT [DF_booking_BookingRooms_LockNotes] DEFAULT (N'');
GO

IF COL_LENGTH(N'booking.BookingRoomNights', N'AllotmentContractID') IS NULL
    ALTER TABLE [booking].[BookingRoomNights] ADD [AllotmentContractID] int NULL;
GO

IF OBJECT_ID(N'[booking].[BookingRoomActions]', N'U') IS NULL
    CREATE TABLE [booking].[BookingRoomActions]
    (
        [BookingRoomID] int            NOT NULL,
        [TypeID]        smallint       NOT NULL,      -- 101 alış, 201 satış
        [ActionID]      int            NOT NULL,
        [StepNo]        smallint       NOT NULL,      -- aynı adımdakiler birlikte uygulanmıştır
        [CategoryID]    int            NOT NULL,
        [AmountTypeID]  int            NOT NULL,
        [AffectingID]   int            NOT NULL,
        [Calculation]   tinyint        NOT NULL,
        [Amount]        decimal(15, 3) NOT NULL,
        [ChildAmount]   decimal(15, 3) NOT NULL,
        [Nights]        smallint       NOT NULL,
        [DateFrom]      date           NULL,
        [DateTo]        date           NULL,
        [ValidFrom]     datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]       datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_booking_BookingRoomActions] PRIMARY KEY CLUSTERED ([BookingRoomID], [TypeID], [ActionID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingRoomActions_Rooms] FOREIGN KEY ([BookingRoomID])
            REFERENCES [booking].[BookingRooms] ([BookingRoomID]),
        CONSTRAINT [FK_booking_BookingRoomActions_Actions] FOREIGN KEY ([ActionID])
            REFERENCES [contract].[ContractActions] ([ActionID]),
        CONSTRAINT [CK_booking_BookingRoomActions_Type] CHECK ([TypeID] IN (101, 201)),
        INDEX [IX_booking_BookingRoomActions_Action] ([ActionID]) WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[BookingRoomActionsHistory]));
GO

IF OBJECT_ID(N'[booking].[BookingPenalties]', N'U') IS NULL
    CREATE TABLE [booking].[BookingPenalties]
    (
        [BookingPenaltyID] int            NOT NULL IDENTITY (1, 1),
        [BookingID]        int            NOT NULL,
        [BookingRoomID]    int            NOT NULL,
        [KindID]           tinyint        NOT NULL,   -- 1 iptal cezası, 2 no-show
        [TypeID]           smallint       NOT NULL,   -- 101 otelin bize, 201 bizim müşteriye yazacağımız
        [DaysBefore]       smallint       NULL,       -- iptalde girişe kalan gün
        [DateFrom]         date           NOT NULL,   -- cezanın ilk gecesi
        [Nights]           smallint       NOT NULL,
        [CurrencyID]       int            NOT NULL,
        [Amount]           decimal(17, 4) NOT NULL,
        [IsManual]         tinyint        NOT NULL DEFAULT ((0)),   -- 1: gece sayısı kontrattan değil, elle
        [IsOneWayTransfer] tinyint        NOT NULL DEFAULT ((0)),   -- no-show: tek yön transfer de alınır
        [Notes]            nvarchar(400)  NOT NULL DEFAULT (N''),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_booking_BookingPenalties] PRIMARY KEY CLUSTERED ([BookingPenaltyID]),
        CONSTRAINT [FK_booking_BookingPenalties_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [FK_booking_BookingPenalties_Rooms] FOREIGN KEY ([BookingRoomID])
            REFERENCES [booking].[BookingRooms] ([BookingRoomID]),
        CONSTRAINT [FK_booking_BookingPenalties_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [CK_booking_BookingPenalties_Values]
            CHECK ([KindID] IN (1, 2) AND [TypeID] IN (101, 201) AND [Nights] >= 0),
        INDEX [IX_booking_BookingPenalties_Booking] ([BookingID], [BookingRoomID]) INCLUDE ([KindID], [Active])
    );
GO

IF OBJECT_ID(N'[booking].[BookingChanges]', N'U') IS NULL
    CREATE TABLE [booking].[BookingChanges]
    (
        [BookingChangeID] bigint         NOT NULL IDENTITY (1, 1),
        [BookingID]       int            NOT NULL,
        [BookingRoomID]   int            NULL,
        [ChangeType]      varchar(20)    NOT NULL,
        [ReasonID]        int            NULL,         -- 14952 - 14960 (Modification Reason)
        [Notes]           nvarchar(400)  NOT NULL DEFAULT (N''),
        [Details]         nvarchar(2000) NOT NULL DEFAULT (N'{}'),   -- {"old":{...},"new":{...}}
        [ChangedBy]       int            NULL,         -- NULL: API anahtarı ya da servis
        [ChangedTerminal] varchar(60)    NOT NULL,
        [ChangedAt]       datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_booking_BookingChanges] PRIMARY KEY CLUSTERED ([BookingID], [BookingChangeID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingChanges_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [FK_booking_BookingChanges_Rooms] FOREIGN KEY ([BookingRoomID])
            REFERENCES [booking].[BookingRooms] ([BookingRoomID]),
        CONSTRAINT [FK_booking_BookingChanges_Reason] FOREIGN KEY ([ReasonID])
            REFERENCES [system].[Captions] ([CaptionID]),
        CONSTRAINT [CK_booking_BookingChanges_Type]
            CHECK ([ChangeType] IN ('Created', 'BookingChanged', 'RoomAdded', 'RoomChanged', 'GuestsChanged',
                                    'FlightsChanged', 'StatusChanged', 'Overbooked', 'Cancelled', 'Reopened',
                                    'OptionExpired', 'NoShow', 'Locked', 'Unlocked'))
    );
GO

-- Tablo bu script'in ilk hâliyle kurulduysa listeye kilit türleri eklenir.
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints AS K
               WHERE  K.[object_id] = OBJECT_ID(N'[booking].[CK_booking_BookingChanges_Type]')
               AND    K.[definition] LIKE N'%Unlocked%')
BEGIN
    BEGIN TRANSACTION;
    ALTER TABLE [booking].[BookingChanges] DROP CONSTRAINT IF EXISTS [CK_booking_BookingChanges_Type];
    ALTER TABLE [booking].[BookingChanges] WITH CHECK ADD CONSTRAINT [CK_booking_BookingChanges_Type]
        CHECK ([ChangeType] IN ('Created', 'BookingChanged', 'RoomAdded', 'RoomChanged', 'GuestsChanged',
                                'FlightsChanged', 'StatusChanged', 'Overbooked', 'Cancelled', 'Reopened',
                                'OptionExpired', 'NoShow', 'Locked', 'Unlocked'));
    COMMIT TRANSACTION;
END;
GO

-- Bırakılamayan opsiyon 2 dakikada bir yeniden denenir (130 ExpireOptions); aynı hata her seferinde loglanmasın diye
-- son hatası burada durur. Opsiyon bırakılınca ya da uzatılınca satır silinir.
IF OBJECT_ID(N'[booking].[OptionFailures]', N'U') IS NULL
    CREATE TABLE [booking].[OptionFailures]
    (
        [BookingID]   int          NOT NULL,
        [ErrorNumber] int          NOT NULL,
        [ErrorLine]   int          NOT NULL,
        [Attempts]    int          NOT NULL DEFAULT ((1)),
        [LastAt]      datetime2(0) NOT NULL,
        [LoggedAt]    datetime2(0) NOT NULL,
        CONSTRAINT [PK_booking_OptionFailures] PRIMARY KEY CLUSTERED ([BookingID])
    );
GO

-- Kuru boş kalan tutarlar: [FillBookingRates] (130) bütün tabloyu okumasın.
IF NOT EXISTS (SELECT 1 FROM sys.indexes AS I
               WHERE  I.[object_id] = OBJECT_ID(N'[booking].[BookingAmounts]')
               AND    I.[name] = N'IX_booking_BookingAmounts_NoRate')
    CREATE INDEX [IX_booking_BookingAmounts_NoRate] ON [booking].[BookingAmounts] ([BookingID], [BookingRoomID])
        INCLUDE ([CurrencyID], [ExchangeRate], [Active])
        WHERE [ExchangeRate] IS NULL AND [Active] = 1;
GO

-- Oda satışının vergileri (%): eski sistemde 2026 satışlarının en az %99,79'u böyledir.
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT V.[Code], V.[IntValue], V.[Notes]
FROM  (VALUES ('BookingVATRate', 10, N'VAT % of the room prices of bookings'),
              ('BookingStayTaxRate', 2, N'Accommodation tax % of the room prices of bookings'))
              AS V ([Code], [IntValue], [Notes])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = V.[Code]);
GO
