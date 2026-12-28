/* ============================================================================
   HappyVerse - SQL kabul testi T051: otel portalı (Sql\136)
   Kalıcı değişiklik bırakmaz: her deneme transaction içinde yapılır ve ROLLBACK ile geri alınır. Giriş
   ('BookingEntryOpen') yalnızca o transaction içinde açılır. Kullanıcıları ve rezervasyonu test kendisi yazar (2036);
   gerçek kayda dokunmaz, hiçbir şey göndermez. Yalnızca kullanılan sıra numaraları ilerler.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T051_booking_hotel_portal.sql
   Kapsam:
     - Yetki : otel yalnızca kendi isteğini görür ve cevaplar; başkasınınki 404; personel ve pasif kullanıcı 403
     - Liste : bekleyen, cevaplanan, iptal; sıradaki istek görünmez, maili belirsiz kalan görünür; süzgeçler
     - Cevap : teyit, ret, düzeltme, toplu; eski sürüm ve eski istek 409; ret nedeni zorunlu; teyitliyi ret 422
     - Oda başka otele geçince eski otel yeni otelin bilgisini görmez
     - Giriş : kullanıcı grubu; aynı adresteki kullanıcıların otelleri birlikte (hesap ve bağlantılar: T052)
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 10000;
GO

DROP TABLE IF EXISTS #Ctx, #List, #Group;
DROP PROCEDURE IF EXISTS #Setup, #Check, #Try, #Seen;
GO
EXECUTE sys.sp_set_session_context N'T051', 0;
CREATE TABLE #Ctx ([BookingID] int, [RoomA] int, [RoomB] int, [HotelID] int, [OtherHotelID] int, [HotelUser] int,
                   [OtherUser] int, [StaffUser] int, [ReqA] int, [ReqB] int);
CREATE TABLE #List
(
    [ConfirmationID] int, [RowVersion] bigint, [RequestType] int, [Status] int, [HotelID] int,
    [HotelName] nvarchar(max), [Voucher] varchar(40), [OperatorCode] varchar(60), [GuestName] nvarchar(200),
    [RoomName] nvarchar(max), [BoardCode] varchar(60), [ArrivalDate] date, [DepartureDate] date, [Nights] int,
    [Adult] int, [Child] int, [Infant] int, [SentAt] varchar(20), [DueAt] varchar(20), [IsOverdue] bit,
    [AnsweredAt] varchar(20), [ConfirmationNo] varchar(40), [Reason] nvarchar(400), [TotalCount] int
);
CREATE TABLE #Group ([UserGroup] int);
GO
CREATE PROCEDURE #Check (@Test nvarchar(200), @Expected nvarchar(400), @Actual nvarchar(400))
AS
BEGIN
    -- Sonuçlar oturum bağlamında durur: ROLLBACK tabloyu silerdi.
    DECLARE @No int = ISNULL(TRY_CONVERT(int, SESSION_CONTEXT(N'T051')), 0) + 1;
    DECLARE @Key sysname = CONCAT(N'T051.', @No);
    DECLARE @Value nvarchar(1200) = (SELECT @Test AS [Test], ISNULL(@Expected, N'') AS [Expected],
                                            ISNULL(@Actual, N'(null)') AS [Actual] FOR JSON PATH,
                                            WITHOUT_ARRAY_WRAPPER);
    EXECUTE sys.sp_set_session_context @Key, @Value;
    EXECUTE sys.sp_set_session_context N'T051', @No;
END
GO
/* Tek misafirli iki odalı kesin rezervasyon (01-04.06.2036); iki oda da otele bildirilmiştir. */
CREATE PROCEDURE #Setup
AS
BEGIN
    DECLARE @HotelID int, @RoomID int, @OtherHotelID int, @OperatorID int, @User int, @Geo int;
    DECLARE @B int = NEXT VALUE FOR [booking].[BookingID];
    DECLARE @A1 int = NEXT VALUE FOR [booking].[BookingRoomID];
    DECLARE @A2 int = NEXT VALUE FOR [booking].[BookingRoomID];
    DECLARE @G1 int = NEXT VALUE FOR [booking].[BookingGuestID];
    DECLARE @G2 int = NEXT VALUE FOR [booking].[BookingGuestID];

    DELETE FROM #Ctx;
    SELECT TOP (1) @HotelID = R.[HotelID], @RoomID = R.[RoomID]
    FROM   [common].[Rooms] AS R INNER JOIN [common].[Hotels] AS H ON H.[HotelID] = R.[HotelID]
    WHERE  R.[Active] = 1 ORDER BY R.[RoomID];
    SELECT @OtherHotelID = MAX(H.[HotelID]) FROM [common].[Hotels] AS H WHERE H.[HotelID] <> @HotelID;
    SELECT @OperatorID = MIN(O.[OperatorID]) FROM [common].[Operators] AS O WHERE O.[Active] = 1;
    SELECT @User = MAX(U.[UsersID]) FROM [system].[Users] AS U;
    SET @Geo = (SELECT MIN([GeographicID]) FROM [system].[Geographics]);

    UPDATE P
    SET    [IntValue] = V.[IntValue]
    FROM   [system].[SystemParameters] AS P
           INNER JOIN (VALUES ('BookingEntryOpen', 1), ('BookingConfirmHours', 24), ('BookingConfirmUrgentHours', 4),
                              ('BookingConfirmUrgentDays', 3)) AS V ([Code], [IntValue])
                   ON V.[Code] = P.[Code];

    -- Uydurma kullanıcılar: iki otel kullanıcısı ve bir personel (-1 numaralı profil yoktur).
    INSERT INTO [system].[Users] ([UsersID], [FirstName], [LastName], [FullName], [LoginName], [EmailAddress],
                                  [ProfileID], [Status], [Active], [Grants])
    VALUES (@User + 1, N'T051', N'HOTEL', N'T051 HOTEL', N't051-hotel', N't051@test.invalid', 11186, 1, 1,
            CONCAT(N'{"hotels":[{"Item":"', @HotelID, N'","Level":1,"Status":1},{"Item":"', @OtherHotelID,
                   N'","Level":1,"Status":0},{"Item":"T051X","Level":1,"Status":1}]}')),
           (@User + 2, N'T051', N'OTHER', N'T051 OTHER', N't051-other', N't051-other@test.invalid', 11186, 1, 1,
            CONCAT(N'{"hotels":[{"Item":"', @OtherHotelID, N'","Level":1,"Status":1}]}')),
           (@User + 3, N'T051', N'STAFF', N'T051 STAFF', N't051-staff', N't051@test.invalid', -1, 1, 1,
            CONCAT(N'{"hotels":[{"Item":"', @HotelID, N'","Level":1,"Status":1}]}'));

    INSERT INTO [booking].[Bookings] ([BookingID], [OperatorID], [Voucher], [SoldDate], [ArrivalDate], [DepartureDate],
                                      [MarketID], [CountryID], [ServiceID], [Status])
    VALUES (@B, @OperatorID, 'T051-VOUCHER', '20260601', '20360601', '20360604', @Geo, @Geo, 100541, 1);
    INSERT INTO [booking].[BookingRooms] ([BookingRoomID], [BookingID], [HotelID], [RoomID], [BoardID], [SoldDate],
                                          [ArrivalDate], [DepartureDate], [Adult])
    VALUES (@A1, @B, @HotelID, @RoomID, 100500, '20260601', '20360601', '20360604', 1),
           (@A2, @B, @HotelID, @RoomID, 100500, '20260601', '20360601', '20360604', 1);
    INSERT INTO [booking].[BookingGuests] ([BookingGuestID], [BookingID], [GuestNo], [FirstName], [LastName],
                                           [BirthDate])
    VALUES (@G1, @B, 1, N'Test', N'T051ONE', '19900601'), (@G2, @B, 2, N'Test', N'T051TWO', '19900602');
    INSERT INTO [booking].[BookingRoomGuests] ([BookingRoomID], [BookingGuestID]) VALUES (@A1, @G1), (@A2, @G2);

    EXECUTE [booking].[RequestConfirmations] @B, NULL, 'T051';
    UPDATE [booking].[RoomConfirmations]
    SET    [Status] = 1, [SentAt] = SYSUTCDATETIME(), [SentChannelID] = 1, [DueAt] = DATEADD(HOUR, 24, SYSUTCDATETIME())
    WHERE  [BookingID] = @B;

    INSERT INTO #Ctx
    SELECT @B, @A1, @A2, @HotelID, @OtherHotelID, @User + 1, @User + 2, @User + 3,
           (SELECT C.[ConfirmationID] FROM [booking].[RoomConfirmations] AS C WHERE C.[BookingRoomID] = @A1),
           (SELECT C.[ConfirmationID] FROM [booking].[RoomConfirmations] AS C WHERE C.[BookingRoomID] = @A2);
END
GO
/* @Call '~' ile ayrılmış adımlardır; son adım denenir, öncekiler hazırlıktır. {b} rezervasyon, {ra} ve {rb} odalar,
   {h} otel, {x} öteki otel, {u} otelin kullanıcısı, {o} öteki otelin kullanıcısı, {s} personel, {a} ve {c} odaların
   ilk istekleri, {va} ve {vc} sürümleri. Hata yoksa 'OK'. */
CREATE PROCEDURE #Try (@Test nvarchar(200), @Expected nvarchar(40), @Call nvarchar(4000))
AS
BEGIN
    DECLARE @Actual nvarchar(400) = N'OK', @Step nvarchar(4000), @No int = 1;
    DECLARE @Steps TABLE ([No] int IDENTITY(1, 1), [Step] nvarchar(4000));
    INSERT INTO @Steps ([Step])
    SELECT S.[value] FROM STRING_SPLIT(@Call, N'~', 1) AS S ORDER BY S.[ordinal];

    WHILE @No <= (SELECT MAX([No]) FROM @Steps) AND @Actual = N'OK'   -- adım sayısı kadar
    BEGIN
        SELECT @Step = [Step] FROM @Steps WHERE [No] = @No;
        SELECT @Step = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
                       @Step, N'{b}', C.[BookingID]), N'{ra}', C.[RoomA]), N'{rb}', C.[RoomB]), N'{h}', C.[HotelID]),
                       N'{x}', C.[OtherHotelID]), N'{u}', C.[HotelUser]), N'{o}', C.[OtherUser]),
                       N'{s}', C.[StaffUser]), N'{a}', C.[ReqA]), N'{c}', C.[ReqB]),
                       N'{va}', (SELECT CONVERT(bigint, Z.[Version]) FROM [booking].[RoomConfirmations] AS Z
                                 WHERE Z.[ConfirmationID] = C.[ReqA])),
                       N'{vc}', (SELECT CONVERT(bigint, Z.[Version]) FROM [booking].[RoomConfirmations] AS Z
                                 WHERE Z.[ConfirmationID] = C.[ReqB]))
        FROM   #Ctx AS C;
        BEGIN TRY
            EXECUTE sys.sp_executesql @Step;
        END TRY
        BEGIN CATCH
            SET @Actual = CONCAT(ERROR_NUMBER(), N'');
            IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
                SET @Actual = LEFT(CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE()), 400);
            -- Hazırlık adımı başarısızsa beklenen hata sanılmasın.
            IF @No < (SELECT MAX([No]) FROM @Steps)
                SET @Actual = LEFT(CONCAT(N'step ', @No, N': ', ERROR_NUMBER(), N' ', ERROR_MESSAGE()), 400);
        END CATCH;
        SET @No += 1;
    END;
    -- Hata veren yordam transaction'ı geri aldıysa sayı eşitlenir (yoksa çağıran 266 alır).
    IF @@TRANCOUNT = 0 BEGIN TRANSACTION;
    EXECUTE #Check @Test, @Expected, @Actual;
END
GO
/* Kullanıcının üç görünümde gördüğü istekler: W bekleyen, A cevaplanan, C iptal; ardından oda, tür ve durum. */
CREATE PROCEDURE #Seen (@UserId int, @Seen nvarchar(400) OUTPUT)
AS
BEGIN
    DECLARE @All TABLE ([View] nchar(1), [ConfirmationID] int, [RequestType] int, [Status] int);
    TRUNCATE TABLE #List;
    INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @UserId, 'EN', 'waiting', 0, N'T051';
    INSERT INTO @All SELECT N'W', [ConfirmationID], [RequestType], [Status] FROM #List;
    TRUNCATE TABLE #List;
    INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @UserId, 'EN', 'answered', 0, N'T051';
    INSERT INTO @All SELECT N'A', [ConfirmationID], [RequestType], [Status] FROM #List;
    TRUNCATE TABLE #List;
    INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @UserId, 'EN', 'cancelled', 0, N'T051';
    INSERT INTO @All SELECT N'C', [ConfirmationID], [RequestType], [Status] FROM #List;

    SELECT @Seen = ISNULL(STRING_AGG(X.[Item], N' ') WITHIN GROUP (ORDER BY X.[Item]), N'')
    FROM  (SELECT CONCAT(L.[View], N':', IIF(C.[BookingRoomID] = T.[RoomA], N'A', N'B'), L.[RequestType],
                         L.[Status]) AS [Item]
           FROM   @All AS L
                  INNER JOIN [booking].[RoomConfirmations] AS C ON C.[ConfirmationID] = L.[ConfirmationID]
                  CROSS JOIN #Ctx AS T) AS X;
END
GO

/* ---------- 1) Cevaplar ve görünürlük: her deneme ayrı transaction'dadır ---------- */
DECLARE @Ans nvarchar(200) = N'EXECUTE [booking].[SetPortalRequestAnswers] {u}, ''T051'', N''[';
DECLARE @End nvarchar(20) = N']'', 1';
DECLARE @YesA nvarchar(200) = N'{"confirmationID":{a},"rowVersion":{va},"isConfirmed":true,"confirmationNo":"NO-1"}';
DECLARE @YesB nvarchar(200) = N'{"confirmationID":{c},"rowVersion":{vc},"isConfirmed":true}';
DECLARE @NoA nvarchar(200) = N'{"confirmationID":{a},"rowVersion":{va},"isConfirmed":false,"reason":"full"}';
DECLARE @Req nvarchar(100) = N'~EXECUTE [booking].[RequestConfirmations] {b}, NULL, ''T051''';
DECLARE @SentAll nvarchar(300) = N'~UPDATE [booking].[RoomConfirmations] SET [Status] = 1, [SentAt] = SYSUTCDATETIME(),
        [SentChannelID] = 1, [DueAt] = DATEADD(HOUR, 1, SYSUTCDATETIME()) WHERE [BookingID] = {b} AND [Status] = 0';
DECLARE @Move nvarchar(200) = N'UPDATE [booking].[BookingRooms] SET [HotelID] = {x}, [RoomID] = NULL,
        [ArrivalDate] = ''20360701'', [DepartureDate] = ''20360705'' WHERE [BookingRoomID] = {ra}';
DECLARE @Off nvarchar(200) = N'UPDATE [booking].[BookingRooms] SET [Status] = 3 WHERE [BookingRoomID] = {ra}';
DECLARE @Queue nvarchar(300) = N'UPDATE [booking].[RoomConfirmations] SET [Status] = 0, [SentAt] = NULL,
        [SentChannelID] = NULL, [DueAt] = NULL WHERE [ConfirmationID] = {a}';
DECLARE @Closed nvarchar(200) = N'UPDATE [system].[SystemParameters] SET [IntValue] = 0
        WHERE [Code] = ''BookingEntryOpen''';
DECLARE @Name nvarchar(200) = N'UPDATE [booking].[BookingGuests] SET [LastName] = N''T051NEW''
        WHERE [BookingID] = {b} AND [GuestNo] = 1';
DECLARE @Cases TABLE ([No] int IDENTITY(1, 1), [Test] nvarchar(200), [Call] nvarchar(4000), [Expected] nvarchar(40),
                      [Seen] nvarchar(200), [SeenOther] nvarchar(200));
DECLARE @CaseNo int = 1, @Test nvarchar(200), @Call nvarchar(4000), @Expected nvarchar(40), @Seen nvarchar(400);
DECLARE @SeenOther nvarchar(400), @X nvarchar(400), @User int, @Other int;

INSERT INTO @Cases ([Test], [Call], [Expected], [Seen], [SeenOther])
VALUES (N'List: both rooms wait, the other hotel sees nothing', N'SELECT 1', N'OK', N'W:A11 W:B11', N''),
       (N'List: a queued request is not shown', @Queue, N'OK', N'W:B11', N''),
       (N'List: closed entry is empty', @Closed, N'OK', N'', N''),
       (N'Answer: confirmed', @Ans + @YesA + @End, N'OK', N'A:A12 W:B11', N''),
       (N'Answer: rejected', @Ans + @NoA + @End, N'OK', N'A:A13 W:B11', N''),
       (N'Answer: both at once', @Ans + @YesA + N',' + @YesB + @End, N'OK', N'A:A12 A:B12', N''),
       (N'Answer: rejected, then confirmed', @Ans + @NoA + @End + N'~' + @Ans + @YesA + @End, N'OK', N'A:A12 W:B11',
        N''),
       (N'Answer: the number is corrected', @Ans + @YesA + @End + N'~' + @Ans + REPLACE(@YesA, N'NO-1', N'NO-2') + @End,
        N'OK', N'A:A12 W:B11', N''),
       (N'Answer: confirmed cannot be rejected', @Ans + @YesA + @End + N'~' + @Ans + @NoA + @End, N'50422', NULL, NULL),
       (N'Answer: the reason is required', @Ans + REPLACE(@NoA, N'full', N' ') + @End, N'50400', NULL, NULL),
       (N'Answer: yes or no is required', @Ans + REPLACE(@YesA, N'true', N'null') + @End, N'50400', NULL, NULL),
       (N'Answer: old version', @Ans + REPLACE(@YesA, N'{va}', N'1') + @End, N'50409', NULL, NULL),
       (N'Answer: one of two is old', @Ans + @YesA + N',' + REPLACE(@YesB, N'{vc}', N'1') + @End, N'50409', NULL, NULL),
       (N'Answer: the same request twice', @Ans + @YesA + N',' + @YesA + @End, N'50400', NULL, NULL),
       (N'Answer: empty list', @Ans + @End, N'50400', NULL, NULL),
       (N'Answer: not a list', N'EXECUTE [booking].[SetPortalRequestAnswers] {u}, ''T051'', N''{}'', 1', N'50400', NULL,
        NULL),
       (N'Answer: a long number', @Ans + REPLACE(@YesA, N'NO-1', REPLICATE(N'9', 41)) + @End, N'50400', NULL, NULL),
       (N'Answer: a queued request does not exist', @Queue + N'~' + @Ans + @YesA + @End, N'50404', NULL, NULL),
       (N'Answer: the room has changed since', @Name + @Req + N'~' + @Ans + @YesA + @End, N'50409', NULL, NULL),
       (N'Answer: entry closed', @Closed + N'~' + @Ans + @YesA + @End, N'50422', NULL, NULL),
       (N'Access: another hotel cannot answer', REPLACE(@Ans, N'{u}', N'{o}') + @YesA + @End, N'50404', NULL, NULL),
       (N'Access: staff cannot answer', REPLACE(@Ans, N'{u}', N'{s}') + @YesA + @End, N'50403', NULL, NULL),
       (N'Access: another hotel cannot open the request', N'EXECUTE [booking].[GetPortalRequest] {o}, {a}', N'50404',
        NULL, NULL),
       (N'Access: staff cannot open the request', N'EXECUTE [booking].[GetPortalRequest] {s}, {a}', N'50403', NULL,
        NULL),
       (N'Access: a passive user', N'UPDATE [system].[Users] SET [Active] = 9 WHERE [UsersID] = {u}~'
        + N'EXECUTE [booking].[GetPortalUser] {u}', N'50403', NULL, NULL),
       (N'Access: staff has no list', N'EXECUTE [booking].[GetPortalRequestsList] {s}', N'50403', NULL, NULL),
       (N'List: unknown view', N'EXECUTE [booking].[GetPortalRequestsList] {u}, ''EN'', ''all''', N'50400', NULL, NULL),
       (N'Cancel: waits for an answer', @Off + @Req + @SentAll, N'OK', N'C:A31 W:A31 W:B11', N''),
       (N'Cancel: confirmed', @Off + @Req + @SentAll + N'~UPDATE #Ctx SET [ReqA] = (SELECT MAX([ConfirmationID])
        FROM [booking].[RoomConfirmations] WHERE [BookingRoomID] = {ra})~' + @Ans + @YesA + @End, N'OK',
        N'A:A32 C:A32 W:B11', N''),
       (N'Move: the old hotel cancels, the new one confirms', @Move + @Req + @SentAll, N'OK', N'C:A31 W:A31 W:B11',
        N'W:A11'),
       (N'Open: the hotel opens its request', N'EXECUTE [booking].[GetPortalRequest] {u}, {a}', N'OK', NULL, NULL),
       (N'Open: a room that went to another hotel', @Move + @Req + @SentAll + N'~UPDATE #Ctx SET [ReqA] =
        (SELECT [ConfirmationID] FROM [booking].[RoomConfirmations] WHERE [BookingRoomID] = {ra} AND [RequestType] = 3)~'
        + N'EXECUTE [booking].[GetPortalRequest] {u}, {a}', N'OK', NULL, NULL);

WHILE @CaseNo <= (SELECT MAX([No]) FROM @Cases)   -- deneme sayısı kadar
BEGIN
    SELECT @Test = [Test], @Call = [Call], @Expected = [Expected], @Seen = [Seen], @SeenOther = [SeenOther]
    FROM   @Cases WHERE [No] = @CaseNo;
    BEGIN TRANSACTION;
    EXECUTE #Setup;
    EXECUTE #Try @Test, @Expected, @Call;
    IF @Seen IS NOT NULL
    BEGIN
        SELECT @User = [HotelUser], @Other = [OtherUser] FROM #Ctx;
        EXECUTE #Seen @User, @X OUTPUT;
        SET @Test = CONCAT(@Test, N'; seen');
        EXECUTE #Check @Test, @Seen, @X;
        EXECUTE #Seen @Other, @X OUTPUT;
        SET @Test = CONCAT(@Test, N' by the other hotel');
        EXECUTE #Check @Test, @SeenOther, @X;
    END;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @CaseNo += 1;
END;
GO

/* ---------- 2) Kolonlar, süzgeçler, eski otelin gördüğü, giriş ---------- */
DECLARE @User int, @Other int, @Staff int, @A int, @B int, @RoomA int, @H int, @O int, @X nvarchar(400);
DECLARE @Version bigint, @Json nvarchar(400), @Super int;

BEGIN TRANSACTION;
EXECUTE #Setup;
SELECT @User = [HotelUser], @Other = [OtherUser], @Staff = [StaffUser], @A = [ReqA], @B = [BookingID],
       @RoomA = [RoomA], @H = [HotelID], @O = [OtherHotelID]
FROM   #Ctx;

SET @X = (SELECT STRING_AGG(CONVERT(nvarchar(20), IIF(P.[HotelID] = @H, N'own', N'other')), N' ')
          FROM [booking].[PortalHotels](@User) AS P);
EXECUTE #Check N'Hotels: a closed or unknown link does not count', N'own', @X;
SET @X = (SELECT COUNT(*) FROM [booking].[PortalHotels](@Staff) AS P);
EXECUTE #Check N'Hotels: staff has none', N'0', @X;

UPDATE [booking].[RoomConfirmations] SET [DueAt] = '20260601' WHERE [ConfirmationID] = @A;
TRUNCATE TABLE #List;
INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @User, 'EN', 'waiting', 0, N'T051ONE';
SET @X = (SELECT CONCAT([GuestName], N' ', [Voucher], N' ', [Nights], N' ', [IsOverdue], N' ', [TotalCount], N' ',
                        [DueAt]) FROM #List);
EXECUTE #Check N'List: search by guest, overdue, UTC text', N'T051ONE Test T051-VOUCHER 3 1 1 2026-06-01T00:00:00Z', @X;
TRUNCATE TABLE #List;
INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @User, 'EN', 'waiting', 0, N'T051-VOUCHER';
SET @X = (SELECT TOP (1) CONCAT([TotalCount], IIF([ConfirmationID] = @A, N' overdue first', N'')) FROM #List);
EXECUTE #Check N'List: search by voucher', N'2 overdue first', @X;
TRUNCATE TABLE #List;
INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @User, 'EN', 'waiting', @O, N'T051';
SET @X = (SELECT COUNT(*) FROM #List);
EXECUTE #Check N'List: the hotel filter cannot open another hotel', N'0', @X;
TRUNCATE TABLE #List;
INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @User, 'EN', 'waiting', 0, N'T051', '20360602';
SET @X = (SELECT COUNT(*) FROM #List);
EXECUTE #Check N'List: arrival filter', N'0', @X;
TRUNCATE TABLE #List;
INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @User, 'EN', 'waiting', 0, N'T051', NULL, NULL, 2, 1;
SET @X = (SELECT CONCAT(COUNT(*), N' of ', MAX([TotalCount])) FROM #List);
EXECUTE #Check N'List: second page', N'1 of 2', @X;

-- Cevabın kaydı
SET @Version = (SELECT CONVERT(bigint, C.[Version]) FROM [booking].[RoomConfirmations] AS C
                WHERE C.[ConfirmationID] = @A);
SET @Json = CONCAT(N'[{"confirmationID":', @A, N',"rowVersion":', @Version,
                   N',"isConfirmed":true,"confirmationNo":" NO-7 ","reason":"ignored"}]');
EXECUTE [booking].[SetPortalRequestAnswers] @User, 'T051', @Json, 1;
SET @X = (SELECT CONCAT(C.[Status], N' ', C.[AnswerChannelID], N' [', C.[ConfirmationNo], N'] [', C.[Reason], N'] ',
                        IIF(C.[UpdatedBy] = @User, N'by the hotel', N''))
          FROM [booking].[RoomConfirmations] AS C WHERE C.[ConfirmationID] = @A);
EXECUTE #Check N'Answer: stored values', N'2 2 [NO-7] [] by the hotel', @X;

-- Giriş
INSERT INTO #Group EXECUTE [auth].[GetUserGroup] @User;
INSERT INTO #Group EXECUTE [auth].[GetUserGroup] @Staff;
SET @X = (SELECT STRING_AGG(CONVERT(nvarchar(10), G.[UserGroup]), N' ') WITHIN GROUP (ORDER BY G.[UserGroup] DESC)
          FROM #Group AS G);
EXECUTE #Check N'Login: a hotel user and an unknown profile', N'1032 0', @X;
UPDATE [system].[Users] SET [ProfileID] = (SELECT MIN([SystemID]) FROM [system].[System] WHERE [Type] = 1021
                                           AND [auth].[LoginGroupOf](1031, [SystemID]) = 1031)
WHERE  [UsersID] = @Staff;
TRUNCATE TABLE #Group;
INSERT INTO #Group EXECUTE [auth].[GetUserGroup] @Staff;
UPDATE [system].[Users] SET [UserType] = 1033 WHERE [UsersID] = @Staff;
INSERT INTO #Group EXECUTE [auth].[GetUserGroup] @Staff;
SET @X = (SELECT STRING_AGG(CONVERT(nvarchar(10), G.[UserGroup]), N' ') WITHIN GROUP (ORDER BY G.[UserGroup])
          FROM #Group AS G);
EXECUTE #Check N'Login: staff, and a hotel user type with a staff profile', N'1031 1032', @X;
UPDATE [system].[Users] SET [EmailAddress] = N' T051-OTHER@TEST.INVALID ' WHERE [UsersID] = @User;
SET @X = (SELECT STRING_AGG(CONVERT(nvarchar(20), IIF(P.[HotelID] = @H, N'own', N'other')), N' ')
                 WITHIN GROUP (ORDER BY IIF(P.[HotelID] = @H, 0, 1))
          FROM [booking].[PortalHotels](@User) AS P);
EXECUTE #Check N'Hotels: the users of one address see their hotels together', N'own other', @X;
UPDATE [booking].[RoomConfirmations]
SET    [Status] = 0, [SentAt] = NULL, [SentChannelID] = NULL, [DueAt] = NULL, [MailID] = NULL, [IsMaybeTold] = 1
WHERE  [ConfirmationID] = @A;
SET @X = (SELECT COUNT(*) FROM [booking].[PortalRequests](@User) AS Q WHERE Q.[ConfirmationID] = @A);
EXECUTE #Check N'List: a request the hotel may know stays visible', N'1', @X;
ROLLBACK TRANSACTION;
GO

/* ---------- 3) Oteli değişen oda. Geçmiş satırı aynı transaction'da da [BookingRoomsHistory]'ye yazılır. ---------- */
DECLARE @User int, @Other int, @RoomA int, @B int, @X nvarchar(400);

BEGIN TRANSACTION;
EXECUTE #Setup;
SELECT @User = [HotelUser], @Other = [OtherUser], @RoomA = [RoomA], @B = [BookingID] FROM #Ctx;
UPDATE [booking].[BookingRooms]
SET    [HotelID] = (SELECT [OtherHotelID] FROM #Ctx), [RoomID] = NULL, [ArrivalDate] = '20360701',
       [DepartureDate] = '20360705'
WHERE  [BookingRoomID] = @RoomA;
EXECUTE [booking].[RequestConfirmations] @B, NULL, 'T051';
UPDATE [booking].[RoomConfirmations]
SET    [Status] = 1, [SentAt] = SYSUTCDATETIME(), [SentChannelID] = 1, [DueAt] = SYSUTCDATETIME()
WHERE  [BookingID] = @B AND [Status] = 0;

SET @X = (SELECT CONCAT(Q.[RequestType], N' ', Q.[ArrivalDate], IIF(Q.[SeenUntil] IS NULL, N' now', N' until'))
          FROM [booking].[PortalRequests](@User) AS Q WHERE Q.[BookingRoomID] = @RoomA);
EXECUTE #Check N'Move: the old hotel sees its own dates', N'3 2036-06-01 until', @X;
SET @X = (SELECT CONCAT(Q.[RequestType], N' ', Q.[ArrivalDate], IIF(Q.[SeenUntil] IS NULL, N' now', N' until'))
          FROM [booking].[PortalRequests](@Other) AS Q WHERE Q.[BookingRoomID] = @RoomA);
EXECUTE #Check N'Move: the new hotel sees the new dates', N'1 2036-07-01 now', @X;
TRUNCATE TABLE #List;
INSERT INTO #List EXECUTE [booking].[GetPortalRequestsList] @User, 'EN', 'cancelled', 0, N'T051';
SET @X = (SELECT CONCAT(ISNULL([GuestName], N'-'), N' ', [Voucher]) FROM #List);
EXECUTE #Check N'Move: the old hotel does not see the current guest in the list', N'- T051-VOUCHER', @X;
ROLLBACK TRANSACTION;
GO

DECLARE @Results TABLE ([TestNo] int, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400));
DECLARE @Count int = CONVERT(int, SESSION_CONTEXT(N'T051'));
DECLARE @Failed int;

INSERT INTO @Results ([TestNo], [Test], [Expected], [Actual])
SELECT N.[No], J.[Test], J.[Expected], J.[Actual]
FROM  (SELECT TOP (@Count) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No] FROM sys.all_columns) AS N
       CROSS APPLY OPENJSON(CONVERT(nvarchar(4000), SESSION_CONTEXT(CONCAT(N'T051.', N.[No]))))
                   WITH ([Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400)) AS J;

SELECT IIF([Expected] = [Actual], N'OK', N'FAILED') AS [Result], [Test], [Expected], [Actual]
FROM   @Results
ORDER BY [TestNo];

SET @Failed = (SELECT COUNT(*) FROM @Results WHERE [Expected] <> [Actual]);
IF @Failed > 0 OR @Count <> 69
    RAISERROR(N'T051: %d of %d tests failed.', 16, 1, @Failed, @Count);
ELSE
    PRINT CONCAT(N'T051: all ', @Count, N' tests passed.');
GO
