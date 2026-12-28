/* ============================================================================
   HappyVerse - Otel portalı: otelin kendi teyit istekleri ve cevabı (HVWeb/portal; 28.12.2026)
   Tekrar çalıştırılabilir. Önce 004, 079, 127, 129, 130, 131 ve 134'ün son hâli ([IsMaybeTold] kolonu) çalışmış olmalıdır.
   Sunucunun bu dalı derlenip kurulmadan ÖNCE çalıştırılır: [auth].[GetUserGroup] her girişte
   çağrılır; portalın girişi 137'dedir.
   HİÇBİR ŞEY GÖNDERMEZ ve tablo açmaz.

   Fonksiyonlar: [auth].[LoginGroupOf]        girişte kullanılan kullanıcı grubu
                 [auth].[PortalUsers]         etkin otel kullanıcıları ve e-posta anahtarları
                 [booking].[PortalHotels]     kullanıcının otelleri (aynı adresteki kullanıcılar birlikte)
                 [booking].[PortalRequests]   kullanıcının görebildiği istekler ve odanın o oteldeki hâli
   Yordamlar   : [auth].[GetUserGroup]                  1031 personel, 1032 otel, 1033 API kullanıcısı, 0 bilinmiyor
                 [booking].[RequirePortalUser]          otel kullanıcısı değilse 403 (iç)
                 [booking].[GetPortalUser]              kullanıcı, otelleri ve bekleyen sayıları
                 [booking].[GetPortalRequestsList]      bekleyenler, cevaplananlar, iptaller
                 [booking].[GetPortalRequest]           bir isteğin ayrıntısı: misafirler ve uçuşlar
                 [booking].[SetPortalRequestAnswers]    teyit ya da ret; tek ya da toplu

   Kurallar
     - Yetki her çağrıda oturumdaki kullanıcıdan bulunur: [system].[Users].[Grants] '$.hotels'. İstemcinin gönderdiği
       otel numarası yalnızca süzgeçtir. Başka otelin isteği "yok" (404) görünür.
     - Otel yalnızca kendisine bildirilen son isteği görür. Maili gönderilip sonucu okunamayan istek de görünür:
       otel maili almış olabilir ([Status] 0; [MailID] dolu ya da [IsMaybeTold] 1).
     - Oda başka otele geçtiyse eski otel, odanın kendisindeki son hâlini görür; yeni otelin bilgisini görmez.
     - Doğum tarihi, pasaport, telefon, mail ve fiyat hiçbir yanıtta yoktur; misafirin adı, tipi ve yaşı vardır.
     - Reddedilen istek sonradan teyit edilebilir. Teyit edilen istek portaldan reddedilemez (422); numarası düzeltilir.
     - Giriş ('BookingEntryOpen') kapalıyken listeler boştur ve cevap yazılmaz (422).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF COL_LENGTH(N'[booking].[RoomConfirmations]', N'IsMaybeTold') IS NULL
    THROW 50422, N'Run the new version of script 134 first: [booking].[RoomConfirmations].[IsMaybeTold] is missing.', 1;
GO

/* Girişte ve token'da kullanılan grup: 1032 otel, 1033 API kullanıcısı, 1031 personel, 0 bilinmiyor (giremez).
   079 [UserGroupOf] tanımadığı her profili personel sayar; burada otel tipindeki kullanıcı (1033) profili ne olursa olsun
   oteldir, personel sayılmak için de profil [system].[System] içinde bulunmalıdır. */
CREATE OR ALTER FUNCTION [auth].[LoginGroupOf]
(
    @UserType  int,
    @ProfileID int
)
RETURNS int
AS
BEGIN
    RETURN CASE WHEN @UserType = 1033 OR [system].[UserGroupOf](@ProfileID) = 1032 THEN 1032
                WHEN [system].[UserGroupOf](@ProfileID) = 1033 THEN 1033
                WHEN EXISTS (SELECT 1 FROM [system].[System] AS P
                             WHERE P.[SystemID] = @ProfileID AND P.[Type] = 1021) THEN 1031
                ELSE 0
           END;
END
GO

/* Etkin otel kullanıcıları ve e-posta anahtarları. Portalda kimlik e-posta adresidir: aynı adresteki kullanıcılar tek
   hesaptır (137). Anahtar küçük harftir; İ, ı ve I aynı sayılır (kolonun Turkish_CI_AS karşılaştırması I ile i'yi ayırır). */
CREATE OR ALTER FUNCTION [auth].[PortalUsers] ()
RETURNS TABLE
AS
RETURN
    SELECT U.[UsersID], K.[EmailKey]
    FROM   [system].[Users] AS U
           CROSS APPLY (SELECT LOWER(TRANSLATE(CONVERT(nvarchar(240), TRIM(ISNULL(U.[EmailAddress], N'')))
                                               COLLATE Latin1_General_100_BIN2, N'İıI', N'iii')) AS [EmailKey]) AS K
    WHERE  U.[Status] = 1
    AND    U.[Active] = 1
    AND    [auth].[LoginGroupOf](U.[UserType], U.[ProfileID]) = 1032;
GO

/* Token'a yazılan grup; sunucu otel kullanıcısını iç uçlara bununla kapatır (uApiPortalGuard). */
CREATE OR ALTER PROCEDURE [auth].[GetUserGroup]
(
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT [auth].[LoginGroupOf](U.[UserType], U.[ProfileID]) AS [UserGroup]
    FROM   [system].[Users] AS U
    WHERE  U.[UsersID] = @UsersID;
END
GO

/* Kullanıcının otelleri: aynı e-posta adresindeki bütün etkin otel kullanıcılarının otelleri birlikte. Parola adrese
   gönderilen bağlantıyla konduğu için (137) adresin sahibi hepsinin sahibidir. Otel kullanıcısı değilse, pasifse ya da
   oteli yoksa boştur. */
CREATE OR ALTER FUNCTION [booking].[PortalHotels]
(
    @UserId int
)
RETURNS TABLE
AS
RETURN
    SELECT DISTINCT H.[HotelID]
    FROM   [auth].[PortalUsers]() AS M
           INNER JOIN [auth].[PortalUsers]() AS S
                   ON S.[UsersID] = M.[UsersID]
                   OR (S.[EmailKey] = M.[EmailKey] AND M.[EmailKey] <> N'')
           INNER JOIN [system].[Users] AS U
                   ON U.[UsersID] = S.[UsersID]
           CROSS APPLY OPENJSON(IIF(ISJSON(U.[Grants]) = 1, U.[Grants], N'{}'), N'$.hotels')
                       WITH ([Item] nvarchar(40) N'$.Item', [Status] nvarchar(10) N'$.Status') AS J
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = TRY_CONVERT(int, J.[Item])
    WHERE  M.[UsersID] = @UserId
    AND    ISNULL(J.[Status], N'1') = N'1';
GO

/* Kullanıcının görebildiği istekler. [Status]: 1 bekliyor, 2 teyitli, 3 reddedildi. [SeenUntil] doluysa oda başka otele
   geçmiştir; kolonlar odanın bu oteldeki son hâlidir ve geçerliliği o anda bitmiştir. */
CREATE OR ALTER FUNCTION [booking].[PortalRequests]
(
    @UserId int
)
RETURNS TABLE
AS
RETURN
    SELECT C.[ConfirmationID], C.[BookingID], C.[BookingRoomID], C.[HotelID], C.[RequestType],
           IIF(C.[Status] = 0, 1, C.[Status]) AS [Status], C.[SentAt], C.[DueAt], C.[AnsweredAt],
           C.[ConfirmationNo], C.[Reason], CONVERT(bigint, C.[Version]) AS [RowVersion],
           X.[RoomID], X.[BoardID], X.[ArrivalDate], X.[DepartureDate], X.[Adult], X.[Child], X.[Infant],
           X.[IsHoneymoon], X.[IsDirectPayment], X.[SeenUntil]
    FROM   [booking].[RoomConfirmations] AS C
           INNER JOIN [booking].[PortalHotels](@UserId) AS P
                   ON P.[HotelID] = C.[HotelID]
           INNER JOIN [booking].[BookingRooms] AS R
                   ON R.[BookingRoomID] = C.[BookingRoomID]
           OUTER APPLY (SELECT TOP (1) S.[RoomID], S.[BoardID], S.[ArrivalDate], S.[DepartureDate], S.[Adult],
                                       S.[Child], S.[Infant], S.[IsHoneymoon], S.[IsDirectPayment], S.[SeenUntil]
                        FROM  (SELECT R.[RoomID], R.[BoardID], R.[ArrivalDate], R.[DepartureDate], R.[Adult],
                                      R.[Child], R.[Infant], R.[IsHoneymoon], R.[IsDirectPayment],
                                      CONVERT(datetime2(7), NULL) AS [SeenUntil]
                               WHERE  R.[HotelID] = C.[HotelID]
                               UNION ALL
                               SELECT H.[RoomID], H.[BoardID], H.[ArrivalDate], H.[DepartureDate], H.[Adult],
                                      H.[Child], H.[Infant], H.[IsHoneymoon], H.[IsDirectPayment], H.[ValidTo]
                               FROM   [booking].[BookingRoomsHistory] AS H
                               WHERE  H.[BookingRoomID] = C.[BookingRoomID]
                               AND    H.[HotelID] = C.[HotelID]
                               AND    R.[HotelID] <> C.[HotelID]) AS S
                        ORDER BY S.[SeenUntil] DESC) AS X
    WHERE  C.[IsCurrent] = 1
    AND   (C.[Status] IN (1, 2, 3) OR (C.[Status] = 0 AND (C.[MailID] IS NOT NULL OR C.[IsMaybeTold] = 1)))
    AND    EXISTS (SELECT 1 FROM [system].[SystemParameters] AS E
                   WHERE E.[Code] = 'BookingEntryOpen' AND E.[IntValue] = 1);
GO

-- Oda geçmişi yalnızca oteli değişen odada okunur; o okuma tabloyu taramasın.
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[booking].[BookingRoomsHistory]')
               AND   [name] = N'IX_booking_BookingRoomsHistory_Room')
    CREATE NONCLUSTERED INDEX [IX_booking_BookingRoomsHistory_Room]
        ON [booking].[BookingRoomsHistory] ([BookingRoomID], [HotelID], [ValidTo]) WITH (DATA_COMPRESSION = PAGE);
GO

/* İç yordam. Personel ve API kullanıcısı da 403 alır: portal yalnızca otel kullanıcısınındır. */
CREATE OR ALTER PROCEDURE [booking].[RequirePortalUser]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [auth].[PortalUsers]() AS U WHERE U.[UsersID] = @UserId)
        EXECUTE [system].[RaiseError] 403, 0, N'This account is not a hotel account.';
END
GO

/* 1. küme: kullanıcı. 2. küme: otelleri; bekleyen ve süresi geçen istek sayılarıyla. */
CREATE OR ALTER PROCEDURE [booking].[GetPortalUser]
(
    @UserId   int,
    @Language varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [booking].[RequirePortalUser] @UserId;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    SELECT U.[FullName], CONVERT(bit, IIF(EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                                                  WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1),
                                          1, 0)) AS [IsOpen]
    FROM   [system].[Users] AS U
    WHERE  U.[UsersID] = @UserId;

    SELECT P.[HotelID], H.[HotelCode], COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode])
               AS [HotelName], ISNULL(W.[Waiting], 0) AS [Waiting], ISNULL(W.[Overdue], 0) AS [Overdue]
    FROM   [booking].[PortalHotels](@UserId) AS P
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = P.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN (SELECT Q.[HotelID], COUNT(*) AS [Waiting], SUM(IIF(Q.[DueAt] < @Now, 1, 0)) AS [Overdue]
                      FROM   [booking].[PortalRequests](@UserId) AS Q
                      WHERE  Q.[Status] = 1
                      AND   (Q.[DepartureDate] IS NULL OR Q.[DepartureDate] >= @Today)
                      GROUP BY Q.[HotelID]) AS W
                  ON W.[HotelID] = P.[HotelID]
    ORDER BY [HotelName], P.[HotelID];
END
GO

/* @View: 'waiting'  cevap bekleyenler (yeni, değişiklik, iptal); son cevap zamanı en yakın olan önce
          'answered' teyit edilen ve reddedilenler; en son cevaplanan önce
          'cancelled' bütün iptaller; en yeni önce
   @Search: voucher, teyit numarası ya da misafirin adı. Zamanlar UTC metindir ('...Z'). */
CREATE OR ALTER PROCEDURE [booking].[GetPortalRequestsList]
(
    @UserId      int,
    @Language    varchar(3)    = 'EN',
    @View        varchar(10)   = 'waiting',
    @HotelID     int           = 0,
    @Search      nvarchar(60)  = N'',
    @ArrivalFrom date          = NULL,
    @ArrivalTo   date          = NULL,
    @Page        int           = 1,
    @PageSize    int           = 50
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [booking].[RequirePortalUser] @UserId;

    DECLARE @Size int = CASE WHEN @PageSize BETWEEN 1 AND 200 THEN @PageSize WHEN @PageSize > 200 THEN 200 ELSE 50 END;
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CONVERT(bigint, ISNULL(@Page, 1) - 1) * @Size);
    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    SELECT @View = ISNULL(NULLIF(TRIM(@View), ''), 'waiting'), @HotelID = ISNULL(@HotelID, 0),
           @Search = TRIM(ISNULL(@Search, N''));

    IF @View NOT IN ('waiting', 'answered', 'cancelled')
        EXECUTE [system].[RaiseError] 400, 0, N'The view is not valid.';

    SELECT Q.[ConfirmationID], Q.[RowVersion], Q.[RequestType], Q.[Status], Q.[HotelID],
           COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode]) AS [HotelName], B.[Voucher],
           O.[OperatorCode], G.[GuestName], COALESCE(NULLIF(KN.TextUser, N''), KN.TextEN) AS [RoomName],
           D.[CommonCode] AS [BoardCode], Q.[ArrivalDate], Q.[DepartureDate],
           DATEDIFF(DAY, Q.[ArrivalDate], Q.[DepartureDate]) AS [Nights], Q.[Adult], Q.[Child], Q.[Infant],
           CONVERT(varchar(19), Q.[SentAt], 126) + 'Z' AS [SentAt],
           CONVERT(varchar(19), Q.[DueAt], 126) + 'Z' AS [DueAt],
           CONVERT(bit, IIF(Q.[Status] = 1 AND Q.[DueAt] < @Now, 1, 0)) AS [IsOverdue],
           CONVERT(varchar(19), Q.[AnsweredAt], 126) + 'Z' AS [AnsweredAt], Q.[ConfirmationNo], Q.[Reason],
           COUNT(*) OVER () AS [TotalCount]
    FROM   [booking].[PortalRequests](@UserId) AS Q
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = Q.[BookingID]
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = Q.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = B.[OperatorID]
           LEFT JOIN [common].[Rooms] AS K
                  ON K.[RoomID] = Q.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS KN
           LEFT JOIN [system].[Commons] AS D
                  ON D.[CommonID] = Q.[BoardID]
           -- Oteli değişen odanın misafiri burada yazılmaz (sonradan değişmiş olabilir); ayrıntıda o günkü hâli var.
           OUTER APPLY (SELECT TOP (1) CONCAT(Z.[LastName], N' ', Z.[FirstName]) AS [GuestName]
                        FROM   [booking].[BookingRoomGuests] AS L
                               INNER JOIN [booking].[BookingGuests] AS Z
                                       ON  Z.[BookingGuestID] = L.[BookingGuestID]
                                       AND Z.[Active] = 1
                        WHERE  L.[BookingRoomID] = Q.[BookingRoomID]
                        AND    Q.[SeenUntil] IS NULL
                        ORDER BY Z.[GuestNo], Z.[BookingGuestID]) AS G
    WHERE ((@View = 'waiting' AND Q.[Status] = 1 AND (Q.[DepartureDate] IS NULL OR Q.[DepartureDate] >= @Today))
           OR (@View = 'answered' AND Q.[Status] IN (2, 3))
           OR (@View = 'cancelled' AND Q.[RequestType] = 3))
    AND   (@HotelID = 0 OR Q.[HotelID] = @HotelID)
    AND   (@ArrivalFrom IS NULL OR Q.[ArrivalDate] >= @ArrivalFrom)
    AND   (@ArrivalTo IS NULL OR Q.[ArrivalDate] <= @ArrivalTo)
    AND   (@Search = N'' OR CHARINDEX(@Search, B.[Voucher]) > 0 OR CHARINDEX(@Search, Q.[ConfirmationNo]) > 0
           OR (Q.[SeenUntil] IS NULL
               AND EXISTS (SELECT 1
                           FROM   [booking].[BookingRoomGuests] AS L
                                  INNER JOIN [booking].[BookingGuests] AS Z
                                          ON  Z.[BookingGuestID] = L.[BookingGuestID]
                                          AND Z.[Active] = 1
                           WHERE  L.[BookingRoomID] = Q.[BookingRoomID]
                           AND   (CHARINDEX(@Search, CONCAT(Z.[LastName], N' ', Z.[FirstName])) > 0
                                  OR CHARINDEX(@Search, CONCAT(Z.[FirstName], N' ', Z.[LastName])) > 0))))
    ORDER BY CASE WHEN @View = 'waiting' THEN ISNULL(Q.[DueAt], '99991231') END,
             CASE WHEN @View = 'waiting' THEN Q.[ArrivalDate] END,
             CASE WHEN @View = 'answered' THEN Q.[AnsweredAt] END DESC,
             Q.[ConfirmationID] DESC
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* 1. küme: istek. 2. küme: odadaki misafirler. 3. küme: uçuşları (oda başka otele geçtiyse boş). */
CREATE OR ALTER PROCEDURE [booking].[GetPortalRequest]
(
    @UserId         int,
    @ConfirmationID int,
    @Language       varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [booking].[RequirePortalUser] @UserId;

    DECLARE @BookingRoomID int, @SeenUntil datetime2(7), @AsOf datetime2(7), @StayDate date;

    SELECT @BookingRoomID = Q.[BookingRoomID], @SeenUntil = Q.[SeenUntil], @StayDate = Q.[ArrivalDate]
    FROM   [booking].[PortalRequests](@UserId) AS Q
    WHERE  Q.[ConfirmationID] = @ConfirmationID;

    IF @BookingRoomID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'The request was not found.';

    SELECT Q.[ConfirmationID], Q.[RowVersion], Q.[RequestType], Q.[Status], Q.[HotelID],
           COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode]) AS [HotelName], B.[Voucher],
           O.[OperatorCode], C.[GeographicCode] AS [CountryCode],
           COALESCE(NULLIF(KN.TextUser, N''), KN.TextEN) AS [RoomName], D.[CommonCode] AS [BoardCode],
           Q.[ArrivalDate], Q.[DepartureDate], DATEDIFF(DAY, Q.[ArrivalDate], Q.[DepartureDate]) AS [Nights],
           Q.[Adult], Q.[Child], Q.[Infant], CONVERT(bit, Q.[IsHoneymoon]) AS [IsHoneymoon],
           CONVERT(bit, Q.[IsDirectPayment]) AS [IsDirectPayment],
           CONVERT(varchar(19), Q.[SentAt], 126) + 'Z' AS [SentAt],
           CONVERT(varchar(19), Q.[DueAt], 126) + 'Z' AS [DueAt],
           CONVERT(bit, IIF(Q.[Status] = 1 AND Q.[DueAt] < SYSUTCDATETIME(), 1, 0)) AS [IsOverdue],
           CONVERT(varchar(19), Q.[AnsweredAt], 126) + 'Z' AS [AnsweredAt], Q.[ConfirmationNo], Q.[Reason]
    FROM   [booking].[PortalRequests](@UserId) AS Q
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = Q.[BookingID]
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = Q.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = B.[OperatorID]
           LEFT JOIN [system].[Geographics] AS C
                  ON C.[GeographicID] = B.[CountryID]
           LEFT JOIN [common].[Rooms] AS K
                  ON K.[RoomID] = Q.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS KN
           LEFT JOIN [system].[Commons] AS D
                  ON D.[CommonID] = Q.[BoardID]
    WHERE  Q.[ConfirmationID] = @ConfirmationID;

    -- Oteli değişen odada misafirlerin o oteldeki son anki hâli okunur.
    IF @SeenUntil IS NULL
        SELECT Z.[FirstName], Z.[LastName], Z.[GuestType],
               ISNULL(DATEDIFF(YEAR, Z.[BirthDate], @StayDate)
                      - IIF(DATEADD(YEAR, DATEDIFF(YEAR, Z.[BirthDate], @StayDate), Z.[BirthDate]) > @StayDate, 1, 0),
                      Z.[Age]) AS [Age]
        FROM   [booking].[BookingRoomGuests] AS L
               INNER JOIN [booking].[BookingGuests] AS Z
                       ON  Z.[BookingGuestID] = L.[BookingGuestID]
                       AND Z.[Active] = 1
        WHERE  L.[BookingRoomID] = @BookingRoomID
        ORDER BY Z.[GuestNo], Z.[BookingGuestID];
    ELSE
    BEGIN
        SET @AsOf = DATEADD(NANOSECOND, -100, @SeenUntil);
        SELECT Z.[FirstName], Z.[LastName], Z.[GuestType],
               ISNULL(DATEDIFF(YEAR, Z.[BirthDate], @StayDate)
                      - IIF(DATEADD(YEAR, DATEDIFF(YEAR, Z.[BirthDate], @StayDate), Z.[BirthDate]) > @StayDate, 1, 0),
                      Z.[Age]) AS [Age]
        FROM   [booking].[BookingRoomGuests] FOR SYSTEM_TIME AS OF @AsOf AS L
               INNER JOIN [booking].[BookingGuests] FOR SYSTEM_TIME AS OF @AsOf AS Z
                       ON  Z.[BookingGuestID] = L.[BookingGuestID]
                       AND Z.[Active] = 1
        WHERE  L.[BookingRoomID] = @BookingRoomID
        ORDER BY Z.[GuestNo], Z.[BookingGuestID];
    END;

    SELECT F.[Direction], F.[FlightDate], F.[FlightCode], F.[PortFrom], F.[PortTo],
           CONVERT(char(5), F.[TakeOff], 108) AS [TakeOff], CONVERT(char(5), F.[Landing], 108) AS [Landing]
    FROM   [booking].[BookingFlights] AS F
    WHERE  @SeenUntil IS NULL
    AND    F.[Active] = 1
    AND    F.[Status] = 1
    AND    EXISTS (SELECT 1
                   FROM   [booking].[BookingRoomGuests] AS L
                          INNER JOIN [booking].[BookingFlightGuests] AS S
                                  ON  S.[BookingGuestID] = L.[BookingGuestID]
                                  AND S.[BookingFlightID] = F.[BookingFlightID]
                                  AND S.[Status] = 1
                   WHERE  L.[BookingRoomID] = @BookingRoomID)
    ORDER BY F.[Direction], F.[FlightDate], F.[TakeOff];
END
GO

/* Otelin cevapları; biri bile yazılamıyorsa hiçbiri yazılmaz. @Answers:
     [{"confirmationID":n,"rowVersion":n,"isConfirmed":true,"confirmationNo":"","reason":""}]   en çok 200 satır
   Ret nedeni zorunludur. Oda istekten sonra değiştiyse ya da satır eskiyse 409. Rezervasyona dokunmaz. */
CREATE OR ALTER PROCEDURE [booking].[SetPortalRequestAnswers]
(
    @UserId       int,
    @UserTerminal varchar(60),
    @Answers      nvarchar(max),
    @IsQuiet      bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @Count int;
    DECLARE @Asked TABLE ([ConfirmationID] int NULL, [RowVersion] bigint NULL, [IsConfirmed] bit NULL,
                          [ConfirmationNo] nvarchar(max) NOT NULL, [Reason] nvarchar(max) NOT NULL);
    DECLARE @Found TABLE ([ConfirmationID] int NOT NULL PRIMARY KEY, [RowVersion] bigint NOT NULL,
                          [Status] tinyint NOT NULL, [IsCurrent] tinyint NOT NULL);

    BEGIN TRY
        EXECUTE [booking].[RequirePortalUser] @UserId;

        IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                       WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
            EXECUTE [system].[RaiseError] 422, 0, N'Bookings are still confirmed in the old portal.';

        IF ISNULL(ISJSON(@Answers), 0) = 0 OR LEFT(TRIM(@Answers), 1) <> N'['
            EXECUTE [system].[RaiseError] 400, 0, N'The list of answers is not valid.';

        INSERT INTO @Asked ([ConfirmationID], [RowVersion], [IsConfirmed], [ConfirmationNo], [Reason])
        SELECT TRY_CONVERT(int, J.[ConfirmationID]), TRY_CONVERT(bigint, J.[RowVersion]),
               CASE J.[IsConfirmed] WHEN N'true' THEN 1 WHEN N'false' THEN 0 END,
               IIF(J.[IsConfirmed] = N'true', TRIM(ISNULL(J.[ConfirmationNo], N'')), N''),
               IIF(J.[IsConfirmed] = N'false', TRIM(ISNULL(J.[Reason], N'')), N'')
        FROM   OPENJSON(@Answers)
               WITH ([ConfirmationID] nvarchar(40) N'$.confirmationID', [RowVersion] nvarchar(40) N'$.rowVersion',
                     [IsConfirmed] nvarchar(10) N'$.isConfirmed',
                     [ConfirmationNo] nvarchar(max) N'$.confirmationNo', [Reason] nvarchar(max) N'$.reason') AS J;
        SET @Count = @@ROWCOUNT;

        IF @Count NOT BETWEEN 1 AND 200
           OR EXISTS (SELECT 1 FROM @Asked AS A WHERE ISNULL(A.[ConfirmationID], 0) <= 0 OR A.[RowVersion] IS NULL)
           OR @Count <> (SELECT COUNT(DISTINCT A.[ConfirmationID]) FROM @Asked AS A)
            EXECUTE [system].[RaiseError] 400, 0, N'The list of answers is not valid.';
        IF EXISTS (SELECT 1 FROM @Asked AS A WHERE A.[IsConfirmed] IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'Say whether you confirm or reject the request.';
        IF EXISTS (SELECT 1 FROM @Asked AS A WHERE A.[IsConfirmed] = 0 AND A.[Reason] = N'')
            EXECUTE [system].[RaiseError] 400, 0, N'The reason of the rejection is required.';
        IF EXISTS (SELECT 1 FROM @Asked AS A WHERE LEN(A.[ConfirmationNo]) > 40 OR LEN(A.[Reason]) > 400)
            EXECUTE [system].[RaiseError] 400, 0,
                N'The confirmation number can have 40 and the reason 400 characters at most.';

        BEGIN TRANSACTION;

        INSERT INTO @Found ([ConfirmationID], [RowVersion], [Status], [IsCurrent])
        SELECT C.[ConfirmationID], CONVERT(bigint, C.[Version]), C.[Status], C.[IsCurrent]
        FROM   @Asked AS A
               INNER JOIN [booking].[RoomConfirmations] AS C WITH (UPDLOCK, ROWLOCK)
                       ON C.[ConfirmationID] = A.[ConfirmationID]
        WHERE  C.[HotelID] IN (SELECT P.[HotelID] FROM [booking].[PortalHotels](@UserId) AS P)
        AND   (C.[Status] <> 0 OR C.[MailID] IS NOT NULL OR C.[IsMaybeTold] = 1);

        -- Başka otelin isteği ile olmayan istek ayırt edilmez.
        IF @@ROWCOUNT <> @Count
            EXECUTE [system].[RaiseError] 404, 0, N'The request was not found.';
        IF EXISTS (SELECT 1 FROM @Found AS F WHERE F.[IsCurrent] = 0)
            EXECUTE [system].[RaiseError] 409, 0,
                N'The booking has changed since this request. Please refresh and answer the last request.';
        IF EXISTS (SELECT 1 FROM @Found AS F
                          INNER JOIN @Asked AS A ON A.[ConfirmationID] = F.[ConfirmationID]
                   WHERE  A.[RowVersion] <> F.[RowVersion])
            EXECUTE [system].[RaiseError] 409, 0, N'The request was changed by another user. Please refresh it.';
        IF EXISTS (SELECT 1 FROM @Found AS F
                          INNER JOIN @Asked AS A ON A.[ConfirmationID] = F.[ConfirmationID]
                   WHERE  F.[Status] = 2 AND A.[IsConfirmed] = 0)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The request is already confirmed. Please contact us to change the answer.';

        UPDATE C
        SET    [Status] = IIF(A.[IsConfirmed] = 1, 2, 3), [SentAt] = ISNULL(C.[SentAt], @Now),
               [SentChannelID] = ISNULL(C.[SentChannelID], 1), [DueAt] = ISNULL(C.[DueAt], D.[DueAt]),
               [AnsweredAt] = @Now, [AnswerChannelID] = 2, [ConfirmationNo] = CONVERT(varchar(40), A.[ConfirmationNo]),
               [Reason] = A.[Reason], [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   @Asked AS A
               INNER JOIN [booking].[RoomConfirmations] AS C
                       ON C.[ConfirmationID] = A.[ConfirmationID]
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = C.[BookingRoomID]
               CROSS APPLY [booking].[ConfirmationDueAt](@Now, R.[ArrivalDate]) AS D;

        COMMIT TRANSACTION;

        IF @IsQuiet = 0
            SELECT @Count AS [Answered], 1 AS [RequestResult];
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

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin):
GRANT EXECUTE ON SCHEMA::auth TO [hv_api];
GRANT EXECUTE ON SCHEMA::booking TO [hv_api];
*/
