/* ============================================================================
   HappyVerse - SQL kabul testi T047: rezervasyon okuma yordamları ve elle kilit (Sql\131, Sql\130)
   Kalıcı değişiklik bırakmaz: her deneme transaction içinde yapılır ve ROLLBACK ile geri alınır. Giriş
   ('BookingEntryOpen') yalnızca o transaction içinde açılır. Rezervasyonu test kendisi yazar (2036); gerçek kayda
   dokunmaz. Yalnızca kullanılan sıra numaraları ilerler.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T047_booking_service.sql
   Kapsam:
     - Liste   : süzgeçler, sayfa, odasız kayıt, alış yetkisi; süzgeçsiz istek reddedilir
     - Kart    : odalar, tutarlar, misafir adları; doğum tarihi ve pasaport yoktur; API anahtarı alışı ve kilidi görmez
     - Misafir : bütün bilgiler Update ister; okuyan günlüğe yazılır
     - Kilit   : kilitli oda değişmez, iptal edilmez, geri açılmaz, no-show olmaz; kaldırma yetkisi; eski sürüm 409
     - Giriş kapalıyken okuma çalışır, kilit 422 döner
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 10000;
GO

DROP TABLE IF EXISTS #Ctx, #List, #Doc;
DROP PROCEDURE IF EXISTS #Setup, #Check, #Try, #Grant, #GetList;
GO
EXECUTE sys.sp_set_session_context N'T047', 0;
CREATE TABLE #Ctx ([BookingID] int, [RoomA] int, [RoomB] int, [TransferID] int, [HotelID] int, [OperatorID] int,
                   [SuperID] int, [UserID] int, [ApiKeyID] int, [OtherKeyID] int, [Version] bigint);
CREATE TABLE #Doc ([Document] nvarchar(max));
CREATE TABLE #List
(
    [BookingID] int, [BookingRoomID] int, [Voucher] varchar(40), [OperatorID] int, [OperatorCode] varchar(60),
    [CompanyID] int, [CompanyCode] varchar(60), [SoldDate] date, [ArrivalDate] date, [DepartureDate] date,
    [Nights] int, [HotelID] int, [HotelCode] varchar(60), [HotelName] nvarchar(max), [RoomID] int,
    [RoomName] nvarchar(max), [BoardID] int, [BoardCode] varchar(60), [Adult] int, [Child] int, [Infant] int,
    [GuestName] nvarchar(200), [MarketID] int, [MarketCode] varchar(60), [ServiceID] int, [ChannelID] int,
    [Status] int, [BookingStatus] int, [OptionUntil] datetime2(0), [CancelledOn] date, [SellingCurrencyID] int,
    [SellingAmount] decimal(17, 4), [SellingEUR] decimal(17, 4), [BuyingCurrencyID] int,
    [BuyingAmount] decimal(17, 4), [BuyingEUR] decimal(17, 4), [IsAccounted] bit, [IsLocked] bit, [RowVersion] bigint,
    [CreatedAt] datetime2(0), [UpdatedAt] datetime2(0), [TotalCount] int
);
GO
CREATE PROCEDURE #Check (@Test nvarchar(200), @Expected nvarchar(400), @Actual nvarchar(400))
AS
BEGIN
    -- Sonuçlar oturum bağlamında durur: ROLLBACK tabloyu silerdi.
    DECLARE @No int = ISNULL(TRY_CONVERT(int, SESSION_CONTEXT(N'T047')), 0) + 1;
    DECLARE @Key sysname = CONCAT(N'T047.', @No);
    DECLARE @Value nvarchar(1200) = (SELECT @Test AS [Test], ISNULL(@Expected, N'') AS [Expected],
                                            ISNULL(@Actual, N'(null)') AS [Actual] FOR JSON PATH,
                                            WITHOUT_ARRAY_WRAPPER);
    EXECUTE sys.sp_set_session_context @Key, @Value;
    EXECUTE sys.sp_set_session_context N'T047', @No;
END
GO
/* İki odalı rezervasyon (alış 100, satış 120 EUR; 01-04.06.2036) ve odasız ikinci bir rezervasyon */
CREATE PROCEDURE #Setup
AS
BEGIN
    DECLARE @HotelID int, @RoomID int, @OperatorID int, @OtherID int, @Super int, @User int, @Geo int;
    DECLARE @B int = NEXT VALUE FOR [booking].[BookingID];
    DECLARE @T int = NEXT VALUE FOR [booking].[BookingID];
    DECLARE @A1 int = NEXT VALUE FOR [booking].[BookingRoomID];
    DECLARE @A2 int = NEXT VALUE FOR [booking].[BookingRoomID];
    DECLARE @G1 int = NEXT VALUE FOR [booking].[BookingGuestID];
    DECLARE @G2 int = NEXT VALUE FOR [booking].[BookingGuestID];

    DELETE FROM #Ctx;
    SELECT TOP (1) @HotelID = R.[HotelID], @RoomID = R.[RoomID]
    FROM   [common].[Rooms] AS R INNER JOIN [common].[Hotels] AS H ON H.[HotelID] = R.[HotelID]
    WHERE  R.[Active] = 1 ORDER BY R.[RoomID];
    SELECT @OperatorID = MIN(O.[OperatorID]), @OtherID = MAX(O.[OperatorID]) FROM [common].[Operators] AS O
    WHERE  O.[Active] = 1;
    -- Uydurma kullanıcılar: gerçek kullanıcının ve profilin yetki satırlarına dokunulmaz. -1 numaralı profil yoktur.
    SELECT @Super = MAX(U.[UsersID]) + 1, @User = MAX(U.[UsersID]) + 2 FROM [system].[Users] AS U;
    INSERT INTO [system].[Users] ([UsersID], [FirstName], [LastName], [FullName], [LoginName], [ProfileID])
    VALUES (@Super, N'T047', N'SUPER', N'T047 SUPER', N't047-super@test.invalid', [system].[SuperProfileID]()),
           (@User, N'T047', N'USER', N'T047 USER', N't047-user@test.invalid', -1);
    SET @Geo = (SELECT MIN([GeographicID]) FROM [system].[Geographics]);

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingEntryOpen';

    INSERT INTO [booking].[Bookings] ([BookingID], [OperatorID], [Voucher], [SoldDate], [ArrivalDate], [DepartureDate],
                                      [MarketID], [CountryID], [ServiceID], [Status])
    VALUES (@B, @OperatorID, 'T047-VOUCHER', '20260601', '20360601', '20360604', @Geo, @Geo, 100541, 1),
           (@T, @OperatorID, 'T047-TRANSFER', '20260602', '20360602', '20360602', @Geo, @Geo, 100541, 1);
    INSERT INTO [booking].[BookingRooms] ([BookingRoomID], [BookingID], [HotelID], [RoomID], [BoardID], [SoldDate],
                                          [ArrivalDate], [DepartureDate], [Adult], [AdultAges], [ChildAges])
    VALUES (@A1, @B, @HotelID, @RoomID, 100500, '20260601', '20360601', '20360604', 1, NULL, NULL),
           (@A2, @B, @HotelID, @RoomID, 100500, '20260601', '20360601', '20360604', 1, NULL, NULL);
    INSERT INTO [booking].[BookingRoomNights] ([BookingRoomID], [StayDate], [BuyingCurrencyID], [BuyingAmount],
                                               [SellingCurrencyID], [SellingAmount])
    SELECT R.[ID], DATEADD(DAY, D.[No], CONVERT(date, '20360601')), 30059, 100, 30059, 120
    FROM  (VALUES (@A1), (@A2)) AS R ([ID]) CROSS JOIN (VALUES (0), (1), (2)) AS D ([No]);
    INSERT INTO [booking].[BookingAmounts] ([BookingID], [BookingRoomID], [TypeID], [CurrencyID], [Amount])
    SELECT @B, R.[ID], V.[TypeID], 30059, V.[Amount]
    FROM  (VALUES (@A1), (@A2)) AS R ([ID]) CROSS JOIN (VALUES (101, 300), (201, 360)) AS V ([TypeID], [Amount]);
    INSERT INTO [booking].[BookingGuests] ([BookingGuestID], [BookingID], [GuestNo], [FirstName], [LastName],
                                           [BirthDate], [Passport], [Phone])
    VALUES (@G1, @B, 1, N'Test', N'T047ONE', '19900101', 'T047-PASS1', 'T047-PHONE'),
           (@G2, @B, 2, N'Test', N'T047TWO', '19910101', 'T047-PASS2', '');
    INSERT INTO [booking].[BookingRoomGuests] ([BookingRoomID], [BookingGuestID]) VALUES (@A1, @G1), (@A2, @G2);

    INSERT INTO [auth].[ApiKey] ([OperatorID], [KeyName], [KeyHint], [KeyHash], [PerMinute], [CreatedBy])
    VALUES (@OperatorID, N'T047-A', 'T047', REPLICATE('A', 60) + 'T47A', 1, N'T047'),
           (@OtherID, N'T047-B', 'T047', REPLICATE('B', 60) + 'T47B', 1, N'T047');

    INSERT INTO #Ctx
    SELECT @B, @A1, @A2, @T, @HotelID, @OperatorID, @Super, @User,
           (SELECT K.[ApiKeyID] FROM [auth].[ApiKey] AS K WHERE K.[KeyName] = N'T047-A' AND K.[KeyHint] = 'T047'),
           (SELECT K.[ApiKeyID] FROM [auth].[ApiKey] AS K WHERE K.[KeyName] = N'T047-B' AND K.[KeyHint] = 'T047'),
           (SELECT CONVERT(bigint, B.[Version]) FROM [booking].[Bookings] AS B WHERE B.[BookingID] = @B);
END
GO
/* Sınırlı kullanıcının formdaki seviyesi; 0: yetkisiz */
CREATE PROCEDURE #Grant (@Form int, @Level int)
AS
BEGIN
    DECLARE @User int = (SELECT [UserID] FROM #Ctx);
    UPDATE [system].[UsersGrants] SET [Active] = 9 WHERE [Form] = @Form AND [Type] = 1031 AND [User] = @User;
    IF @Level > 0
        INSERT INTO [system].[UsersGrants] ([Type], [User], [Form], [SysType], [Grants], [Status], [Active])
        VALUES (1031, @User, @Form, 1013, @Level, 1, 1);
END
GO
/* @Call bir EXECUTE metnidir; {b} rezervasyon, {a} ve {c} odalar, {s} tam yetkili, {u} sınırlı kullanıcı, {v} güncel
   sürüm, {k} ve {o} API anahtarları. Hata numarası yoksa 'OK'. */
CREATE PROCEDURE #Try (@Test nvarchar(200), @Expected nvarchar(40), @Call nvarchar(2000))
AS
BEGIN
    DECLARE @Actual nvarchar(400) = N'OK';
    SELECT @Call = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@Call, N'{b}', C.[BookingID]),
                   N'{a}', C.[RoomA]), N'{c}', C.[RoomB]), N'{s}', C.[SuperID]), N'{u}', C.[UserID]), N'{k}',
                   C.[ApiKeyID]), N'{o}', C.[OtherKeyID]), N'{v}',
                   (SELECT CONVERT(bigint, B.[Version]) FROM [booking].[Bookings] AS B
                    WHERE B.[BookingID] = C.[BookingID]))
    FROM   #Ctx AS C;
    BEGIN TRY
        EXECUTE sys.sp_executesql @Call;
    END TRY
    BEGIN CATCH
        SET @Actual = CONCAT(ERROR_NUMBER(), IIF(ERROR_MESSAGE() LIKE N'%The room is locked.%', N' locked', N''));
        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
            SET @Actual = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
    -- Hata veren yordam transaction'ı geri aldıysa sayı eşitlenir (yoksa çağıran 266 alır).
    IF @@TRANCOUNT = 0 BEGIN TRANSACTION;
    -- @Test NULL: hazırlık adımı; yalnızca başarısızsa yazılır.
    IF @Test IS NOT NULL
        EXECUTE #Check @Test, @Expected, @Actual;
    ELSE IF @Actual <> N'OK'
        EXECUTE #Check @Call, N'OK', @Actual;
END
GO

/* ---------- 1) Liste ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @S int, @U int, @B int, @A int, @T int, @O int, @H int, @X nvarchar(400);
SELECT @S = [SuperID], @U = [UserID], @B = [BookingID], @A = [RoomA], @T = [TransferID], @O = [OperatorID],
       @H = [HotelID] FROM #Ctx;

INSERT INTO #List EXECUTE [booking].[GetBookingsList] @UserId = @S, @Voucher = 'T047-VOU';
SELECT @X = CONCAT(COUNT(*), N'/', MAX([TotalCount]), N'/', MIN([GuestName]), N'/', MAX([GuestName]), N'/',
                   CONVERT(decimal(9, 2), SUM([SellingAmount])), N'/', CONVERT(decimal(9, 2), SUM([BuyingAmount])))
FROM   #List;
EXECUTE #Check N'List: one row per room, guest and amounts of the room',
        N'2/2/T047ONE Test/T047TWO Test/720.00/600.00', @X;

DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetBookingsList] @UserId = @S, @ArrivalFrom = '20360601',
        @ArrivalTo = '20360630', @OperatorID = @O, @SortBy = '-Arrival', @PageSize = 2;
SELECT @X = CONCAT(COUNT(*), N'/', MAX([TotalCount]), N'/', MAX(IIF([BookingRoomID] IS NULL, [Voucher], '')))
FROM   #List;
EXECUTE #Check N'List: a booking without rooms is one row; total is not the page', N'2/3/T047-TRANSFER', @X;

DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetBookingsList] @UserId = @S, @ArrivalFrom = '20360601',
        @ArrivalTo = '20360630', @OperatorID = @O, @SortBy = 'Arrival', @PageSize = 2, @Page = 2;
SELECT @X = CONCAT(COUNT(*), N'/', MAX([Voucher])) FROM #List;
EXECUTE #Check N'List: second page', N'1/T047-TRANSFER', @X;

DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetBookingsList] @UserId = @S, @StayFrom = '20360604', @StayTo = '20360604',
        @OperatorID = @O;
INSERT INTO #List EXECUTE [booking].[GetBookingsList] @UserId = @S, @StayFrom = '20360603', @StayTo = '20360603',
        @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'') FROM #List WHERE [Voucher] LIKE 'T047%';
EXECUTE #Check N'List: the departure day is not a stay day', N'2', @X;

DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetBookingsList] @UserId = @S, @GuestName = N't047two test';
SELECT @X = CONCAT(COUNT(*), N'') FROM #List;
EXECUTE #Check N'List: guest name finds the rooms of the booking', N'2', @X;

EXECUTE #Try N'List: a filter is required', N'50400', N'EXECUTE [booking].[GetBookingsList] @UserId = {s}';
EXECUTE #Try N'List: more than 400 days', N'50400',
        N'EXECUTE [booking].[GetBookingsList] @UserId = {s}, @SoldFrom = ''20250101'', @SoldTo = ''20270101''';
EXECUTE #Grant 10292, 0;
EXECUTE #Try N'List: no grant', N'50403', N'EXECUTE [booking].[GetBookingsList] @UserId = {u}, @BookingID = {b}';
EXECUTE #Grant 10292, 10444;
EXECUTE #Grant 10294, 0;
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetBookingsList] @UserId = @U, @BookingID = @B;
SELECT @X = CONCAT(COUNT(*), N'/', COUNT([SellingAmount]), N'/', COUNT([BuyingAmount]), N'/', COUNT([BuyingEUR]))
FROM   #List;
EXECUTE #Check N'List: buying needs the card grant', N'2/2/0/0', @X;
ROLLBACK TRANSACTION;
GO

/* ---------- 2) Kart, misafirler, geçmiş ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @S int, @U int, @B int, @K int, @D nvarchar(max), @X nvarchar(400);
SELECT @S = [SuperID], @U = [UserID], @B = [BookingID], @K = [ApiKeyID] FROM #Ctx;

DELETE FROM #Doc;
INSERT INTO #Doc EXECUTE [booking].[GetBooking] @BookingID = @B, @UserId = @S;
SET @D = (SELECT [Document] FROM #Doc);
SET @X = CONCAT(ISJSON(@D), N'/', JSON_VALUE(@D, '$.voucher'), N'/', (SELECT COUNT(*) FROM OPENJSON(@D, '$.rooms')),
                N'/', (SELECT COUNT(*) FROM OPENJSON(@D, '$.rooms[0].amounts')), N'/',
                (SELECT COUNT(*) FROM OPENJSON(@D, '$.rooms[0].roomNights')), N'/',
                JSON_QUERY(@D, '$.rooms[1].guestNos'), N'/', JSON_VALUE(@D, '$.guestNames[0].age'));
EXECUTE #Check N'Card: rooms, amounts, nights, guests', N'1/T047-VOUCHER/2/2/3/[2]/46', @X;
SET @X = IIF(@D LIKE N'%T047-PASS%' OR @D LIKE N'%T047-PHONE%' OR @D LIKE N'%1990-01-01%' OR @D LIKE N'%birthDate%',
             N'visible', N'hidden');
EXECUTE #Check N'Card: passport, phone and birth date are not in the card', N'hidden', @X;
SET @X = CONCAT(JSON_VALUE(@D, '$.rowVersion'), N'/', IIF(JSON_QUERY(@D, '$.guests') IS NULL, N'no guests', N'guests'));
SET @D = CONCAT((SELECT [Version] FROM #Ctx), N'/no guests');
EXECUTE #Check N'Card: version of the booking; guests cannot be saved back', @D, @X;

-- Yaşları bilinen odada, çocuk yazılan ama yetişkin fiyatı alan misafir işaretlenir.
UPDATE R SET [AdultAges] = '45', [ChildAges] = '' FROM [booking].[BookingRooms] AS R
       INNER JOIN #Ctx AS C ON C.[RoomB] = R.[BookingRoomID];
UPDATE [booking].[BookingGuests] SET [GuestType] = 2 WHERE [BookingID] = @B;
DELETE FROM #Doc;
INSERT INTO #Doc EXECUTE [booking].[GetBooking] @BookingID = @B, @UserId = @S;
SET @D = (SELECT [Document] FROM #Doc);
SET @X = CONCAT(JSON_QUERY(@D, '$.rooms[0].guestTypeDiffers'), JSON_QUERY(@D, '$.rooms[1].guestTypeDiffers'));
EXECUTE #Check N'Card: a guest whose type does not match the age is marked', N'[][2]', @X;

DELETE FROM #Doc;
INSERT INTO #Doc EXECUTE [booking].[GetBooking] @BookingID = @B, @ApiKeyID = @K;
SET @D = (SELECT [Document] FROM #Doc);
SET @X = CONCAT(IIF(@D LIKE N'%"typeID":101%' OR @D LIKE N'%buying%' OR @D LIKE N'%locked%' OR @D LIKE N'%ByName%'
                    OR @D LIKE N'%accounted%', N'visible', N'hidden'), N'/',
                (SELECT COUNT(*) FROM OPENJSON(@D, '$.rooms[0].amounts')));
EXECUTE #Check N'Card: an API key does not see buying, locks and users', N'hidden/1', @X;
EXECUTE #Try N'Card: key of another operator', N'50404',
        N'EXECUTE [booking].[GetBooking] @BookingID = {b}, @ApiKeyID = {o}';
EXECUTE #Try N'Card: unknown booking', N'50404', N'EXECUTE [booking].[GetBooking] @BookingID = -1, @UserId = {s}';
EXECUTE #Grant 10294, 0;
EXECUTE #Try N'Card: no grant', N'50403', N'EXECUTE [booking].[GetBooking] @BookingID = {b}, @UserId = {u}';
EXECUTE #Grant 10294, 10444;
EXECUTE #Grant 10294, 10442;
DELETE FROM #Doc;
INSERT INTO #Doc EXECUTE [booking].[GetBookingGuests] @BookingID = @B, @UserId = @U, @UserTerminal = 'T047';
SET @D = (SELECT [Document] FROM #Doc);
SET @X = CONCAT(JSON_VALUE(@D, '$.guests[1].passport'), N'/', JSON_VALUE(@D, '$.guests[0].birthDate'), N'/',
                (SELECT COUNT(*) FROM [booking].[BookingGuestReads] AS R
                 WHERE R.[BookingID] = @B AND R.[ReadBy] = @U AND R.[ReadTerminal] = 'T047'));
EXECUTE #Check N'Guests: all fields, and the read is logged', N'T047-PASS2/1990-01-01/1', @X;
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingEntryOpen';
EXECUTE #Try N'Entry closed: users can read the card', N'OK',
        N'DECLARE @T TABLE (D nvarchar(max));
          INSERT INTO @T EXECUTE [booking].[GetBooking] @BookingID = {b}, @UserId = {s}';
EXECUTE #Try N'Entry closed: API keys cannot', N'50422',
        N'EXECUTE [booking].[GetBooking] @BookingID = {b}, @ApiKeyID = {k}';
EXECUTE #Try N'Entry closed: the rate job does nothing', N'OK',
        N'DECLARE @T TABLE (F int, M int); INSERT INTO @T EXECUTE [booking].[FillBookingRates] @IsJob = 1;
          IF NOT EXISTS (SELECT 1 FROM @T WHERE F = 0 AND M = 0) RAISERROR(N''rates'', 16, 1)';
EXECUTE #Try N'Entry closed: no hotels to audit', N'OK',
        N'DECLARE @T TABLE (H int); INSERT INTO @T EXECUTE [booking].[GetAuditHotels];
          IF EXISTS (SELECT 1 FROM @T) RAISERROR(N''hotels'', 16, 1)';
ROLLBACK TRANSACTION;
GO

/* ---------- 3) Kilit: her deneme ayrı transaction'dadır, çünkü hata veren yordam transaction'ı geri alır ---------- */
DECLARE @Lock nvarchar(400) = N'EXECUTE [booking].[SetBookingLock] @BookingID = {b}, @UserTerminal = ''T047'',
                                        @IsQuiet = 1, @IsLocked = ';
DECLARE @Save nvarchar(400) = N'EXECUTE [booking].[SaveBooking] @BookingID = {b}, @RowVersion = {v}, @UserId = {s},
                                        @UserTerminal = ''T047'', @IsQuiet = 1, @Document = N''';
DECLARE @Cancel nvarchar(400) = N'EXECUTE [booking].[CancelBooking] @BookingID = {b}, @RowVersion = {v},
                                          @ReasonID = 14954, @UserId = {s}, @UserTerminal = ''T047'', @IsQuiet = 1';
DECLARE @Reopen nvarchar(400) = N'EXECUTE [booking].[ReopenBooking] @BookingID = {b}, @RowVersion = {v},
                                          @ReasonID = 14954, @UserId = {s}, @UserTerminal = ''T047'', @IsQuiet = 1';
DECLARE @NoShow nvarchar(400) = N'EXECUTE [booking].[SetNoShow] @BookingID = {b}, @RowVersion = {v},
            @BookingRoomID = {a}, @SellingNights = 1, @UserId = {s}, @UserTerminal = ''T047'', @IsQuiet = 1';
DECLARE @By nvarchar(100) = N'UPDATE [booking].[BookingRooms] SET [LockedBy] = {s} WHERE [BookingRoomID] = {a}; ';
DECLARE @Cases TABLE ([No] int IDENTITY(1, 1), [Test] nvarchar(200), [Level] int, [First] nvarchar(2000),
                      [Call] nvarchar(2000), [Expected] nvarchar(40), [State] nvarchar(200));
DECLARE @No int = 1, @Test nvarchar(200), @Level int, @First nvarchar(2000), @Call nvarchar(2000);
DECLARE @Expected nvarchar(40), @State nvarchar(200), @X nvarchar(400);

-- [State]: kilitli oda sayısı / kilit geçmişi / rezervasyonun durumu / etkin oda sayısı
INSERT INTO @Cases ([Test], [Level], [First], [Call], [Expected], [State])
VALUES (N'Lock: all rooms', 10442, NULL, @Lock + N'1, @UserId = {u}, @Notes = N''x''', N'OK', N'2/2/1/2'),
       (N'Lock: one room', 10442, NULL, @Lock + N'1, @UserId = {u}, @BookingRoomIDs = ''{a}''', N'OK', N'1/1/1/2'),
       (N'Lock: twice changes nothing', 10442, @Lock + N'1, @UserId = {s}', @Lock + N'1, @UserId = {u}', N'OK',
        N'2/2/1/2'),
       (N'Lock: Read is not enough', 10444, NULL, @Lock + N'1, @UserId = {u}', N'50403', NULL),
       (N'Lock: old version', 10442, NULL, @Lock + N'1, @UserId = {s}, @RowVersion = 1', N'50409', NULL),
       (N'Lock: room of another booking', 10442, NULL, @Lock + N'1, @UserId = {s}, @BookingRoomIDs = ''{a},7''',
        N'50422', NULL),
       (N'Lock: accounted room', 10442, N'UPDATE [booking].[BookingAmounts] SET [AccountingID] = 5
        WHERE [BookingRoomID] = {a}', @Lock + N'1, @UserId = {s}', N'50422', NULL),
       (N'Lock: entry closed', 10442, N'UPDATE [system].[SystemParameters] SET [IntValue] = 0
        WHERE [Code] = ''BookingEntryOpen''', @Lock + N'1, @UserId = {s}', N'50422', NULL),
       (N'Unlock: by the user who locked', 10442, @Lock + N'1, @UserId = {u}', @Lock + N'0, @UserId = {u}', N'OK',
        N'0/4/1/2'),
       (N'Unlock: by another user', 10442, @Lock + N'1, @UserId = {s}', @Lock + N'0, @UserId = {u}', N'50403', NULL),
       (N'Unlock: by a supervisor', 10440, @Lock + N'1, @UserId = {s}', @Lock + N'0, @UserId = {u}', N'OK', N'0/4/1/2'),
       (N'Locked: stay cannot change', 10442, @By,
        @Save + N'{"reasonID":14954,"rooms":[{"bookingRoomID":{a},"departureDate":"2036-06-05"}]}''',
        N'50422 locked', NULL),
       (N'Locked: status cannot change', 10442, @By, @Save + N'{"reasonID":14954,"status":2}''', N'50422 locked', NULL),
       (N'Locked: special flag cannot change', 10442, @By,
        @Save + N'{"reasonID":14954,"rooms":[{"bookingRoomID":{a},"specialID":15141}]}''', N'50422 locked', NULL),
       (N'Locked: voucher can change', 10442, @By, @Save + N'{"voucher":"T047-NEW"}''', N'OK', N'1/0/1/2'),
       (N'Locked: cannot be cancelled', 10442, @By, @Cancel, N'50422 locked', NULL),
       (N'Locked: the other room can be cancelled', 10442, @By, @Cancel + N', @BookingRoomIDs = ''{c}''', N'OK',
        N'1/0/1/1'),
       (N'Locked: cannot be reopened', 10442, @Cancel + N'; ' + @By, @Reopen, N'50422 locked', NULL),
       (N'Lock: a cancelled room', 10442, @Cancel,
        @Lock + N'1, @UserId = {s}, @BookingRoomIDs = ''{a}''', N'50422', NULL),
       (N'Locked: no-show', 10442, @By, @NoShow, N'50422 locked', NULL),
       (N'Guests: Read is not enough', 10444, NULL,
        N'EXECUTE [booking].[GetBookingGuests] @BookingID = {b}, @UserId = {u}, @UserTerminal = ''T047''', N'50403',
        NULL);

WHILE @No <= (SELECT MAX([No]) FROM @Cases)   -- deneme sayısı kadar
BEGIN
    SELECT @Test = [Test], @Level = [Level], @First = [First], @Call = [Call], @Expected = [Expected], @State = [State]
    FROM   @Cases WHERE [No] = @No;
    BEGIN TRANSACTION;
    EXECUTE #Setup;
    EXECUTE #Grant 10294, @Level;
    IF @First IS NOT NULL
        EXECUTE #Try NULL, NULL, @First;
    EXECUTE #Try @Test, @Expected, @Call;
    IF @State IS NOT NULL
    BEGIN
        SET @X = NULL;
        SELECT @X = CONCAT(SUM(IIF(R.[LockedBy] IS NULL, 0, 1)), N'/',
                           (SELECT COUNT(*) FROM [booking].[BookingChanges] AS H WHERE H.[BookingID] = C.[BookingID]
                            AND H.[ChangeType] IN ('Locked', 'Unlocked')), N'/', MAX(B.[Status]), N'/',
                           SUM(IIF(R.[Status] = 3, 0, 1)))
        FROM   #Ctx AS C
               INNER JOIN [booking].[Bookings] AS B ON B.[BookingID] = C.[BookingID]
               INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingID] = C.[BookingID]
        GROUP BY C.[BookingID];
        SET @Test = CONCAT(@Test, N': result');
        EXECUTE #Check @Test, @State, @X;
    END;
    ROLLBACK TRANSACTION;
    SET @No += 1;
END;
GO

DECLARE @Results TABLE ([TestNo] int, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400));
DECLARE @Count int = CONVERT(int, SESSION_CONTEXT(N'T047'));
DECLARE @Failed int;

INSERT INTO @Results ([TestNo], [Test], [Expected], [Actual])
SELECT N.[No], J.[Test], J.[Expected], J.[Actual]
FROM  (SELECT TOP (@Count) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No] FROM sys.all_columns) AS N
       CROSS APPLY OPENJSON(CONVERT(nvarchar(4000), SESSION_CONTEXT(CONCAT(N'T047.', N.[No]))))
                   WITH ([Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400)) AS J;

SELECT IIF([Expected] = [Actual], N'OK', N'FAILED') AS [Result], [Test], [Expected], [Actual]
FROM   @Results
ORDER BY [TestNo];

SET @Failed = (SELECT COUNT(*) FROM @Results WHERE [Expected] <> [Actual]);
IF @Failed > 0 OR @Count <> 50
    RAISERROR(N'T047: %d of %d tests failed.', 16, 1, @Failed, @Count);
ELSE
    PRINT CONCAT(N'T047: all ', @Count, N' tests passed.');
GO
