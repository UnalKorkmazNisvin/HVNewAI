/* ============================================================================
   HappyVerse - SQL kabul testi T050: otele mail kuyruğu (Sql\135, Sql\134)
   Kalıcı değişiklik bırakmaz: her bölüm transaction içindedir ve ROLLBACK ile geri alınır. Giriş ve mail yalnızca o
   transaction içinde açılır. HİÇBİR MAİL GÖNDERMEZ: gönderim sunucudadır, burada yalnızca kuyruk denenir; adresler
   test.invalid'dir. Rezervasyonu test kendisi yazar (2036). Yalnızca kullanılan sıra numaraları ilerler.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T050_booking_mail.sql
   Kapsam:
     - Kapı   : giriş ya da mail kapalıyken, anahtar yokken, kartta adres yokken ve sınır dolunca mail çıkmaz
     - Toplu  : otelin bütün odaları tek maildir, iptaller ayrı; bekleme süresi; satış tarihi gelmemiş oda
     - Sonuç  : gönderildi, gönderilemedi (bekleme, adres düzeltme), bilinmiyor; aynı istek iki kez gitmez
     - Değişim: mail yoldayken değişen ya da iptal olan oda; mail giderse, gitmezse ve bilinmezse
     - Ekran  : yeniden gönderme, yetkisi ve listedeki mail durumu
     - Adres  : portal kullanıcısından doldurma
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 10000;
GO

DROP TABLE IF EXISTS #Ctx, #List, #Mail;
DROP PROCEDURE IF EXISTS #Setup, #Check, #Try, #Grant, #State, #Take, #Ask, #Mails;
GO
EXECUTE sys.sp_set_session_context N'T050', 0;
CREATE TABLE #Ctx ([BookingID] int, [RoomA] int, [RoomB] int, [HotelID] int, [OtherHotelID] int, [SuperID] int,
                   [UserID] int);
CREATE TABLE #List
(
    [ConfirmationID] int, [WorkType] varchar(10), [RequestType] int, [Status] int, [BookingID] int,
    [BookingRoomID] int, [Voucher] varchar(40), [OperatorID] int, [OperatorCode] varchar(60), [HotelID] int,
    [HotelCode] varchar(60), [HotelName] nvarchar(max), [ArrivalDate] date, [DepartureDate] date, [RoomStatus] int,
    [SendFrom] date, [SentAt] datetime2(0), [SentChannelID] int, [DueAt] datetime2(0), [AnsweredAt] datetime2(0),
    [Reason] nvarchar(400), [CreatedAt] datetime2(0), [RowVersion] bigint, [MailState] varchar(10),
    [MailError] nvarchar(400), [TotalCount] int
);
CREATE TABLE #Mail ([MailID] int, [HotelID] int, [MailType] int, [Requests] int, [Recipients] nvarchar(1000),
                    [HotelName] nvarchar(max));
GO
CREATE PROCEDURE #Check (@Test nvarchar(200), @Expected nvarchar(400), @Actual nvarchar(400))
AS
BEGIN
    -- Sonuçlar oturum bağlamında durur: ROLLBACK tabloyu silerdi.
    DECLARE @No int = ISNULL(TRY_CONVERT(int, SESSION_CONTEXT(N'T050')), 0) + 1;
    DECLARE @Key sysname = CONCAT(N'T050.', @No);
    DECLARE @Value nvarchar(1200) = (SELECT @Test AS [Test], ISNULL(@Expected, N'') AS [Expected],
                                            ISNULL(@Actual, N'(null)') AS [Actual] FOR JSON PATH,
                                            WITHOUT_ARRAY_WRAPPER);
    EXECUTE sys.sp_set_session_context @Key, @Value;
    EXECUTE sys.sp_set_session_context N'T050', @No;
END
GO
/* Tek misafirli iki odalı kesin rezervasyon (01-04.06.2036) */
CREATE PROCEDURE #Setup
AS
BEGIN
    DECLARE @HotelID int, @RoomID int, @OtherHotelID int, @OperatorID int, @Super int, @User int, @Geo int;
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
    -- Uydurma kullanıcılar: gerçek kullanıcının ve profilin yetki satırlarına dokunulmaz. -1 numaralı profil yoktur.
    SELECT @Super = MAX(U.[UsersID]) + 1, @User = MAX(U.[UsersID]) + 2 FROM [system].[Users] AS U;
    INSERT INTO [system].[Users] ([UsersID], [FirstName], [LastName], [FullName], [LoginName], [ProfileID])
    VALUES (@Super, N'T050', N'SUPER', N'T050 SUPER', N't049-super@test.invalid', [system].[SuperProfileID]()),
           (@User, N'T050', N'USER', N'T050 USER', N't049-user@test.invalid', -1);
    SET @Geo = (SELECT MIN([GeographicID]) FROM [system].[Geographics]);

    UPDATE P
    SET    [IntValue] = V.[IntValue]
    FROM   [system].[SystemParameters] AS P
           INNER JOIN (VALUES ('BookingEntryOpen', 1), ('BookingConfirmationMail', 1),
                              ('BookingConfirmationMailDelay', 10), ('BookingConfirmationMailPerMinute', 1000),
                              ('BookingConfirmationMailPerHour', 1000),
                              ('BookingConfirmHours', 24), ('BookingConfirmUrgentHours', 4),
                              ('BookingConfirmUrgentDays', 3)) AS V ([Code], [IntValue])
                   ON V.[Code] = P.[Code];

    -- Yalnızca testin istekleri sıraya girsin.
    UPDATE [booking].[RoomConfirmations] SET [SendFrom] = '20991231' WHERE [IsCurrent] = 1 AND [Status] = 0;
    UPDATE [common].[Hotels]
    SET    [Commons] = N'{"commonaddress":{"email":{"main":"x@test.invalid",'
                       + N'"reservation":" BI@test.invalid; a@test.invalid,wrong"}}}'
    WHERE  [HotelID] IN (@HotelID, @OtherHotelID);

    INSERT INTO [booking].[Bookings] ([BookingID], [OperatorID], [Voucher], [SoldDate], [ArrivalDate], [DepartureDate],
                                      [MarketID], [CountryID], [ServiceID], [Status])
    VALUES (@B, @OperatorID, 'T050-VOUCHER', '20260601', '20360601', '20360604', @Geo, @Geo, 100541, 1);
    INSERT INTO [booking].[BookingRooms] ([BookingRoomID], [BookingID], [HotelID], [RoomID], [BoardID], [SoldDate],
                                          [ArrivalDate], [DepartureDate], [Adult])
    VALUES (@A1, @B, @HotelID, @RoomID, 100500, '20260601', '20360601', '20360604', 1),
           (@A2, @B, @HotelID, @RoomID, 100500, '20260601', '20360601', '20360604', 1);
    INSERT INTO [booking].[BookingRoomNights] ([BookingRoomID], [StayDate], [BuyingCurrencyID], [BuyingAmount],
                                               [SellingCurrencyID], [SellingAmount])
    SELECT R.[ID], DATEADD(DAY, D.[No], CONVERT(date, '20360601')), 30059, 100, 30059, 120
    FROM  (VALUES (@A1), (@A2)) AS R ([ID]) CROSS JOIN (VALUES (0), (1), (2)) AS D ([No]);
    INSERT INTO [booking].[BookingGuests] ([BookingGuestID], [BookingID], [GuestNo], [FirstName], [LastName],
                                           [BirthDate])
    VALUES (@G1, @B, 1, N'Test', N'T050ONE', '19900101'), (@G2, @B, 2, N'Test', N'T050TWO', '19910101');
    INSERT INTO [booking].[BookingRoomGuests] ([BookingRoomID], [BookingGuestID]) VALUES (@A1, @G1), (@A2, @G2);

    INSERT INTO #Ctx VALUES (@B, @A1, @A2, @HotelID, @OtherHotelID, @Super, @User);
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
/* Oda başına istekler: oda harfi, tür (1 yeni, 2 değişiklik, 3 iptal), durum (0 sırada, 1 gönderildi, 2 teyitli,
   3 reddedildi, 4 geçersiz); sonda * o oteldeki son istektir. */
CREATE PROCEDURE #State (@State nvarchar(400) OUTPUT)
AS
BEGIN
    SELECT @State = STRING_AGG(X.[Item], N' ') WITHIN GROUP (ORDER BY X.[Room], X.[IsCurrent], X.[ConfirmationID],
                                                                      X.[Item])
    FROM  (SELECT IIF(C.[BookingRoomID] = T.[RoomA], N'A', N'B') AS [Room], C.[IsCurrent],
                  IIF(C.[IsCurrent] = 1, 0, C.[ConfirmationID]) AS [ConfirmationID],
                  CONCAT(IIF(C.[BookingRoomID] = T.[RoomA], N'A', N'B'), C.[RequestType], C.[Status],
                         IIF(C.[IsCurrent] = 1, N'*', N'')) AS [Item]
           FROM   #Ctx AS T
                  INNER JOIN [booking].[RoomConfirmations] AS C ON C.[BookingID] = T.[BookingID]) AS X;
END
GO
/* Test rezervasyonunun isteklerini üretir; @Minutes kadar önce yazılmış gibi */
CREATE PROCEDURE #Ask (@Minutes int = 11)
AS
BEGIN
    DECLARE @B int = (SELECT [BookingID] FROM #Ctx);
    EXECUTE [booking].[RequestConfirmations] @B, NULL, 'T050';
    UPDATE [booking].[RoomConfirmations] SET [CreatedAt] = DATEADD(MINUTE, -@Minutes, SYSUTCDATETIME())
    WHERE  [BookingID] = @B AND [Status] = 0 AND [MailID] IS NULL;
END
GO
/* Sıradaki mail: tür, oda sayısı ve alıcılar; yoksa boş (#Mail'de önceki mail kalır) */
CREATE PROCEDURE #Take (@Test nvarchar(200), @Expected nvarchar(400))
AS
BEGIN
    DECLARE @X nvarchar(400);
    DECLARE @New TABLE ([MailID] int, [HotelID] int, [MailType] int, [Requests] int, [Recipients] nvarchar(1000),
                        [HotelName] nvarchar(max));
    INSERT INTO @New EXECUTE [booking].[TakeConfirmationMail];
    SELECT @X = CONCAT([MailType], N'/', [Requests], N'/', [Recipients]) FROM @New;
    DELETE FROM #Mail WHERE EXISTS (SELECT 1 FROM @New);
    INSERT INTO #Mail SELECT * FROM @New;
    SET @X = ISNULL(@X, N'');
    EXECUTE #Check @Test, @Expected, @X;
END
GO
/* Son alınan mailin sonucu */
CREATE PROCEDURE #Mails (@Status int, @Error nvarchar(400) = N'')
AS
BEGIN
    DECLARE @ID int = (SELECT MAX([MailID]) FROM #Mail);
    EXECUTE [booking].[FinishConfirmationMail] @ID, @Status, @Error, 'T050';
END
GO
/* Hata numarası; yoksa 'OK' */
CREATE PROCEDURE #Try (@Test nvarchar(200), @Expected nvarchar(40), @Call nvarchar(4000))
AS
BEGIN
    DECLARE @X nvarchar(400) = N'OK';
    BEGIN TRY
        EXECUTE sys.sp_executesql @Call;
    END TRY
    BEGIN CATCH
        SET @X = CONCAT(ERROR_NUMBER(), IIF(ERROR_NUMBER() BETWEEN 50400 AND 50499, N'', N': ' + ERROR_MESSAGE()));
    END CATCH;
    -- Hata veren yordam transaction'ı geri aldıysa sayı eşitlenir (yoksa çağıran 266 alır).
    IF @@TRANCOUNT = 0 BEGIN TRANSACTION;
    EXECUTE #Check @Test, @Expected, @X;
END
GO

/* ---------- 1) Kapı ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
EXECUTE #Ask;
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingConfirmationMail';
EXECUTE #Take N'Gate: mail is off', N'';
UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingConfirmationMail';
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingEntryOpen';
EXECUTE #Take N'Gate: the entry is closed', N'';
UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingEntryOpen';
UPDATE H SET [Commons] = JSON_MODIFY([Commons], '$.commonaddress.email.reservation', N'wrong')
FROM   [common].[Hotels] AS H INNER JOIN #Ctx AS C ON C.[HotelID] = H.[HotelID];
EXECUTE #Take N'Gate: no valid address on the hotel card', N'';
DECLARE @X nvarchar(400), @S int, @H int, @B int;
SELECT @S = [SuperID], @H = [HotelID], @B = [BookingID] FROM #Ctx;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'/', MIN([MailState]), N'/', MAX([MailState])) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: no address', N'2/NoAddress/NoAddress', @X;
SELECT @X = CONCAT(COUNT(*), N'') FROM [booking].[ConfirmationMails] WHERE [HotelID] = @H;
EXECUTE #Check N'Gate: no mail row was written', N'0', @X;
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
EXECUTE #Try N'No key: nothing waits, no error', N'OK', N'EXECUTE [booking].[TakeConfirmationMail] @CanSend = 0';
EXECUTE #Ask;
EXECUTE #Try N'No key: a waiting mail is an error', N'50422',
        N'EXECUTE [booking].[TakeConfirmationMail] @CanSend = 0';
ROLLBACK TRANSACTION;
GO

/* ---------- 2) Toplu mail ve sonucu ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @S int, @H int, @B int, @A int, @C int;
SELECT @S = [SuperID], @H = [HotelID], @B = [BookingID], @A = [RoomA], @C = [RoomB] FROM #Ctx;
EXECUTE #Ask 5;
EXECUTE #Take N'Batch: waits ten minutes', N'';
EXECUTE #Ask 11;
EXECUTE #Take N'Batch: one mail for both rooms, cleaned recipients', N'1/2/a@test.invalid;bi@test.invalid';
EXECUTE #Take N'Batch: the same requests are not taken twice', N'';
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'/', MIN([MailState]), N'/', MAX([MailState])) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: sending', N'2/Sending/Sending', @X;
EXECUTE #Mails 1;
EXECUTE #State @X OUTPUT;
EXECUTE #Check N'Sent: both rooms are told', N'A11* B11*', @X;
SELECT @X = CONCAT(MIN([SentChannelID]), N'/', MIN(DATEDIFF(HOUR, [SentAt], [DueAt])))
FROM   [booking].[RoomConfirmations] WHERE  [BookingID] = @B;
EXECUTE #Check N'Sent: by mail, the answer time starts', N'1/24', @X;
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H, @WorkType = 'Waiting';
SELECT @X = CONCAT(COUNT(*), N'/', MAX([MailState])) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: no mail state after it was sent', N'2/', @X;

UPDATE [booking].[BookingRooms] SET [Status] = 3 WHERE [BookingRoomID] = @A;
UPDATE [booking].[BookingRooms] SET [DepartureDate] = '20360606' WHERE [BookingRoomID] = @C;
EXECUTE #Ask;
EXECUTE #Take N'Batch: the change', N'1/1/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 1;
EXECUTE #Take N'Batch: the cancellation is another mail', N'3/1/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 1;
SET @X = NULL;
EXECUTE #State @X OUTPUT;
EXECUTE #Check N'Sent: change and cancellation', N'A14 A31* B14 B21*', @X;
EXECUTE #Take N'Batch: nothing is left', N'';
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
UPDATE R SET [SoldDate] = '20360101' FROM [booking].[BookingRooms] AS R INNER JOIN #Ctx AS C
                                          ON C.[RoomA] = R.[BookingRoomID];
EXECUTE #Ask;
EXECUTE #Take N'Batch: a room sold later waits', N'1/1/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 1;
DECLARE @X nvarchar(400);
EXECUTE #State @X OUTPUT;
EXECUTE #Check N'Sent: the later room is still waiting', N'A10* B11*', @X;
DECLARE @Call nvarchar(400) = CONCAT(N'EXECUTE [booking].[FinishConfirmationMail] ',
                                     (SELECT [MailID] FROM #Mail), N', 1');
EXECUTE #Try N'Finish: only once', N'50409', @Call;
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
EXECUTE #Try N'Finish: unknown result', N'50400', N'EXECUTE [booking].[FinishConfirmationMail] 1, 4';
ROLLBACK TRANSACTION;
GO

/* ---------- 3) Gönderilemeyen mail ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @S int, @H int, @B int, @Ids varchar(100);
SELECT @S = [SuperID], @H = [HotelID], @B = [BookingID] FROM #Ctx;
EXECUTE #Ask;
EXECUTE #Take N'Failed: first try', N'1/2/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 2, N'refused';
SELECT @X = CONCAT(DATEDIFF(MINUTE, [FinishedAt], [NextTryAt]), N'') FROM [booking].[ConfirmationMails]
WHERE  [MailID] = (SELECT [MailID] FROM #Mail);
EXECUTE #Check N'Failed: tried again in 5 minutes', N'5', @X;
EXECUTE #Take N'Failed: not before', N'';
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'/', MIN([MailState]), N'/', MAX([MailError])) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: failed and why', N'2/Failed/refused', @X;
UPDATE [booking].[ConfirmationMails] SET [NextTryAt] = SYSUTCDATETIME() WHERE [HotelID] = @H;
EXECUTE #Take N'Failed: second try', N'1/2/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 2, N'refused';
SELECT @X = CONCAT(DATEDIFF(MINUTE, [FinishedAt], [NextTryAt]), N'') FROM [booking].[ConfirmationMails]
WHERE  [MailID] = (SELECT [MailID] FROM #Mail);
EXECUTE #Check N'Failed: then in 15 minutes', N'15', @X;
UPDATE [common].[Hotels] SET [Commons] = JSON_MODIFY([Commons], '$.commonaddress.email.reservation', N'c@test.invalid')
WHERE  [HotelID] = @H;
EXECUTE #Take N'Failed: a corrected address goes at once', N'1/2/c@test.invalid';
EXECUTE #Mails 2, N'refused';
SELECT @Ids = STRING_AGG(CONVERT(varchar(20), [ConfirmationID]), ',') FROM [booking].[RoomConfirmations]
WHERE  [BookingID] = @B AND [IsCurrent] = 1;
EXECUTE [booking].[RetryConfirmationMails] @Ids, @S, 'T050', 1;
EXECUTE #Take N'Failed: mail again does not wait', N'1/2/c@test.invalid';
ROLLBACK TRANSACTION;
GO

/* ---------- 4) Sonucu bilinmeyen mail; yolda değişen oda ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @S int, @H int, @B int, @A int, @Ids varchar(100);
SELECT @S = [SuperID], @H = [HotelID], @B = [BookingID], @A = [RoomA] FROM #Ctx;
EXECUTE #Ask;
EXECUTE #Take N'Unknown: first try', N'1/2/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 3, N'timeout';
EXECUTE #Take N'Unknown: is not sent again by itself', N'';
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'/', MIN([MailState]), N'/', MAX([MailError])) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: unknown and why', N'2/Unknown/timeout', @X;
SELECT @Ids = CONVERT(varchar(20), [ConfirmationID]) FROM [booking].[RoomConfirmations] WHERE [BookingRoomID] = @A;
EXECUTE [booking].[SetConfirmationsSent] @Ids, 3, @S, 'T050', 1;
SELECT @Ids = CONVERT(varchar(20), [ConfirmationID]) FROM [booking].[RoomConfirmations]
WHERE  [BookingID] = @B AND [BookingRoomID] <> @A;
EXECUTE [booking].[RetryConfirmationMails] @Ids, @S, 'T050', 1;
EXECUTE #Take N'Unknown: one marked as sent, the other mailed again', N'1/1/a@test.invalid;bi@test.invalid';
UPDATE [booking].[ConfirmationMails] SET [CreatedAt] = DATEADD(MINUTE, -11, SYSUTCDATETIME())
WHERE  [MailID] = (SELECT [MailID] FROM #Mail);
DECLARE @Last int = (SELECT [MailID] FROM #Mail);
EXECUTE #Take N'Stopped server: nothing is sent again', N'';
SELECT @X = CONCAT([Status], N'') FROM [booking].[ConfirmationMails] WHERE [MailID] = @Last;
EXECUTE #Check N'Stopped server: the result is unknown', N'3', @X;
EXECUTE [booking].[FinishConfirmationMail] @Last, 1;
SET @X = NULL;
EXECUTE #State @X OUTPUT;
EXECUTE #Check N'Late result: still written', N'A11* B11*', @X;
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @A int, @C int;
SELECT @A = [RoomA], @C = [RoomB] FROM #Ctx;
EXECUTE #Ask;
EXECUTE #Take N'On the way: the mail', N'1/2/a@test.invalid;bi@test.invalid';
DECLARE @First int = (SELECT [MailID] FROM #Mail);
UPDATE [booking].[BookingRooms] SET [Status] = 3 WHERE [BookingRoomID] = @A;
UPDATE [booking].[BookingRooms] SET [DepartureDate] = '20360606' WHERE [BookingRoomID] = @C;
EXECUTE #Ask;
EXECUTE #State @X OUTPUT;
EXECUTE #Check N'On the way: cancelled and changed rooms are told next', N'A14 A30* B14 B20*', @X;
EXECUTE [booking].[FinishConfirmationMail] @First, 1;
SET @X = NULL;
EXECUTE #State @X OUTPUT;
EXECUTE #Check N'On the way: the result does not touch the new requests', N'A14 A30* B14 B20*', @X;
EXECUTE #Take N'On the way: the change goes', N'1/1/a@test.invalid;bi@test.invalid';
EXECUTE #Take N'On the way: the cancellation goes', N'3/1/a@test.invalid;bi@test.invalid';
ROLLBACK TRANSACTION;
GO

/* Mail yoldayken yapılan işlem ve sonucu. [Before]: ilk mail bu türdeyse önce yeni kayıtlar bildirilmiştir. */
DECLARE @No int = 1, @Test nvarchar(200), @Step nvarchar(600), @Expected nvarchar(400), @Status int, @IsCancel bit,
        @X nvarchar(400), @Mail int;
DECLARE @A nvarchar(200) = N'UPDATE R SET [Status] = 3 FROM [booking].[BookingRooms] AS R INNER JOIN #Ctx AS C
                             ON C.[RoomA] = R.[BookingRoomID]; EXECUTE #Ask; ';
DECLARE @D nvarchar(200) = N'UPDATE R SET [DepartureDate] = ''20360606'' FROM [booking].[BookingRooms] AS R
                             INNER JOIN #Ctx AS C ON C.[RoomA] = R.[BookingRoomID]; EXECUTE #Ask; ';
DECLARE @O nvarchar(200) = N'UPDATE R SET [Status] = 1 FROM [booking].[BookingRooms] AS R INNER JOIN #Ctx AS C
                             ON C.[RoomA] = R.[BookingRoomID]; EXECUTE #Ask; ';
DECLARE @Cases TABLE ([No] int IDENTITY(1, 1), [Test] nvarchar(200), [IsCancel] bit, [Step] nvarchar(600),
                      [Status] int, [Expected] nvarchar(400));
INSERT INTO @Cases ([Test], [IsCancel], [Step], [Status], [Expected])
VALUES (N'Refused: the hotel never knew the cancelled room', 0, @A, 2, N'A14 A34 B10*'),
       (N'Refused: the change becomes a new room', 0, @D, 2, N'A14 A10* B10*'),
       (N'Refused: changed, then cancelled', 0, @D + @A, 2, N'A14 A24 A34 B10*'),
       (N'Refused: cancelled, then reopened', 0, @A + @O, 2, N'A14 A34 A10* B10*'),
       (N'Refused: nothing changed', 0, N'', 2, N'A10* B10*'),
       (N'Not tried: the hotel never knew the cancelled room', 0, @A, 0, N'A14 A34 B10*'),
       (N'Unknown: the cancellation stays', 0, @A, 3, N'A14 A30* B10*'),
       (N'Refused cancellation: the reopened room is a change', 1, @O, 2, N'A14 A34 A20* B14 B30*'),
       (N'Refused cancellation: reopened and cancelled again', 1, @O + @A, 2, N'A14 A14 A30* B14 B30*'),
       (N'Refused cancellation: tried again', 1, N'', 2, N'A14 A30* B14 B30*');
WHILE @No <= (SELECT MAX([No]) FROM @Cases)   -- deneme sayısı kadar
BEGIN
    SELECT @Test = [Test], @IsCancel = [IsCancel], @Step = [Step], @Status = [Status], @Expected = [Expected],
           @X = NULL
    FROM   @Cases WHERE [No] = @No;
    BEGIN TRANSACTION;
    EXECUTE #Setup;
    EXECUTE #Ask;
    DELETE FROM #Mail;
    INSERT INTO #Mail EXECUTE [booking].[TakeConfirmationMail];
    IF @IsCancel = 1
    BEGIN
        EXECUTE #Mails 1;
        UPDATE R SET [Status] = 3 FROM [booking].[BookingRooms] AS R INNER JOIN #Ctx AS C
                                       ON C.[BookingID] = R.[BookingID];
        EXECUTE #Ask;
        DELETE FROM #Mail;
        INSERT INTO #Mail EXECUTE [booking].[TakeConfirmationMail];
    END;
    EXECUTE sys.sp_executesql @Step;
    EXECUTE #Mails @Status, N'x';
    EXECUTE #State @X OUTPUT;
    EXECUTE #Check @Test, @Expected, @X;
    ROLLBACK TRANSACTION;
    SET @No += 1;
END;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @S int, @H int, @B int, @A int, @Mail int, @Ids varchar(100);
SELECT @S = [SuperID], @H = [HotelID], @B = [BookingID], @A = [RoomA] FROM #Ctx;
DECLARE @Check TABLE ([CanSend] int);
EXECUTE #Ask;
EXECUTE #Take N'Before sending: the mail', N'1/2/a@test.invalid;bi@test.invalid';
SELECT @Mail = [MailID] FROM #Mail;
INSERT INTO @Check EXECUTE [booking].[CheckConfirmationMail] @Mail;
SELECT @X = CONCAT([CanSend], N'') FROM @Check;
EXECUTE #Check N'Before sending: open', N'1', @X;
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingConfirmationMail';
DELETE FROM @Check;
INSERT INTO @Check EXECUTE [booking].[CheckConfirmationMail] @Mail;
SELECT @X = CONCAT([CanSend], N'') FROM @Check;
EXECUTE #Check N'Before sending: switched off meanwhile', N'0', @X;
EXECUTE #Mails 0;
SELECT @X = CONCAT(COUNT(*), N'') FROM [booking].[ConfirmationMails] WHERE [MailID] = @Mail;
EXECUTE #Check N'Not tried: the mail is deleted', N'0', @X;
UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingConfirmationMail';
EXECUTE #Take N'Not tried: goes when it is switched on', N'1/2/a@test.invalid;bi@test.invalid';
SELECT @Mail = [MailID] FROM #Mail;
UPDATE [booking].[BookingRooms] SET [Status] = 3 WHERE [BookingID] = @B;
EXECUTE #Ask;
DELETE FROM @Check;
INSERT INTO @Check EXECUTE [booking].[CheckConfirmationMail] @Mail;
SELECT @X = CONCAT([CanSend], N'') FROM @Check;
EXECUTE #Check N'Before sending: every room was cancelled', N'0', @X;
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @S int, @H int, @B int, @A int, @Ids varchar(100);
SELECT @S = [SuperID], @H = [HotelID], @B = [BookingID], @A = [RoomA] FROM #Ctx;
EXECUTE #Ask;
EXECUTE #Take N'Maybe told: the mail', N'1/2/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 3;
SELECT @Ids = STRING_AGG(CONVERT(varchar(20), [ConfirmationID]), ',') FROM [booking].[RoomConfirmations]
WHERE  [BookingID] = @B;
EXECUTE [booking].[RetryConfirmationMails] @Ids, @S, 'T050', 1;
UPDATE [booking].[BookingRooms] SET [Status] = 3 WHERE [BookingRoomID] = @A;
EXECUTE #Ask;
EXECUTE #State @X OUTPUT;
EXECUTE #Check N'Maybe told: cancelled before it was mailed again', N'A14 A30* B10*', @X;
ROLLBACK TRANSACTION;
GO

/* ---------- Sınır ve alınmayan adres ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @S int, @H int, @B int, @A int, @C int;
SELECT @S = [SuperID], @H = [HotelID], @B = [BookingID], @A = [RoomA], @C = [RoomB] FROM #Ctx;
UPDATE [booking].[ConfirmationMails] SET [CreatedAt] = DATEADD(DAY, -1, [CreatedAt]);
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingConfirmationMailPerMinute';
EXECUTE #Ask;
EXECUTE #Take N'Limit: 0 in a minute is no mail', N'';
UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingConfirmationMailPerMinute';
EXECUTE #Take N'Limit: the first of the minute', N'1/2/a@test.invalid;bi@test.invalid';
EXECUTE #Mails 1, N'["bi@test.invalid"]';
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'/', MIN([WorkType]), N'/', MIN([MailState]), N'/', MAX([MailError])) FROM #List
WHERE  [BookingID] = @B;
EXECUTE #Check N'List: one address was refused', N'2/Waiting/Partial/["bi@test.invalid"]', @X;
UPDATE [booking].[BookingRooms] SET [DepartureDate] = '20360606' WHERE [BookingRoomID] = @C;
EXECUTE #Ask;
EXECUTE #Take N'Limit: the second waits', N'';
UPDATE [booking].[ConfirmationMails] SET [CreatedAt] = DATEADD(MINUTE, -2, SYSUTCDATETIME()) WHERE [HotelID] = @H;
UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingConfirmationMailPerHour';
EXECUTE #Take N'Limit: the hour is full', N'';
UPDATE [system].[SystemParameters] SET [IntValue] = 2 WHERE [Code] = 'BookingConfirmationMailPerHour';
EXECUTE #Take N'Limit: room in the minute and the hour', N'1/1/a@test.invalid;bi@test.invalid';
UPDATE [common].[Hotels] SET [Commons] = JSON_MODIFY([Commons], '$.commonaddress.email.reservation', N'a@test.invalid')
WHERE  [HotelID] = @H;
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'/', MIN([MailState])) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: the address was corrected on the card', N'1/Sending', @X;
ROLLBACK TRANSACTION;
GO

/* ---------- 5) Yeniden gönderme ---------- */
DECLARE @No int = 1, @Test nvarchar(200), @Step nvarchar(400), @Expected nvarchar(40), @Ids varchar(100), @User int,
        @Call nvarchar(4000);
DECLARE @Cases TABLE ([No] int IDENTITY(1, 1), [Test] nvarchar(200), [Step] nvarchar(400), [Expected] nvarchar(40));
INSERT INTO @Cases ([Test], [Step], [Expected])
VALUES (N'Retry: Read is not enough', N'EXECUTE #Mails 3; EXECUTE #Grant 10294, 10444', N'50403'),
       (N'Retry: Update is enough', N'EXECUTE #Mails 3; EXECUTE #Grant 10294, 10442', N'OK'),
       (N'Retry: not while it is being sent', N'EXECUTE #Grant 10294, 10442', N'50409'),
       (N'Retry: not after it was sent', N'EXECUTE #Mails 1; EXECUTE #Grant 10294, 10442', N'50409'),
       (N'Retry: mail is off', N'EXECUTE #Mails 3; EXECUTE #Grant 10294, 10442; UPDATE [system].[SystemParameters]
        SET [IntValue] = 0 WHERE [Code] = ''BookingConfirmationMail''', N'50422');
WHILE @No <= (SELECT MAX([No]) FROM @Cases)   -- deneme sayısı kadar
BEGIN
    SELECT @Test = [Test], @Step = [Step], @Expected = [Expected] FROM @Cases WHERE [No] = @No;
    BEGIN TRANSACTION;
    EXECUTE #Setup;
    EXECUTE #Ask;
    DELETE FROM #Mail;
    INSERT INTO #Mail EXECUTE [booking].[TakeConfirmationMail];
    EXECUTE sys.sp_executesql @Step;
    SELECT @Ids = STRING_AGG(CONVERT(varchar(20), C.[ConfirmationID]), ','), @User = MAX(T.[UserID])
    FROM   [booking].[RoomConfirmations] AS C INNER JOIN #Ctx AS T ON T.[BookingID] = C.[BookingID];
    SET @Call = CONCAT(N'EXECUTE [booking].[RetryConfirmationMails] ''', @Ids, N''', ', @User, N', ''T050'', 1');
    EXECUTE #Try @Test, @Expected, @Call;
    ROLLBACK TRANSACTION;
    SET @No += 1;
END;
GO

/* ---------- 6) Adreslerin portal kullanıcılarından doldurulması ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @X nvarchar(400), @H int, @O int, @ID int, @Grants nvarchar(400);
SELECT @H = [HotelID], @O = [OtherHotelID] FROM #Ctx;
SELECT @ID = MAX([UsersID]) FROM [system].[Users];
UPDATE [system].[Users] SET [Active] = 9 WHERE [Grants] LIKE N'%hotels%';
UPDATE [common].[Hotels] SET [Commons] = N'{"commonaddress":{"email":{"main":"x@test.invalid","reservation":""}}}'
WHERE  [HotelID] = @H;
SET @Grants = CONCAT(N'{"hotels":[{"Item":"', @H, N'"},{"Item":"', @O, N'"}]}');
INSERT INTO [system].[Users] ([UsersID], [FirstName], [LastName], [FullName], [LoginName], [ProfileID], [UserType],
                              [Status], [EmailAddress], [Grants])
VALUES (@ID + 1, N'T050', N'P2', N'T050 P2', N't050-p2@test.invalid', -1, 1033, 1, N'z@test.invalid', @Grants),
       (@ID + 2, N'T050', N'P1', N'T050 P1', N't050-p1@test.invalid', -1, 1033, 1, N' MI@test.invalid ', @Grants),
       (@ID + 3, N'T050', N'IN', N'T050 IN', N't050-in@test.invalid', -1, 1031, 1, N'a@test.invalid', @Grants),
       (@ID + 4, N'T050', N'OF', N'T050 OF', N't050-of@test.invalid', -1, 1033, 5, N'b@test.invalid', @Grants);
EXECUTE [booking].[ImportHotelMailAddresses] @Apply = 0;
SELECT @X = JSON_VALUE([Commons], '$.commonaddress.email.reservation') FROM [common].[Hotels] WHERE [HotelID] = @H;
EXECUTE #Check N'Addresses: a trial writes nothing', N'', @X;
EXECUTE [booking].[ImportHotelMailAddresses] @Apply = 1;
SELECT @X = CONCAT(JSON_VALUE([Commons], '$.commonaddress.email.reservation'), N'/',
                   JSON_VALUE([Commons], '$.commonaddress.email.main'))
FROM   [common].[Hotels] WHERE [HotelID] = @H;
EXECUTE #Check N'Addresses: the first active portal user, not our staff', N'mi@test.invalid/x@test.invalid', @X;
SELECT @X = JSON_VALUE([Commons], '$.commonaddress.email.reservation') FROM [common].[Hotels] WHERE [HotelID] = @O;
EXECUTE #Check N'Addresses: a filled card is kept', N' BI@test.invalid; a@test.invalid,wrong', @X;
ROLLBACK TRANSACTION;
GO

DECLARE @Results TABLE ([TestNo] int, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400));
DECLARE @Count int = CONVERT(int, SESSION_CONTEXT(N'T050'));
DECLARE @Failed int;

INSERT INTO @Results ([TestNo], [Test], [Expected], [Actual])
SELECT N.[No], J.[Test], J.[Expected], J.[Actual]
FROM  (SELECT TOP (@Count) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No] FROM sys.all_columns) AS N
       CROSS APPLY OPENJSON(CONVERT(nvarchar(4000), SESSION_CONTEXT(CONCAT(N'T050.', N.[No]))))
                   WITH ([Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400)) AS J;

SELECT IIF([Expected] = [Actual], N'OK', N'FAILED') AS [Result], [Test], [Expected], [Actual]
FROM   @Results
ORDER BY [TestNo];

SET @Failed = (SELECT COUNT(*) FROM @Results WHERE [Expected] <> [Actual]);
IF @Failed > 0 OR @Count <> 75
    RAISERROR(N'T050: %d of %d tests failed.', 16, 1, @Failed, @Count);
ELSE
    PRINT CONCAT(N'T050: all ', @Count, N' tests passed.');
GO
