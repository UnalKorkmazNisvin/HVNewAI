/* ============================================================================
   HappyVerse - Rezervasyon, 3. aşama: servisin okuma yordamları ve elle kilit (27.12.2026)
   Tekrar çalıştırılabilir. Önce 129 ve 130'un kilitli hâlleri çalışmış olmalıdır. Giriş ('BookingEntryOpen') kapalı
   kalır; okuma yordamları giriş kapalıyken de çalışır (aktarılan rezervasyonlar görünür).

   [booking].[GetBookingsList]        liste: satır başına bir oda (form 10292 Reservations)
   [booking].[GetBookingChangesList]  rezervasyonun geçmişi
   [booking].[GetBooking]             kart: tek satırda JSON ([Document])
   [booking].[GetBookingGuests]       misafirlerin bütün bilgileri; okuyan [BookingGuestReads]'e yazılır
   [booking].[SetBookingLock]         elle kilit koyar ve kaldırır
   [booking].[ImportBookingLocks]     eski elle kilitler (HAPPYBOOKS.books.Locks, tür 101); geçişte bir kez
   [booking].[GetAuditHotels]         gece kontenjan denetiminin otelleri (servis görevi)

   Kişisel veri: listede ve kartta yalnızca ad ve yaş vardır. Doğum tarihi, pasaport, telefon ve mail yalnızca
                 [GetBookingGuests]'tedir; 10294 formunda Update yetkisi ister (yalnızca okuyabilen göremez).
   Kart        : alan adları SaveBooking belgesinin adlarıdır, ama kart olduğu gibi geri gönderilmez: misafirler
                 [guestNames], kontrat [saleContractID], tutarlar [amounts] adıyla gelir ki kaydedilirken pasaport
                 silinmesin, fiyat yeniden hesaplanmasın. Misafir değiştirecek ekran önce [GetBookingGuests]'i okur.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[booking].[BookingGuestReads]', N'U') IS NULL
    CREATE TABLE [booking].[BookingGuestReads]
    (
        [BookingGuestReadID] bigint       NOT NULL IDENTITY (1, 1),
        [BookingID]          int          NOT NULL,
        [ReadBy]             int          NOT NULL,
        [ReadTerminal]       varchar(60)  NOT NULL,
        [ReadAt]             datetime2(0) NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_booking_BookingGuestReads] PRIMARY KEY CLUSTERED ([BookingGuestReadID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_BookingGuestReads_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        INDEX [IX_booking_BookingGuestReads_Booking] ([BookingID], [ReadAt]) INCLUDE ([ReadBy])
    );
GO

-- Liste süzgeçleri: 127'de odanın tarihiyle başlayan indeks yoktur.
IF NOT EXISTS (SELECT 1 FROM sys.indexes AS I
               WHERE  I.[object_id] = OBJECT_ID(N'[booking].[BookingRooms]')
               AND    I.[name] = N'IX_booking_BookingRooms_Arrival')
    CREATE INDEX [IX_booking_BookingRooms_Arrival] ON [booking].[BookingRooms] ([ArrivalDate], [DepartureDate])
        INCLUDE ([BookingID], [HotelID], [Status], [Active]) WITH (DATA_COMPRESSION = PAGE);
IF NOT EXISTS (SELECT 1 FROM sys.indexes AS I
               WHERE  I.[object_id] = OBJECT_ID(N'[booking].[BookingRooms]')
               AND    I.[name] = N'IX_booking_BookingRooms_Departure')
    CREATE INDEX [IX_booking_BookingRooms_Departure] ON [booking].[BookingRooms] ([DepartureDate])
        INCLUDE ([BookingID], [HotelID], [ArrivalDate], [Status], [Active]) WITH (DATA_COMPRESSION = PAGE);
GO

/* Satır başına bir oda; odası olmayan (yalnızca transfer ya da uçuş) rezervasyon tek satırdır, BookingRoomID NULL.
   En az biri zorunludur: @BookingID, @Voucher, @GuestName ya da baştan ve sondan kapalı bir tarih aralığı (en çok 400
   gün); yoksa 400.
     @Status      : 0 hepsi, 1 kesin, 2 istek, 3 iptal, 4 test, 5 opsiyon (odanınki; odasızda rezervasyonunki)
     @Voucher     : baştan arar. @GuestName: soyadın ya da adın başı; "SOYAD AD" da yazılabilir.
     @SoldFrom/To : rezervasyonun satış tarihi. @StayFrom/To: o günlerde otelde olanlar (çıkış günü sayılmaz).
     @IsLocked    : 1 yalnızca elle kilitli odalar
     @SortBy      : Arrival (varsayılan), Departure, Sold, Hotel, Voucher, Id; başına '-' azalan sıra
     @PageSize    : en çok 500, boşsa 100
   Tutarlar odanın etkin satış ve alış toplamıdır; alış yalnızca 10294 formunu okuyabilene döner. */
CREATE OR ALTER PROCEDURE [booking].[GetBookingsList]
(
    @UserId        int,
    @Language      varchar(3)    = 'EN',
    @BookingID     int           = 0,
    @Voucher       varchar(40)   = '',
    @GuestName     nvarchar(80)  = N'',
    @ArrivalFrom   date          = NULL,
    @ArrivalTo     date          = NULL,
    @DepartureFrom date          = NULL,
    @DepartureTo   date          = NULL,
    @StayFrom      date          = NULL,
    @StayTo        date          = NULL,
    @SoldFrom      date          = NULL,
    @SoldTo        date          = NULL,
    @OperatorID    int           = 0,
    @CompanyID     int           = 0,
    @HotelID       int           = 0,
    @MarketID      int           = 0,
    @CountryID     int           = 0,
    @ServiceID     int           = 0,
    @ChannelID     int           = 0,
    @Status        tinyint       = 0,
    @IsLocked      tinyint       = 0,
    @SortBy        varchar(20)   = NULL,
    @Page          int           = NULL,
    @PageSize      int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [system].[RequireGrant] @UserId, 10292, 10444;

    DECLARE @Size int = IIF(ISNULL(@PageSize, 0) BETWEEN 1 AND 500, @PageSize, IIF(@PageSize > 500, 500, 100));
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CONVERT(bigint, ISNULL(@Page, 1) - 1) * @Size);
    DECLARE @Sort varchar(20) = TRIM(ISNULL(@SortBy, ''));
    DECLARE @CanSeeBuying bit = IIF([system].[IsSuperUser](@UserId) = 1
                                    OR EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                                               WHERE G.[Form] = 10294 AND G.[Grants] BETWEEN 10439 AND 10444), 1, 0);
    DECLARE @VoucherLike varchar(90), @GuestLike nvarchar(170), @MaxDays int = 400;

    SELECT @Voucher = TRIM(ISNULL(@Voucher, '')), @GuestName = TRIM(ISNULL(@GuestName, N'')),
           @BookingID = ISNULL(@BookingID, 0), @OperatorID = ISNULL(@OperatorID, 0),
           @CompanyID = ISNULL(@CompanyID, 0), @HotelID = ISNULL(@HotelID, 0), @MarketID = ISNULL(@MarketID, 0),
           @CountryID = ISNULL(@CountryID, 0), @ServiceID = ISNULL(@ServiceID, 0),
           @ChannelID = ISNULL(@ChannelID, 0), @Status = ISNULL(@Status, 0), @IsLocked = ISNULL(@IsLocked, 0);

    IF @BookingID <= 0 AND LEN(@Voucher) < 3 AND LEN(@GuestName) < 2
       AND ISNULL(DATEDIFF(DAY, @ArrivalFrom, @ArrivalTo), 9999) > @MaxDays
       AND ISNULL(DATEDIFF(DAY, @DepartureFrom, @DepartureTo), 9999) > @MaxDays
       AND ISNULL(DATEDIFF(DAY, @StayFrom, @StayTo), 9999) > @MaxDays
       AND ISNULL(DATEDIFF(DAY, @SoldFrom, @SoldTo), 9999) > @MaxDays
        EXECUTE [system].[RaiseError] 400, 0,
            N'Give a booking number, a voucher, a guest name or a date range of at most 400 days.';

    SET @VoucherLike = REPLACE(REPLACE(REPLACE(REPLACE(@Voucher, '\', '\\'), '%', '\%'), '_', '\_'), '[', '\[') + '%';
    SET @GuestLike = REPLACE(REPLACE(REPLACE(REPLACE(@GuestName, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'), N'[',
                             N'\[') + N'%';

    CREATE TABLE #Rows ([BookingID] int NOT NULL, [BookingRoomID] int NULL, [ArrivalDate] date NOT NULL,
                        [DepartureDate] date NOT NULL, [Status] tinyint NOT NULL);
    CREATE TABLE #Page ([No] int NOT NULL PRIMARY KEY, [BookingID] int NOT NULL, [BookingRoomID] int NULL,
                        [ArrivalDate] date NOT NULL, [DepartureDate] date NOT NULL, [Status] tinyint NOT NULL,
                        [TotalCount] int NOT NULL);

    INSERT INTO #Rows ([BookingID], [BookingRoomID], [ArrivalDate], [DepartureDate], [Status])
    SELECT B.[BookingID], R.[BookingRoomID], R.[ArrivalDate], R.[DepartureDate], R.[Status]
    FROM   [booking].[Bookings] AS B
           INNER JOIN [booking].[BookingRooms] AS R
                   ON  R.[BookingID] = B.[BookingID]
                   AND R.[Active] = 1
    WHERE  B.[Active] = 1
    AND   (@BookingID = 0 OR B.[BookingID] = @BookingID)
    AND   (@Voucher = '' OR B.[Voucher] LIKE @VoucherLike ESCAPE '\')
    AND   (@GuestName = N''
           OR B.[BookingID] IN (SELECT G.[BookingID] FROM [booking].[BookingGuests] AS G
                                WHERE  G.[Active] = 1
                                AND   (G.[LastName] LIKE @GuestLike ESCAPE N'\'
                                       OR G.[FirstName] LIKE @GuestLike ESCAPE N'\'
                                       OR CONCAT(G.[LastName], N' ', G.[FirstName]) LIKE @GuestLike ESCAPE N'\')))
    AND   (@ArrivalFrom IS NULL OR R.[ArrivalDate] >= @ArrivalFrom)
    AND   (@ArrivalTo IS NULL OR R.[ArrivalDate] <= @ArrivalTo)
    AND   (@DepartureFrom IS NULL OR R.[DepartureDate] >= @DepartureFrom)
    AND   (@DepartureTo IS NULL OR R.[DepartureDate] <= @DepartureTo)
    AND   (@StayFrom IS NULL OR R.[DepartureDate] > @StayFrom)
    AND   (@StayTo IS NULL OR R.[ArrivalDate] <= @StayTo)
    AND   (@SoldFrom IS NULL OR B.[SoldDate] >= @SoldFrom)
    AND   (@SoldTo IS NULL OR B.[SoldDate] <= @SoldTo)
    AND   (@OperatorID = 0 OR B.[OperatorID] = @OperatorID)
    AND   (@CompanyID = 0 OR B.[CompanyID] = @CompanyID)
    AND   (@HotelID = 0 OR R.[HotelID] = @HotelID)
    AND   (@MarketID = 0 OR B.[MarketID] = @MarketID)
    AND   (@CountryID = 0 OR B.[CountryID] = @CountryID)
    AND   (@ServiceID = 0 OR B.[ServiceID] = @ServiceID)
    AND   (@ChannelID = 0 OR B.[ChannelID] = @ChannelID)
    AND   (@Status = 0 OR R.[Status] = @Status)
    AND   (@IsLocked = 0 OR R.[LockedBy] IS NOT NULL)
    OPTION (RECOMPILE);

    IF @HotelID = 0 AND @IsLocked = 0
        INSERT INTO #Rows ([BookingID], [ArrivalDate], [DepartureDate], [Status])
        SELECT B.[BookingID], B.[ArrivalDate], B.[DepartureDate], B.[Status]
        FROM   [booking].[Bookings] AS B
        WHERE  B.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS R
                           WHERE  R.[BookingID] = B.[BookingID] AND R.[Active] = 1)
        AND   (@BookingID = 0 OR B.[BookingID] = @BookingID)
        AND   (@Voucher = '' OR B.[Voucher] LIKE @VoucherLike ESCAPE '\')
        AND   (@GuestName = N''
               OR B.[BookingID] IN (SELECT G.[BookingID] FROM [booking].[BookingGuests] AS G
                                    WHERE  G.[Active] = 1
                                    AND   (G.[LastName] LIKE @GuestLike ESCAPE N'\'
                                           OR G.[FirstName] LIKE @GuestLike ESCAPE N'\'
                                           OR CONCAT(G.[LastName], N' ', G.[FirstName]) LIKE @GuestLike ESCAPE N'\')))
        AND   (@ArrivalFrom IS NULL OR B.[ArrivalDate] >= @ArrivalFrom)
        AND   (@ArrivalTo IS NULL OR B.[ArrivalDate] <= @ArrivalTo)
        AND   (@DepartureFrom IS NULL OR B.[DepartureDate] >= @DepartureFrom)
        AND   (@DepartureTo IS NULL OR B.[DepartureDate] <= @DepartureTo)
        AND    @StayFrom IS NULL
        AND    @StayTo IS NULL
        AND   (@SoldFrom IS NULL OR B.[SoldDate] >= @SoldFrom)
        AND   (@SoldTo IS NULL OR B.[SoldDate] <= @SoldTo)
        AND   (@OperatorID = 0 OR B.[OperatorID] = @OperatorID)
        AND   (@CompanyID = 0 OR B.[CompanyID] = @CompanyID)
        AND   (@MarketID = 0 OR B.[MarketID] = @MarketID)
        AND   (@CountryID = 0 OR B.[CountryID] = @CountryID)
        AND   (@ServiceID = 0 OR B.[ServiceID] = @ServiceID)
        AND   (@ChannelID = 0 OR B.[ChannelID] = @ChannelID)
        AND   (@Status = 0 OR B.[Status] = @Status)
        OPTION (RECOMPILE);

    -- Önce sayfa seçilir; ad, tutar ve kişi yalnızca o satırlar için okunur.
    INSERT INTO #Page ([No], [BookingID], [BookingRoomID], [ArrivalDate], [DepartureDate], [Status], [TotalCount])
    SELECT X.[No], X.[BookingID], X.[BookingRoomID], X.[ArrivalDate], X.[DepartureDate], X.[Status], X.[TotalCount]
    FROM  (SELECT ROW_NUMBER() OVER (ORDER BY
                      CASE WHEN @Sort = 'Departure' THEN S.[DepartureDate] WHEN @Sort = 'Sold' THEN B.[SoldDate] END,
                      CASE WHEN @Sort = '-Departure' THEN S.[DepartureDate] WHEN @Sort = '-Sold' THEN B.[SoldDate]
                           WHEN @Sort = '-Arrival' THEN S.[ArrivalDate] END DESC,
                      CASE WHEN @Sort = 'Hotel' THEN H.[HotelCode] END,
                      CASE WHEN @Sort = '-Hotel' THEN H.[HotelCode] END DESC,
                      CASE WHEN @Sort = 'Voucher' THEN B.[Voucher] END,
                      CASE WHEN @Sort = '-Voucher' THEN B.[Voucher] END DESC,
                      CASE WHEN @Sort = 'Id' THEN S.[BookingID] END,
                      CASE WHEN @Sort = '-Id' THEN S.[BookingID] END DESC,
                      S.[ArrivalDate], S.[BookingID], S.[BookingRoomID]) AS [No],
                  S.[BookingID], S.[BookingRoomID], S.[ArrivalDate], S.[DepartureDate], S.[Status],
                  COUNT(*) OVER () AS [TotalCount]
           FROM   #Rows AS S
                  INNER JOIN [booking].[Bookings] AS B
                          ON B.[BookingID] = S.[BookingID]
                  LEFT JOIN [booking].[BookingRooms] AS R
                         ON R.[BookingRoomID] = S.[BookingRoomID]
                  LEFT JOIN [common].[Hotels] AS H
                         ON H.[HotelID] = R.[HotelID]) AS X
    WHERE  X.[No] >  @Skip
    AND    X.[No] <= @Skip + @Size
    OPTION (RECOMPILE);

    SELECT P.[BookingID], P.[BookingRoomID], B.[Voucher], B.[OperatorID], O.[OperatorCode], B.[CompanyID],
           Y.[CompanyCode], B.[SoldDate], P.[ArrivalDate], P.[DepartureDate], R.[Nights], R.[HotelID], H.[HotelCode],
           COALESCE(NULLIF(HN.TextUser, N''), HN.TextEN) AS [HotelName], R.[RoomID],
           COALESCE(NULLIF(KN.TextUser, N''), KN.TextEN) AS [RoomName], R.[BoardID], D.[CommonCode] AS [BoardCode],
           R.[Adult], R.[Child], R.[Infant], G.[GuestName], B.[MarketID], M.[GeographicCode] AS [MarketCode],
           B.[ServiceID], B.[ChannelID], P.[Status], B.[Status] AS [BookingStatus], B.[OptionUntil],
           ISNULL(R.[CancelledOn], B.[CancelledOn]) AS [CancelledOn], A.[SellingCurrencyID], A.[SellingAmount],
           A.[SellingEUR], IIF(@CanSeeBuying = 1, A.[BuyingCurrencyID], NULL) AS [BuyingCurrencyID],
           IIF(@CanSeeBuying = 1, A.[BuyingAmount], NULL) AS [BuyingAmount],
           IIF(@CanSeeBuying = 1, A.[BuyingEUR], NULL) AS [BuyingEUR],
           CONVERT(bit, ISNULL(A.[IsAccounted], 0)) AS [IsAccounted],
           CONVERT(bit, IIF(R.[LockedBy] IS NULL, 0, 1)) AS [IsLocked], CONVERT(bigint, B.[Version]) AS [RowVersion],
           B.[CreatedAt], B.[UpdatedAt], P.[TotalCount]
    FROM   #Page AS P
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = P.[BookingID]
           LEFT JOIN [booking].[BookingRooms] AS R
                  ON R.[BookingRoomID] = P.[BookingRoomID]
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = B.[OperatorID]
           LEFT JOIN [common].[Company] AS Y
                  ON Y.[CompanyID] = B.[CompanyID]
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = R.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [common].[Rooms] AS K
                  ON K.[RoomID] = R.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS KN
           LEFT JOIN [system].[Commons] AS D
                  ON D.[CommonID] = R.[BoardID]
           LEFT JOIN [system].[Geographics] AS M
                  ON M.[GeographicID] = B.[MarketID]
           -- Odanın ilk misafiri; odaya bağlı misafir yoksa rezervasyonunki.
           OUTER APPLY (SELECT TOP (1) TRIM(CONCAT(Z.[LastName], N' ', Z.[FirstName])) AS [GuestName]
                        FROM   [booking].[BookingGuests] AS Z
                               LEFT JOIN [booking].[BookingRoomGuests] AS L
                                      ON  L.[BookingGuestID] = Z.[BookingGuestID]
                                      AND L.[BookingRoomID] = P.[BookingRoomID]
                        WHERE  Z.[BookingID] = P.[BookingID]
                        AND    Z.[Active] = 1
                        ORDER BY IIF(L.[BookingGuestID] IS NULL, 1, 0), Z.[GuestNo]) AS G
           -- Tek satırda tek döviz: karışıksa döviz ve tutar boş kalır, EUR toplamı durur.
           OUTER APPLY (SELECT IIF(MIN(X.[Selling]) = MAX(X.[Selling]), MAX(X.[Selling]), NULL)
                                   AS [SellingCurrencyID],
                               IIF(MIN(X.[Selling]) = MAX(X.[Selling]), SUM(IIF(X.[TypeID] = 201, X.[Amount], NULL)),
                                   NULL) AS [SellingAmount],
                               IIF(MIN(X.[Buying]) = MAX(X.[Buying]), MAX(X.[Buying]), NULL) AS [BuyingCurrencyID],
                               IIF(MIN(X.[Buying]) = MAX(X.[Buying]), SUM(IIF(X.[TypeID] = 101, X.[Amount], NULL)),
                                   NULL) AS [BuyingAmount],
                               IIF(SUM(IIF(X.[TypeID] = 201 AND X.[AmountEUR] IS NULL, 1, 0)) = 0,
                                   SUM(IIF(X.[TypeID] = 201, X.[AmountEUR], NULL)), NULL) AS [SellingEUR],
                               IIF(SUM(IIF(X.[TypeID] = 101 AND X.[AmountEUR] IS NULL, 1, 0)) = 0,
                                   SUM(IIF(X.[TypeID] = 101, X.[AmountEUR], NULL)), NULL) AS [BuyingEUR],
                               MAX(IIF(X.[AccountingID] > 0, 1, 0)) AS [IsAccounted]
                        FROM  (SELECT T.[TypeID], T.[Amount], T.[AmountEUR], T.[AccountingID],
                                      IIF(T.[TypeID] = 201, T.[CurrencyID], NULL) AS [Selling],
                                      IIF(T.[TypeID] = 101, T.[CurrencyID], NULL) AS [Buying]
                               FROM   [booking].[BookingAmounts] AS T
                               WHERE  T.[BookingID] = P.[BookingID]
                               AND    ISNULL(T.[BookingRoomID], 0) = ISNULL(P.[BookingRoomID], 0)
                               AND    T.[Active] = 1) AS X) AS A
    ORDER BY P.[No];
END
GO

/* Rezervasyonun geçmişi, yeniden eskiye. [Details] = {"old":{...},"new":{...}}; misafir bilgisi yoktur. */
CREATE OR ALTER PROCEDURE [booking].[GetBookingChangesList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @BookingID int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [system].[RequireGrant] @UserId, 10294, 10444;

    SELECT C.[BookingChangeID], C.[BookingRoomID], C.[ChangeType], C.[ReasonID],
           COALESCE(NULLIF(T.TextUser, N''), T.TextEN) AS [ReasonName], C.[Notes], C.[Details], C.[ChangedBy],
           U.[FullName] AS [ChangedByName], C.[ChangedTerminal], C.[ChangedAt]
    FROM   [booking].[BookingChanges] AS C
           LEFT JOIN [system].[Captions] AS R
                  ON R.[CaptionID] = C.[ReasonID]
           OUTER APPLY [system].[CaptionTexts](R.[CaptionName], @Language) AS T
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = C.[ChangedBy]
    WHERE  C.[BookingID] = @BookingID
    ORDER BY C.[BookingChangeID] DESC;
END
GO

/* Rezervasyon kartı; tek satır, tek kolon: [Document]. Kayıt yoksa 404.
   @ApiKeyID doluysa anahtar kendi operatörünün kaydını okur: alış, not, kilit, kullanıcı ve terminal dönmez; giriş
   kapalıysa 422. */
CREATE OR ALTER PROCEDURE [booking].[GetBooking]
(
    @BookingID int,
    @Language  varchar(3) = 'EN',
    @UserId    int        = NULL,
    @ApiKeyID  int        = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @IsUser bit = IIF(@ApiKeyID IS NULL, 1, 0), @Document nvarchar(max);

    IF @IsUser = 1
    BEGIN
        EXECUTE [system].[RequireGrant] @UserId, 10294, 10444;
        IF NOT EXISTS (SELECT 1 FROM [booking].[Bookings] AS B
                       WHERE B.[BookingID] = @BookingID AND B.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'The booking was not found.';
    END
    ELSE
        EXECUTE [booking].[RequireBookingAccess] @UserId, @ApiKeyID, 10444, @BookingID;

    SET @Document =
       (SELECT B.[BookingID] AS [bookingID], CONVERT(bigint, B.[Version]) AS [rowVersion],
               B.[OperatorID] AS [operatorID],
               O.[OperatorCode] AS [operatorCode], B.[CompanyID] AS [companyID], Y.[CompanyName] AS [companyName],
               B.[AgentID] AS [agentID], B.[Voucher] AS [voucher], B.[SoldDate] AS [soldDate],
               B.[ArrivalDate] AS [arrivalDate], B.[DepartureDate] AS [departureDate], B.[MarketID] AS [marketID],
               M.[GeographicCode] AS [marketCode], B.[CountryID] AS [countryID], C.[GeographicCode] AS [countryCode],
               B.[ServiceID] AS [serviceID], COALESCE(NULLIF(SN.TextUser, N''), SN.TextEN) AS [serviceName],
               B.[ChannelID] AS [channelID], B.[Status] AS [status],
               CONVERT(varchar(19), B.[OptionUntil], 126) + 'Z' AS [optionUntil], B.[CancelledOn] AS [cancelledOn],
               CONVERT(varchar(19), B.[CreatedAt], 126) + 'Z' AS [createdAt],
               CONVERT(varchar(19), B.[UpdatedAt], 126) + 'Z' AS [updatedAt],
               IIF(@IsUser = 1, CU.[FullName], NULL) AS [createdByName],
               IIF(@IsUser = 1, UU.[FullName], NULL) AS [updatedByName],
               JSON_QUERY(ISNULL(
                 (SELECT R.[BookingRoomID] AS [bookingRoomID], R.[HotelID] AS [hotelID], H.[HotelCode] AS [hotelCode],
                         COALESCE(NULLIF(HN.TextUser, N''), HN.TextEN) AS [hotelName], R.[RoomID] AS [roomID],
                         COALESCE(NULLIF(KN.TextUser, N''), KN.TextEN) AS [roomName], R.[BoardID] AS [boardID],
                         D.[CommonCode] AS [boardCode], V.[ContractID] AS [saleContractID],
                         V.[RevisionNo] AS [saleRevisionNo], R.[SoldDate] AS [soldDate],
                         R.[ArrivalDate] AS [arrivalDate], R.[DepartureDate] AS [departureDate],
                         R.[Nights] AS [nights], R.[Adult] AS [adult], R.[Child] AS [child], R.[Infant] AS [infant],
                         R.[AdultAges] AS [adultAges], R.[ChildAges] AS [childAges], R.[IsHoneymoon] AS [isHoneymoon],
                         IIF(@IsUser = 1, R.[IsCompanyCard], NULL) AS [isCompanyCard],
                         IIF(@IsUser = 1, R.[IsExpedient], NULL) AS [isExpedient],
                         R.[IsDirectPayment] AS [isDirectPayment],
                         IIF(@IsUser = 1, R.[IsSpecialPrice], NULL) AS [isSpecialPrice],
                         IIF(@IsUser = 1, R.[SpecialID], NULL) AS [specialID],
                         IIF(@IsUser = 1, R.[InvoicingID], NULL) AS [invoicingID], R.[Status] AS [status],
                         R.[CancelledOn] AS [cancelledOn],
                         IIF(@IsUser = 1, R.[LockedBy], NULL) AS [lockedBy],
                         IIF(@IsUser = 1, LU.[FullName], NULL) AS [lockedByName],
                         IIF(@IsUser = 1, CONVERT(varchar(19), R.[LockedAt], 126) + 'Z', NULL) AS [lockedAt],
                         IIF(@IsUser = 1, NULLIF(R.[LockNotes], N''), NULL) AS [lockNotes],
                         JSON_QUERY(ISNULL(
                           (SELECT CONCAT(N'[', STRING_AGG(CONVERT(nvarchar(max), G.[GuestNo]), N',')
                                                    WITHIN GROUP (ORDER BY G.[GuestNo]), N']')
                            FROM   [booking].[BookingRoomGuests] AS L
                                   INNER JOIN [booking].[BookingGuests] AS G
                                           ON  G.[BookingGuestID] = L.[BookingGuestID]
                                           AND G.[Active] = 1
                            WHERE  L.[BookingRoomID] = R.[BookingRoomID]), N'[]')) AS [guestNos],
                         -- Yazılan tipi fiyattaki yerine uymayan misafirler (130 RoomGuestTypes)
                         JSON_QUERY(ISNULL(
                           (SELECT CONCAT(N'[', STRING_AGG(CONVERT(nvarchar(max), T.[GuestNo]), N',')
                                                    WITHIN GROUP (ORDER BY T.[GuestNo]), N']')
                            FROM   [booking].[RoomGuestTypes](R.[BookingRoomID]) AS T
                            WHERE  T.[IsDifferent] = 1), N'[]')) AS [guestTypeDiffers],
                         JSON_QUERY(ISNULL(
                           (SELECT A.[TypeID] AS [typeID], A.[CurrencyID] AS [currencyID],
                                   F.[FinancialCode] AS [currency], A.[Amount] AS [amount],
                                   A.[NetAmount] AS [netAmount], A.[VATAmount] AS [vatAmount],
                                   A.[StayTaxAmount] AS [stayTaxAmount],
                                   IIF(@IsUser = 1, A.[RateDate], NULL) AS [rateDate],
                                   IIF(@IsUser = 1, A.[AmountEUR], NULL) AS [amountEUR],
                                   IIF(@IsUser = 1, IIF(A.[AccountingID] > 0, 1, 0), NULL) AS [isAccounted]
                            FROM   [booking].[BookingAmounts] AS A
                                   LEFT JOIN [system].[Financials] AS F
                                          ON F.[FinancialID] = A.[CurrencyID]
                            WHERE  A.[BookingRoomID] = R.[BookingRoomID]
                            AND    A.[Active] = 1
                            AND   (@IsUser = 1 OR A.[TypeID] IN (201, 999))
                            ORDER BY A.[TypeID], A.[LineNo], A.[BookingAmountID]
                            FOR JSON PATH), N'[]')) AS [amounts],
                         JSON_QUERY(ISNULL(
                           (SELECT N.[StayDate] AS [stayDate], N.[SellingCurrencyID] AS [sellingCurrencyID],
                                   N.[SellingAmount] AS [sellingAmount],
                                   IIF(@IsUser = 1, N.[BuyingCurrencyID], NULL) AS [buyingCurrencyID],
                                   IIF(@IsUser = 1, N.[BuyingAmount], NULL) AS [buyingAmount]
                            FROM   [booking].[BookingRoomNights] AS N
                            WHERE  N.[BookingRoomID] = R.[BookingRoomID]
                            ORDER BY N.[StayDate]
                            FOR JSON PATH), N'[]')) AS [roomNights],
                         JSON_QUERY(ISNULL(
                           (SELECT T.[TypeID] AS [typeID], T.[ActionID] AS [actionID], T.[StepNo] AS [stepNo],
                                   T.[CategoryID] AS [categoryID], T.[AmountTypeID] AS [amountTypeID],
                                   T.[AffectingID] AS [affectingID], T.[Amount] AS [amount],
                                   T.[ChildAmount] AS [childAmount], T.[Nights] AS [nights],
                                   T.[DateFrom] AS [dateFrom], T.[DateTo] AS [dateTo]
                            FROM   [booking].[BookingRoomActions] AS T
                            WHERE  T.[BookingRoomID] = R.[BookingRoomID]
                            AND   (@IsUser = 1 OR T.[TypeID] = 201)
                            ORDER BY T.[TypeID], T.[StepNo], T.[ActionID]
                            FOR JSON PATH), N'[]')) AS [actions],
                         JSON_QUERY(ISNULL(
                           (SELECT P.[KindID] AS [kindID], P.[TypeID] AS [typeID], P.[DaysBefore] AS [daysBefore],
                                   P.[DateFrom] AS [dateFrom], P.[Nights] AS [nights], P.[CurrencyID] AS [currencyID],
                                   P.[Amount] AS [amount], IIF(@IsUser = 1, P.[IsManual], NULL) AS [isManual],
                                   P.[IsOneWayTransfer] AS [isOneWayTransfer],
                                   IIF(@IsUser = 1, NULLIF(P.[Notes], N''), NULL) AS [notes]
                            FROM   [booking].[BookingPenalties] AS P
                            WHERE  P.[BookingRoomID] = R.[BookingRoomID]
                            AND    P.[Active] = 1
                            AND   (@IsUser = 1 OR P.[TypeID] = 201)
                            ORDER BY P.[KindID], P.[TypeID]
                            FOR JSON PATH), N'[]')) AS [penalties]
                  FROM   [booking].[BookingRooms] AS R
                         INNER JOIN [common].[Hotels] AS H
                                 ON H.[HotelID] = R.[HotelID]
                         OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
                         LEFT JOIN [common].[Rooms] AS K
                                ON K.[RoomID] = R.[RoomID]
                         OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS KN
                         LEFT JOIN [system].[Commons] AS D
                                ON D.[CommonID] = R.[BoardID]
                         LEFT JOIN [contract].[ContractRevisions] AS V
                                ON V.[RevisionID] = R.[RevisionID]
                         LEFT JOIN [system].[Users] AS LU
                                ON LU.[UsersID] = R.[LockedBy]
                  WHERE  R.[BookingID] = B.[BookingID]
                  AND    R.[Active] = 1
                  ORDER BY R.[ArrivalDate], R.[BookingRoomID]
                  FOR JSON PATH), N'[]')) AS [rooms],
               JSON_QUERY(ISNULL(
                 (SELECT A.[TypeID] AS [typeID], A.[ReferenceID] AS [referenceID], A.[CurrencyID] AS [currencyID],
                         F.[FinancialCode] AS [currency], A.[Amount] AS [amount],
                         IIF(@IsUser = 1, A.[AmountEUR], NULL) AS [amountEUR],
                         IIF(@IsUser = 1, IIF(A.[AccountingID] > 0, 1, 0), NULL) AS [isAccounted]
                  FROM   [booking].[BookingAmounts] AS A
                         LEFT JOIN [system].[Financials] AS F
                                ON F.[FinancialID] = A.[CurrencyID]
                  WHERE  A.[BookingID] = B.[BookingID]
                  AND    A.[BookingRoomID] IS NULL
                  AND    A.[Active] = 1
                  AND   (@IsUser = 1 OR A.[TypeID] IN (201, 999))
                  ORDER BY A.[TypeID], A.[LineNo], A.[BookingAmountID]
                  FOR JSON PATH), N'[]')) AS [amounts],
               JSON_QUERY(ISNULL(
                 (SELECT G.[GuestNo] AS [guestNo], G.[GuestType] AS [guestType], G.[TitleID] AS [titleID],
                         G.[FirstName] AS [firstName], G.[LastName] AS [lastName], X.[Age] AS [age]
                  FROM   [booking].[BookingGuests] AS G
                         CROSS APPLY [booking].[StayAge](G.[BirthDate], G.[Age], B.[ArrivalDate]) AS X
                  WHERE  G.[BookingID] = B.[BookingID]
                  AND    G.[Active] = 1
                  ORDER BY G.[GuestNo]
                  FOR JSON PATH), N'[]')) AS [guestNames],
               JSON_QUERY(ISNULL(
                 (SELECT F.[BookingFlightID] AS [bookingFlightID], F.[Direction] AS [direction],
                         F.[FlightDate] AS [flightDate], F.[FlightCode] AS [flightCode], F.[PortFrom] AS [portFrom],
                         F.[PortTo] AS [portTo], CONVERT(varchar(5), F.[TakeOff], 108) AS [takeOff],
                         CONVERT(varchar(5), F.[Landing], 108) AS [landing], F.[IsNextDay] AS [isNextDay],
                         F.[Status] AS [status],
                         JSON_QUERY(ISNULL(
                           (SELECT CONCAT(N'[', STRING_AGG(CONVERT(nvarchar(max), G.[GuestNo]), N',')
                                                    WITHIN GROUP (ORDER BY G.[GuestNo]), N']')
                            FROM   [booking].[BookingFlightGuests] AS L
                                   INNER JOIN [booking].[BookingGuests] AS G
                                           ON  G.[BookingGuestID] = L.[BookingGuestID]
                                           AND G.[Active] = 1
                            WHERE  L.[BookingFlightID] = F.[BookingFlightID]
                            AND    L.[Status] = 1), N'[]')) AS [guestNos]
                  FROM   [booking].[BookingFlights] AS F
                  WHERE  F.[BookingID] = B.[BookingID]
                  AND    F.[Active] = 1
                  ORDER BY F.[Direction], F.[FlightDate], F.[BookingFlightID]
                  FOR JSON PATH), N'[]')) AS [flights]
        FROM   [booking].[Bookings] AS B
               LEFT JOIN [common].[Operators] AS O
                      ON O.[OperatorID] = B.[OperatorID]
               LEFT JOIN [common].[Company] AS Y
                      ON Y.[CompanyID] = B.[CompanyID]
               LEFT JOIN [system].[Geographics] AS M
                      ON M.[GeographicID] = B.[MarketID]
               LEFT JOIN [system].[Geographics] AS C
                      ON C.[GeographicID] = B.[CountryID]
               LEFT JOIN [system].[Commons] AS S
                      ON S.[CommonID] = B.[ServiceID]
               OUTER APPLY [system].[CaptionTexts](S.[CommonName], @Language) AS SN
               LEFT JOIN [system].[Users] AS CU
                      ON CU.[UsersID] = B.[CreatedBy]
               LEFT JOIN [system].[Users] AS UU
                      ON UU.[UsersID] = B.[UpdatedBy]
        WHERE  B.[BookingID] = @BookingID
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    SELECT @Document AS [Document];
END
GO

/* Misafirlerin bütün bilgileri ([Document]: {"bookingID":..,"rowVersion":..,"guests":[...]}). [guests] değiştirilip
   SaveBooking belgesine konabilir. Her okuma [BookingGuestReads]'e yazılır; yazılamazsa bilgi verilmez. */
CREATE OR ALTER PROCEDURE [booking].[GetBookingGuests]
(
    @BookingID    int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    EXECUTE [system].[RequireGrant] @UserId, 10294, 10442;

    INSERT INTO [booking].[BookingGuestReads] ([BookingID], [ReadBy], [ReadTerminal])
    SELECT B.[BookingID], @UserId, @UserTerminal
    FROM   [booking].[Bookings] AS B
    WHERE  B.[BookingID] = @BookingID
    AND    B.[Active] = 1;

    IF @@ROWCOUNT = 0
        EXECUTE [system].[RaiseError] 404, 0, N'The booking was not found.';

    DECLARE @Document nvarchar(max) =
       (SELECT B.[BookingID] AS [bookingID], CONVERT(bigint, B.[Version]) AS [rowVersion],
               JSON_QUERY(ISNULL(
                 (SELECT G.[GuestNo] AS [guestNo], G.[GuestType] AS [guestType], G.[TitleID] AS [titleID],
                         G.[NationalityID] AS [nationalityID], G.[FirstName] AS [firstName],
                         G.[LastName] AS [lastName], G.[BirthDate] AS [birthDate], G.[Age] AS [age],
                         G.[Passport] AS [passport], G.[Email] AS [email], G.[Phone] AS [phone]
                  FROM   [booking].[BookingGuests] AS G
                  WHERE  G.[BookingID] = B.[BookingID]
                  AND    G.[Active] = 1
                  ORDER BY G.[GuestNo]
                  FOR JSON PATH), N'[]')) AS [guests]
        FROM   [booking].[Bookings] AS B
        WHERE  B.[BookingID] = @BookingID
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    SELECT @Document AS [Document];
END
GO

/* Elle kilit (eski books.Locks, tür 101). @BookingRoomIDs NULL: koyarken iptal edilmemiş, kaldırırken bütün odalar;
   doluysa virgüllü oda listesi. Koymak Update, başkasının kilidini kaldırmak Supervisor yetkisi ister.
   Muhasebeleşmiş oda kilitlenemez (zaten değişmez). Zaten kilitli odanın kilidi ve sahibi değişmez.
   Rezervasyonun sürümü ilerler: açık kartlar yenilenmeden kaydedilemez. @RowVersion NULL ise denetlenmez (liste). */
CREATE OR ALTER PROCEDURE [booking].[SetBookingLock]
(
    @BookingID      int,
    @RowVersion     bigint        = NULL,
    @BookingRoomIDs varchar(max)  = NULL,
    @IsLocked       bit,
    @Notes          nvarchar(400) = N'',
    @UserId         int,
    @UserTerminal   varchar(60),
    @IsQuiet        bit           = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @Version bigint;
    DECLARE @Rooms TABLE ([BookingRoomID] int NOT NULL PRIMARY KEY, [LockedBy] int NULL, [Status] tinyint NOT NULL);

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, NULL, 10442, @BookingID;

        SET @Notes = ISNULL(TRIM(@Notes), N'');
        IF @IsLocked IS NULL
            EXECUTE [system].[RaiseError] 400, 0, N'Say whether the rooms are locked or unlocked.';

        BEGIN TRANSACTION;

        SELECT @Version = CONVERT(bigint, B.[Version])
        FROM   [booking].[Bookings] AS B WITH (UPDLOCK, ROWLOCK)
        WHERE  B.[BookingID] = @BookingID;

        IF ISNULL(@RowVersion, @Version) <> @Version
            EXECUTE [system].[RaiseError] 409, 0, N'The booking was changed by another user. Please refresh it.';

        INSERT INTO @Rooms ([BookingRoomID], [LockedBy], [Status])
        SELECT R.[BookingRoomID], R.[LockedBy], R.[Status]
        FROM   [booking].[BookingRooms] AS R
        WHERE  R.[BookingID] = @BookingID
        AND    R.[Active] = 1
        AND   (@BookingRoomIDs IS NOT NULL OR @IsLocked = 0 OR R.[Status] <> 3)
        AND   (@BookingRoomIDs IS NULL
               OR R.[BookingRoomID] IN (SELECT TRY_CONVERT(int, V.[value])
                                         FROM   STRING_SPLIT(@BookingRoomIDs, ',') AS V));

        IF NOT EXISTS (SELECT 1 FROM @Rooms)
           OR (@BookingRoomIDs IS NOT NULL
               AND (SELECT COUNT(*) FROM @Rooms)
                   <> (SELECT COUNT(DISTINCT TRIM(V.[value])) FROM STRING_SPLIT(@BookingRoomIDs, ',') AS V))
            EXECUTE [system].[RaiseError] 422, 0, N'The room is not in this booking.';

        IF @IsLocked = 1 AND EXISTS (SELECT 1 FROM @Rooms AS S WHERE S.[Status] = 3)
            EXECUTE [system].[RaiseError] 422, 0, N'A cancelled room cannot be locked.';

        -- İstenen durumda olan oda işleme girmez.
        DELETE FROM @Rooms WHERE IIF([LockedBy] IS NULL, 0, 1) = @IsLocked;

        IF @IsLocked = 1 AND EXISTS (SELECT 1
                                     FROM   @Rooms AS S
                                            INNER JOIN [booking].[BookingAmounts] AS A
                                                    ON A.[BookingRoomID] = S.[BookingRoomID]
                                     WHERE  A.[Active] = 1
                                     AND    A.[AccountingID] > 0)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The room has been transferred to accounting; it cannot be changed anyway.';

        IF @IsLocked = 0 AND EXISTS (SELECT 1 FROM @Rooms AS S WHERE S.[LockedBy] <> @UserId)
        BEGIN
            BEGIN TRY
                EXECUTE [system].[RequireGrant] @UserId, 10294, 10440;
            END TRY
            BEGIN CATCH
                IF ERROR_NUMBER() <> 50403
                    THROW;
                EXECUTE [system].[RaiseError] 403, 0,
                    N'Only the user who locked the room or a supervisor can unlock it.';
            END CATCH;
        END;

        IF EXISTS (SELECT 1 FROM @Rooms)
        BEGIN
            UPDATE R
            SET    [LockedBy] = IIF(@IsLocked = 1, @UserId, NULL), [LockedAt] = IIF(@IsLocked = 1, @Now, NULL),
                   [LockNotes] = IIF(@IsLocked = 1, @Notes, N''), [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            FROM   @Rooms AS S
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON R.[BookingRoomID] = S.[BookingRoomID];

            UPDATE [booking].[Bookings]
            SET    [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            WHERE  [BookingID] = @BookingID;

            INSERT INTO [booking].[BookingChanges] ([BookingID], [BookingRoomID], [ChangeType], [Notes], [ChangedBy],
                                                    [ChangedTerminal])
            SELECT @BookingID, S.[BookingRoomID], IIF(@IsLocked = 1, 'Locked', 'Unlocked'), @Notes, @UserId,
                   @UserTerminal
            FROM   @Rooms AS S;
        END;

        IF @IsQuiet = 0
            SELECT B.[BookingID], B.[Status], CONVERT(bigint, B.[Version]) AS [RowVersion],
                   (SELECT COUNT(*) FROM @Rooms) AS [Rooms], 1 AS [RequestResult]
            FROM   [booking].[Bookings] AS B
            WHERE  B.[BookingID] = @BookingID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (1205, 13535)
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

/* Eski elle kilitleri odalara yazar. Geçişte, son [ImportOldBookings]'ten sonra ve giriş açılmadan çalıştırılır;
   yinelenebilir, eskide kaldırılmış kilidi de kaldırır. "Kullanımda" kilidi (201) alınmaz. Eski kilit satırı otel
   satırı başınadır (DetailID = BookingRoomID). Eski sisteme hiçbir şey yazmaz.
   @Apply 0: deneme; sayar, yazmaz. Sonuçlar:
     1) oda sayısı: Locked, Unlocked, Unchanged ve bu sistemde etkin odası olmayan (Skipped)
     2) Skipped odalar, nedeniyle:
          OldRoomMissing     eski oda satırı yok          OldRoomInactive  eski oda satırı silinmiş
          OldBookingInactive eski rezervasyon silinmiş    BookingNotImported, RoomNotImported  aktarım almadı (nedeni
          128'in 2. sonucunda)                            RoomInactive  aktarılmış, sonra silinmiş */
CREATE OR ALTER PROCEDURE [booking].[ImportBookingLocks]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @Skipped int;

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Bookings are entered here; the old locks cannot be imported anymore.';

    CREATE TABLE #OldLocks ([BookingRoomID] int NOT NULL PRIMARY KEY, [OldBookingID] int NULL,
                            [LockedBy] int NOT NULL, [LockedAt] datetime2(0) NOT NULL,
                            [LockNotes] nvarchar(400) NOT NULL);
    CREATE TABLE #Changes ([BookingRoomID] int NOT NULL PRIMARY KEY, [LockedBy] int NULL,
                           [LockedAt] datetime2(0) NULL, [LockNotes] nvarchar(400) NOT NULL);

    BEGIN TRY
        INSERT INTO #OldLocks ([BookingRoomID], [OldBookingID], [LockedBy], [LockedAt], [LockNotes])
        SELECT X.[DetailID], X.[BookingID], X.[UserID], X.[LockedAt], X.[Remarks]
        FROM  (SELECT L.[DetailID], L.[BookingID], L.[UserID],
                      CONVERT(datetime2(0), L.[UserDate] AT TIME ZONE 'Turkey Standard Time' AT TIME ZONE 'UTC')
                          AS [LockedAt],
                      ISNULL(TRIM(L.[Remarks]), N'') COLLATE DATABASE_DEFAULT AS [Remarks],
                      ROW_NUMBER() OVER (PARTITION BY L.[DetailID] ORDER BY L.[UserDate] DESC, L.[LockID] DESC)
                          AS [No]
               FROM   [HAPPYBOOKS].[books].[Locks] AS L
               WHERE  L.[LockType] = 101
               AND    L.[LockStatus] = 1
               AND    L.[DetailID] > 0) AS X
        WHERE  X.[No] = 1;

        SET @Skipped = (SELECT COUNT(*) FROM #OldLocks AS L
                        WHERE NOT EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS R
                                          WHERE R.[BookingRoomID] = L.[BookingRoomID] AND R.[Active] = 1));

        INSERT INTO #Changes ([BookingRoomID], [LockedBy], [LockedAt], [LockNotes])
        SELECT R.[BookingRoomID], L.[LockedBy], L.[LockedAt], ISNULL(L.[LockNotes], N'')
        FROM   [booking].[BookingRooms] AS R
               LEFT JOIN #OldLocks AS L
                      ON L.[BookingRoomID] = R.[BookingRoomID]
        WHERE  R.[Active] = 1
        AND   (L.[BookingRoomID] IS NOT NULL OR R.[LockedBy] IS NOT NULL)
        AND    EXISTS (SELECT R.[LockedBy], R.[LockedAt], R.[LockNotes]
                       EXCEPT
                       SELECT L.[LockedBy], L.[LockedAt], ISNULL(L.[LockNotes], N''));

        IF @Apply = 1
            UPDATE R
            SET    [LockedBy] = C.[LockedBy], [LockedAt] = C.[LockedAt], [LockNotes] = C.[LockNotes],
                   [UpdatedBy] = NULL, [UpdatedTerminal] = 'HVIMPORT', [UpdatedAt] = @Now
            FROM   #Changes AS C
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON R.[BookingRoomID] = C.[BookingRoomID];

        SELECT (SELECT COUNT(*) FROM #Changes AS C WHERE C.[LockedBy] IS NOT NULL) AS [Locked],
               (SELECT COUNT(*) FROM #Changes AS C WHERE C.[LockedBy] IS NULL) AS [Unlocked],
               (SELECT COUNT(*) FROM #OldLocks) - @Skipped
                   - (SELECT COUNT(*) FROM #Changes AS C WHERE C.[LockedBy] IS NOT NULL) AS [Unchanged],
               @Skipped AS [Skipped], @Apply AS [IsApplied];

        SELECT L.[BookingRoomID], ISNULL(H.[BookingID], L.[OldBookingID]) AS [BookingID], H.[ArrivalDate],
               H.[Status] AS [OldStatus], L.[LockedBy], L.[LockedAt],
               CASE WHEN H.[HotelsID] IS NULL THEN 'OldRoomMissing'
                    WHEN H.[IsActive] <> 1 THEN 'OldRoomInactive'
                    WHEN ISNULL(O.[IsActive], 0) <> 1 THEN 'OldBookingInactive'
                    WHEN B.[BookingID] IS NULL THEN 'BookingNotImported'
                    WHEN R.[BookingRoomID] IS NULL THEN 'RoomNotImported'
                    ELSE 'RoomInactive' END AS [Reason]
        FROM   #OldLocks AS L
               LEFT JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                      ON H.[HotelsID] = L.[BookingRoomID]
               LEFT JOIN [HAPPYBOOKS].[books].[Bookings] AS O
                      ON O.[BookingID] = H.[BookingID]
               LEFT JOIN [booking].[Bookings] AS B
                      ON B.[BookingID] = H.[BookingID]
               LEFT JOIN [booking].[BookingRooms] AS R
                      ON R.[BookingRoomID] = L.[BookingRoomID]
        WHERE  R.[BookingRoomID] IS NULL
        OR     R.[Active] <> 1
        ORDER BY [Reason], L.[BookingRoomID];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* Gece denetiminin otelleri: servis her biri için [CompareAllotments]'ı ayrı çağırır (kısa komutlar; servis dururken
   sıradaki otelden önce kesilir). Giriş kapalıyken boş döner: Sold o sırada kontrat aktarımınındır (108). */
CREATE OR ALTER PROCEDURE [booking].[GetAuditHotels]
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    SELECT X.[HotelID]
    FROM  (SELECT A.[HotelID]
           FROM   [contract].[Allotments] AS A
           WHERE  A.[StayDate] >= @Today
           UNION
           SELECT R.[HotelID]
           FROM   [booking].[BookingRooms] AS R
           WHERE  R.[DepartureDate] > @Today) AS X
    WHERE  EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
    ORDER BY X.[HotelID];
END
GO
