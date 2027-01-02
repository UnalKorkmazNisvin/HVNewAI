/* ============================================================================
   HappyVerse - Tur satışları, yolcular ve bilet koçanları (Operasyon > Turlar: Turlar Gezgini 10317, Satış 10318,
                Bilet Koçanları 10320; 30.12.2026)
   Tekrar çalıştırılabilir. Önce 000-151 çalışmış olmalıdır; ardından R001 ve R002 yeniden çalışır.

   Tablolar: [excursion].[TicketBooklets] rehbere verilen koçan (seri, ilk ve son numara)
             [excursion].[Tickets]        koçanın biletleri; Status 0 boş, 1 satılmış, 3 iptal
             [excursion].[TicketSales]    satış; Status 1 geçerli, 3 iptal. Bilet başına bir aktif satış vardır.
             [excursion].[TicketPaxes]    satışın yolcuları (gelmeyen yolcu: IsNoShow)
             [excursion].[TicketAmounts]  satışın tutarı, taraf başına: Side 1 rehber, 2 operatör. İki tarafın
                                          hesaplaşması ayrıdır; eskide aynı tarafın ikinci satırı (LineNo 2) da vardır.
             [excursion].[TourDayLocks]   transfer planı yapılıp kilitlenen tur günleri (ekranı planlama aşamasında)
   Numaralar: eski sistemden gelen kayıt numarasını korur; yeni kayıtlar 1.000.001'den başlar.
   Fiyat    : SellingID 14184 normal   : operatörün (ya da paylaşım yapılan operatörün) satış kontratı
                        14187 promosyon: aynı şekilde satış promosyonu; promosyon yoksa kayıt yapılmaz (422)
                        14185 elle     : SellingAmount
                        14186 ücretsiz : tutar satırı yoktur
              Kişi başıdır: Mr / Mrs yetişkin fiyatı; çocuk ve bebek, yaşı kontratın çocuk yaşlarındaysa çocuk fiyatı;
              daha büyükse yetişkin sayılır ve unvanı da değişir; daha küçükse ücretsizdir. Fiyatı bulunmayan satış
              tutarsız kaydedilir ([TicketPriceRow], [PriceTicketSale]).
   Kurallar : - Hesaplaşmaya giren satış değişmez (422); yalnızca gelmeyen yolcu işaretlenebilir.
              - Kilitli tur gününün satışı eklenemez ve değişmez (422).
              - İptalde satış ve bilet Status 3 olur, neden zorunludur; geri alınabilir. Silinen satışın bileti boşalır.
              - Satılmış ya da iptal bileti olan koçanın rehberi, serisi ve numaraları değişmez, koçan silinmez.
   Kişisel veri: doğum tarihi, telefon ve mail yalnızca Satış formunda Update yetkisi olana verilir. Pasaport eski
              ekranda yoktu, burada da tutulmaz.
   Kayıt    : 'TicketEntryOpen' = 0 iken Crud yordamları 422 döner (giriş eski sistemde, aktarım 153); 1 olunca
              aktarım çalışmaz.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TicketBookletID]'))
    CREATE SEQUENCE [excursion].[TicketBookletID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TicketID]'))
    CREATE SEQUENCE [excursion].[TicketID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TicketSaleID]'))
    CREATE SEQUENCE [excursion].[TicketSaleID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TicketPaxID]'))
    CREATE SEQUENCE [excursion].[TicketPaxID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TicketAmountID]'))
    CREATE SEQUENCE [excursion].[TicketAmountID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TourDayLockID]'))
    CREATE SEQUENCE [excursion].[TourDayLockID] AS int START WITH 1000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[excursion].[TicketBooklets]', N'U') IS NULL
    CREATE TABLE [excursion].[TicketBooklets]
    (
        [BookletID]        int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TicketBookletID]),
        [GuideID]          int            NOT NULL,
        [IssuedOn]         date           NOT NULL,
        [Serial]           varchar(5)     NOT NULL,
        [FirstNo]          int            NOT NULL,
        [LastNo]           int            NOT NULL,
        [Notes]            nvarchar(300)  NOT NULL DEFAULT (N''),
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
        CONSTRAINT [PK_excursion_TicketBooklets] PRIMARY KEY CLUSTERED ([BookletID]),
        CONSTRAINT [CK_excursion_TicketBooklets_Numbers] CHECK ([FirstNo] >= 1 AND [FirstNo] <= [LastNo]),
        INDEX [IX_excursion_TicketBooklets_Guide] ([GuideID], [Serial]) INCLUDE ([FirstNo], [LastNo], [Active]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TicketBookletsHistory]));
GO

IF OBJECT_ID(N'[excursion].[Tickets]', N'U') IS NULL
    CREATE TABLE [excursion].[Tickets]
    (
        [TicketID]         int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TicketID]),
        [BookletID]        int            NOT NULL,
        [GuideID]          int            NOT NULL,      -- satılan bilet, koçan el değiştirse de satan rehberde kalır
        [TicketNo]         int            NOT NULL,
        [TicketCode]       varchar(15)    NOT NULL,      -- Serial-TicketNo
        [Status]           tinyint        NOT NULL DEFAULT ((0)),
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
        CONSTRAINT [PK_excursion_Tickets] PRIMARY KEY CLUSTERED ([TicketID]),
        CONSTRAINT [FK_excursion_Tickets_Booklets] FOREIGN KEY ([BookletID])
            REFERENCES [excursion].[TicketBooklets] ([BookletID]),
        CONSTRAINT [CK_excursion_Tickets_Status] CHECK ([Status] IN (0, 1, 3)),
        INDEX [IX_excursion_Tickets_Booklet] ([BookletID], [TicketNo]) INCLUDE ([Status], [Active]),
        INDEX [IX_excursion_Tickets_Guide] ([GuideID], [Status], [TicketNo]) INCLUDE ([TicketCode]) WHERE [Active] = 1,
        INDEX [IX_excursion_Tickets_Code] ([TicketCode]) INCLUDE ([Active]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TicketsHistory]));
GO

IF OBJECT_ID(N'[excursion].[TicketSales]', N'U') IS NULL
    CREATE TABLE [excursion].[TicketSales]
    (
        [TicketSaleID]     int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TicketSaleID]),
        [TicketID]         int            NULL,          -- eskide bileti bulunmayan satışta boştur
        [GuideID]          int            NOT NULL,
        [ExcursionID]      int            NOT NULL,
        [HotelID]          int            NOT NULL,
        [OperatorID]       int            NULL,
        [BookingID]        int            NULL,          -- rezervasyon bu sistemde olmayabilir; bu yüzden FK yok
        [Voucher]          varchar(40)    NOT NULL DEFAULT (''),
        [RoomNumber]       varchar(12)    NOT NULL DEFAULT (''),
        [PickupTime]       time(0)        NULL,
        [SoldDate]         date           NOT NULL,
        [TourDate]         date           NOT NULL,
        [SellingID]        int            NOT NULL,
        [SellingAmount]    decimal(15, 2) NOT NULL DEFAULT ((0)),   -- yalnızca 14185
        [CurrencyID]       int            NULL,                     -- yalnızca 14185
        [PaymentID]        int            NOT NULL,
        [Provision]        varchar(20)    NOT NULL DEFAULT (''),
        [Adult]            smallint       NOT NULL DEFAULT ((0)),
        [Child]            smallint       NOT NULL DEFAULT ((0)),
        [Infant]           smallint       NOT NULL DEFAULT ((0)),
        [Notes]            nvarchar(1000) NOT NULL DEFAULT (N''),
        [CancelNote]       nvarchar(400)  NOT NULL DEFAULT (N''),
        [CancelledOn]      date           NULL,
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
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
        CONSTRAINT [PK_excursion_TicketSales] PRIMARY KEY CLUSTERED ([TicketSaleID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_excursion_TicketSales_Tickets] FOREIGN KEY ([TicketID])
            REFERENCES [excursion].[Tickets] ([TicketID]),
        CONSTRAINT [FK_excursion_TicketSales_Tours] FOREIGN KEY ([ExcursionID])
            REFERENCES [common].[Excursions] ([ExcursionID]),
        CONSTRAINT [FK_excursion_TicketSales_Hotels] FOREIGN KEY ([HotelID])
            REFERENCES [common].[Hotels] ([HotelID]),
        CONSTRAINT [FK_excursion_TicketSales_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [FK_excursion_TicketSales_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [CK_excursion_TicketSales_Values]
            CHECK ([Adult] >= 0 AND [Child] >= 0 AND [Infant] >= 0 AND [Status] IN (1, 3)
                   AND [SellingID] IN (14184, 14185, 14186, 14187)),
        INDEX [UX_excursion_TicketSales_Ticket] UNIQUE ([TicketID]) WHERE [Active] = 1 AND [TicketID] IS NOT NULL,
        INDEX [IX_excursion_TicketSales_TourDate] ([TourDate], [ExcursionID]) INCLUDE ([Status], [Active]),
        INDEX [IX_excursion_TicketSales_SoldDate] ([SoldDate], [GuideID]) INCLUDE ([Status], [Active]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TicketSalesHistory]));
GO

IF OBJECT_ID(N'[excursion].[TicketPaxes]', N'U') IS NULL
    CREATE TABLE [excursion].[TicketPaxes]
    (
        [TicketPaxID]      int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TicketPaxID]),
        [TicketSaleID]     int            NOT NULL,
        [PaxNo]            smallint       NOT NULL,
        [BookingGuestID]   int            NULL,          -- rezervasyondaki misafir (FK yok)
        [TitleID]          int            NOT NULL,      -- 13078 Mr., 13079 Mrs., 13080 Chd., 13081 Inf.
        [FullName]         nvarchar(180)  NOT NULL DEFAULT (N''),
        [BirthDate]        date           NULL,
        [Age]              smallint       NOT NULL DEFAULT ((0)),
        [LanguageID]       int            NULL,
        [NationalityID]    int            NULL,
        [Voucher]          varchar(40)    NOT NULL DEFAULT (''),
        [Phone]            varchar(24)    NOT NULL DEFAULT (''),
        [Email]            varchar(80)    NOT NULL DEFAULT (''),
        [IsNoShow]         bit            NOT NULL DEFAULT ((0)),
        [NoShowNote]       nvarchar(180)  NOT NULL DEFAULT (N''),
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
        CONSTRAINT [PK_excursion_TicketPaxes] PRIMARY KEY CLUSTERED ([TicketPaxID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_excursion_TicketPaxes_Sales] FOREIGN KEY ([TicketSaleID])
            REFERENCES [excursion].[TicketSales] ([TicketSaleID]),
        CONSTRAINT [FK_excursion_TicketPaxes_Language] FOREIGN KEY ([LanguageID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [FK_excursion_TicketPaxes_Nationality] FOREIGN KEY ([NationalityID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [CK_excursion_TicketPaxes_Values] 
            CHECK ([TitleID] BETWEEN 13078 AND 13081 AND [Age] BETWEEN 0 AND 120),
        INDEX [IX_excursion_TicketPaxes_Sale] ([TicketSaleID], [PaxNo]) INCLUDE ([TitleID], [Age], [Active]),
        INDEX [IX_excursion_TicketPaxes_Guest] ([BookingGuestID]) INCLUDE ([TicketSaleID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TicketPaxesHistory]));
GO

IF OBJECT_ID(N'[excursion].[TicketAmounts]', N'U') IS NULL
    CREATE TABLE [excursion].[TicketAmounts]
    (
        [TicketAmountID]   int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TicketAmountID]),
        [TicketSaleID]     int            NOT NULL,
        [Side]             tinyint        NOT NULL,      -- 1 rehber, 2 operatör
        [LineNo]           smallint       NOT NULL DEFAULT ((1)),
        [CurrencyID]       int            NULL,          -- eskide dövizi yazılmamış satırlar vardır
        [Amount]           decimal(15, 2) NOT NULL DEFAULT ((0)),
        [Vat]              decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [SettledAmount]    decimal(15, 2) NOT NULL DEFAULT ((0)),
        [SettlementID]     int            NULL,          -- eski hesaplaşmanın numarası; tablosu hesaplaşma aşamasında
        [SettledOn]        date           NULL,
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
        CONSTRAINT [PK_excursion_TicketAmounts] PRIMARY KEY CLUSTERED ([TicketAmountID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_excursion_TicketAmounts_Sales] FOREIGN KEY ([TicketSaleID])
            REFERENCES [excursion].[TicketSales] ([TicketSaleID]),
        CONSTRAINT [FK_excursion_TicketAmounts_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [CK_excursion_TicketAmounts_Side] CHECK ([Side] IN (1, 2)),
        INDEX [UX_excursion_TicketAmounts_Line] UNIQUE ([TicketSaleID], [Side], [LineNo]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TicketAmountsHistory]));
GO

IF OBJECT_ID(N'[excursion].[TourDayLocks]', N'U') IS NULL
    CREATE TABLE [excursion].[TourDayLocks]
    (
        [TourDayLockID]    int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TourDayLockID]),
        [ExcursionID]      int            NOT NULL,
        [TourDate]         date           NOT NULL,
        [IsLocked]         bit            NOT NULL DEFAULT ((1)),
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
        CONSTRAINT [PK_excursion_TourDayLocks] PRIMARY KEY CLUSTERED ([TourDayLockID]),
        CONSTRAINT [FK_excursion_TourDayLocks_Tours] FOREIGN KEY ([ExcursionID])
            REFERENCES [common].[Excursions] ([ExcursionID]),
        INDEX [UX_excursion_TourDayLocks_Day] UNIQUE ([ExcursionID], [TourDate]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TourDayLocksHistory]));
GO

-- Eksikse eklenir; var olan değer korunur (giriş açıldıktan sonra script yeniden çalışırsa kapanmaz).
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'TicketEntryOpen', 0,
       N'0: tour tickets are sold in the old system and imported; 1: tour tickets are sold here'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'TicketEntryOpen');
GO

/* Seçenekler: değer ve CaptionID aynıdır. */
CREATE OR ALTER FUNCTION [excursion].[TicketSaleOptions] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[Kind], V.[ID]
    FROM  (VALUES ('Selling', 14184), ('Selling', 14187), ('Selling', 14185), ('Selling', 14186),
                  ('Payment', 16418), ('Payment', 16419),
                  ('Title', 13078), ('Title', 13079), ('Title', 13080), ('Title', 13081)) AS V ([Kind], [ID]);
GO

/* Satışın fiyat satırı: kontrat, döviz ve kişi başı fiyatlar; kontrat yoksa satır dönmez, kontratta bu turun bu
   bölgeye fiyatı yoksa fiyatlar NULL'dur. 14187 promosyona, ötekiler satış kontratına bakar. Birden çok kontrat
   uyarsa normal satışta operatörün kendi kontratı, sonra en yeni numara geçerlidir. */
CREATE OR ALTER FUNCTION [excursion].[TicketPriceRow]
(
    @SellingID   int,
    @OperatorID  int,
    @HotelID     int,
    @ExcursionID int,
    @SoldDate    date,
    @TourDate    date
)
RETURNS TABLE
AS
RETURN
    SELECT TOP (1) C.[ContractID], C.[CurrencyID], P.[Adult], P.[Child], P.[AgeFrom], P.[AgeTo]
    FROM   [common].[Hotels] AS H
           INNER JOIN [system].[Geographics] AS S
                   ON  S.[GeographicID] = H.[SubRegionID]
                   AND S.[GeographicType] = 1115
           INNER JOIN [system].[Geographics] AS R
                   ON  R.[GeographicID] = S.[UpperID]
                   AND R.[GeographicType] = 1114
           INNER JOIN [excursion].[TourContracts] AS C
                   ON  C.[AreaID] = R.[ReferID]
                   AND C.[CategoryID] = IIF(@SellingID = 14187, 14605, 14604)
                   AND C.[Active] = 1
                   AND @SoldDate BETWEEN C.[SalesFrom] AND C.[SalesTo]
                   AND @TourDate BETWEEN C.[DateFrom] AND C.[DateTo]
           LEFT JOIN [excursion].[TourSales] AS P
                  ON  P.[ContractID] = C.[ContractID]
                  AND P.[ExcursionID] = @ExcursionID
                  AND P.[RegionID] = R.[GeographicID]
                  AND P.[Active] = 1
    WHERE  H.[HotelID] = @HotelID
    AND   (C.[OperatorID] = @OperatorID
           OR EXISTS (SELECT 1 FROM [excursion].[TourShares] AS X
                      WHERE  X.[ContractID] = C.[ContractID] AND X.[OperatorID] = @OperatorID AND X.[Active] = 1))
    ORDER BY IIF(@SellingID <> 14187 AND C.[OperatorID] = @OperatorID, 0, 1), C.[ContractID] DESC;
GO

/* Turun otelden alış saati: otelin kendi saati, yoksa alt bölgesininki. */
CREATE OR ALTER FUNCTION [excursion].[TicketPickupTime]
(
    @ExcursionID int,
    @HotelID     int
)
RETURNS TABLE
AS
RETURN
    SELECT TOP (1) CONVERT(time(0), T.[Time]) AS [PickupTime]
    FROM   [common].[Hotels] AS H
           INNER JOIN [excursion].[PickUpTimes] AS T
                   ON  T.[ExcursionID] = @ExcursionID
                   AND T.[Active] = 1
                   AND T.[Status] = 1
                   AND (T.[HotelID] = H.[HotelID] OR (T.[HotelID] = 0 AND T.[SubRegionID] = H.[SubRegionID]))
    WHERE  H.[HotelID] = @HotelID
    ORDER BY IIF(T.[HotelID] > 0, 0, 1), T.[PickUpsID] DESC;
GO

/* Satışları Satış (10318) ve Turlar Gezgini (10317) formları okur; kullanıcının birinde yetkisi yeter. */
CREATE OR ALTER PROCEDURE [excursion].[RequireTicketSalesGrant]
(
    @UserId int,
    @Level  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID  int = [system].[EntityFormID]('TicketSales', 0);   -- 10318
    DECLARE @OtherID int = [system].[EntityFormID]('TicketSales', 1);   -- 10317

    IF [system].[IsSuperUser](@UserId) = 0
       AND NOT EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                       WHERE G.[Form] = @FormID AND G.[Grants] BETWEEN 10439 AND @Level)
       AND EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                   WHERE G.[Form] = @OtherID AND G.[Grants] BETWEEN 10439 AND @Level)
        SET @FormID = @OtherID;

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;
END
GO

/* Yazan yordamların ortak başlangıcı (çağıranın transaction'ı içinde): giriş açık mı ve yazanlar sırada mı.
   Tek kilit yeter: günde en çok birkaç yüz satış yazılır; iki kullanıcı aynı bileti satamaz. */
CREATE OR ALTER PROCEDURE [excursion].[BeginTicketWrite]
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Result int;

    IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'TicketEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Tour tickets are still sold in the old system.';

    EXECUTE @Result = sys.sp_getapplock @Resource = N'excursion.tickets', @LockMode = 'Exclusive',
                                        @LockOwner = 'Transaction', @LockTimeout = 15000;
    IF @Result < 0
        EXECUTE [system].[RaiseError] 409, 0, N'Another user is saving a ticket. Please try again.';
END
GO

/* Satış değişebilir mi: hesaplaşmaya girmiş ya da tur günü kilitlenmiş satış değişmez. */
CREATE OR ALTER PROCEDURE [excursion].[RequireOpenTicketSale]
(
    @TicketSaleID int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM [excursion].[TicketAmounts] AS A
               WHERE A.[TicketSaleID] = @TicketSaleID AND A.[Active] = 1 AND A.[SettlementID] > 0)
        EXECUTE [system].[RaiseError] 422, 21541, N'The ticket is settled or invoiced. It cannot be changed.';

    IF EXISTS (SELECT 1
               FROM   [excursion].[TicketSales] AS S
                      INNER JOIN [excursion].[TourDayLocks] AS L
                              ON  L.[ExcursionID] = S.[ExcursionID]
                              AND L.[TourDate] = S.[TourDate]
                              AND L.[IsLocked] = 1
                              AND L.[Active] = 1
               WHERE  S.[TicketSaleID] = @TicketSaleID)
        EXECUTE [system].[RaiseError] 422, 23398, N'The tour day is locked by the transfer plan.';
END
GO

/* Yolcuları sıralar (yetişkinler kendi sırasında, sonra büyükten küçüğe çocuklar), satıştaki sayıları yazar ve tutarı
   hesaplar. İç yordam; çağıranın transaction'ında çalışır, hesaplaşmış satışta çağrılmaz. */
CREATE OR ALTER PROCEDURE [excursion].[PriceTicketSale]
(
    @TicketSaleID int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @SellingID  int;
    DECLARE @Amount     decimal(15, 2);
    DECLARE @CurrencyID int;
    DECLARE @ContractID int;
    DECLARE @Vat        decimal(5, 2);
    DECLARE @AdultRate  decimal(15, 2);
    DECLARE @ChildRate  decimal(15, 2);
    DECLARE @AgeFrom    decimal(5, 2);
    DECLARE @AgeTo      decimal(5, 2);

    SELECT @SellingID  = S.[SellingID],
           @Amount     = IIF(S.[SellingID] = 14185, S.[SellingAmount], 0),
           @CurrencyID = IIF(S.[SellingID] = 14185, ISNULL(S.[CurrencyID], P.[CurrencyID]), P.[CurrencyID]),
           @ContractID = P.[ContractID],
           @AdultRate  = P.[Adult],
           @ChildRate  = P.[Child],
           @AgeFrom    = P.[AgeFrom],
           @AgeTo      = P.[AgeTo],
           @Vat        = ISNULL(V.[Vat], 0)
    FROM   [excursion].[TicketSales] AS S
           OUTER APPLY [excursion].[TicketPriceRow](S.[SellingID], S.[OperatorID], S.[HotelID], S.[ExcursionID],
                                                    S.[SoldDate], S.[TourDate]) AS P
           OUTER APPLY (SELECT TOP (1) T.[Vat]
                        FROM   [system].[TaxRates] AS T
                        WHERE  T.[ProductType] = 10402
                        AND    T.[Active] = 1
                        AND    S.[SoldDate] BETWEEN T.[DateFrom] AND T.[DateTo]
                        ORDER BY T.[DateFrom] DESC) AS V
    WHERE  S.[TicketSaleID] = @TicketSaleID;

    IF @SellingID = 14187 AND ISNULL(@AdultRate, 0) = 0 AND ISNULL(@ChildRate, 0) = 0
        EXECUTE [system].[RaiseError] 422, 21812, N'There is no promotion price for this tour on these dates.';

    IF @SellingID IN (14184, 14187)
    BEGIN
        -- Çocuk yaşını geçmiş yolcu yetişkindir.
        UPDATE X
        SET    [TitleID] = 13078, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketPaxes] AS X
        WHERE  X.[TicketSaleID] = @TicketSaleID
        AND    X.[Active] = 1
        AND    X.[TitleID] >= 13080
        AND    @AgeTo > 0
        AND    X.[Age] > @AgeTo;

        SELECT @Amount = ISNULL(SUM(CASE WHEN X.[TitleID] < 13080 THEN @AdultRate
                                         WHEN X.[Age] BETWEEN @AgeFrom AND @AgeTo THEN @ChildRate
                                         ELSE 0 END), 0)
        FROM   [excursion].[TicketPaxes] AS X
        WHERE  X.[TicketSaleID] = @TicketSaleID
        AND    X.[Active] = 1;
    END;

    WITH [Ordered] AS
    (
        SELECT X.[PaxNo], X.[UpdatedBy], X.[UpdatedTerminal], X.[UpdatedAt],
               ROW_NUMBER() OVER (ORDER BY IIF(X.[TitleID] < 13080, 13078, X.[TitleID]),
                                           IIF(X.[TitleID] < 13080, 0, -X.[Age]), X.[PaxNo], X.[TicketPaxID]) AS [NewNo]
        FROM   [excursion].[TicketPaxes] AS X
        WHERE  X.[TicketSaleID] = @TicketSaleID
        AND    X.[Active] = 1
    )
    UPDATE O
    SET    [PaxNo] = O.[NewNo], [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt] = SYSUTCDATETIME()
    FROM   [Ordered] AS O
    WHERE  O.[PaxNo] <> O.[NewNo];

    UPDATE S
    SET    [Adult] = N.[Adult], [Child] = N.[Child], [Infant] = N.[Infant], [UpdatedBy] = @UserId,
           [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    FROM   [excursion].[TicketSales] AS S
           CROSS APPLY (SELECT COUNT(IIF(X.[TitleID] < 13080, 1, NULL)) AS [Adult],
                               COUNT(IIF(X.[TitleID] = 13080, 1, NULL)) AS [Child],
                               COUNT(IIF(X.[TitleID] = 13081, 1, NULL)) AS [Infant]
                        FROM   [excursion].[TicketPaxes] AS X
                        WHERE  X.[TicketSaleID] = S.[TicketSaleID]
                        AND    X.[Active] = 1) AS N
    WHERE  S.[TicketSaleID] = @TicketSaleID
    AND   (S.[Adult] <> N.[Adult] OR S.[Child] <> N.[Child] OR S.[Infant] <> N.[Infant]);

    IF @Amount > 0 AND @CurrencyID IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The currency is required.';

    UPDATE A
    SET    [Active] = IIF(@Amount > 0 AND A.[LineNo] = 1, 1, 9),
           [Amount] = IIF(@Amount > 0 AND A.[LineNo] = 1, @Amount, A.[Amount]),
           [CurrencyID] = IIF(@Amount > 0 AND A.[LineNo] = 1, @CurrencyID, A.[CurrencyID]),
           [Vat] = IIF(@Amount > 0 AND A.[LineNo] = 1, @Vat, A.[Vat]),
           [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    FROM   [excursion].[TicketAmounts] AS A
    WHERE  A.[TicketSaleID] = @TicketSaleID
    AND    A.[Active] = 1
    AND   (@Amount <= 0 OR A.[LineNo] > 1 OR A.[Amount] <> @Amount OR ISNULL(A.[CurrencyID], 0) <> @CurrencyID
           OR A.[Vat] <> @Vat);

    INSERT INTO [excursion].[TicketAmounts]
           ([TicketSaleID], [Side], [LineNo], [CurrencyID], [Amount], [Vat], [CreatedBy], [CreatedTerminal])
    SELECT @TicketSaleID, V.[Side], 1, @CurrencyID, @Amount, @Vat, @UserId, @UserTerminal
    FROM  (VALUES (1), (2)) AS V ([Side])
    WHERE  @Amount > 0
    AND    NOT EXISTS (SELECT 1 FROM [excursion].[TicketAmounts] AS A
                       WHERE  A.[TicketSaleID] = @TicketSaleID AND A.[Side] = V.[Side] AND A.[LineNo] = 1
                       AND    A.[Active] = 1);
END
GO

/* Satışın yolcularını istenen sayılara getirir. İç yordam.
   Eksik yolcu adsız eklenir (çocuk 7, bebek 1 yaşında). Fazla yolcu yalnızca adsızsa düşer; adlı yolcu listeden
   elle silinir. */
CREATE OR ALTER PROCEDURE [excursion].[SetTicketPaxCounts]
(
    @TicketSaleID int,
    @Adult        int,
    @Child        int,
    @Infant       int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Groups TABLE ([TitleID] int PRIMARY KEY, [Wanted] int, [Existing] int, [Age] smallint);

    INSERT INTO @Groups ([TitleID], [Wanted], [Existing], [Age])
    SELECT V.[TitleID], V.[Wanted],
           (SELECT COUNT(*) FROM [excursion].[TicketPaxes] AS X
            WHERE  X.[TicketSaleID] = @TicketSaleID AND X.[Active] = 1
            AND    IIF(X.[TitleID] < 13080, 13078, X.[TitleID]) = V.[TitleID]), V.[Age]
    FROM  (VALUES (13078, @Adult, 0), (13080, @Child, 7), (13081, @Infant, 1)) AS V ([TitleID], [Wanted], [Age]);

    WITH [Surplus] AS
    (
        SELECT X.[Active], X.[UpdatedBy], X.[UpdatedTerminal], X.[UpdatedAt], G.[Existing] - G.[Wanted] AS [Extra],
               ROW_NUMBER() OVER (PARTITION BY G.[TitleID] ORDER BY X.[PaxNo] DESC, X.[TicketPaxID] DESC) AS [RowNo]
        FROM   [excursion].[TicketPaxes] AS X
               INNER JOIN @Groups AS G
                       ON G.[TitleID] = IIF(X.[TitleID] < 13080, 13078, X.[TitleID])
        WHERE  X.[TicketSaleID] = @TicketSaleID
        AND    X.[Active] = 1
        AND    X.[FullName] = N''
    )
    UPDATE S
    SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    FROM   [Surplus] AS S
    WHERE  S.[RowNo] <= S.[Extra];

    IF EXISTS (SELECT 1 FROM @Groups AS G
               WHERE  G.[Wanted] < (SELECT COUNT(*) FROM [excursion].[TicketPaxes] AS X
                                    WHERE  X.[TicketSaleID] = @TicketSaleID AND X.[Active] = 1
                                    AND    IIF(X.[TitleID] < 13080, 13078, X.[TitleID]) = G.[TitleID]))
        EXECUTE [system].[RaiseError] 422, 0,
            N'The ticket has more passengers than entered. Delete them from the passenger list first.';

    INSERT INTO [excursion].[TicketPaxes]
           ([TicketSaleID], [PaxNo], [TitleID], [Age], [CreatedBy], [CreatedTerminal])
    SELECT @TicketSaleID, 1000 + N.[No], G.[TitleID], G.[Age], @UserId, @UserTerminal
    FROM   @Groups AS G
           INNER JOIN (SELECT TOP (200) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No]
                       FROM sys.all_columns) AS N
                   ON N.[No] <= G.[Wanted] - G.[Existing];
END
GO

/* Süzgece uyan satışların numaraları. NULL ve 0 süzmez. @DateType: 1 tur tarihi, 2 satış tarihi. */
CREATE OR ALTER FUNCTION [excursion].[TicketSaleFilter]
(
    @DateType    tinyint,
    @DateFrom    date,
    @DateTo      date,
    @GuideID     int,
    @ExcursionID int,
    @HotelID     int,
    @OperatorID  int,
    @RegionID    int,
    @SubRegionID int,
    @Status      tinyint,
    @TicketCode  varchar(15)
)
RETURNS TABLE
AS
RETURN
    SELECT S.[TicketSaleID]
    FROM   [excursion].[TicketSales] AS S
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = S.[HotelID]
           LEFT JOIN [system].[Geographics] AS G
                  ON  G.[GeographicID] = H.[SubRegionID]
                  AND G.[GeographicType] = 1115
           LEFT JOIN [excursion].[Tickets] AS T
                  ON T.[TicketID] = S.[TicketID]
    WHERE  S.[Active] = 1
    AND   (@DateFrom IS NULL OR (@DateType = 2 AND S.[SoldDate] >= @DateFrom)
           OR (@DateType <> 2 AND S.[TourDate] >= @DateFrom))
    AND   (@DateTo IS NULL OR (@DateType = 2 AND S.[SoldDate] <= @DateTo)
           OR (@DateType <> 2 AND S.[TourDate] <= @DateTo))
    AND   (ISNULL(@GuideID, 0) = 0 OR S.[GuideID] = @GuideID)
    AND   (ISNULL(@ExcursionID, 0) = 0 OR S.[ExcursionID] = @ExcursionID)
    AND   (ISNULL(@HotelID, 0) = 0 OR S.[HotelID] = @HotelID)
    AND   (ISNULL(@OperatorID, 0) = 0 OR S.[OperatorID] = @OperatorID)
    AND   (ISNULL(@SubRegionID, 0) = 0 OR H.[SubRegionID] = @SubRegionID)
    AND   (ISNULL(@RegionID, 0) = 0 OR G.[UpperID] = @RegionID)
    AND   (ISNULL(@Status, 0) = 0 OR S.[Status] = @Status)
    AND   (ISNULL(@TicketCode, '') = '' OR T.[TicketCode] = @TicketCode);
GO

/* Satış ve Gezgin ekranlarının listeleri. Yetki: Satış ya da Turlar Gezgini Read (10444); @View 3 için Create (10443).
   @View = 0: satışlar. Tarih aralığı (en çok 400 gün) ya da bilet numarası zorunludur; yoksa 400.
              @Status 0 hepsi, 1 geçerli, 3 iptal
   @View = 1: seçim listeleri (Kind, ID, Name, ParentID); EntryOpen satırının ID'si 1 ise satış bu sistemde yapılır
   @View = 2: rehberin otelleri: @DateFrom günü, kartındaki operatörlerden misafiri olanlar
   @View = 3: @HotelID otelinde @DateFrom günü kalan misafirler; @GuideID verilirse yalnızca onun operatörleri
   @View = 4: rehberin ilk 200 boş bileti
   @View = 5: fiyat ve alış saati ön bilgisi (@SellingID, @OperatorID, @HotelID, @ExcursionID, @DateFrom satış,
              @DateTo tur tarihi, @Adult, @Child); bebek ücretsiz varsayılır
   @View = 6: 0'daki süzgeçle yolcular; @NoShow 1 yalnızca gelmeyenler
   @View = 7: @TicketSaleID satışındaki misafirlerin öteki biletleri */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketSalesList]
(
    @UserId       int,
    @Language     varchar(3)  = 'EN',
    @View         tinyint     = 0,
    @DateType     tinyint     = 1,
    @DateFrom     date        = NULL,
    @DateTo       date        = NULL,
    @GuideID      int         = NULL,
    @ExcursionID  int         = NULL,
    @HotelID      int         = NULL,
    @OperatorID   int         = NULL,
    @RegionID     int         = NULL,
    @SubRegionID  int         = NULL,
    @Status       tinyint     = 0,
    @TicketCode   varchar(15) = NULL,
    @TicketSaleID int         = NULL,
    @SellingID    int         = NULL,
    @Adult        int         = NULL,
    @Child        int         = NULL,
    @NoShow       bit         = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Level int = IIF(@View = 3, 10443, 10444);
    EXECUTE [excursion].[RequireTicketSalesGrant] @UserId, @Level;

    IF @View = 1
    BEGIN
        SELECT L.[Kind], L.[ID], L.[Name], L.[ParentID]
        FROM  (SELECT 'Guide' AS [Kind], P.[PersonID] AS [ID], P.[Name], 0 AS [ParentID], 0 AS [Order]
               FROM   [operation].[Persons] AS P
               WHERE  P.[Active] = 1
               AND   (P.[TypeID] = 10346
                      OR EXISTS (SELECT 1 FROM [excursion].[TicketBooklets] AS B
                                 WHERE B.[GuideID] = P.[PersonID] AND B.[Active] = 1))
               UNION ALL
               SELECT 'Tour', E.[ExcursionID],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), E.[ExcursionCode], N''), 0, 0
               FROM   [common].[Excursions] AS E
                      CROSS APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS N
               WHERE  E.[CategoryID] = 10402
               AND    E.[Active] = 1
               AND    E.[Status] = 1
               UNION ALL
               SELECT 'Operator', O.[OperatorID],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), O.[OperatorCode], N''), 0, 0
               FROM   [common].[Operators] AS O
                      CROSS APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
               WHERE  O.[Active] = 1
               AND    O.[Status] = 1
               UNION ALL
               SELECT 'Hotel', H.[HotelID],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), H.[HotelCode], N''), H.[SubRegionID], 0
               FROM   [common].[Hotels] AS H
                      CROSS APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
               WHERE  H.[Active] = 1
               AND    H.[Status] = 1
               UNION ALL
               SELECT CASE G.[GeographicType] WHEN 1114 THEN 'Region' WHEN 1115 THEN 'SubRegion'
                                              WHEN 1118 THEN 'Language' ELSE 'Nationality' END, G.[GeographicID],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), G.[GeographicCode], N''),
                      IIF(G.[GeographicType] = 1115, G.[UpperID], 0), 0
               FROM   [system].[Geographics] AS G
                      CROSS APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N
               WHERE  G.[GeographicType] IN (1112, 1114, 1115, 1118)
               AND    G.[Active] = 1
               UNION ALL
               SELECT 'Currency', F.[FinancialID], ISNULL(F.[FinancialCode], N''), 0, F.[Order]
               FROM   [system].[Financials] AS F
               WHERE  F.[FinancialType] = 1132
               AND    F.[Active] = 1
               AND    F.[Status] = 1
               UNION ALL
               SELECT P.[Kind], P.[ID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')), 0, P.[ID]
               FROM   [excursion].[TicketSaleOptions]() AS P
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = P.[ID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               UNION ALL
               SELECT 'EntryOpen', ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                           WHERE  P.[Code] = 'TicketEntryOpen'), 0), N'', 0, 0) AS L
        ORDER BY L.[Kind], L.[Order], L.[Name], L.[ID];

        RETURN;
    END;

    IF @View IN (2, 3)
    BEGIN
        IF @DateFrom IS NULL OR (@View = 2 AND ISNULL(@GuideID, 0) = 0) OR (@View = 3 AND ISNULL(@HotelID, 0) = 0)
            EXECUTE [system].[RaiseError] 400, 0, N'The date and the guide or the hotel are required.';

        SELECT DISTINCT O.[OperatorID]
        INTO   #GuideOperators
        FROM   [operation].[Persons] AS P
               CROSS APPLY OPENJSON(IIF(ISJSON(P.[Details]) = 1, P.[Details], N'{}'), N'$.Operators') AS J
               INNER JOIN [common].[Operators] AS O
                       ON  O.[OperatorCode] = LTRIM(RTRIM(CONVERT(varchar(20), J.[value]))) COLLATE DATABASE_DEFAULT
                       AND O.[Active] = 1
        WHERE  P.[PersonID] = @GuideID
        AND    P.[Active] = 1;

        IF @View = 2
        BEGIN
            SELECT H.[HotelID], COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), H.[HotelCode]) AS [HotelName],
                   ISNULL(NULLIF(SN.TextUser, N''), ISNULL(SN.TextEN, N'')) AS [SubRegionName],
                   SUM(R.[Adult] + R.[Child] + R.[Infant]) AS [Guests]
            FROM   [booking].[BookingRooms] AS R
                   INNER JOIN [booking].[Bookings] AS B
                           ON  B.[BookingID] = R.[BookingID]
                           AND B.[Active] = 1
                           AND B.[Status] = 1
                   INNER JOIN #GuideOperators AS O
                           ON O.[OperatorID] = B.[OperatorID]
                   INNER JOIN [common].[Hotels] AS H
                           ON H.[HotelID] = R.[HotelID]
                   OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
                   LEFT JOIN [system].[Geographics] AS G
                          ON G.[GeographicID] = H.[SubRegionID]
                   OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS SN
            WHERE  R.[Active] = 1
            AND    R.[Status] = 1
            AND    R.[ArrivalDate] <= @DateFrom
            AND    R.[DepartureDate] >= @DateFrom
            AND    EXISTS (SELECT 1 FROM [excursion].[GuideHotels] AS X
                           WHERE  X.[GuideID] = @GuideID AND X.[HotelID] = R.[HotelID] AND X.[Category] = 3
                           AND    X.[Active] = 1 AND X.[Status] >= 1
                           AND    X.[DateFrom] <= R.[DepartureDate] AND X.[DateTo] >= R.[ArrivalDate])
            GROUP BY H.[HotelID], N.TextUser, N.TextEN, H.[HotelCode], SN.TextUser, SN.TextEN
            ORDER BY [SubRegionName], [HotelName]
            OPTION (RECOMPILE);

            RETURN;
        END;

        SELECT R.[BookingRoomID], R.[BookingID], X.[BookingGuestID], ISNULL(B.[OperatorID], 0) AS [OperatorID],
               ISNULL(O.[OperatorCode], '') AS [OperatorCode], B.[Voucher],
               LTRIM(RTRIM(CONCAT(X.[LastName], N' ', X.[FirstName]))) AS [FullName], X.[TitleID],
               ISNULL(A.[Age], 0) AS [Age], CONVERT(varchar(10), R.[ArrivalDate], 23) AS [ArrivalDate],
               CONVERT(varchar(10), R.[DepartureDate], 23) AS [DepartureDate], R.[Adult], R.[Child], R.[Infant]
        FROM   [booking].[BookingRooms] AS R
               INNER JOIN [booking].[Bookings] AS B
                       ON  B.[BookingID] = R.[BookingID]
                       AND B.[Active] = 1
                       AND B.[Status] = 1
               INNER JOIN [booking].[BookingRoomGuests] AS L
                       ON L.[BookingRoomID] = R.[BookingRoomID]
               INNER JOIN [booking].[BookingGuests] AS X
                       ON  X.[BookingGuestID] = L.[BookingGuestID]
                       AND X.[Active] = 1
               CROSS APPLY [booking].[StayAge](X.[BirthDate], X.[Age], R.[ArrivalDate]) AS A
               LEFT JOIN [common].[Operators] AS O
                      ON O.[OperatorID] = B.[OperatorID]
        WHERE  R.[HotelID] = @HotelID
        AND    R.[Active] = 1
        AND    R.[Status] = 1
        AND    R.[ArrivalDate] <= @DateFrom
        AND    R.[DepartureDate] >= @DateFrom
        AND   (ISNULL(@GuideID, 0) = 0
               OR EXISTS (SELECT 1 FROM #GuideOperators AS G WHERE G.[OperatorID] = B.[OperatorID]))
        ORDER BY O.[OperatorCode], B.[Voucher], R.[BookingRoomID], X.[GuestNo]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 4
    BEGIN
        SELECT TOP (200) T.[TicketID], T.[TicketCode], T.[TicketNo]
        FROM   [excursion].[Tickets] AS T
        WHERE  T.[GuideID] = @GuideID
        AND    T.[Status] = 0
        AND    T.[Active] = 1
        ORDER BY T.[TicketNo], T.[TicketID];

        RETURN;
    END;

    IF @View = 5
    BEGIN
        SELECT ISNULL(P.[ContractID], 0) AS [ContractID], ISNULL(P.[CurrencyID], 0) AS [CurrencyID],
               ISNULL(F.[FinancialCode], N'') AS [CurrencyCode], ISNULL(P.[Adult], 0) AS [AdultPrice],
               ISNULL(P.[Child], 0) AS [ChildPrice], ISNULL(P.[AgeFrom], 0) AS [AgeFrom],
               ISNULL(P.[AgeTo], 0) AS [AgeTo],
               IIF(@SellingID IN (14184, 14187),
                   ISNULL(P.[Adult] * ISNULL(@Adult, 0) + P.[Child] * ISNULL(@Child, 0), 0), 0) AS [Amount],
               ISNULL(CONVERT(varchar(5), T.[PickupTime]), '') AS [PickupTime]
        FROM  (SELECT 1 AS [One]) AS V
               OUTER APPLY [excursion].[TicketPriceRow](@SellingID, @OperatorID, @HotelID, @ExcursionID, @DateFrom,
                                                        @DateTo) AS P
               OUTER APPLY [excursion].[TicketPickupTime](@ExcursionID, @HotelID) AS T
               LEFT JOIN [system].[Financials] AS F
                      ON F.[FinancialID] = P.[CurrencyID];

        RETURN;
    END;

    CREATE TABLE #Sales ([TicketSaleID] int PRIMARY KEY);

    IF @View = 7
        INSERT INTO #Sales ([TicketSaleID])
        SELECT DISTINCT S.[TicketSaleID]
        FROM   [excursion].[TicketPaxes] AS M
               INNER JOIN [excursion].[TicketPaxes] AS X
                       ON  X.[BookingGuestID] = M.[BookingGuestID]
                       AND X.[Active] = 1
               INNER JOIN [excursion].[TicketSales] AS S
                       ON  S.[TicketSaleID] = X.[TicketSaleID]
                       AND S.[Active] = 1
        WHERE  M.[TicketSaleID] = @TicketSaleID
        AND    M.[Active] = 1
        AND    M.[BookingGuestID] > 0
        AND    S.[TicketSaleID] <> @TicketSaleID;
    ELSE
    BEGIN
        IF ISNULL(@TicketCode, '') = ''
           AND (@DateFrom IS NULL OR @DateTo IS NULL OR DATEDIFF(DAY, @DateFrom, @DateTo) NOT BETWEEN 0 AND 400)
            EXECUTE [system].[RaiseError] 400, 0, N'Enter a date range of at most 400 days or a ticket number.';

        INSERT INTO #Sales ([TicketSaleID])
        SELECT F.[TicketSaleID]
        FROM   [excursion].[TicketSaleFilter](@DateType, @DateFrom, @DateTo, @GuideID, @ExcursionID, @HotelID,
                                              @OperatorID, @RegionID, @SubRegionID, @Status, @TicketCode) AS F
        OPTION (RECOMPILE);
    END;

    IF @View = 6
    BEGIN
        SELECT X.[TicketPaxID], S.[TicketSaleID], ISNULL(T.[TicketCode], '') AS [TicketCode], X.[PaxNo], X.[FullName],
               X.[TitleID], ISNULL(NULLIF(TN.TextUser, N''), ISNULL(TN.TextEN, N'')) AS [TitleName], X.[Age],
               S.[ExcursionID], ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ExcursionName],
               ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName], S.[RoomNumber],
               ISNULL(O.[OperatorCode], '') AS [OperatorCode],
               IIF(X.[Voucher] = '', S.[Voucher], X.[Voucher]) AS [Voucher],
               ISNULL(CONVERT(varchar(5), S.[PickupTime]), '') AS [PickupTime],
               CONVERT(varchar(10), S.[TourDate], 23) AS [TourDate], S.[Status],
               CONVERT(int, X.[IsNoShow]) AS [IsNoShow], X.[NoShowNote], CONVERT(bigint, X.[Version]) AS [RowVersion]
        FROM   #Sales AS L
               INNER JOIN [excursion].[TicketSales] AS S
                       ON S.[TicketSaleID] = L.[TicketSaleID]
               INNER JOIN [excursion].[TicketPaxes] AS X
                       ON  X.[TicketSaleID] = S.[TicketSaleID]
                       AND X.[Active] = 1
               LEFT JOIN [excursion].[Tickets] AS T
                      ON T.[TicketID] = S.[TicketID]
               INNER JOIN [common].[Excursions] AS E
                       ON E.[ExcursionID] = S.[ExcursionID]
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
               INNER JOIN [common].[Hotels] AS H
                       ON H.[HotelID] = S.[HotelID]
               OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
               LEFT JOIN [common].[Operators] AS O
                      ON O.[OperatorID] = S.[OperatorID]
               LEFT JOIN [system].[Captions] AS C
                      ON C.[CaptionID] = X.[TitleID]
               OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS TN
        WHERE (ISNULL(@NoShow, 0) = 0 OR X.[IsNoShow] = 1)
        ORDER BY S.[TourDate], [ExcursionName], [HotelName], T.[TicketCode], X.[PaxNo]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT S.[TicketSaleID], ISNULL(S.[TicketID], 0) AS [TicketID], ISNULL(T.[TicketCode], '') AS [TicketCode],
           S.[GuideID], ISNULL(P.[Name], N'') AS [GuideName], S.[ExcursionID],
           ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ExcursionName], S.[HotelID],
           ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName],
           ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N'')) AS [RegionName],
           ISNULL(S.[OperatorID], 0) AS [OperatorID], ISNULL(O.[OperatorCode], '') AS [OperatorCode], S.[Voucher],
           S.[RoomNumber], ISNULL(X.[FullName], N'') AS [ClientName], S.[Adult], S.[Child], S.[Infant],
           S.[Adult] + S.[Child] + S.[Infant] AS [TotalPax],
           ISNULL(CONVERT(varchar(5), S.[PickupTime]), '') AS [PickupTime], S.[SellingID],
           S.[SellingAmount], ISNULL(S.[CurrencyID], 0) AS [CurrencyID],
           ISNULL(NULLIF(SN.TextUser, N''), ISNULL(SN.TextEN, N'')) AS [SellingName], S.[PaymentID],
           ISNULL(NULLIF(YN.TextUser, N''), ISNULL(YN.TextEN, N'')) AS [PaymentName],
           ISNULL(A.[Amount], 0) AS [Amount], ISNULL(A.[SettledAmount], 0) AS [SettledAmount],
           ISNULL(F.[FinancialCode], N'') AS [CurrencyCode], CONVERT(varchar(10), S.[TourDate], 23) AS [TourDate],
           CONVERT(varchar(10), S.[SoldDate], 23) AS [SoldDate],
           ISNULL(CONVERT(varchar(10), S.[CancelledOn], 23), '') AS [CancelledOn], S.[Notes], S.[CancelNote],
           S.[Status],
           IIF(EXISTS (SELECT 1 FROM [excursion].[TicketAmounts] AS Z
                       WHERE  Z.[TicketSaleID] = S.[TicketSaleID] AND Z.[Active] = 1 AND Z.[SettlementID] > 0), 1, 0)
               AS [IsSettled],
           IIF(EXISTS (SELECT 1 FROM [excursion].[TourDayLocks] AS K
                       WHERE  K.[ExcursionID] = S.[ExcursionID] AND K.[TourDate] = S.[TourDate] AND K.[IsLocked] = 1
                       AND    K.[Active] = 1), 1, 0) AS [IsDayLocked],
           (SELECT COUNT(*) FROM [excursion].[TicketPaxes] AS N
            WHERE  N.[TicketSaleID] = S.[TicketSaleID] AND N.[Active] = 1 AND N.[IsNoShow] = 1) AS [NoShows],
           CONVERT(bigint, S.[Version]) AS [RowVersion]
    FROM   #Sales AS L
           INNER JOIN [excursion].[TicketSales] AS S
                   ON S.[TicketSaleID] = L.[TicketSaleID]
           LEFT JOIN [excursion].[Tickets] AS T
                  ON T.[TicketID] = S.[TicketID]
           LEFT JOIN [operation].[Persons] AS P
                  ON P.[PersonID] = S.[GuideID]
           INNER JOIN [common].[Excursions] AS E
                   ON E.[ExcursionID] = S.[ExcursionID]
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = S.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           LEFT JOIN [system].[Geographics] AS U
                  ON U.[GeographicID] = G.[UpperID]
           OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS RN
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = S.[OperatorID]
           LEFT JOIN [system].[Captions] AS SC
                  ON SC.[CaptionID] = S.[SellingID]
           OUTER APPLY [system].[CaptionTexts](SC.[CaptionName], @Language) AS SN
           LEFT JOIN [system].[Captions] AS YC
                  ON YC.[CaptionID] = S.[PaymentID]
           OUTER APPLY [system].[CaptionTexts](YC.[CaptionName], @Language) AS YN
           OUTER APPLY (SELECT TOP (1) M.[FullName]
                        FROM   [excursion].[TicketPaxes] AS M
                        WHERE  M.[TicketSaleID] = S.[TicketSaleID]
                        AND    M.[Active] = 1
                        ORDER BY IIF(M.[FullName] = N'', 1, 0), M.[PaxNo]) AS X
           -- Rehber tarafının tutarı satışın tutarıdır; operatör tarafı aynı tutarın ikinci kaydıdır.
           OUTER APPLY (SELECT SUM(M.[Amount]) AS [Amount], SUM(M.[SettledAmount]) AS [SettledAmount],
                               MAX(M.[CurrencyID]) AS [CurrencyID]
                        FROM   [excursion].[TicketAmounts] AS M
                        WHERE  M.[TicketSaleID] = S.[TicketSaleID]
                        AND    M.[Side] = 1
                        AND    M.[Active] = 1) AS A
           LEFT JOIN [system].[Financials] AS F
                  ON F.[FinancialID] = A.[CurrencyID]
    ORDER BY S.[TourDate], [ExcursionName], [RegionName], [HotelName], T.[TicketCode], S.[TicketSaleID]
    OPTION (RECOMPILE);
END
GO

/* Tek satış. Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketSalesItem]
(
    @TicketSaleID int,
    @UserId       int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireTicketSalesGrant] @UserId, 10444;

    SELECT S.[TicketSaleID], S.[TicketID], T.[TicketCode], S.[GuideID], S.[ExcursionID], S.[HotelID], S.[OperatorID],
           S.[BookingID], S.[Voucher], S.[RoomNumber], CONVERT(varchar(5), S.[PickupTime]) AS [PickupTime],
           CONVERT(varchar(10), S.[SoldDate], 23) AS [SoldDate], CONVERT(varchar(10), S.[TourDate], 23) AS [TourDate],
           S.[SellingID], S.[SellingAmount], S.[CurrencyID], S.[PaymentID], S.[Provision], S.[Adult], S.[Child],
           S.[Infant], S.[Notes], S.[CancelNote], CONVERT(varchar(10), S.[CancelledOn], 23) AS [CancelledOn],
           S.[Status], CONVERT(bigint, S.[Version]) AS [RowVersion]
    FROM   [excursion].[TicketSales] AS S
           LEFT JOIN [excursion].[Tickets] AS T
                  ON T.[TicketID] = S.[TicketID]
    WHERE  S.[TicketSaleID] = @TicketSaleID
    AND    S.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Satış formu (10318). Gönderilmeyen (NULL) alan UPDATE'te korunur.
   CREATE: @BookingRoomID verilirse otel, operatör, voucher ve yolcular odadan gelir (@Adult / @Child / @Infant boşsa
           hepsi); @SourceID verilirse yolcular o satıştan kopyalanır (aynı misafirlere ikinci tur). İkisi de yoksa
           @ClientName ilk yolcunun adıdır. Alış saati boşsa turun saatinden gelir.
   UPDATE: @Status 3 iptal eder (@CancelNote zorunlu), 1 geri alır; iptal satışın başka alanı değişmez. Tutar yalnızca
           fiyatı etkileyen bir alan ya da kişi sayısı değişince, ya da @Recalculate = 1 ile yeniden hesaplanır.
   DELETE: satışı siler, bileti boşaltır. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTicketSales]
(
    @TicketSaleID  int,
    @TicketID      int            = NULL,
    @GuideID       int            = NULL,
    @ExcursionID   int            = NULL,
    @HotelID       int            = NULL,
    @OperatorID    int            = NULL,
    @BookingRoomID int            = NULL,
    @SourceID      int            = NULL,
    @ClientName    nvarchar(180)  = NULL,
    @Voucher       varchar(40)    = NULL,
    @RoomNumber    varchar(12)    = NULL,
    @PickupTime    varchar(8)     = NULL,
    @SoldDate      date           = NULL,
    @TourDate      date           = NULL,
    @SellingID     int            = NULL,
    @SellingAmount decimal(15, 2) = NULL,
    @CurrencyID    int            = NULL,
    @PaymentID     int            = NULL,
    @Provision     varchar(20)    = NULL,
    @Adult         int            = NULL,
    @Child         int            = NULL,
    @Infant        int            = NULL,
    @Notes         nvarchar(1000) = NULL,
    @CancelNote    nvarchar(400)  = NULL,
    @Status        tinyint        = NULL,
    @Recalculate   bit            = 0,
    @RowVersion    bigint         = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int = [system].[EntityFormID]('TicketSales', 0);
    DECLARE @Today      date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @BookingID  int;
    DECLARE @OldStatus  tinyint;
    DECLARE @OldTicket  int;
    DECLARE @OldGuide   int;
    DECLARE @OldPax     int;
    DECLARE @RowVer     bigint;
    DECLARE @Reprice    bit = 0;
    DECLARE @Time       time(0);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    SET @BookingRoomID = NULLIF(@BookingRoomID, 0);
    SET @SourceID      = NULLIF(@SourceID, 0);
    SET @CurrencyID    = NULLIF(@CurrencyID, 0);
    SET @Time          = TRY_CONVERT(time(0), NULLIF(@PickupTime, ''));
    IF NULLIF(@PickupTime, '') IS NOT NULL AND @Time IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The pick up time is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTicketWrite];

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer    = CONVERT(bigint, S.[Version]),
                   @OldStatus = S.[Status],
                   @OldTicket = S.[TicketID],
                   @OldGuide  = S.[GuideID],
                   @OldPax    = S.[Adult] * 1000000 + S.[Child] * 1000 + S.[Infant]
            FROM   [excursion].[TicketSales] AS S WITH (UPDLOCK, HOLDLOCK)
            WHERE  S.[TicketSaleID] = @TicketSaleID
            AND    S.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            EXECUTE [excursion].[RequireOpenTicketSale] @TicketSaleID;
        END;

        IF @Request = 'DELETE'
        BEGIN
            UPDATE [excursion].[TicketPaxes]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TicketSaleID] = @TicketSaleID AND [Active] = 1;
            UPDATE [excursion].[TicketAmounts]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TicketSaleID] = @TicketSaleID AND [Active] = 1;
            UPDATE [excursion].[TicketSales]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TicketSaleID] = @TicketSaleID;
            UPDATE [excursion].[Tickets]
            SET    [Status] = 0, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TicketID] = @OldTicket;
        END
        ELSE IF @Request = 'UPDATE' AND ISNULL(@Status, @OldStatus) <> @OldStatus
        BEGIN
            IF @Status NOT IN (1, 3)
                EXECUTE [system].[RaiseError] 400, 0, N'The status is not valid.';
            IF @Status = 3 AND LTRIM(RTRIM(ISNULL(@CancelNote, N''))) = N''
                EXECUTE [system].[RaiseError] 400, 20935, N'The cancellation reason is required.';

            UPDATE [excursion].[TicketSales]
            SET    [Status] = @Status,
                   [CancelNote] = IIF(@Status = 3, LTRIM(RTRIM(@CancelNote)), N''),
                   [CancelledOn] = IIF(@Status = 3, @Today, NULL),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TicketSaleID] = @TicketSaleID;
            UPDATE [excursion].[Tickets]
            SET    [Status] = @Status, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TicketID] = @OldTicket;
        END
        ELSE
        BEGIN
            IF @Request = 'UPDATE' AND @OldStatus = 3
                EXECUTE [system].[RaiseError] 422, 0, N'The ticket is cancelled. Set it active first.';

            IF @Request = 'CREATE' AND @BookingRoomID IS NOT NULL
            BEGIN
                SELECT @BookingID  = B.[BookingID],
                       @HotelID    = R.[HotelID],
                       @OperatorID = ISNULL(B.[OperatorID], @OperatorID),
                       @Voucher    = ISNULL(NULLIF(@Voucher, ''), B.[Voucher])
                FROM   [booking].[BookingRooms] AS R
                       INNER JOIN [booking].[Bookings] AS B
                               ON  B.[BookingID] = R.[BookingID]
                               AND B.[Active] = 1
                WHERE  R.[BookingRoomID] = @BookingRoomID
                AND    R.[Active] = 1;

                IF @BookingID IS NULL
                    EXECUTE [system].[RaiseError] 404, 0, N'The booking was not found.';
            END;

            IF @Request = 'CREATE' AND @SourceID IS NOT NULL
            BEGIN
                SELECT @BookingID  = S.[BookingID],
                       @HotelID    = ISNULL(NULLIF(@HotelID, 0), S.[HotelID]),
                       @OperatorID = ISNULL(NULLIF(@OperatorID, 0), S.[OperatorID]),
                       @Voucher    = ISNULL(NULLIF(@Voucher, ''), S.[Voucher]),
                       @RoomNumber = ISNULL(NULLIF(@RoomNumber, ''), S.[RoomNumber])
                FROM   [excursion].[TicketSales] AS S
                WHERE  S.[TicketSaleID] = @SourceID
                AND    S.[Active] = 1;

                IF @@ROWCOUNT = 0
                    EXECUTE [system].[RaiseError] 404, 0, N'The source ticket was not found.';
            END;

            IF @Request = 'CREATE'
                SELECT @SoldDate  = ISNULL(@SoldDate, @Today),
                       @SellingID = ISNULL(NULLIF(@SellingID, 0), 14184),
                       @PaymentID = ISNULL(NULLIF(@PaymentID, 0), 16418),
                       @Reprice   = 1;
            ELSE
                SELECT @Reprice = IIF(@Recalculate = 1
                                          OR NOT EXISTS (SELECT S.[ExcursionID], S.[HotelID], S.[OperatorID],
                                                                S.[SoldDate], S.[TourDate], S.[SellingID],
                                                                S.[SellingAmount], S.[CurrencyID]
                                                         INTERSECT
                                                         SELECT ISNULL(NULLIF(@ExcursionID, 0), S.[ExcursionID]),
                                                                ISNULL(NULLIF(@HotelID, 0), S.[HotelID]),
                                                                ISNULL(NULLIF(@OperatorID, 0), S.[OperatorID]),
                                                                ISNULL(@SoldDate, S.[SoldDate]),
                                                                ISNULL(@TourDate, S.[TourDate]),
                                                                ISNULL(NULLIF(@SellingID, 0), S.[SellingID]),
                                                                ISNULL(@SellingAmount, S.[SellingAmount]),
                                                                ISNULL(@CurrencyID, S.[CurrencyID])), 1, 0)
                FROM   [excursion].[TicketSales] AS S
                WHERE  S.[TicketSaleID] = @TicketSaleID;

            IF @Request = 'UPDATE'
                SELECT @TicketID    = ISNULL(NULLIF(@TicketID, 0), S.[TicketID]),
                       @GuideID     = ISNULL(NULLIF(@GuideID, 0), S.[GuideID]),
                       @ExcursionID = ISNULL(NULLIF(@ExcursionID, 0), S.[ExcursionID]),
                       @HotelID     = ISNULL(NULLIF(@HotelID, 0), S.[HotelID]),
                       @OperatorID  = ISNULL(NULLIF(@OperatorID, 0), S.[OperatorID]),
                       @BookingID   = S.[BookingID],
                       @Voucher     = ISNULL(@Voucher, S.[Voucher]),
                       @RoomNumber  = ISNULL(@RoomNumber, S.[RoomNumber]),
                       @Time        = IIF(@PickupTime IS NULL, S.[PickupTime], @Time),
                       @SoldDate    = ISNULL(@SoldDate, S.[SoldDate]),
                       @TourDate    = ISNULL(@TourDate, S.[TourDate]),
                       @SellingID   = ISNULL(NULLIF(@SellingID, 0), S.[SellingID]),
                       @SellingAmount = ISNULL(@SellingAmount, S.[SellingAmount]),
                       @CurrencyID  = ISNULL(@CurrencyID, S.[CurrencyID]),
                       @PaymentID   = ISNULL(NULLIF(@PaymentID, 0), S.[PaymentID]),
                       @Provision   = ISNULL(@Provision, S.[Provision]),
                       @Adult       = ISNULL(@Adult, S.[Adult]),
                       @Child       = ISNULL(@Child, S.[Child]),
                       @Infant      = ISNULL(@Infant, S.[Infant]),
                       @Notes       = ISNULL(@Notes, S.[Notes])
                FROM   [excursion].[TicketSales] AS S
                WHERE  S.[TicketSaleID] = @TicketSaleID;

            /* ---------- Denetimler (son haller) ---------- */
            IF @SoldDate IS NULL OR @TourDate IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The sales date and the tour date are required.';
            IF @Reprice = 1 AND @SoldDate > @Today
                EXECUTE [system].[RaiseError] 400, 22544, N'The sales date cannot be later than today.';
            IF @Reprice = 1 AND @SoldDate > @TourDate
                EXECUTE [system].[RaiseError] 400, 21343, N'The sales date cannot be later than the tour date.';
            IF NOT EXISTS (SELECT 1 FROM [operation].[Persons] AS P
                           WHERE P.[PersonID] = @GuideID AND P.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 23325, N'The guide is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                           WHERE E.[ExcursionID] = @ExcursionID AND E.[CategoryID] = 10402 AND E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 21175, N'The tour is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 20896, N'The hotel is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O
                           WHERE O.[OperatorID] = @OperatorID AND O.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 21030, N'The operator is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [excursion].[TicketSaleOptions]() AS P
                           WHERE P.[Kind] = 'Selling' AND P.[ID] = @SellingID)
                EXECUTE [system].[RaiseError] 400, 23329, N'The selling type is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [excursion].[TicketSaleOptions]() AS P
                           WHERE P.[Kind] = 'Payment' AND P.[ID] = @PaymentID)
                EXECUTE [system].[RaiseError] 400, 20902, N'The type of payment is not valid.';
            IF @PaymentID = 16419 AND ISNULL(@Provision, '') = ''
                EXECUTE [system].[RaiseError] 400, 23317, N'The provision number is required for credit card.';
            IF @SellingID = 14185 AND ISNULL(@SellingAmount, 0) <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The price is required for this selling type.';
            IF @CurrencyID IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM [system].[Financials] AS F
                               WHERE F.[FinancialID] = @CurrencyID AND F.[FinancialType] = 1132 AND F.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The currency is not valid.';
            IF ISNULL(@Adult, 1) < 1 OR @Child < 0 OR @Infant < 0 OR @Adult > 99 OR @Child > 99 OR @Infant > 99
                EXECUTE [system].[RaiseError] 400, 21476, N'The number of passengers is not valid.';
            IF @Request = 'CREATE' AND @BookingRoomID IS NULL AND @SourceID IS NULL
               AND LTRIM(RTRIM(ISNULL(@ClientName, N''))) = N''
                EXECUTE [system].[RaiseError] 400, 21438, N'The client name is required.';

            IF EXISTS (SELECT 1 FROM [excursion].[TourDayLocks] AS L
                       WHERE  L.[ExcursionID] = @ExcursionID AND L.[TourDate] = @TourDate AND L.[IsLocked] = 1
                       AND    L.[Active] = 1)
                EXECUTE [system].[RaiseError] 422, 23398, N'The tour day is locked by the transfer plan.';

            IF @Request = 'CREATE' OR ISNULL(@OldTicket, 0) <> ISNULL(@TicketID, 0) OR @OldGuide <> @GuideID
            BEGIN
                IF NOT EXISTS (SELECT 1 FROM [excursion].[Tickets] AS T
                               WHERE T.[TicketID] = @TicketID AND T.[GuideID] = @GuideID AND T.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 21180, N'The ticket does not belong to the guide.';
                IF ISNULL(@OldTicket, 0) <> @TicketID
                   AND EXISTS (SELECT 1 FROM [excursion].[Tickets] AS T
                               WHERE T.[TicketID] = @TicketID AND T.[Status] <> 0)
                    EXECUTE [system].[RaiseError] 409, 23328, N'The ticket is already used.';
            END;

            IF @Request = 'CREATE'
            BEGIN
                IF @Time IS NULL
                    SELECT @Time = T.[PickupTime]
                    FROM   [excursion].[TicketPickupTime](@ExcursionID, @HotelID) AS T;

                SET @TicketSaleID = NEXT VALUE FOR [excursion].[TicketSaleID];

                INSERT INTO [excursion].[TicketSales]
                       ([TicketSaleID], [TicketID], [GuideID], [ExcursionID], [HotelID], [OperatorID], [BookingID],
                        [Voucher], [RoomNumber], [PickupTime], [SoldDate], [TourDate], [SellingID], [SellingAmount],
                        [CurrencyID], [PaymentID], [Provision], [Notes], [CreatedBy], [CreatedTerminal])
                VALUES (@TicketSaleID, @TicketID, @GuideID, @ExcursionID, @HotelID, @OperatorID, @BookingID,
                        ISNULL(@Voucher, ''), ISNULL(@RoomNumber, ''), @Time, @SoldDate, @TourDate, @SellingID,
                        IIF(@SellingID = 14185, @SellingAmount, 0), IIF(@SellingID = 14185, @CurrencyID, NULL),
                        @PaymentID, ISNULL(@Provision, ''), ISNULL(@Notes, N''), @UserId, @UserTerminal);

                WITH [Guests] AS
                (
                    SELECT X.[BookingGuestID], X.[GuestNo] AS [No], X.[TitleID],
                           CONVERT(nvarchar(180), LTRIM(RTRIM(CONCAT(X.[LastName], N' ', X.[FirstName]))))
                               AS [FullName], X.[BirthDate],
                           ISNULL(A.[Age], CASE X.[TitleID] WHEN 13080 THEN 7 WHEN 13081 THEN 1 ELSE 0 END) AS [Age],
                           CONVERT(int, NULL) AS [LanguageID], X.[NationalityID], ISNULL(@Voucher, '') AS [Voucher],
                           CONVERT(varchar(24), X.[Phone]) AS [Phone], X.[Email]
                    FROM   [booking].[BookingRoomGuests] AS L
                           INNER JOIN [booking].[BookingGuests] AS X
                                   ON  X.[BookingGuestID] = L.[BookingGuestID]
                                   AND X.[Active] = 1
                           CROSS APPLY [booking].[StayAge](X.[BirthDate], X.[Age], @TourDate) AS A
                    WHERE  L.[BookingRoomID] = @BookingRoomID
                    AND    @SourceID IS NULL
                    UNION ALL
                    SELECT X.[BookingGuestID], X.[PaxNo], X.[TitleID], X.[FullName], X.[BirthDate], X.[Age],
                           X.[LanguageID], X.[NationalityID], X.[Voucher], X.[Phone], X.[Email]
                    FROM   [excursion].[TicketPaxes] AS X
                    WHERE  X.[TicketSaleID] = @SourceID
                    AND    X.[Active] = 1
                    UNION ALL
                    SELECT NULL, 1, 13078, LTRIM(RTRIM(@ClientName)), NULL, 0, NULL, NULL, ISNULL(@Voucher, ''), '', ''
                    WHERE  @SourceID IS NULL
                    AND    @BookingRoomID IS NULL
                ),
                [Numbered] AS
                (
                    SELECT G.*, CASE WHEN G.[TitleID] < 13080 THEN @Adult WHEN G.[TitleID] = 13080 THEN @Child
                                     ELSE @Infant END AS [Wanted],
                           ROW_NUMBER() OVER (PARTITION BY IIF(G.[TitleID] < 13080, 13078, G.[TitleID])
                                              ORDER BY G.[No]) AS [RowNo]
                    FROM   [Guests] AS G
                )
                INSERT INTO [excursion].[TicketPaxes]
                       ([TicketSaleID], [PaxNo], [BookingGuestID], [TitleID], [FullName], [BirthDate], [Age],
                        [LanguageID], [NationalityID], [Voucher], [Phone], [Email], [CreatedBy], [CreatedTerminal])
                SELECT @TicketSaleID, N.[No], N.[BookingGuestID], N.[TitleID], N.[FullName], N.[BirthDate],
                       IIF(N.[Age] BETWEEN 0 AND 120, N.[Age], 0), N.[LanguageID], N.[NationalityID], N.[Voucher],
                       N.[Phone], N.[Email], @UserId, @UserTerminal
                FROM   [Numbered] AS N
                WHERE  N.[Wanted] IS NULL
                OR     N.[RowNo] <= N.[Wanted];

                -- Misafirin doğum tarihi, telefonu ve maili rezervasyondan okundu (131'deki kayıt kuralı).
                IF @BookingRoomID IS NOT NULL AND @SourceID IS NULL
                    INSERT INTO [booking].[BookingGuestReads] ([BookingID], [ReadBy], [ReadTerminal])
                    VALUES (@BookingID, @UserId, @UserTerminal);

                SELECT @Adult  = ISNULL(@Adult, COUNT(IIF(X.[TitleID] < 13080, 1, NULL))),
                       @Child  = ISNULL(@Child, COUNT(IIF(X.[TitleID] = 13080, 1, NULL))),
                       @Infant = ISNULL(@Infant, COUNT(IIF(X.[TitleID] = 13081, 1, NULL)))
                FROM   [excursion].[TicketPaxes] AS X
                WHERE  X.[TicketSaleID] = @TicketSaleID
                AND    X.[Active] = 1;

                IF @Adult < 1
                    EXECUTE [system].[RaiseError] 400, 21476, N'The number of passengers is not valid.';
            END
            ELSE
            BEGIN
                UPDATE [excursion].[TicketSales]
                SET    [TicketID] = @TicketID, [GuideID] = @GuideID, [ExcursionID] = @ExcursionID, [HotelID] = @HotelID,
                       [OperatorID] = @OperatorID, [Voucher] = @Voucher, [RoomNumber] = @RoomNumber,
                       [PickupTime] = @Time, [SoldDate] = @SoldDate, [TourDate] = @TourDate, [SellingID] = @SellingID,
                       [SellingAmount] = IIF(@SellingID = 14185, @SellingAmount, 0),
                       [CurrencyID] = IIF(@SellingID = 14185, @CurrencyID, NULL), [PaymentID] = @PaymentID,
                       [Provision] = @Provision, [Notes] = @Notes, [UpdatedBy] = @UserId,
                       [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
                WHERE  [TicketSaleID] = @TicketSaleID;

                IF LTRIM(RTRIM(ISNULL(@ClientName, N''))) <> N''
                    UPDATE X
                    SET    [FullName] = LTRIM(RTRIM(@ClientName)), [UpdatedBy] = @UserId,
                           [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
                    FROM   [excursion].[TicketPaxes] AS X
                    WHERE  X.[TicketSaleID] = @TicketSaleID
                    AND    X.[Active] = 1
                    AND    X.[PaxNo] = 1
                    AND    X.[FullName] <> LTRIM(RTRIM(@ClientName));

                IF @OldPax <> @Adult * 1000000 + @Child * 1000 + @Infant
                    SET @Reprice = 1;
            END;

            IF @Request = 'CREATE' OR @OldPax <> @Adult * 1000000 + @Child * 1000 + @Infant
                EXECUTE [excursion].[SetTicketPaxCounts] @TicketSaleID, @Adult, @Child, @Infant, @UserId, @UserTerminal;

            IF ISNULL(@OldTicket, 0) <> ISNULL(@TicketID, 0)
                UPDATE [excursion].[Tickets]
                SET    [Status] = IIF([TicketID] = @TicketID, 1, 0), [UpdatedBy] = @UserId,
                       [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
                WHERE  [TicketID] IN (@TicketID, @OldTicket);

            IF @Reprice = 1
                EXECUTE [excursion].[PriceTicketSale] @TicketSaleID, @UserId, @UserTerminal;
        END;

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

/* Satışın yolcuları. Doğum tarihi, telefon ve mail yalnızca Satış formunda Update (10442) yetkisi olana dolu gelir;
   [IsMasked] 1 ise gizlenmiştir. */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketPaxesList]
(
    @UserId       int,
    @Language     varchar(3) = 'EN',
    @TicketSaleID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireTicketSalesGrant] @UserId, 10444;

    DECLARE @FormID int = [system].[EntityFormID]('TicketSales', 0);
    DECLARE @Shown  bit = IIF([system].[IsSuperUser](@UserId) = 1
                              OR EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                                         WHERE G.[Form] = @FormID AND G.[Grants] BETWEEN 10439 AND 10442), 1, 0);

    SELECT X.[TicketPaxID], X.[TicketSaleID], X.[PaxNo], X.[FullName], X.[TitleID],
           ISNULL(NULLIF(TN.TextUser, N''), ISNULL(TN.TextEN, N'')) AS [TitleName],
           IIF(@Shown = 1, ISNULL(CONVERT(varchar(10), X.[BirthDate], 23), ''), '') AS [BirthDate], X.[Age],
           X.[Voucher],
           ISNULL(X.[LanguageID], 0) AS [LanguageID],
           ISNULL(NULLIF(LN.TextUser, N''), ISNULL(LN.TextEN, N'')) AS [LanguageName],
           ISNULL(X.[NationalityID], 0) AS [NationalityID],
           ISNULL(NULLIF(NN.TextUser, N''), ISNULL(NN.TextEN, N'')) AS [NationalityName],
           IIF(@Shown = 1, X.[Phone], '') AS [Phone], IIF(@Shown = 1, X.[Email], '') AS [Email],
           CONVERT(int, X.[IsNoShow]) AS [IsNoShow], X.[NoShowNote], IIF(@Shown = 1, 0, 1) AS [IsMasked],
           CONVERT(bigint, X.[Version]) AS [RowVersion]
    FROM   [excursion].[TicketPaxes] AS X
           LEFT JOIN [system].[Captions] AS C
                  ON C.[CaptionID] = X.[TitleID]
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS TN
           LEFT JOIN [system].[Geographics] AS L
                  ON L.[GeographicID] = X.[LanguageID]
           OUTER APPLY [system].[CaptionTexts](L.[GeographicName], @Language) AS LN
           LEFT JOIN [system].[Geographics] AS N
                  ON N.[GeographicID] = X.[NationalityID]
           OUTER APPLY [system].[CaptionTexts](N.[GeographicName], @Language) AS NN
    WHERE  X.[TicketSaleID] = @TicketSaleID
    AND    X.[Active] = 1
    ORDER BY X.[PaxNo], X.[TicketPaxID];
END
GO

/* Tek yolcu; bütün bilgileri verdiği için Satış formunda Update yetkisi ister. */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketPaxesItem]
(
    @TicketPaxID int,
    @UserId      int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TicketSales', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    SELECT X.[TicketPaxID], X.[TicketSaleID], X.[PaxNo], X.[FullName], X.[TitleID],
           CONVERT(varchar(10), X.[BirthDate], 23) AS [BirthDate], X.[Age], X.[Voucher], X.[LanguageID],
           X.[NationalityID], X.[Phone], X.[Email], CONVERT(int, X.[IsNoShow]) AS [IsNoShow], X.[NoShowNote],
           CONVERT(bigint, X.[Version]) AS [RowVersion]
    FROM   [excursion].[TicketPaxes] AS X
    WHERE  X.[TicketPaxID] = @TicketPaxID
    AND    X.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Satış formu (10318) Update.
   Yalnızca @IsNoShow / @NoShowNote gönderilen UPDATE gelmeyen yolcu işaretidir: Turlar Gezgini (10317) Update yetkisi
   de yeter, hesaplaşmış ya da kilitli satışta da yapılır; @AllPaxes = 1 satışın bütün yolcularına uygular.
   Unvan, yaş ya da doğum tarihi değişince ve yolcu eklenip silinince satışın sayıları ve tutarı yeniden hesaplanır.
   @LanguageID / @NationalityID / 0 boşaltır; @BirthDate verilince yaş tur gününe göre hesaplanır. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTicketPaxes]
(
    @TicketPaxID   int,
    @TicketSaleID  int           = NULL,
    @FullName      nvarchar(180) = NULL,
    @TitleID       int           = NULL,
    @BirthDate     date          = NULL,
    @Age           int           = NULL,
    @LanguageID    int           = NULL,
    @NationalityID int           = NULL,
    @Voucher       varchar(40)   = NULL,
    @Phone         varchar(24)   = NULL,
    @Email         varchar(80)   = NULL,
    @IsNoShow      bit           = NULL,
    @NoShowNote    nvarchar(180) = NULL,
    @AllPaxes      bit           = 0,
    @RowVersion    bigint        = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID   int = [system].[EntityFormID]('TicketSales', 0);
    DECLARE @TourDate date;
    DECLARE @RowVer   bigint;
    DECLARE @Status   tinyint;
    DECLARE @OldTitle int;
    DECLARE @OldAge   int;
    DECLARE @OldBirth date;
    DECLARE @Mark     bit = IIF(@Request = 'UPDATE' AND @IsNoShow IS NOT NULL AND @FullName IS NULL AND @TitleID IS NULL
                                AND @BirthDate IS NULL AND @Age IS NULL AND @LanguageID IS NULL
                                AND @NationalityID IS NULL AND @Voucher IS NULL AND @Phone IS NULL AND @Email IS NULL,
                                1, 0);

    IF ISNULL(@Request, '') NOT IN ('CREATE', 'UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    IF @Mark = 1
        EXECUTE [excursion].[RequireTicketSalesGrant] @UserId, 10442;
    ELSE
        EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTicketWrite];

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer       = CONVERT(bigint, X.[Version]),
                   @TicketSaleID = X.[TicketSaleID],
                   @OldTitle     = X.[TitleID],
                   @OldAge       = X.[Age],
                   @OldBirth     = X.[BirthDate]
            FROM   [excursion].[TicketPaxes] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[TicketPaxID] = @TicketPaxID
            AND    X.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        SELECT @TourDate = S.[TourDate],
               @Status   = S.[Status]
        FROM   [excursion].[TicketSales] AS S
        WHERE  S.[TicketSaleID] = @TicketSaleID
        AND    S.[Active] = 1;

        IF @Status IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        IF @Status = 3
            EXECUTE [system].[RaiseError] 422, 0, N'The ticket is cancelled. Set it active first.';

        IF @Mark = 1
            UPDATE [excursion].[TicketPaxes]
            SET    [IsNoShow] = @IsNoShow, [NoShowNote] = IIF(@IsNoShow = 1, ISNULL(@NoShowNote, N''), N''),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [TicketSaleID] = @TicketSaleID
            AND    [Active] = 1
            AND   (@AllPaxes = 1 OR [TicketPaxID] = @TicketPaxID);
        ELSE
        BEGIN
            EXECUTE [excursion].[RequireOpenTicketSale] @TicketSaleID;

            -- Ekran bütün alanları gönderir: yalnızca yaş değiştiyse kayıtlı doğum tarihi onu ezmez.
            IF @Request = 'UPDATE' AND @BirthDate = @OldBirth AND @Age <> @OldAge
                SET @BirthDate = NULL;
            IF @BirthDate > @TourDate
                EXECUTE [system].[RaiseError] 400, 0, N'The birth date is not valid.';
            IF @BirthDate IS NOT NULL
                SELECT @Age = A.[Age] FROM [booking].[StayAge](@BirthDate, NULL, @TourDate) AS A;
            IF @Age NOT BETWEEN 0 AND 120
                EXECUTE [system].[RaiseError] 400, 0, N'The age is not valid.';
            IF @TitleID IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM [excursion].[TicketSaleOptions]() AS P
                               WHERE P.[Kind] = 'Title' AND P.[ID] = @TitleID)
                EXECUTE [system].[RaiseError] 400, 0, N'The title is not valid.';
            IF (@LanguageID > 0 AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                                WHERE G.[GeographicID] = @LanguageID AND G.[GeographicType] = 1118))
               OR (@NationalityID > 0 AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                                      WHERE  G.[GeographicID] = @NationalityID
                                                      AND    G.[GeographicType] = 1112))
                EXECUTE [system].[RaiseError] 400, 0, N'The language or the nationality is not valid.';

            IF @Request = 'CREATE'
            BEGIN
                SET @TitleID     = ISNULL(@TitleID, 13078);
                SET @TicketPaxID = NEXT VALUE FOR [excursion].[TicketPaxID];

                INSERT INTO [excursion].[TicketPaxes]
                       ([TicketPaxID], [TicketSaleID], [PaxNo], [TitleID], [FullName], [BirthDate], [Age], [LanguageID],
                        [NationalityID], [Voucher], [Phone], [Email], [CreatedBy], [CreatedTerminal])
                SELECT @TicketPaxID, @TicketSaleID, 1000, @TitleID, ISNULL(LTRIM(RTRIM(@FullName)), N''), @BirthDate,
                       ISNULL(@Age, CASE @TitleID WHEN 13080 THEN 7 WHEN 13081 THEN 1 ELSE 0 END),
                       NULLIF(@LanguageID, 0), NULLIF(@NationalityID, 0), ISNULL(@Voucher, ''), ISNULL(@Phone, ''),
                       ISNULL(@Email, ''), @UserId, @UserTerminal;
            END
            ELSE IF @Request = 'UPDATE'
                UPDATE [excursion].[TicketPaxes]
                SET    [FullName] = ISNULL(LTRIM(RTRIM(@FullName)), [FullName]),
                       [TitleID] = ISNULL(@TitleID, [TitleID]),
                       -- Yaş elle değişirse eski doğum tarihi kalmaz.
                       [BirthDate] = CASE WHEN @BirthDate IS NOT NULL THEN @BirthDate
                                          WHEN @Age <> [Age] THEN NULL ELSE [BirthDate] END,
                       [Age] = ISNULL(@Age, [Age]),
                       [LanguageID] = IIF(@LanguageID IS NULL, [LanguageID], NULLIF(@LanguageID, 0)),
                       [NationalityID] = IIF(@NationalityID IS NULL, [NationalityID], NULLIF(@NationalityID, 0)),
                       [Voucher] = ISNULL(@Voucher, [Voucher]), [Phone] = ISNULL(@Phone, [Phone]),
                       [Email] = ISNULL(@Email, [Email]), [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt] = SYSUTCDATETIME()
                WHERE  [TicketPaxID] = @TicketPaxID;
            ELSE
                UPDATE [excursion].[TicketPaxes]
                SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt] = SYSUTCDATETIME()
                WHERE  [TicketPaxID] = @TicketPaxID;

            IF NOT EXISTS (SELECT 1 FROM [excursion].[TicketPaxes] AS X
                           WHERE X.[TicketSaleID] = @TicketSaleID AND X.[Active] = 1 AND X.[TitleID] < 13080)
                EXECUTE [system].[RaiseError] 422, 21476, N'The ticket needs at least one adult.';

            IF @Request <> 'UPDATE' OR ISNULL(@TitleID, @OldTitle) <> @OldTitle OR ISNULL(@Age, @OldAge) <> @OldAge
                EXECUTE [excursion].[PriceTicketSale] @TicketSaleID, @UserId, @UserTerminal;
        END;

        COMMIT TRANSACTION;

        SELECT @TicketPaxID AS ItemID, 1 AS RequestResult;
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

/* Bilet koçanları. Yetki: Bilet Koçanları formu (10320) Read.
   @View = 0: koçanlar (@GuideID doluysa o rehberin), bilet sayılarıyla
   @View = 1: @BookletID koçanının biletleri ve satışları
   @View = 2: rehberler; yeni koçan için önerilen seri (rehberin kodu) ve ilk numara, boş bilet sayısı. EntryOpen 1 ise
              koçanlar bu sistemde girilir. */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketBookletsList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @View      tinyint    = 0,
    @GuideID   int        = NULL,
    @BookletID int        = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TicketBooklets', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT T.[TicketID], T.[TicketNo], T.[TicketCode], T.[Status], ISNULL(S.[TicketSaleID], 0) AS [TicketSaleID],
               ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ExcursionName],
               ISNULL(CONVERT(varchar(10), S.[SoldDate], 23), '') AS [SoldDate],
               ISNULL(CONVERT(varchar(10), S.[TourDate], 23), '') AS [TourDate],
               ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName],
               ISNULL(O.[OperatorCode], '') AS [OperatorCode],
               ISNULL(NULLIF(YN.TextUser, N''), ISNULL(YN.TextEN, N'')) AS [PaymentName],
               IIF(S.[TicketSaleID] IS NULL, NULL, ISNULL(A.[Amount], 0)) AS [Amount],
               ISNULL(F.[FinancialCode], N'') AS [CurrencyCode]
        FROM   [excursion].[Tickets] AS T
               LEFT JOIN [excursion].[TicketSales] AS S
                      ON  S.[TicketID] = T.[TicketID]
                      AND S.[Active] = 1
               LEFT JOIN [common].[Excursions] AS E
                      ON E.[ExcursionID] = S.[ExcursionID]
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
               LEFT JOIN [common].[Hotels] AS H
                      ON H.[HotelID] = S.[HotelID]
               OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
               LEFT JOIN [common].[Operators] AS O
                      ON O.[OperatorID] = S.[OperatorID]
               LEFT JOIN [system].[Captions] AS Y
                      ON Y.[CaptionID] = S.[PaymentID]
               OUTER APPLY [system].[CaptionTexts](Y.[CaptionName], @Language) AS YN
               OUTER APPLY (SELECT SUM(M.[Amount]) AS [Amount], MAX(M.[CurrencyID]) AS [CurrencyID]
                            FROM   [excursion].[TicketAmounts] AS M
                            WHERE  M.[TicketSaleID] = S.[TicketSaleID]
                            AND    M.[Side] = 1
                            AND    M.[Active] = 1) AS A
               LEFT JOIN [system].[Financials] AS F
                      ON F.[FinancialID] = A.[CurrencyID]
        WHERE  T.[BookletID] = @BookletID
        AND    T.[Active] = 1
        ORDER BY T.[TicketNo], T.[TicketID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 2
    BEGIN
        SELECT P.[PersonID] AS [GuideID], P.[Name] AS [GuideName],
               COALESCE(L.[Serial], CONVERT(varchar(5), P.[Codes]), '') AS [Serial],
               ISNULL(L.[LastNo], 0) + 1 AS [NextNo], ISNULL(N.[Free], 0) AS [Free],
               ISNULL((SELECT V.[IntValue] FROM [system].[SystemParameters] AS V
                       WHERE V.[Code] = 'TicketEntryOpen'), 0) AS [EntryOpen]
        FROM   [operation].[Persons] AS P
               OUTER APPLY (SELECT TOP (1) B.[Serial], B.[LastNo]
                            FROM   [excursion].[TicketBooklets] AS B
                            WHERE  B.[GuideID] = P.[PersonID]
                            AND    B.[Active] = 1
                            ORDER BY B.[IssuedOn] DESC, B.[LastNo] DESC) AS L
               OUTER APPLY (SELECT COUNT(*) AS [Free]
                            FROM   [excursion].[Tickets] AS T
                            WHERE  T.[GuideID] = P.[PersonID]
                            AND    T.[Status] = 0
                            AND    T.[Active] = 1) AS N
        WHERE  P.[Active] = 1
        AND   (P.[TypeID] = 10346 OR L.[LastNo] IS NOT NULL)
        ORDER BY P.[Name], P.[PersonID];

        RETURN;
    END;

    SELECT B.[BookletID], B.[GuideID], ISNULL(P.[Name], N'') AS [GuideName], B.[Serial], B.[FirstNo], B.[LastNo],
           CONVERT(varchar(10), B.[IssuedOn], 23) AS [IssuedOn], B.[Notes], N.[Free], N.[Sold], N.[Cancelled],
           CONVERT(bigint, B.[Version]) AS [RowVersion]
    FROM   [excursion].[TicketBooklets] AS B
           LEFT JOIN [operation].[Persons] AS P
                  ON P.[PersonID] = B.[GuideID]
           CROSS APPLY (SELECT COUNT(IIF(T.[Status] = 0, 1, NULL)) AS [Free],
                               COUNT(IIF(T.[Status] = 1, 1, NULL)) AS [Sold],
                               COUNT(IIF(T.[Status] = 3, 1, NULL)) AS [Cancelled]
                        FROM   [excursion].[Tickets] AS T
                        WHERE  T.[BookletID] = B.[BookletID]
                        AND    T.[Active] = 1) AS N
    WHERE  B.[Active] = 1
    AND   (ISNULL(@GuideID, 0) = 0 OR B.[GuideID] = @GuideID)
    ORDER BY P.[Name], B.[Serial], B.[FirstNo];
END
GO

/* Tek koçan. Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTicketBookletsItem]
(
    @BookletID int,
    @UserId    int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TicketBooklets', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT B.[BookletID], B.[GuideID], B.[Serial], B.[FirstNo], B.[LastNo],
           CONVERT(varchar(10), B.[IssuedOn], 23) AS [IssuedOn], B.[Notes], CONVERT(bigint, B.[Version]) AS [RowVersion]
    FROM   [excursion].[TicketBooklets] AS B
    WHERE  B.[BookletID] = @BookletID
    AND    B.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Bilet Koçanları formu (10320).
   CREATE her numara için boş bir bilet açar (en çok 10.000). Aynı rehberin aynı serideki koçanları çakışamaz (409).
   UPDATE'te rehber, seri ya da numaralar değişirse biletler de değişir; satılmış ya da iptal bilet varsa 422. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTicketBooklets]
(
    @BookletID    int,
    @GuideID      int           = NULL,
    @Serial       varchar(20)   = NULL,
    @FirstNo      int           = NULL,
    @LastNo       int           = NULL,
    @IssuedOn     date          = NULL,
    @Notes        nvarchar(300) = NULL,
    @RowVersion   bigint        = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int = [system].[EntityFormID]('TicketBooklets', 0);
    DECLARE @RowVer     bigint;
    DECLARE @Changed    bit = 1;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    SET @Serial = LTRIM(RTRIM(@Serial));

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTicketWrite];

        IF @Request <> 'CREATE'
        BEGIN
            -- @Changed önce: aşağıdaki SELECT boş parametreleri kayıttan doldurur.
            SELECT @Changed = IIF(@Request = 'DELETE' OR EXISTS (SELECT @GuideID, @Serial, @FirstNo, @LastNo
                                                                  EXCEPT
                                                                  SELECT IIF(@GuideID IS NULL, NULL, B.[GuideID]),
                                                                         IIF(@Serial IS NULL, NULL, B.[Serial]),
                                                                         IIF(@FirstNo IS NULL, NULL, B.[FirstNo]),
                                                                         IIF(@LastNo IS NULL, NULL, B.[LastNo])), 1, 0)
            FROM   [excursion].[TicketBooklets] AS B WITH (UPDLOCK, HOLDLOCK)
            WHERE  B.[BookletID] = @BookletID
            AND    B.[Active] = 1;

            SELECT @RowVer   = CONVERT(bigint, B.[Version]),
                   @GuideID  = ISNULL(@GuideID, B.[GuideID]),
                   @Serial   = ISNULL(@Serial, B.[Serial]),
                   @FirstNo  = ISNULL(@FirstNo, B.[FirstNo]),
                   @LastNo   = ISNULL(@LastNo, B.[LastNo]),
                   @IssuedOn = ISNULL(@IssuedOn, B.[IssuedOn]),
                   @Notes    = ISNULL(@Notes, B.[Notes])
            FROM   [excursion].[TicketBooklets] AS B
            WHERE  B.[BookletID] = @BookletID
            AND    B.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
            IF @Changed = 1
               AND EXISTS (SELECT 1 FROM [excursion].[Tickets] AS T
                           WHERE T.[BookletID] = @BookletID AND T.[Active] = 1 AND T.[Status] <> 0)
                EXECUTE [system].[RaiseError] 422, 0, N'The booklet has sold or cancelled tickets.';
        END;

        IF @Request <> 'DELETE' AND @Changed = 1
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [operation].[Persons] AS P
                           WHERE P.[PersonID] = @GuideID AND P.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 23325, N'The guide is not valid.';
            IF ISNULL(@Serial, '') = '' OR LEN(@Serial) > 5 OR @Serial LIKE '%-%'
                EXECUTE [system].[RaiseError] 400, 0, N'The serial must have 1 to 5 characters without a dash.';
            IF ISNULL(@FirstNo, 0) < 1 OR @FirstNo > ISNULL(@LastNo, 0) OR @LastNo > 99999999
                EXECUTE [system].[RaiseError] 400, 0, N'The ticket numbers are not valid.';
            IF @LastNo - @FirstNo >= 10000
                EXECUTE [system].[RaiseError] 400, 0, N'A booklet can have at most 10000 tickets.';
            IF EXISTS (SELECT 1 FROM [excursion].[TicketBooklets] AS B
                       WHERE  B.[Active] = 1 AND B.[GuideID] = @GuideID AND B.[Serial] = @Serial
                       AND    B.[FirstNo] <= @LastNo AND B.[LastNo] >= @FirstNo
                       AND   (@Request = 'CREATE' OR B.[BookletID] <> @BookletID))
                EXECUTE [system].[RaiseError] 409, 0, N'The guide already has these ticket numbers.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @BookletID = NEXT VALUE FOR [excursion].[TicketBookletID];

            INSERT INTO [excursion].[TicketBooklets]
                   ([BookletID], [GuideID], [IssuedOn], [Serial], [FirstNo], [LastNo], [Notes], [CreatedBy],
                    [CreatedTerminal])
            VALUES (@BookletID, @GuideID,
                    ISNULL(@IssuedOn, CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC'
                                                    AT TIME ZONE 'Turkey Standard Time')),
                    @Serial, @FirstNo, @LastNo, ISNULL(@Notes, N''), @UserId, @UserTerminal);
        END
        ELSE
            UPDATE [excursion].[TicketBooklets]
            SET    [GuideID] = @GuideID, [IssuedOn] = @IssuedOn, [Serial] = @Serial, [FirstNo] = @FirstNo,
                   [LastNo] = @LastNo, [Notes] = @Notes, [Active] = IIF(@Request = 'DELETE', 9, 1),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [BookletID] = @BookletID;

        IF @Request <> 'CREATE' AND @Changed = 1
            UPDATE [excursion].[Tickets]
            SET    [GuideID] = @GuideID, [TicketCode] = CONCAT(@Serial, '-', [TicketNo]),
                   [Active] = IIF(@Request = 'DELETE' OR [TicketNo] NOT BETWEEN @FirstNo AND @LastNo, 9, 1),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [BookletID] = @BookletID
            AND    [Active] = 1;

        IF @Request <> 'DELETE' AND @Changed = 1
            INSERT INTO [excursion].[Tickets]
                   ([BookletID], [GuideID], [TicketNo], [TicketCode], [CreatedBy], [CreatedTerminal])
            SELECT @BookletID, @GuideID, N.[No], CONCAT(@Serial, '-', N.[No]), @UserId, @UserTerminal
            FROM  (SELECT TOP (@LastNo - @FirstNo + 1)
                          @FirstNo - 1 + CONVERT(int, ROW_NUMBER() OVER (ORDER BY (SELECT NULL))) AS [No]
                   FROM   sys.all_columns AS A
                          CROSS JOIN sys.all_columns AS B) AS N
            WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[Tickets] AS T
                               WHERE T.[BookletID] = @BookletID AND T.[TicketNo] = N.[No] AND T.[Active] = 1);

        COMMIT TRANSACTION;

        SELECT @BookletID AS ItemID, 1 AS RequestResult;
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
                (1921, N'Passengers', N'Yolcular'),
                (1922, N'Passenger', N'Yolcu'),
                (1923, N'Ticket Booklets', N'Bilet Koçanları'),
                (1924, N'Ticket Booklet', N'Bilet Koçanı'),
                (1925, N'Free Tickets', N'Boş Biletler'),
                (1926, N'Sold Tickets', N'Satılan Biletler'),
                (1927, N'Unused', N'Boş'),
                (1928, N'Used', N'Satılmış'),
                (1929, N'New Ticket', N'Yeni Bilet'),
                (1930, N'Same Clients', N'Aynı Misafirler'),
                (1931, N'Guests in House', N'Oteldeki Misafirler'),
                (1932, N'Other Tickets', N'Diğer Biletler'),
                (1933, N'Cancel Ticket', N'Bileti İptal Et'),
                (1934, N'Set as Free', N'Bileti Boşalt'),
                (1935, N'Settled', N'Hesaplaşıldı'),
                (1936, N'Whole Ticket', N'Bütün Bilet'),
                (1937, N'Cancellation Reason', N'İptal Nedeni'),
                (1938, N'Tour tickets are still sold in the old system. This screen is view only.',
                 N'Tur biletleri hâlâ eski sistemde satılıyor. Bu ekran yalnızca görüntüler.'),
                (1939, N'No price was found for this tour on these dates.',
                 N'Bu tur için bu tarihlerde fiyat bulunamadı.')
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
    AND    [Order] BETWEEN 1921 AND 1939
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: Satış ve Turlar Gezgini aynı tablonun iki ekranıdır (tür 0 ve 1). */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"', V.[Entity], N'","type":', V.[EntityType],
                                  N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 152',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10318, N'ticketsales', 0), (10317, N'ticketsales', 1), (10320, N'ticketbooklets', 0))
                  AS V ([FormID], [Entity], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> V.[Entity]
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: üç menü kaydı ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G
        WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [GrantRows]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10317, 10318, 10320);
GO
