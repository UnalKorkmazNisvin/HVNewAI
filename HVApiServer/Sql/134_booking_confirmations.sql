/* ============================================================================
   HappyVerse - Rezervasyon, 5. aşama: otel teyidinin takibi (form 10292 liste, 10294 kart; 28.12.2026)
   Tekrar çalıştırılabilir. Önce 127, 129, 130 ve 131 çalışmış olmalıdır. 130 bu aşamada değişti, yeniden
   çalıştırılır: SaveBooking, CancelBooking ve ReopenBooking isteği aynı transaction'da üretir.
   HİÇBİR ŞEY GÖNDERMEZ: mail gönderen kod henüz yoktur ve 'BookingConfirmationMail' 0 ile kurulur. Giriş
   ('BookingEntryOpen') kapalıyken istek de üretilmez.

   Yeni tablo : [booking].[RoomConfirmations]   otele giden her yeni kayıt, değişiklik ve iptal bir satırdır
   Yordamlar  : RequestConfirmations    odanın bugünkü hâlini otelin bildiğiyle karşılaştırır, farkı sıraya koyar (iç)
                SetConfirmationsSent    telefonla ya da portaldan bildirileni "gönderildi" yapar
                SetConfirmationAnswer   otelin cevabını elle yazar: teyit no ya da ret nedeni
                GetConfirmationsList    iş listesi: reddedilen, süresi geçen ve gönderilmemiş istekler
                GetBookingConfirmations kartın teyit geçmişi
                ImportConfirmations     geçişte eskinin gönderim ve teyit durumunu alır
                ApplyOldSends           eskiden okunan gönderimleri sınıflar (iç; [ImportConfirmations] ve T049)
   Tetikleyici: TR_SystemParameters_BookingEntryOpen   130'un eski sürümü kuruluyken giriş açılamaz (422): o sürüm
                istek üretmez, otellere değişiklik ve iptal sessizce bildirilmezdi

   Kurallar
     - Otele yalnızca kesin oda bildirilir (eski kural); istek, test ve opsiyon bildirilmez.
     - Otel değişirse eski otele iptal, yeni otele yeni kayıt gider. Oda, pansiyon, tarih, kişi, misafir (ad, tip,
       doğum tarihi), balayı ya da "ödeme otele" değişirse teyit düşer ve değişiklik gider. Fiyat, uçuş, voucher ve
       not değişince gitmez. Misafir bilgisi burada saklanmaz; karşılaştırma özetle (SHA-256) yapılır.
     - Otelin henüz haberi olmayan istek değişirse yerine yenisi geçer; iptal olursa otele hiçbir şey gitmez.
     - Satış tarihi ileri olan kayıt o güne kadar sırada bekler (SendFrom). İptal beklemez.
     - Çıkışı geçmiş oda için istek üretilmez.
     - Ret, rezervasyonu iptal etmez; oda değişene, iptal edilene ya da otel teyit edene kadar iş listesinde durur.
     - Cevap süresi: 'BookingConfirmHours' (24); girişe 'BookingConfirmUrgentDays' (3) günden az kalmışsa
       'BookingConfirmUrgentHours' (4).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[booking].[RoomConfirmations]', N'U') IS NULL
    CREATE TABLE [booking].[RoomConfirmations]
    (
        [ConfirmationID]   int            NOT NULL IDENTITY (1, 1),
        [BookingID]        int            NOT NULL,
        [BookingRoomID]    int            NOT NULL,
        [HotelID]          int            NOT NULL,      -- isteğin gittiği otel; odanınki sonradan değişebilir
        [RequestType]      tinyint        NOT NULL,      -- 1 yeni, 2 değişiklik, 3 iptal (eski WebStatus)
        [Status]           tinyint        NOT NULL DEFAULT ((0)),   -- 0 sırada, 1 gönderildi, 2 teyitli, 3 reddedildi,
                                                                    -- 4 cevap gelmeden yerine yenisi geçti
        [IsCurrent]        tinyint        NOT NULL DEFAULT ((1)),   -- odanın bu oteldeki son isteği
        [Fingerprint]      binary(32)     NOT NULL,      -- otele bildirilen hâlin özeti
        [SendFrom]         date           NOT NULL,      -- bu günden önce gönderilmez
        [SentAt]           datetime2(0)   NULL,          -- UTC
        [SentChannelID]    tinyint        NULL,          -- 1 mail, 2 portal, 3 elle (telefon)
        [DueAt]            datetime2(0)   NULL,          -- UTC; son cevap zamanı
        [AnsweredAt]       datetime2(0)   NULL,
        [AnswerChannelID]  tinyint        NULL,
        [ConfirmationNo]   varchar(40)    NOT NULL DEFAULT (''),
        [Reason]           nvarchar(400)  NOT NULL DEFAULT (N''),
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL,
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL,
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_booking_RoomConfirmations] PRIMARY KEY CLUSTERED ([ConfirmationID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_booking_RoomConfirmations_Bookings] FOREIGN KEY ([BookingID])
            REFERENCES [booking].[Bookings] ([BookingID]),
        CONSTRAINT [FK_booking_RoomConfirmations_Rooms] FOREIGN KEY ([BookingRoomID])
            REFERENCES [booking].[BookingRooms] ([BookingRoomID]),
        CONSTRAINT [FK_booking_RoomConfirmations_Hotels] FOREIGN KEY ([HotelID])
            REFERENCES [common].[Hotels] ([HotelID]),
        CONSTRAINT [CK_booking_RoomConfirmations_Values]
            CHECK ([RequestType] BETWEEN 1 AND 3 AND [Status] <= 4 AND [IsCurrent] <= 1
                   AND ([SentChannelID] IS NULL OR [SentChannelID] BETWEEN 1 AND 3)
                   AND ([AnswerChannelID] IS NULL OR [AnswerChannelID] BETWEEN 1 AND 3)),
        CONSTRAINT [CK_booking_RoomConfirmations_State]
            CHECK (([Status] <> 0 OR [SentAt] IS NULL)
                   AND ([Status] NOT IN (1, 2, 3) OR ([SentAt] IS NOT NULL AND [DueAt] IS NOT NULL))
                   AND ([Status] NOT IN (2, 3) OR [AnsweredAt] IS NOT NULL)
                   AND ([Status] <> 4 OR [IsCurrent] = 0)),
        INDEX [UX_booking_RoomConfirmations_Current] UNIQUE ([BookingRoomID], [HotelID]) WHERE [IsCurrent] = 1,
        INDEX [IX_booking_RoomConfirmations_Booking] ([BookingID], [ConfirmationID]) WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_booking_RoomConfirmations_Open] ([Status], [DueAt])
            INCLUDE ([BookingID], [BookingRoomID], [HotelID], [RequestType], [SendFrom], [IsCurrent])
            WHERE [IsCurrent] = 1 AND [Status] IN (0, 1, 3) WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [booking].[RoomConfirmationsHistory]));
GO

-- Eksikse eklenir; var olan değer korunur.
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT V.[Code], V.[IntValue], V.[Notes]
FROM  (VALUES ('BookingConfirmationMail', 0, N'1: the server mails new, changed and cancelled rooms to the hotels'),
              ('BookingConfirmHours', 24, N'Hours a hotel has to answer a booking request'),
              ('BookingConfirmUrgentHours', 4, N'Hours a hotel has to answer when the arrival is near'),
              ('BookingConfirmUrgentDays', 3, N'Arrivals in less than this many days are urgent'))
              AS V ([Code], [IntValue], [Notes])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = V.[Code]);
GO

/* Otelin gördüğü bilgilerin özeti. Aynı bilgiler aynı özeti verir; misafirlerin sırası fark etmez. İç fonksiyon. */
CREATE OR ALTER FUNCTION [booking].[ConfirmationFingerprint]
(
    @BookingRoomID int
)
RETURNS TABLE
AS
RETURN
    SELECT CONVERT(binary(32), HASHBYTES('SHA2_256',
               CONCAT(CONVERT(nvarchar(max), R.[RoomID]), N'|', R.[BoardID], N'|',
                      CONVERT(char(8), R.[ArrivalDate], 112), N'|', CONVERT(char(8), R.[DepartureDate], 112), N'|',
                      R.[Adult], N'|', R.[Child], N'|', R.[Infant], N'|', R.[IsHoneymoon], N'|', R.[IsDirectPayment],
                      N'|', G.[Guests]))) AS [Fingerprint]
    FROM   [booking].[BookingRooms] AS R
           OUTER APPLY (SELECT STRING_AGG(CONVERT(nvarchar(max), X.[Guest]), NCHAR(30))
                                   WITHIN GROUP (ORDER BY X.[Guest]) AS [Guests]
                        FROM  (SELECT CONCAT(Z.[LastName], NCHAR(31), Z.[FirstName], NCHAR(31), Z.[GuestType],
                                             NCHAR(31), CONVERT(char(8), Z.[BirthDate], 112), NCHAR(31),
                                             IIF(Z.[BirthDate] IS NULL, Z.[Age], NULL)) AS [Guest]
                               FROM   [booking].[BookingRoomGuests] AS L
                                      INNER JOIN [booking].[BookingGuests] AS Z
                                              ON  Z.[BookingGuestID] = L.[BookingGuestID]
                                              AND Z.[Active] = 1
                               WHERE  L.[BookingRoomID] = R.[BookingRoomID]) AS X) AS G
    WHERE  R.[BookingRoomID] = @BookingRoomID;
GO

/* @SentAt'te (UTC) gönderilen isteğin son cevap zamanı. İç fonksiyon. */
CREATE OR ALTER FUNCTION [booking].[ConfirmationDueAt]
(
    @SentAt      datetime2(0),
    @ArrivalDate date
)
RETURNS TABLE
AS
RETURN
    SELECT DATEADD(HOUR, IIF(DATEDIFF(DAY, CONVERT(date, @SentAt AT TIME ZONE 'UTC'
                                                         AT TIME ZONE 'Turkey Standard Time'), @ArrivalDate) < P.[Days],
                             P.[UrgentHours], P.[Hours]), @SentAt) AS [DueAt]
    FROM  (SELECT ISNULL((SELECT MAX(S.[IntValue]) FROM [system].[SystemParameters] AS S
                          WHERE  S.[Code] = 'BookingConfirmHours'), 24) AS [Hours],
                  ISNULL((SELECT MAX(S.[IntValue]) FROM [system].[SystemParameters] AS S
                          WHERE  S.[Code] = 'BookingConfirmUrgentHours'), 4) AS [UrgentHours],
                  ISNULL((SELECT MAX(S.[IntValue]) FROM [system].[SystemParameters] AS S
                          WHERE  S.[Code] = 'BookingConfirmUrgentDays'), 3) AS [Days]) AS P;
GO

/* Odaların bugünkü hâlini otelin bildiği hâlle karşılaştırır ve farkı sıraya koyar. Fark yoksa bir şey yapmaz; ikinci
   kez çağrılması zararsızdır. İç yordam: çağıranın transaction'ı içinde, rezervasyon satırı kilitliyken çağrılır.
   @BookingID NULL: çıkışı geçmemiş bütün rezervasyonlar (geçiş, [ImportConfirmations]). */
CREATE OR ALTER PROCEDURE [booking].[RequestConfirmations]
(
    @BookingID    int         = NULL,
    @UserId       int         = NULL,
    @UserTerminal varchar(60) = 'HVSERVER'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    CREATE TABLE #Wanted ([BookingRoomID] int NOT NULL PRIMARY KEY, [BookingID] int NOT NULL, [HotelID] int NOT NULL,
                          [SendFrom] date NOT NULL, [Fingerprint] binary(32) NOT NULL);
    -- [IsTold]: otel odayı biliyor. İptal satırında: otel iptali biliyor.
    CREATE TABLE #Told ([ConfirmationID] int NOT NULL PRIMARY KEY, [BookingID] int NOT NULL,
                        [BookingRoomID] int NOT NULL, [HotelID] int NOT NULL, [RequestType] tinyint NOT NULL,
                        [IsTold] bit NOT NULL, [Fingerprint] binary(32) NOT NULL);
    CREATE TABLE #Requests ([BookingRoomID] int NOT NULL, [HotelID] int NOT NULL, [BookingID] int NOT NULL,
                            [RequestType] tinyint NOT NULL, [SendFrom] date NOT NULL,
                            [Fingerprint] binary(32) NOT NULL, PRIMARY KEY ([BookingRoomID], [HotelID]));

    INSERT INTO #Wanted ([BookingRoomID], [BookingID], [HotelID], [SendFrom], [Fingerprint])
    SELECT R.[BookingRoomID], R.[BookingID], R.[HotelID], IIF(R.[SoldDate] > @Today, R.[SoldDate], @Today),
           F.[Fingerprint]
    FROM   [booking].[BookingRooms] AS R
           CROSS APPLY [booking].[ConfirmationFingerprint](R.[BookingRoomID]) AS F
    WHERE (@BookingID IS NULL OR R.[BookingID] = @BookingID)
    AND    R.[Active] = 1
    AND    R.[Status] = 1
    AND    R.[DepartureDate] >= @Today
    OPTION (RECOMPILE);

    INSERT INTO #Told ([ConfirmationID], [BookingID], [BookingRoomID], [HotelID], [RequestType], [IsTold],
                       [Fingerprint])
    SELECT C.[ConfirmationID], C.[BookingID], C.[BookingRoomID], C.[HotelID], C.[RequestType],
           IIF(C.[SentAt] IS NOT NULL OR C.[RequestType] = 2, 1, 0), C.[Fingerprint]
    FROM   [booking].[RoomConfirmations] AS C WITH (UPDLOCK)
           INNER JOIN [booking].[BookingRooms] AS R
                   ON R.[BookingRoomID] = C.[BookingRoomID]
    WHERE (@BookingID IS NULL OR C.[BookingID] = @BookingID)
    AND    C.[IsCurrent] = 1
    AND    R.[DepartureDate] >= @Today
    OPTION (RECOMPILE);

    -- Otelin bildiği ama artık o otelde kesin olmayan oda: iptal
    INSERT INTO #Requests ([BookingRoomID], [HotelID], [BookingID], [RequestType], [SendFrom], [Fingerprint])
    SELECT T.[BookingRoomID], T.[HotelID], T.[BookingID], 3, @Today, T.[Fingerprint]
    FROM   #Told AS T
    WHERE  T.[RequestType] <> 3
    AND    T.[IsTold] = 1
    AND    NOT EXISTS (SELECT 1 FROM #Wanted AS W
                       WHERE W.[BookingRoomID] = T.[BookingRoomID] AND W.[HotelID] = T.[HotelID]);

    -- Otelin bilmediği oda yeni; değişen ya da iptali henüz gitmeden geri açılan oda değişikliktir.
    INSERT INTO #Requests ([BookingRoomID], [HotelID], [BookingID], [RequestType], [SendFrom], [Fingerprint])
    SELECT W.[BookingRoomID], W.[HotelID], W.[BookingID],
           CASE WHEN T.[ConfirmationID] IS NULL THEN 1
                WHEN T.[RequestType] = 3 THEN IIF(T.[IsTold] = 1, 1, 2)
                ELSE IIF(T.[IsTold] = 1, 2, 1) END,
           W.[SendFrom], W.[Fingerprint]
    FROM   #Wanted AS W
           LEFT JOIN #Told AS T
                  ON  T.[BookingRoomID] = W.[BookingRoomID]
                  AND T.[HotelID] = W.[HotelID]
    WHERE  T.[ConfirmationID] IS NULL
    OR     T.[RequestType] = 3
    OR     T.[Fingerprint] <> W.[Fingerprint];

    UPDATE C
    SET    [IsCurrent] = 0, [Status] = IIF(C.[Status] IN (0, 1), 4, C.[Status]), [UpdatedBy] = @UserId,
           [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
    FROM   #Told AS T
           INNER JOIN [booking].[RoomConfirmations] AS C
                   ON C.[ConfirmationID] = T.[ConfirmationID]
    WHERE  EXISTS (SELECT 1 FROM #Requests AS Q
                   WHERE Q.[BookingRoomID] = T.[BookingRoomID] AND Q.[HotelID] = T.[HotelID])
    OR    (T.[RequestType] <> 3
           AND NOT EXISTS (SELECT 1 FROM #Wanted AS W
                           WHERE W.[BookingRoomID] = T.[BookingRoomID] AND W.[HotelID] = T.[HotelID]));

    -- Satış tarihi değişen, hâlâ sıradaki istek
    UPDATE C
    SET    [SendFrom] = W.[SendFrom], [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
    FROM   #Wanted AS W
           INNER JOIN [booking].[RoomConfirmations] AS C
                   ON  C.[BookingRoomID] = W.[BookingRoomID]
                   AND C.[HotelID] = W.[HotelID]
                   AND C.[IsCurrent] = 1
    WHERE  C.[Status] = 0
    AND    C.[RequestType] <> 3
    AND    C.[SendFrom] <> W.[SendFrom]
    AND   (C.[SendFrom] > @Today OR W.[SendFrom] > @Today);

    INSERT INTO [booking].[RoomConfirmations] ([BookingID], [BookingRoomID], [HotelID], [RequestType], [Fingerprint],
                                               [SendFrom], [CreatedBy], [CreatedTerminal], [UpdatedBy],
                                               [UpdatedTerminal])
    SELECT Q.[BookingID], Q.[BookingRoomID], Q.[HotelID], Q.[RequestType], Q.[Fingerprint], Q.[SendFrom], @UserId,
           @UserTerminal, @UserId, @UserTerminal
    FROM   #Requests AS Q;
END
GO

/* Otele uygulama dışından bildirilen istekler; cevap süresi şimdi başlar. Biri bile sırada değilse hiçbiri yazılmaz. */
CREATE OR ALTER PROCEDURE [booking].[SetConfirmationsSent]
(
    @ConfirmationIDs varchar(max),
    @ChannelID       tinyint      = 3,      -- 2 portal, 3 elle
    @UserId          int,
    @UserTerminal    varchar(60),
    @IsQuiet         bit          = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @Count int;
    DECLARE @Asked TABLE ([ConfirmationID] int NOT NULL PRIMARY KEY);

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, NULL, 10442;

        SET @ChannelID = ISNULL(@ChannelID, 3);

        IF @ChannelID NOT IN (2, 3)
            EXECUTE [system].[RaiseError] 400, 0,
                N'Only a request told by phone or on the portal can be marked as sent.';

        IF EXISTS (SELECT 1 FROM STRING_SPLIT(@ConfirmationIDs, ',') AS V
                   WHERE  ISNULL(TRY_CONVERT(int, V.[value]), 0) <= 0)
            EXECUTE [system].[RaiseError] 400, 0, N'The list of requests is not valid.';

        INSERT INTO @Asked ([ConfirmationID])
        SELECT DISTINCT CONVERT(int, V.[value])
        FROM   STRING_SPLIT(@ConfirmationIDs, ',') AS V;
        SET @Count = @@ROWCOUNT;

        IF @Count = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The list of requests is not valid.';

        BEGIN TRANSACTION;

        UPDATE C
        SET    [Status] = 1, [SentAt] = @Now, [SentChannelID] = @ChannelID, [DueAt] = D.[DueAt], [UpdatedBy] = @UserId,
               [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   @Asked AS A
               INNER JOIN [booking].[RoomConfirmations] AS C
                       ON C.[ConfirmationID] = A.[ConfirmationID]
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = C.[BookingRoomID]
               CROSS APPLY [booking].[ConfirmationDueAt](@Now, R.[ArrivalDate]) AS D
        WHERE  C.[IsCurrent] = 1
        AND    C.[Status] = 0;

        IF @@ROWCOUNT <> @Count
            EXECUTE [system].[RaiseError] 409, 0,
                N'A request was already sent or the room has changed since. Please refresh the list.';

        COMMIT TRANSACTION;

        IF @IsQuiet = 0
            SELECT @Count AS [Requests], 1 AS [RequestResult];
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

/* Otelin cevabı. Yalnızca son istek cevaplanır; oda sonradan değiştiyse 409. Sıradaki istek cevaplanırsa o an elle
   bildirilmiş sayılır. Yanlış yazılan cevap yeniden yazılabilir; eskisi geçmiş tablosunda kalır. Ret nedeni zorunludur.
   Rezervasyona dokunmaz. */
CREATE OR ALTER PROCEDURE [booking].[SetConfirmationAnswer]
(
    @ConfirmationID int,
    @RowVersion     bigint,
    @IsConfirmed    bit,
    @ConfirmationNo varchar(40)   = '',
    @Reason         nvarchar(400) = N'',
    @UserId         int,
    @UserTerminal   varchar(60),
    @IsQuiet        bit           = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @Version bigint, @IsCurrent tinyint;

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, NULL, 10442;

        SET @ConfirmationNo = ISNULL(TRIM(@ConfirmationNo), '');
        SET @Reason = ISNULL(TRIM(@Reason), N'');

        IF @IsConfirmed IS NULL
            EXECUTE [system].[RaiseError] 400, 0, N'Say whether the hotel confirmed or rejected the request.';
        IF @IsConfirmed = 0 AND @Reason = N''
            EXECUTE [system].[RaiseError] 400, 0, N'The reason of the rejection is required.';

        BEGIN TRANSACTION;

        SELECT @Version = CONVERT(bigint, C.[Version]), @IsCurrent = C.[IsCurrent]
        FROM   [booking].[RoomConfirmations] AS C WITH (UPDLOCK, ROWLOCK)
        WHERE  C.[ConfirmationID] = @ConfirmationID;

        IF @Version IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'The request was not found.';
        IF @IsCurrent = 0
            EXECUTE [system].[RaiseError] 409, 0,
                N'The room has changed since this request. Please refresh and answer the last request.';
        IF ISNULL(@RowVersion, 0) <> @Version
            EXECUTE [system].[RaiseError] 409, 0, N'The request was changed by another user. Please refresh it.';

        UPDATE C
        SET    [Status] = IIF(@IsConfirmed = 1, 2, 3), [SentAt] = ISNULL(C.[SentAt], @Now),
               [SentChannelID] = ISNULL(C.[SentChannelID], 3), [DueAt] = ISNULL(C.[DueAt], D.[DueAt]),
               [AnsweredAt] = @Now, [AnswerChannelID] = 3,
               [ConfirmationNo] = IIF(@IsConfirmed = 1, @ConfirmationNo, ''), [Reason] = @Reason,
               [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   [booking].[RoomConfirmations] AS C
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = C.[BookingRoomID]
               CROSS APPLY [booking].[ConfirmationDueAt](@Now, R.[ArrivalDate]) AS D
        WHERE  C.[ConfirmationID] = @ConfirmationID;

        IF @IsQuiet = 0
            SELECT C.[ConfirmationID], C.[Status], CONVERT(bigint, C.[Version]) AS [RowVersion], 1 AS [RequestResult]
            FROM   [booking].[RoomConfirmations] AS C
            WHERE  C.[ConfirmationID] = @ConfirmationID;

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

/* İş listesi; girişi en yakın olan önce. Çıkışı geçmiş odalar görünmez. [WorkType]:
     Rejected  otel reddetti               Overdue  cevap süresi geçti
     NotSent   gönderilmeyi bekliyor       Waiting  gönderildi, süresi var      Later  satış tarihi ileride
   @WorkType boşsa ilk üçü döner. Giriş kapalıyken boştur. Misafir bilgisi yoktur. */
CREATE OR ALTER PROCEDURE [booking].[GetConfirmationsList]
(
    @UserId      int,
    @Language    varchar(3)  = 'EN',
    @WorkType    varchar(10) = '',
    @HotelID     int         = 0,
    @OperatorID  int         = 0,
    @ArrivalFrom date        = NULL,
    @ArrivalTo   date        = NULL,
    @Page        int         = NULL,
    @PageSize    int         = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [system].[RequireGrant] @UserId, 10292, 10444;

    DECLARE @Size int = IIF(ISNULL(@PageSize, 0) BETWEEN 1 AND 500, @PageSize, IIF(@PageSize > 500, 500, 100));
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CONVERT(bigint, ISNULL(@Page, 1) - 1) * @Size);
    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    SELECT @WorkType = TRIM(ISNULL(@WorkType, '')), @HotelID = ISNULL(@HotelID, 0),
           @OperatorID = ISNULL(@OperatorID, 0);

    IF @WorkType NOT IN ('', 'Rejected', 'Overdue', 'NotSent', 'Waiting', 'Later')
        EXECUTE [system].[RaiseError] 400, 0, N'The work type is not valid.';

    SELECT C.[ConfirmationID], W.[WorkType], C.[RequestType], C.[Status], C.[BookingID], C.[BookingRoomID],
           B.[Voucher], B.[OperatorID], O.[OperatorCode], C.[HotelID], H.[HotelCode],
           COALESCE(NULLIF(HN.TextUser, N''), HN.TextEN) AS [HotelName], R.[ArrivalDate], R.[DepartureDate],
           R.[Status] AS [RoomStatus], C.[SendFrom], C.[SentAt], C.[SentChannelID], C.[DueAt], C.[AnsweredAt],
           C.[Reason], C.[CreatedAt], CONVERT(bigint, C.[Version]) AS [RowVersion], COUNT(*) OVER () AS [TotalCount]
    FROM   [booking].[RoomConfirmations] AS C
           INNER JOIN [booking].[BookingRooms] AS R
                   ON R.[BookingRoomID] = C.[BookingRoomID]
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = C.[BookingID]
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = B.[OperatorID]
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           CROSS APPLY (SELECT CASE WHEN C.[Status] = 3 THEN 'Rejected'
                                    WHEN C.[Status] = 1 THEN IIF(C.[DueAt] < @Now, 'Overdue', 'Waiting')
                                    ELSE IIF(C.[SendFrom] <= @Today, 'NotSent', 'Later') END AS [WorkType]) AS W
    WHERE  C.[IsCurrent] = 1
    AND    C.[Status] IN (0, 1, 3)
    AND    R.[DepartureDate] >= @Today
    AND    EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
    AND   (W.[WorkType] = @WorkType OR @WorkType = '' AND W.[WorkType] IN ('Rejected', 'Overdue', 'NotSent'))
    AND   (@HotelID = 0 OR C.[HotelID] = @HotelID)
    AND   (@OperatorID = 0 OR B.[OperatorID] = @OperatorID)
    AND   (@ArrivalFrom IS NULL OR R.[ArrivalDate] >= @ArrivalFrom)
    AND   (@ArrivalTo IS NULL OR R.[ArrivalDate] <= @ArrivalTo)
    ORDER BY R.[ArrivalDate], C.[ConfirmationID]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Rezervasyonun bütün teyit istekleri, yeniden eskiye. */
CREATE OR ALTER PROCEDURE [booking].[GetBookingConfirmations]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @BookingID int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [system].[RequireGrant] @UserId, 10294, 10444;

    SELECT C.[ConfirmationID], C.[BookingRoomID], C.[HotelID], H.[HotelCode],
           COALESCE(NULLIF(HN.TextUser, N''), HN.TextEN) AS [HotelName], C.[RequestType], C.[Status],
           CONVERT(bit, C.[IsCurrent]) AS [IsCurrent], C.[SendFrom], C.[SentAt], C.[SentChannelID], C.[DueAt],
           C.[AnsweredAt], C.[AnswerChannelID], C.[ConfirmationNo], C.[Reason], C.[CreatedBy], C.[CreatedAt],
           C.[UpdatedBy], U.[FullName] AS [UpdatedByName], C.[UpdatedAt], CONVERT(bigint, C.[Version]) AS [RowVersion]
    FROM   [booking].[RoomConfirmations] AS C
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = C.[UpdatedBy]
    WHERE  C.[BookingID] = @BookingID
    ORDER BY C.[ConfirmationID] DESC;
END
GO

/* Eskiden okunan gönderimleri isteğe çevirir ve bugünkü hâlle karşılaştırır. İç yordam: çağıranın transaction'ı içinde.
   Çağıran şunları oluşturur ve ilkini doldurur (oda ve otel başına en çok bir bugünkü, bir geçmiş gönderim):
     #OldSends ([BookingRoomID] int, [HotelID] int, [IsLast] bit, [RequestType] tinyint, [Status] tinyint,
                [SentAt] datetime2(0), [AnsweredAt] datetime2(0))
       [IsLast] 1: odanın eskideki bugünkü hâli gönderilmiş. 0: önceki bir hâli gönderilmiş, sonra oda değişmiş.
     #OldSendNotes ([Note] varchar(30), [BookingID] int, [BookingRoomID] int, [HotelID] int, [SentAt] datetime2(0))
       SentBefore           otel odanın eski hâlini biliyor: kesin odada değişiklik, iptal odada iptal sıraya girer
       OldHotelNotCancelled oda gönderildikten sonra otel değişmiş; [HotelID] eski oteldir ve iptali ona bildirildiği
                            görünmüyor. İstek üretilmez, elle denetlenir.
   Son gönderimi iptal olan geçmiş satır alınmaz: otel odayı bilmiyor sayılır. */
CREATE OR ALTER PROCEDURE [booking].[ApplyOldSends]
(
    @BookingID int = NULL      -- NULL: hepsi
)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO #OldSendNotes ([Note], [BookingID], [BookingRoomID], [HotelID], [SentAt])
    SELECT IIF(S.[HotelID] = R.[HotelID], 'SentBefore', 'OldHotelNotCancelled'), R.[BookingID], R.[BookingRoomID],
           S.[HotelID], S.[SentAt]
    FROM   #OldSends AS S
           INNER JOIN [booking].[BookingRooms] AS R
                   ON R.[BookingRoomID] = S.[BookingRoomID]
    WHERE  S.[RequestType] <> 3
    AND   (S.[HotelID] <> R.[HotelID] OR S.[IsLast] = 0)
    AND    NOT EXISTS (SELECT 1 FROM #OldSends AS X
                       WHERE  X.[BookingRoomID] = S.[BookingRoomID]
                       AND    X.[HotelID] = S.[HotelID]
                       AND    X.[IsLast] > S.[IsLast]);

    -- Geçmiş gönderimin özeti bilinemez; sıfır yazılır ki bugünkü hâlinden farklı sayılsın.
    INSERT INTO [booking].[RoomConfirmations] ([BookingID], [BookingRoomID], [HotelID], [RequestType], [Status],
                                               [Fingerprint], [SendFrom], [SentAt], [SentChannelID], [DueAt],
                                               [AnsweredAt], [AnswerChannelID], [CreatedTerminal], [UpdatedTerminal])
    SELECT R.[BookingID], R.[BookingRoomID], R.[HotelID], S.[RequestType], S.[Status],
           IIF(S.[IsLast] = 1, F.[Fingerprint], CONVERT(binary(32), 0x00)),
           CONVERT(date, S.[SentAt] AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time'), S.[SentAt], 2, D.[DueAt],
           IIF(S.[Status] = 1, NULL, IIF(S.[AnsweredAt] >= S.[SentAt], S.[AnsweredAt], S.[SentAt])),
           IIF(S.[Status] = 1, NULL, 2), 'HVIMPORT', 'HVIMPORT'
    FROM   #OldSends AS S
           INNER JOIN [booking].[BookingRooms] AS R
                   ON  R.[BookingRoomID] = S.[BookingRoomID]
                   AND R.[HotelID] = S.[HotelID]
           CROSS APPLY [booking].[ConfirmationDueAt](S.[SentAt], R.[ArrivalDate]) AS D
           CROSS APPLY [booking].[ConfirmationFingerprint](R.[BookingRoomID]) AS F
    WHERE  S.[IsLast] = 1
    OR    (S.[RequestType] <> 3
           AND NOT EXISTS (SELECT 1 FROM #OldSends AS X
                           WHERE  X.[BookingRoomID] = S.[BookingRoomID]
                           AND    X.[HotelID] = S.[HotelID]
                           AND    X.[IsLast] = 1));

    EXECUTE [booking].[RequestConfirmations] @BookingID = @BookingID, @UserTerminal = 'HVIMPORT';
END
GO

/* Eskinin gönderim ve teyit durumu. Geçişte, son [ImportOldBookings]'ten sonra ve giriş açılmadan çalıştırılır; yoksa
   otellere bildikleri rezervasyonlar "yeni" diye gider. Çıkışı geçmemiş odaları alır. Yinelenebilir: önceki aktarımın
   satırlarını silip yeniden yazar. Aktarımın yazmadığı ya da sonradan değişmiş tek satır bile varsa 422 ile durur ve
   hiçbir şey silmez. Eski sisteme hiçbir şey yazmaz.
   Eskide gönderilmiş ama bugünkü hâlini otelin bilmediği (iptali gitmemiş, hiç gönderilmemiş kesin) odalar için sıraya
   istek koyar. @Apply 0: deneme; aynı işi yapıp geri alır.
   Sonuç 1: istek türü ve durum başına oda sayısı. Sonuç 2: tek tek bakılacak odalar ([ApplyOldSends] #OldSendNotes);
   [QueuedType] sıraya konan istektir, OldHotelNotCancelled satırında yeni otelinkidir. */
CREATE OR ALTER PROCEDURE [booking].[ImportConfirmations]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Totals TABLE ([RequestType] tinyint NOT NULL, [Status] tinyint NOT NULL, [IsImported] bit NOT NULL,
                           [Rooms] int NOT NULL);
    -- Tablo değişkeni ROLLBACK'ten etkilenmez.
    DECLARE @Notes TABLE ([Note] varchar(30) NOT NULL, [BookingID] int NOT NULL, [BookingRoomID] int NOT NULL,
                          [HotelID] int NOT NULL, [CurrentHotelID] int NOT NULL, [RoomStatus] tinyint NOT NULL,
                          [SentAt] datetime2(0) NOT NULL, [QueuedType] tinyint NULL);

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0,
            N'Bookings are entered here; the old confirmations cannot be imported anymore.';

    CREATE TABLE #OldSends ([BookingRoomID] int NOT NULL, [HotelID] int NOT NULL, [IsLast] bit NOT NULL,
                            [RequestType] tinyint NOT NULL, [Status] tinyint NOT NULL, [SentAt] datetime2(0) NOT NULL,
                            [AnsweredAt] datetime2(0) NULL, PRIMARY KEY ([BookingRoomID], [HotelID], [IsLast]));
    CREATE TABLE #OldSendNotes ([Note] varchar(30) NOT NULL, [BookingID] int NOT NULL, [BookingRoomID] int NOT NULL,
                                [HotelID] int NOT NULL, [SentAt] datetime2(0) NOT NULL);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Kilit, denetimle silme arasında satır yazılmasını önler.
        IF EXISTS (SELECT 1 FROM [booking].[RoomConfirmations] AS C WITH (TABLOCKX, HOLDLOCK)
                   WHERE C.[CreatedTerminal] <> 'HVIMPORT' OR C.[UpdatedTerminal] <> 'HVIMPORT')
            EXECUTE [system].[RaiseError] 422, 0,
                N'There are confirmations that were not written by the import; nothing was deleted.';

        WITH [Versions] AS
        (
            SELECT H.[HotelsID], H.[HotelID], CONVERT(bit, 1) AS [IsLast], H.[WebStatus], H.[HotelConfirmed],
                   H.[HotelSentDate], H.[HotelConfirmedTime], H.[ValidFrom]
            FROM   [booking].[BookingRooms] AS R
                   INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                           ON H.[HotelsID] = R.[BookingRoomID]
            WHERE  R.[Active] = 1
            AND    R.[DepartureDate] >= @Today
            AND    H.[IsActive] = 1
            AND    H.[HotelSent] = 1
            UNION ALL
            SELECT V.[HotelsID], V.[HotelID], 0, V.[WebStatus], V.[HotelConfirmed], V.[HotelSentDate],
                   V.[HotelConfirmedTime], V.[ValidFrom]
            FROM   [booking].[BookingRooms] AS R
                   INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                           ON H.[HotelsID] = R.[BookingRoomID]
                   INNER JOIN [HAPPYBOOKS].[books].[HotelsHistory] AS V
                           ON V.[HotelsID] = R.[BookingRoomID]
            WHERE  R.[Active] = 1
            AND    R.[DepartureDate] >= @Today
            AND    H.[IsActive] = 1
            AND    V.[IsActive] = 1
            AND    V.[HotelSent] = 1
        ), [Ordered] AS
        (
            SELECT V.[HotelsID], V.[HotelID], V.[IsLast], V.[WebStatus], V.[HotelConfirmed], V.[HotelSentDate],
                   V.[HotelConfirmedTime],
                   ROW_NUMBER() OVER (PARTITION BY V.[HotelsID], V.[HotelID], V.[IsLast]
                                      ORDER BY V.[ValidFrom] DESC, V.[HotelSentDate] DESC) AS [No]
            FROM   [Versions] AS V
            WHERE  V.[HotelSentDate] >= '20200101'
            AND    V.[HotelID] IS NOT NULL
        )
        INSERT INTO #OldSends ([BookingRoomID], [HotelID], [IsLast], [RequestType], [Status], [SentAt], [AnsweredAt])
        SELECT O.[HotelsID], O.[HotelID], O.[IsLast], IIF(O.[WebStatus] IN (2, 3), O.[WebStatus], 1),
               CASE WHEN O.[HotelConfirmed] = 1 THEN 2 WHEN O.[HotelConfirmed] IN (2, 3) THEN 3 ELSE 1 END,
               O.[HotelSentDate] AT TIME ZONE 'Turkey Standard Time' AT TIME ZONE 'UTC',
               O.[HotelConfirmedTime] AT TIME ZONE 'Turkey Standard Time' AT TIME ZONE 'UTC'
        FROM   [Ordered] AS O
        WHERE  O.[No] = 1;

        DELETE FROM [booking].[RoomConfirmations];

        EXECUTE [booking].[ApplyOldSends];

        INSERT INTO @Totals ([RequestType], [Status], [IsImported], [Rooms])
        SELECT C.[RequestType], C.[Status], IIF(C.[SentAt] IS NULL, 0, 1), COUNT(*)
        FROM   [booking].[RoomConfirmations] AS C
        WHERE  C.[IsCurrent] = 1
        GROUP BY C.[RequestType], C.[Status], IIF(C.[SentAt] IS NULL, 0, 1);

        INSERT INTO @Notes ([Note], [BookingID], [BookingRoomID], [HotelID], [CurrentHotelID], [RoomStatus], [SentAt],
                            [QueuedType])
        SELECT N.[Note], N.[BookingID], N.[BookingRoomID], N.[HotelID], R.[HotelID], R.[Status], N.[SentAt],
               C.[RequestType]
        FROM   #OldSendNotes AS N
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = N.[BookingRoomID]
               LEFT JOIN [booking].[RoomConfirmations] AS C
                      ON  C.[BookingRoomID] = R.[BookingRoomID]
                      AND C.[HotelID] = R.[HotelID]
                      AND C.[IsCurrent] = 1
                      AND C.[Status] = 0;

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT T.[RequestType], T.[Status], T.[IsImported], T.[Rooms], @Apply AS [IsApplied]
        FROM   @Totals AS T
        ORDER BY T.[RequestType], T.[Status];

        SELECT N.[Note], N.[BookingID], N.[BookingRoomID], N.[RoomStatus], N.[HotelID], H.[HotelCode],
               N.[CurrentHotelID], X.[HotelCode] AS [CurrentHotelCode], N.[SentAt], N.[QueuedType]
        FROM   @Notes AS N
               LEFT JOIN [common].[Hotels] AS H
                      ON H.[HotelID] = N.[HotelID]
               LEFT JOIN [common].[Hotels] AS X
                      ON X.[HotelID] = N.[CurrentHotelID]
        ORDER BY N.[Note], N.[BookingID], N.[BookingRoomID];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
            EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* Giriş, isteği üretmeyen eski bir 130 kuruluyken açılamaz. Yalnızca 'BookingEntryOpen' 1 yapılırken bakar. */
CREATE OR ALTER TRIGGER [system].[TR_SystemParameters_BookingEntryOpen]
ON [system].[SystemParameters]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted AS I WHERE I.[Code] = 'BookingEntryOpen' AND I.[IntValue] = 1)
        RETURN;

    IF (SELECT COUNT(DISTINCT D.[referencing_id])
        FROM   sys.sql_expression_dependencies AS D
        WHERE  D.[referencing_id] IN (OBJECT_ID(N'[booking].[SaveBooking]'), OBJECT_ID(N'[booking].[CancelBooking]'),
                                      OBJECT_ID(N'[booking].[ReopenBooking]'))
        AND    D.[referenced_schema_name] = N'booking'
        AND    D.[referenced_entity_name] = N'RequestConfirmations') <> 3
        EXECUTE [system].[RaiseError] 422, 0,
            N'The booking entry cannot be opened: run script 130 again, it does not write the hotel requests.';
END
GO
