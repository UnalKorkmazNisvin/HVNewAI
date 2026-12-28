/* ============================================================================
   HappyVerse - SQL kabul testi T049: otel teyidinin takibi (Sql\134, Sql\130)
   Kalıcı değişiklik bırakmaz: her deneme transaction içinde yapılır ve ROLLBACK ile geri alınır. Giriş
   ('BookingEntryOpen') yalnızca o transaction içinde açılır. Rezervasyonu test kendisi yazar (2036); gerçek kayda
   dokunmaz, hiçbir şey göndermez. Yalnızca kullanılan sıra numaraları ilerler.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T049_booking_confirmations.sql
   Kapsam:
     - İstek  : yeni, değişiklik, iptal; otelin bilmediği istek yenilenir ya da düşer; otel değişikliği iki istektir
     - Motor  : SaveBooking, CancelBooking ve ReopenBooking isteği üretir; voucher değişince teyit düşmez
     - Cevap  : teyit, ret, düzeltme; eski sürüm ve eski istek 409; ret nedeni zorunlu; yetki
     - Süre   : 24 saat, yakın girişte 4 saat; satış tarihi ilerideyse bekler
     - Aktarım: eskinin geçmişteki gönderimi, oteli değişen oda, yabancı satır varken durma (eski tablolara dokunmaz)
     - Liste  : reddedilen, süresi geçen, gönderilmemiş; giriş kapalıyken boş
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 10000;
GO

DROP TABLE IF EXISTS #Ctx, #List, #Card;
DROP PROCEDURE IF EXISTS #Setup, #Check, #Try, #Grant, #State;
GO
EXECUTE sys.sp_set_session_context N'T049', 0;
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
CREATE TABLE #Card
(
    [ConfirmationID] int, [BookingRoomID] int, [HotelID] int, [HotelCode] varchar(60), [HotelName] nvarchar(max),
    [RequestType] int, [Status] int, [IsCurrent] bit, [SendFrom] date, [SentAt] datetime2(0), [SentChannelID] int,
    [DueAt] datetime2(0), [AnsweredAt] datetime2(0), [AnswerChannelID] int, [ConfirmationNo] varchar(40),
    [Reason] nvarchar(400), [CreatedBy] int, [CreatedAt] datetime2(0), [UpdatedBy] int,
    [UpdatedByName] nvarchar(200), [UpdatedAt] datetime2(0), [RowVersion] bigint
);
GO
CREATE PROCEDURE #Check (@Test nvarchar(200), @Expected nvarchar(400), @Actual nvarchar(400))
AS
BEGIN
    -- Sonuçlar oturum bağlamında durur: ROLLBACK tabloyu silerdi.
    DECLARE @No int = ISNULL(TRY_CONVERT(int, SESSION_CONTEXT(N'T049')), 0) + 1;
    DECLARE @Key sysname = CONCAT(N'T049.', @No);
    DECLARE @Value nvarchar(1200) = (SELECT @Test AS [Test], ISNULL(@Expected, N'') AS [Expected],
                                            ISNULL(@Actual, N'(null)') AS [Actual] FOR JSON PATH,
                                            WITHOUT_ARRAY_WRAPPER);
    EXECUTE sys.sp_set_session_context @Key, @Value;
    EXECUTE sys.sp_set_session_context N'T049', @No;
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
    VALUES (@Super, N'T049', N'SUPER', N'T049 SUPER', N't049-super@test.invalid', [system].[SuperProfileID]()),
           (@User, N'T049', N'USER', N'T049 USER', N't049-user@test.invalid', -1);
    SET @Geo = (SELECT MIN([GeographicID]) FROM [system].[Geographics]);

    UPDATE P
    SET    [IntValue] = V.[IntValue]
    FROM   [system].[SystemParameters] AS P
           INNER JOIN (VALUES ('BookingEntryOpen', 1), ('BookingConfirmHours', 24), ('BookingConfirmUrgentHours', 4),
                              ('BookingConfirmUrgentDays', 3)) AS V ([Code], [IntValue])
                   ON V.[Code] = P.[Code];

    INSERT INTO [booking].[Bookings] ([BookingID], [OperatorID], [Voucher], [SoldDate], [ArrivalDate], [DepartureDate],
                                      [MarketID], [CountryID], [ServiceID], [Status])
    VALUES (@B, @OperatorID, 'T049-VOUCHER', '20260601', '20360601', '20360604', @Geo, @Geo, 100541, 1);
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
    VALUES (@G1, @B, 1, N'Test', N'T049ONE', '19900101'), (@G2, @B, 2, N'Test', N'T049TWO', '19910101');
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
/* @Call '~' ile ayrılmış adımlardır; son adım denenir, öncekiler hazırlıktır. {b} rezervasyon, {a} ve {c} odalar,
   {h} başka bir otel, {s} tam yetkili, {u} sınırlı kullanıcı, {v} rezervasyonun sürümü, {ca} ve {cb} odaların son
   isteği, {va} A'nınkinin sürümü, {oa} A'nın ilk isteği. Hata numarası yoksa 'OK'. */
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
        SELECT @Step = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@Step,
                       N'{b}', C.[BookingID]), N'{a}', C.[RoomA]), N'{c}', C.[RoomB]), N'{h}', C.[OtherHotelID]),
                       N'{s}', C.[SuperID]), N'{u}', C.[UserID]),
                       N'{v}', (SELECT CONVERT(bigint, B.[Version]) FROM [booking].[Bookings] AS B
                                WHERE B.[BookingID] = C.[BookingID])),
                       N'{ca}', ISNULL(A.[ConfirmationID], 0)), N'{va}', ISNULL(A.[Version], 0)),
                       N'{cb}', ISNULL((SELECT MAX(Z.[ConfirmationID]) FROM [booking].[RoomConfirmations] AS Z
                                        WHERE Z.[BookingRoomID] = C.[RoomB] AND Z.[IsCurrent] = 1), 0)),
                       N'{oa}', ISNULL((SELECT MIN(Z.[ConfirmationID]) FROM [booking].[RoomConfirmations] AS Z
                                        WHERE Z.[BookingRoomID] = C.[RoomA]), 0))
        FROM   #Ctx AS C
               OUTER APPLY (SELECT TOP (1) Z.[ConfirmationID], CONVERT(bigint, Z.[Version]) AS [Version]
                            FROM   [booking].[RoomConfirmations] AS Z
                            WHERE  Z.[BookingRoomID] = C.[RoomA] AND Z.[IsCurrent] = 1
                            ORDER BY Z.[ConfirmationID] DESC) AS A;
        BEGIN TRY
            EXECUTE sys.sp_executesql @Step;
        END TRY
        BEGIN CATCH
            SET @Actual = CONCAT(ERROR_NUMBER(), N'');
            IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
                SET @Actual = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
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

/* ---------- 1) İstekler ve cevaplar: her deneme ayrı transaction'dadır ---------- */
DECLARE @Req nvarchar(200) = N'EXECUTE [booking].[RequestConfirmations] {b}, {s}, ''T049''';
DECLARE @Sent nvarchar(300) = N'~EXECUTE [booking].[SetConfirmationsSent] ''{ca},{cb}'', 3, {s}, ''T049'', 1';
DECLARE @SentA nvarchar(300) = N'~EXECUTE [booking].[SetConfirmationsSent] ''{ca}'', 3, {s}, ''T049'', 1';
DECLARE @Yes nvarchar(300) = N'~EXECUTE [booking].[SetConfirmationAnswer] {ca}, {va}, 1, ''T049-NO'', N'''', {s},
                                        ''T049'', 1';
DECLARE @No nvarchar(300) = N'~EXECUTE [booking].[SetConfirmationAnswer] {ca}, {va}, 0, '''', N''full'', {s},
                                       ''T049'', 1';
DECLARE @Cancel nvarchar(400) = N'~EXECUTE [booking].[CancelBooking] @BookingID = {b}, @RowVersion = {v},
                                          @ReasonID = 14954, @UserId = {s}, @UserTerminal = ''T049'', @IsQuiet = 1';
DECLARE @Reopen nvarchar(400) = N'~EXECUTE [booking].[ReopenBooking] @BookingID = {b}, @RowVersion = {v},
            @ReasonID = 14954, @OverrideReason = N''T049'', @UserId = {s}, @UserTerminal = ''T049'', @IsQuiet = 1';
DECLARE @Save nvarchar(400) = N'~EXECUTE [booking].[SaveBooking] @BookingID = {b}, @RowVersion = {v}, @UserId = {s},
                                        @UserTerminal = ''T049'', @IsQuiet = 1, @Document = N''';
DECLARE @Name nvarchar(300) = N'~UPDATE [booking].[BookingGuests] SET [LastName] = N''T049NEW''
                                 WHERE [BookingID] = {b} AND [GuestNo] = 1~' + @Req;
DECLARE @Room nvarchar(100) = N'~UPDATE [booking].[BookingRooms] SET ';
DECLARE @Cases TABLE ([No] int IDENTITY(1, 1), [Test] nvarchar(200), [Call] nvarchar(4000), [Expected] nvarchar(40),
                      [State] nvarchar(200));
DECLARE @CaseNo int = 1, @Test nvarchar(200), @Call nvarchar(4000), @Expected nvarchar(40), @State nvarchar(200);
DECLARE @X nvarchar(400);

INSERT INTO @Cases ([Test], [Call], [Expected], [State])
VALUES (N'New: one request per room', @Req, N'OK', N'A10* B10*'),
       (N'New: asking twice changes nothing', @Req + N'~' + @Req, N'OK', N'A10* B10*'),
       (N'New: not told yet, the room changes', @Req + @Name, N'OK', N'A14 A10* B10*'),
       (N'New: not told yet, cancelled', @Req + @Cancel, N'OK', N'A14 B14'),
       (N'New: a request, test or option is not told', @Room + N'[Status] = 2 WHERE [BookingRoomID] = {a}~' + @Req,
        N'OK', N'B10*'),
       (N'New: a finished stay is not told', @Room + N'[ArrivalDate] = ''20260101'', [DepartureDate] = ''20260105''
        WHERE [BookingRoomID] = {a}~' + @Req, N'OK', N'B10*'),
       (N'Sent: both rooms', @Req + @Sent, N'OK', N'A11* B11*'),
       (N'Sent: the guest changes', @Req + @SentA + @Name, N'OK', N'A14 A20* B10*'),
       (N'Sent: a change that is not told changes again', @Req + @SentA + @Name + REPLACE(@Name, N'T049NEW', N'T049X'),
        N'OK', N'A14 A24 A20* B10*'),
       (N'Confirmed: dates change', @Req + @SentA + @Yes + @Room + N'[DepartureDate] = ''20360605''
        WHERE [BookingRoomID] = {a}~' + @Req, N'OK', N'A12 A20* B10*'),
       (N'Confirmed: the board changes', @Req + @SentA + @Yes + @Room + N'[BoardID] = NULL
        WHERE [BookingRoomID] = {a}~' + @Req, N'OK', N'A12 A20* B10*'),
       (N'Confirmed: a new voucher keeps the confirmation', @Req + @SentA + @Yes + @Save + N'{"voucher":"T049-X"}''',
        N'OK', N'A12* B10*'),
       (N'Confirmed: honeymoon and direct payment keep the confirmation', @Req + @SentA + @Yes + @Room
        + N'[IsHoneymoon] = 1, [IsDirectPayment] = 1 WHERE [BookingRoomID] = {a}~' + @Req, N'OK', N'A12* B10*'),
       (N'Confirmed: SaveBooking to request cancels at the hotel', @Req + @SentA + @Yes + @Save
        + N'{"reasonID":14954,"status":2}''', N'OK', N'A12 A30* B14'),
       (N'Sent: another hotel', @Req + @SentA + @Room + N'[HotelID] = {h}, [RoomID] = NULL
        WHERE [BookingRoomID] = {a}~' + @Req, N'OK', N'A14 A10* A30* B10*'),
       (N'Not sent: another hotel', @Req + @Room + N'[HotelID] = {h}, [RoomID] = NULL
        WHERE [BookingRoomID] = {a}~' + @Req, N'OK', N'A14 A10* B10*'),
       (N'Cancel: told rooms', @Req + @Sent + @Cancel, N'OK', N'A14 A30* B14 B30*'),
       (N'Cancel: one room', @Req + @Sent + @Cancel + N', @BookingRoomIDs = ''{a}''', N'OK', N'A14 A30* B11*'),
       (N'Reopen: the hotel does not know the cancellation', @Req + @SentA + @Yes + @Cancel + @Reopen, N'OK',
        N'A12 A34 A20* B14 B10*'),
       (N'Reopen: the hotel knows the cancellation', @Req + @SentA + @Cancel + @SentA + @Reopen, N'OK',
        N'A14 A34 A10* B14 B10*'),
       (N'Answer: confirmed', @Req + @SentA + @Yes, N'OK', N'A12* B10*'),
       (N'Answer: before it was marked as sent', @Req + @Yes, N'OK', N'A12* B10*'),
       (N'Answer: rejected', @Req + @SentA + @No, N'OK', N'A13* B10*'),
       (N'Answer: corrected', @Req + @SentA + @No + @Yes, N'OK', N'A12* B10*'),
       (N'Answer: a rejection does not cancel, a change is asked again', @Req + @SentA + @No + @Name, N'OK',
        N'A13 A20* B10*'),
       (N'Answer: the reason is required', @Req + @SentA + REPLACE(@No, N'full', N' '), N'50400', NULL),
       (N'Answer: old version', @Req + @SentA + REPLACE(@Yes, N'{va}', N'1'), N'50409', NULL),
       (N'Answer: the room has changed since', @Req + @SentA + @Name + REPLACE(@Yes, N'{ca}', N'{oa}'), N'50409',
        NULL),
       (N'Answer: unknown request', REPLACE(@Yes, N'~', N''), N'50404', NULL),
       (N'Answer: Read is not enough', @Req + N'~EXECUTE #Grant 10294, 10444' + REPLACE(@Yes, N'{s}', N'{u}'),
        N'50403', NULL),
       (N'Answer: Update is enough', @Req + N'~EXECUTE #Grant 10294, 10442' + REPLACE(@Yes, N'{s}', N'{u}'), N'OK',
        N'A12* B10*'),
       (N'Sent: twice', @Req + @SentA + @SentA, N'50409', NULL),
       (N'Sent: one of two is already sent', @Req + @SentA + @Sent, N'50409', NULL),
       (N'Sent: not a number', @Req + REPLACE(@SentA, N'{ca}', N'{ca},x'), N'50400', NULL),
       (N'Sent: by mail only the server can', @Req + REPLACE(@SentA, N', 3,', N', 1,'), N'50400', NULL),
       (N'Entry closed: no answer', @Req + N'~UPDATE [system].[SystemParameters] SET [IntValue] = 0
        WHERE [Code] = ''BookingEntryOpen''' + @Yes, N'50422', NULL);

WHILE @CaseNo <= (SELECT MAX([No]) FROM @Cases)   -- deneme sayısı kadar
BEGIN
    SELECT @Test = [Test], @Call = IIF([Call] LIKE N'~%', STUFF([Call], 1, 1, N''), [Call]), @Expected = [Expected],
           @State = [State]
    FROM   @Cases WHERE [No] = @CaseNo;
    BEGIN TRANSACTION;
    EXECUTE #Setup;
    EXECUTE #Try @Test, @Expected, @Call;
    IF @State IS NOT NULL
    BEGIN
        SET @X = NULL;
        EXECUTE #State @X OUTPUT;
        SET @Test = CONCAT(@Test, N': result');
        EXECUTE #Check @Test, @State, @X;
    END;
    ROLLBACK TRANSACTION;
    SET @CaseNo += 1;
END;
GO

/* ---------- 2) Süre ve iş listesi ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @S int, @U int, @B int, @A int, @C int, @H int, @X nvarchar(400), @Ids varchar(100), @Id int, @V bigint;
DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
SELECT @S = [SuperID], @U = [UserID], @B = [BookingID], @A = [RoomA], @C = [RoomB], @H = [HotelID] FROM #Ctx;

SELECT @X = CONCAT(COUNT(*), N'/', SUM(P.[IntValue])) FROM [system].[SystemParameters] AS P
WHERE  P.[Code] = 'BookingConfirmationMail';
EXECUTE #Check N'Mail: the switch exists and is off', N'1/0', @X;

UPDATE [booking].[BookingRooms]
SET    [ArrivalDate] = DATEADD(DAY, 2, @Today), [DepartureDate] = DATEADD(DAY, 5, @Today)
WHERE  [BookingRoomID] = @A;
UPDATE [booking].[BookingRooms]
SET    [ArrivalDate] = DATEADD(DAY, 3, @Today), [DepartureDate] = DATEADD(DAY, 6, @Today)
WHERE  [BookingRoomID] = @C;
EXECUTE [booking].[RequestConfirmations] @B, @S, 'T049';
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'/', MIN([WorkType]), N'/', MAX([WorkType]), N'')
FROM   #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: requests that are not sent', N'2/NotSent/NotSent', @X;

SELECT @Ids = STRING_AGG(CONVERT(varchar(20), [ConfirmationID]), ',') FROM [booking].[RoomConfirmations]
WHERE  [BookingID] = @B;
EXECUTE [booking].[SetConfirmationsSent] @Ids, 2, @S, 'T049', 1;
SELECT @X = STRING_AGG(CONCAT(DATEDIFF(HOUR, [SentAt], [DueAt]), N':', [SentChannelID]), N'/')
            WITHIN GROUP (ORDER BY [BookingRoomID])
FROM   [booking].[RoomConfirmations] WHERE [BookingID] = @B;
EXECUTE #Check N'Due: 4 hours when the arrival is in 2 days, 24 hours in 3 days', N'4:2/24:2', @X;

UPDATE [booking].[RoomConfirmations] SET [DueAt] = DATEADD(MINUTE, -1, SYSUTCDATETIME()) WHERE [BookingRoomID] = @A;
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H, @WorkType = 'Waiting';
SELECT @X = STRING_AGG(CONCAT(IIF([BookingRoomID] = @A, N'A', N'B'), N':', [WorkType]), N'/')
            WITHIN GROUP (ORDER BY [BookingRoomID])
FROM   #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: overdue is work, waiting only when asked', N'A:Overdue/B:Waiting', @X;

SELECT @Id = [ConfirmationID], @V = CONVERT(bigint, [Version]) FROM [booking].[RoomConfirmations]
WHERE  [BookingRoomID] = @C;
EXECUTE [booking].[SetConfirmationAnswer] @Id, @V, 0, '', N'No room', @S, 'T049', 1;
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H, @WorkType = 'Rejected';
SELECT @X = CONCAT(COUNT(*), N'/', MAX([Reason]), N'/', MAX([RoomStatus])) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: rejected; the room stays confirmed in the booking', N'1/No room/1', @X;

INSERT INTO #Card EXECUTE [booking].[GetBookingConfirmations] @UserId = @S, @BookingID = @B;
SELECT @X = CONCAT(COUNT(*), N'/', MAX([Reason]), N'/', MAX(IIF([Status] = 3, [UpdatedByName], N''))) FROM #Card;
EXECUTE #Check N'Card: the history of the booking', N'2/No room/T049 SUPER', @X;

EXECUTE #Grant 10292, 10444;
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @U, @HotelID = @H;
SELECT @X = CONCAT(COUNT(*), N'') FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'List: Read is enough', N'2', @X;

UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingEntryOpen';
DELETE FROM #List;
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S;
SELECT @X = CONCAT(COUNT(*), N'') FROM #List;
EXECUTE #Check N'Entry closed: the list is empty', N'0', @X;
ROLLBACK TRANSACTION;
GO

BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @S int, @B int, @H int, @X nvarchar(400);
DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
SELECT @S = [SuperID], @B = [BookingID], @H = [HotelID] FROM #Ctx;
UPDATE [booking].[BookingRooms] SET [SoldDate] = DATEADD(DAY, 10, @Today) WHERE [BookingID] = @B;
EXECUTE [booking].[RequestConfirmations] @B, @S, 'T049';
INSERT INTO #List EXECUTE [booking].[GetConfirmationsList] @UserId = @S, @HotelID = @H, @WorkType = 'Later';
SELECT @X = CONCAT(COUNT(*), N'/', DATEDIFF(DAY, @Today, MIN([SendFrom]))) FROM #List WHERE [BookingID] = @B;
EXECUTE #Check N'Later: waits for the sales date', N'2/10', @X;
UPDATE [booking].[BookingRooms] SET [SoldDate] = @Today WHERE [BookingID] = @B;
EXECUTE [booking].[RequestConfirmations] @B, @S, 'T049';
SELECT @X = CONCAT(COUNT(*), N'/', DATEDIFF(DAY, @Today, MAX([SendFrom]))) FROM [booking].[RoomConfirmations]
WHERE  [BookingID] = @B;
EXECUTE #Check N'Later: the sales date comes back, the same requests go today', N'2/0', @X;
ROLLBACK TRANSACTION;
GO

BEGIN TRANSACTION;
EXECUTE #Setup;
EXECUTE #Grant 10292, 0;
EXECUTE #Try N'List: no grant', N'50403', N'EXECUTE [booking].[GetConfirmationsList] @UserId = {u}';
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
EXECUTE #Try N'List: unknown work type', N'50400',
        N'EXECUTE [booking].[GetConfirmationsList] @UserId = {s}, @WorkType = ''Other''';
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
EXECUTE #Try N'Import: not when the entry is open', N'50422', N'EXECUTE [booking].[ImportConfirmations] @Apply = 0';
ROLLBACK TRANSACTION;
GO

BEGIN TRANSACTION;
EXECUTE #Setup;
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingEntryOpen';
EXECUTE #Try N'Import: stops when there are rows it did not write', N'50422',
        N'EXECUTE [booking].[RequestConfirmations] {b}, {s}, ''T049''~EXECUTE [booking].[ImportConfirmations]';
ROLLBACK TRANSACTION;
GO
BEGIN TRANSACTION;
EXECUTE #Setup;
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingEntryOpen';
EXECUTE #Try N'Import: stops when an imported row has changed', N'50422',
        N'EXECUTE [booking].[RequestConfirmations] {b}, {s}, ''HVIMPORT''~UPDATE [booking].[RoomConfirmations]
          SET [UpdatedTerminal] = ''T049'' WHERE [ConfirmationID] = {ca}~EXECUTE [booking].[ImportConfirmations]';
ROLLBACK TRANSACTION;
GO

/* ---------- 3) Eski gönderimlerin sınıflanması. Gönderimler uydurmadır, eski tablolar okunmaz ve yazılmaz. ----------
   [Sends]: oda harfi, otel (= odanın, x başka), hâli (L bugünkü, P geçmiş), tür, durum.
   A odasının misafiri dün giriş yapmışsa [InHouseA] 1'dir. */
DECLARE @Cases TABLE ([No] int IDENTITY(1, 1), [Test] nvarchar(200), [Sends] nvarchar(200), [CancelA] bit,
                      [State] nvarchar(200), [Notes] nvarchar(200), [InHouseA] bit NOT NULL DEFAULT (0));
DECLARE @No int = 1, @Test nvarchar(200), @Sends nvarchar(200), @CancelA bit, @State nvarchar(200),
        @Notes nvarchar(200), @X nvarchar(400), @B int, @InHouseA bit;
DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

INSERT INTO @Cases ([Test], [Sends], [CancelA], [State], [Notes])
VALUES (N'never sent', N'', 0, N'A10* B10*', N''),
       (N'sent and confirmed', N'A=L12 B=L11', 0, N'A12* B11*', N''),
       (N'sent before, still confirmed: a change', N'A=P11 B=L12', 0, N'A14 A20* B12*', N'A:SentBefore'),
       (N'confirmed before, still confirmed: a change', N'A=P12 B=L12', 0, N'A12 A20* B12*', N'A:SentBefore'),
       (N'sent before, cancelled now: a cancellation', N'A=P11 B=L12', 1, N'A14 A30* B12*', N'A:SentBefore'),
       (N'sent now, cancelled now: a cancellation', N'A=L12 B=L12', 1, N'A12 A30* B12*', N''),
       (N'the cancellation was sent', N'A=L31 B=L12', 1, N'A31* B12*', N''),
       (N'the cancellation was sent before', N'A=P31 B=L12', 1, N'B12*', N''),
       (N'the cancellation was sent before, open again: new', N'A=P31 B=L12', 0, N'A10* B12*', N''),
       (N'sent before and now: only now counts', N'A=P11 A=L22 B=L12', 0, N'A22* B12*', N''),
       (N'another hotel knows the room: only a warning', N'AxP11 A=L11 B=L12', 0, N'A11* B12*',
        N'A:OldHotelNotCancelled'),
       (N'another hotel, the new one was not told', N'AxP12 B=L12', 0, N'A10* B12*', N'A:OldHotelNotCancelled'),
       (N'another hotel knows the cancellation', N'AxP31 A=L11 B=L12', 0, N'A11* B12*', N'');
INSERT INTO @Cases ([Test], [Sends], [CancelA], [State], [Notes], [InHouseA])
VALUES (N'never sent, the guest is at the hotel: not new', N'', 0, N'A12* B10*', N'', 1),
       (N'sent before, the guest is at the hotel: a change', N'A=P11 B=L12', 0, N'A14 A20* B12*', N'A:SentBefore', 1);

CREATE TABLE #OldSends ([BookingRoomID] int NOT NULL, [HotelID] int NOT NULL, [IsLast] bit NOT NULL,
                        [RequestType] tinyint NOT NULL, [Status] tinyint NOT NULL, [SentAt] datetime2(0) NOT NULL,
                        [AnsweredAt] datetime2(0) NULL, PRIMARY KEY ([BookingRoomID], [HotelID], [IsLast]));
CREATE TABLE #OldSendNotes ([Note] varchar(30) NOT NULL, [BookingID] int NOT NULL, [BookingRoomID] int NOT NULL,
                            [HotelID] int NOT NULL, [SentAt] datetime2(0) NOT NULL);

WHILE @No <= (SELECT MAX([No]) FROM @Cases)   -- deneme sayısı kadar
BEGIN
    SELECT @Test = CONCAT(N'Import: ', [Test]), @Sends = [Sends], @CancelA = [CancelA], @State = [State],
           @Notes = [Notes], @InHouseA = [InHouseA]
    FROM   @Cases WHERE [No] = @No;
    BEGIN TRANSACTION;
    EXECUTE #Setup;
    SET @B = (SELECT [BookingID] FROM #Ctx);
    UPDATE R SET [Status] = 3 FROM [booking].[BookingRooms] AS R INNER JOIN #Ctx AS C ON C.[RoomA] = R.[BookingRoomID]
    WHERE  @CancelA = 1;
    UPDATE R SET [ArrivalDate] = DATEADD(DAY, -1, @Today), [DepartureDate] = DATEADD(DAY, 2, @Today)
    FROM   [booking].[BookingRooms] AS R INNER JOIN #Ctx AS C ON C.[RoomA] = R.[BookingRoomID]
    WHERE  @InHouseA = 1;
    INSERT INTO #OldSends ([BookingRoomID], [HotelID], [IsLast], [RequestType], [Status], [SentAt], [AnsweredAt])
    SELECT IIF(S.[value] LIKE N'A%', C.[RoomA], C.[RoomB]),
           IIF(SUBSTRING(S.[value], 2, 1) = N'x', C.[OtherHotelID], C.[HotelID]),
           IIF(SUBSTRING(S.[value], 3, 1) = N'L', 1, 0), SUBSTRING(S.[value], 4, 1), SUBSTRING(S.[value], 5, 1),
           '20260601 10:00', NULL
    FROM   #Ctx AS C CROSS JOIN STRING_SPLIT(@Sends, N' ') AS S
    WHERE  S.[value] <> N'';
    EXECUTE [booking].[ApplyOldSends] @BookingID = @B;
    SET @X = NULL;
    EXECUTE #State @X OUTPUT;
    EXECUTE #Check @Test, @State, @X;
    SELECT @X = ISNULL(STRING_AGG(CONCAT(IIF(N.[BookingRoomID] = C.[RoomA], N'A:', N'B:'), N.[Note]), N' ')
                       WITHIN GROUP (ORDER BY N.[BookingRoomID]), N'')
    FROM   #OldSendNotes AS N CROSS JOIN #Ctx AS C;
    SET @Test = CONCAT(@Test, N'; list');
    EXECUTE #Check @Test, @Notes, @X;
    ROLLBACK TRANSACTION;   -- #OldSends ve #OldSendNotes da boşalır
    SET @No += 1;
END;
GO

DECLARE @Results TABLE ([TestNo] int, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400));
DECLARE @Count int = CONVERT(int, SESSION_CONTEXT(N'T049'));
DECLARE @Failed int;

INSERT INTO @Results ([TestNo], [Test], [Expected], [Actual])
SELECT N.[No], J.[Test], J.[Expected], J.[Actual]
FROM  (SELECT TOP (@Count) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No] FROM sys.all_columns) AS N
       CROSS APPLY OPENJSON(CONVERT(nvarchar(4000), SESSION_CONTEXT(CONCAT(N'T049.', N.[No]))))
                   WITH ([Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400)) AS J;

SELECT IIF([Expected] = [Actual], N'OK', N'FAILED') AS [Result], [Test], [Expected], [Actual]
FROM   @Results
ORDER BY [TestNo];

SET @Failed = (SELECT COUNT(*) FROM @Results WHERE [Expected] <> [Actual]);
IF @Failed > 0 OR @Count <> 107
    RAISERROR(N'T049: %d of %d tests failed.', 16, 1, @Failed, @Count);
ELSE
    PRINT CONCAT(N'T049: all ', @Count, N' tests passed.');
GO
