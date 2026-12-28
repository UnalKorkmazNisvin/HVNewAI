/* ============================================================================
   HappyVerse - Rezervasyon, 5. aşama: otele mail kuyruğu (28.12.2026)
   Tekrar çalıştırılabilir. Önce 134 çalışmış olmalıdır (bu aşamada değişti, yeniden çalıştırılır).
   Mail ancak 'BookingEntryOpen' VE 'BookingConfirmationMail' 1 iken çıkar; ikincisi 0 ile kurulur (134). Maili sunucu
   gönderir (uBookingJobs); servis ayarında mail anahtarı yoksa da çıkmaz.

   Yordamlar : TakeConfirmationMail      sıradaki maili alır: bir otelin bekleyen istekleri (iç)
               FinishConfirmationMail    gönderimin sonucunu yazar (iç)
               RetryConfirmationMails    gönderilemeyen ya da sonucu bilinmeyen isteği yeniden sıraya koyar (ekran)
               ImportHotelMailAddresses  otel kartının boş rezervasyon mailini portal kullanıcısından doldurur (elle)

   Kurallar
     - Otel başına tek mail: günü gelmiş bütün yeni ve değişen odalar bir mail, iptaller ayrı bir maildir (şablonları
       ayrıdır). En eski isteğin üzerinden 'BookingConfirmationMailDelay' (10) dakika geçince gider.
     - Alıcı, otel kartının rezervasyon mailidir; yoksa istek "gönderilmedi" olarak listede kalır.
     - Bir istek iki maile girmez. Mail, gönderilmeden önce yazılır; sunucu yarıda kalırsa ya da sağlayıcının cevabı
       okunamazsa sonuç "bilinmiyor" olur ve kendiliğinden yinelenmez: kişi yeniden gönderir ya da bildirildi yapar.
     - Sağlayıcının almadığı mail 5, 15, 60, sonra 240 dakikada bir yeniden denenir; adres düzeltilince hemen.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF COL_LENGTH(N'[booking].[RoomConfirmations]', N'MailID') IS NULL
    RAISERROR(N'135: run script 134 again first.', 16, 1);
GO

/* Sıradaki maili yazar ve döndürür; yoksa sonuç kümesi boştur. Çağıran gönderir, [FinishConfirmationMail] ile bitirir.
   @CanSend 0: sunucuda anahtar yok; gönderilecek mail varsa 422, hiçbir şey yazılmaz. İç yordam. */
CREATE OR ALTER PROCEDURE [booking].[TakeConfirmationMail]
(
    @CanSend bit = 1
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @Delay int, @HotelID int, @MailType tinyint, @MailID int,
            @Recipients nvarchar(1000), @Requests int,
            @Lock int = -1, @IsOpen bit = 0;
    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    IF (SELECT COUNT(DISTINCT P.[Code])
        FROM   [system].[SystemParameters] AS P
        WHERE  P.[Code] IN ('BookingEntryOpen', 'BookingConfirmationMail')
        AND    P.[IntValue] = 1) = 2
        SET @IsOpen = 1;

    SET @Delay = ISNULL((SELECT MAX(P.[IntValue]) FROM [system].[SystemParameters] AS P
                         WHERE  P.[Code] = 'BookingConfirmationMailDelay'), 10);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @IsOpen = 1
            EXECUTE @Lock = sp_getapplock @Resource = N'booking.ConfirmationMail', @LockMode = 'Exclusive',
                                          @LockOwner = 'Transaction', @LockTimeout = 0;

        IF @Lock >= 0
        BEGIN
            -- Yarıda kalmış gönderim (sunucu durmuş)
            UPDATE M
            SET    [Status] = 3, [Error] = N'The server stopped before the result was known.', [FinishedAt] = @Now
            FROM   [booking].[ConfirmationMails] AS M
            WHERE  M.[Status] = 0
            AND    M.[CreatedAt] < DATEADD(MINUTE, -10, @Now);

            SELECT TOP (1) @HotelID = G.[HotelID], @MailType = G.[MailType], @Recipients = A.[Recipients]
            FROM  (SELECT C.[HotelID], IIF(C.[RequestType] = 3, 3, 1) AS [MailType], MIN(C.[CreatedAt]) AS [Oldest]
                   FROM   [booking].[RoomConfirmations] AS C
                          INNER JOIN [booking].[BookingRooms] AS R
                                  ON R.[BookingRoomID] = C.[BookingRoomID]
                   WHERE  C.[IsCurrent] = 1
                   AND    C.[Status] = 0
                   AND    C.[MailID] IS NULL
                   AND    C.[SendFrom] <= @Today
                   AND    R.[DepartureDate] >= @Today
                   GROUP BY C.[HotelID], IIF(C.[RequestType] = 3, 3, 1)) AS G
                   CROSS APPLY [booking].[HotelMailAddresses](G.[HotelID]) AS A
                   OUTER APPLY (SELECT TOP (1) M.[Status], M.[NextTryAt], M.[Recipients]
                                FROM   [booking].[ConfirmationMails] AS M
                                WHERE  M.[HotelID] = G.[HotelID]
                                AND    M.[MailType] = G.[MailType]
                                ORDER BY M.[MailID] DESC) AS L
            WHERE  A.[Recipients] <> N''
            AND    G.[Oldest] <= DATEADD(MINUTE, -@Delay, @Now)
            AND   (L.[Status] IS NULL OR L.[Status] <> 2 OR L.[NextTryAt] <= @Now OR L.[Recipients] <> A.[Recipients])
            ORDER BY G.[Oldest], G.[HotelID], G.[MailType]
            OPTION (RECOMPILE);

            IF @HotelID IS NOT NULL AND @CanSend = 0
                EXECUTE [system].[RaiseError] 422, 0,
                    N'Hotel mails are waiting but the mail key is not set in the server settings.';

            IF @HotelID IS NOT NULL
            BEGIN
                INSERT INTO [booking].[ConfirmationMails] ([HotelID], [MailType], [Requests], [Recipients], [CreatedAt])
                VALUES (@HotelID, @MailType, 0, @Recipients, @Now);
                SET @MailID = SCOPE_IDENTITY();

                UPDATE C
                SET    [MailID] = @MailID, [UpdatedTerminal] = 'HVSERVER', [UpdatedAt] = @Now
                FROM   [booking].[RoomConfirmations] AS C
                       INNER JOIN [booking].[BookingRooms] AS R
                               ON R.[BookingRoomID] = C.[BookingRoomID]
                WHERE  C.[HotelID] = @HotelID
                AND    IIF(C.[RequestType] = 3, 3, 1) = @MailType
                AND    C.[IsCurrent] = 1
                AND    C.[Status] = 0
                AND    C.[MailID] IS NULL
                AND    C.[SendFrom] <= @Today
                AND    R.[DepartureDate] >= @Today
                OPTION (RECOMPILE);
                SET @Requests = @@ROWCOUNT;

                UPDATE [booking].[ConfirmationMails] SET [Requests] = @Requests WHERE [MailID] = @MailID;

                -- İstekler bu arada elle bildirilmiş ya da düşmüş
                IF @Requests = 0
                BEGIN
                    DELETE FROM [booking].[ConfirmationMails] WHERE [MailID] = @MailID;
                    SET @MailID = NULL;
                END;
            END;
        END;

        COMMIT TRANSACTION;

        SELECT M.[MailID], M.[HotelID], M.[MailType], M.[Requests], M.[Recipients],
               COALESCE(NULLIF(N.TextTR, N''), N.TextEN) AS [HotelName]
        FROM   [booking].[ConfirmationMails] AS M
               INNER JOIN [common].[Hotels] AS H
                       ON H.[HotelID] = M.[HotelID]
               CROSS APPLY [system].[CaptionTexts](H.[HotelName], 'TR') AS N
        WHERE  M.[MailID] = @MailID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* Gönderimin sonucu. @Status 1: sağlayıcı aldı; hâlâ geçerli istekler "gönderildi" olur ve cevap süresi başlar.
   2: almadı; istekler yeniden sıraya girer. 3: bilinmiyor; istekler maile bağlı kalır. İç yordam. */
CREATE OR ALTER PROCEDURE [booking].[FinishConfirmationMail]
(
    @MailID     int,
    @Status     tinyint,
    @Error      nvarchar(400) = N'',
    @ProviderID varchar(60)   = ''
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @HotelID int, @MailType tinyint, @Failures int;

    IF ISNULL(@Status, 0) NOT IN (1, 2, 3)
        EXECUTE [system].[RaiseError] 400, 0, N'The mail status is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 3: gönderim uzadığı için [TakeConfirmationMail] kapatmış; sonuç yine de yazılır.
        SELECT @HotelID = M.[HotelID], @MailType = M.[MailType]
        FROM   [booking].[ConfirmationMails] AS M WITH (UPDLOCK, ROWLOCK)
        WHERE  M.[MailID] = @MailID
        AND    M.[Status] IN (0, 3);

        IF @HotelID IS NULL
            EXECUTE [system].[RaiseError] 409, 0, N'The mail is already finished.';

        -- Bu otelin son başarılı mailinden beri gönderilemeyenler
        IF @Status = 2
            SELECT @Failures = COUNT(*)
            FROM   [booking].[ConfirmationMails] AS M
            WHERE  M.[HotelID] = @HotelID
            AND    M.[MailType] = @MailType
            AND    M.[Status] = 2
            AND    M.[MailID] > ISNULL((SELECT MAX(X.[MailID]) FROM [booking].[ConfirmationMails] AS X
                                        WHERE  X.[HotelID] = @HotelID AND X.[MailType] = @MailType
                                        AND    X.[Status] = 1), 0);

        UPDATE [booking].[ConfirmationMails]
        SET    [Status] = @Status, [Error] = ISNULL(@Error, N''), [ProviderID] = ISNULL(@ProviderID, ''),
               [FinishedAt] = @Now,
               [NextTryAt] = IIF(@Status = 2, DATEADD(MINUTE, CASE @Failures WHEN 0 THEN 5 WHEN 1 THEN 15 WHEN 2 THEN 60
                                                                             ELSE 240 END, @Now), NULL)
        WHERE  [MailID] = @MailID;

        IF @Status = 1
            UPDATE C
            SET    [Status] = 1, [SentAt] = @Now, [SentChannelID] = 1, [DueAt] = D.[DueAt],
                   [UpdatedTerminal] = 'HVSERVER', [UpdatedAt] = @Now
            FROM   [booking].[RoomConfirmations] AS C
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON R.[BookingRoomID] = C.[BookingRoomID]
                   CROSS APPLY [booking].[ConfirmationDueAt](@Now, R.[ArrivalDate]) AS D
            WHERE  C.[MailID] = @MailID
            AND    C.[IsCurrent] = 1
            AND    C.[Status] = 0;

        IF @Status = 2
            UPDATE [booking].[RoomConfirmations]
            SET    [MailID] = NULL, [UpdatedTerminal] = 'HVSERVER', [UpdatedAt] = @Now
            WHERE  [MailID] = @MailID
            AND    [IsCurrent] = 1
            AND    [Status] = 0;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* Seçilen istekler yeniden sıraya girer ve sunucunun sonraki turunda gider. Sonucu bilinmeyen mail otele ikinci kez
   gidebilir; ekran bunu sorar. Biri bile gönderilmiş, değişmiş ya da şu an gönderiliyorsa hiçbiri yazılmaz. */
CREATE OR ALTER PROCEDURE [booking].[RetryConfirmationMails]
(
    @ConfirmationIDs varchar(max),
    @UserId          int,
    @UserTerminal    varchar(60),
    @IsQuiet         bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(0) = SYSUTCDATETIME(), @Count int;
    DECLARE @Asked TABLE ([ConfirmationID] int NOT NULL PRIMARY KEY);

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, NULL, 10442;

        IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                       WHERE P.[Code] = 'BookingConfirmationMail' AND P.[IntValue] = 1)
            EXECUTE [system].[RaiseError] 422, 0, N'Mails to the hotels are switched off.';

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
        SET    [MailID] = NULL, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   @Asked AS A
               INNER JOIN [booking].[RoomConfirmations] AS C
                       ON C.[ConfirmationID] = A.[ConfirmationID]
               LEFT JOIN [booking].[ConfirmationMails] AS M
                      ON M.[MailID] = C.[MailID]
        WHERE  C.[IsCurrent] = 1
        AND    C.[Status] = 0
        AND    ISNULL(M.[Status], 3) = 3;

        IF @@ROWCOUNT <> @Count
            EXECUTE [system].[RaiseError] 409, 0,
                N'A request was already sent or the room has changed since. Please refresh the list.';

        -- Gönderilemeyen mailin bekleme süresi kalkar.
        UPDATE M
        SET    [NextTryAt] = @Now
        FROM   [booking].[ConfirmationMails] AS M
        WHERE  M.[Status] = 2
        AND    M.[NextTryAt] > @Now
        AND    EXISTS (SELECT 1
                       FROM   @Asked AS A
                              INNER JOIN [booking].[RoomConfirmations] AS C
                                      ON C.[ConfirmationID] = A.[ConfirmationID]
                       WHERE  C.[HotelID] = M.[HotelID]
                       AND    IIF(C.[RequestType] = 3, 3, 1) = M.[MailType]);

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

/* Otel kartının boş rezervasyon mailini portal kullanıcılarından doldurur (bir kez, elle çalıştırılır). Eski sistem
   oteli gören ilk kullanıcıya gönderiyordu; aynı kişi yazılır, ama kendi personelimiz (UserType 1031) alınmaz. Dolu
   adrese dokunmaz. @Apply 0: deneme; hiçbir şey yazmaz.
   Sonuç 1: sayılar. Sonuç 2: bakılacak oteller. ManyUsers: oteli birden çok portal kullanıcısı görüyor, yalnızca ilki
   yazıldı. NoAddress: çıkışı geçmemiş rezervasyonu var ama yazılacak adres bulunamadı. */
CREATE OR ALTER PROCEDURE [booking].[ImportHotelMailAddresses]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    CREATE TABLE #Found ([HotelID] int NOT NULL PRIMARY KEY, [Address] nvarchar(240) NOT NULL, [Users] int NOT NULL);

    WITH [Links] AS
    (
        SELECT TRY_CONVERT(int, J.[Item]) AS [HotelID], LOWER(TRIM(U.[EmailAddress]) COLLATE Latin1_General_100_CI_AS)
                                                        AS [Address]
        FROM   [system].[Users] AS U
               CROSS APPLY OPENJSON(IIF(ISJSON(U.[Grants]) = 1, U.[Grants], N'{}'), '$.hotels')
                           WITH ([Item] nvarchar(50) '$.Item') AS J
        WHERE  U.[Active] = 1
        AND    U.[Status] = 1
        AND    U.[UserType] = 1033
        AND    TRIM(U.[EmailAddress]) LIKE N'%_@_%._%'
        AND    TRIM(U.[EmailAddress]) NOT LIKE N'%[ ;,/<>"]%'
    )
    INSERT INTO #Found ([HotelID], [Address], [Users])
    SELECT L.[HotelID], MIN(L.[Address]), COUNT(DISTINCT L.[Address])
    FROM   [Links] AS L
           INNER JOIN [common].[Hotels] AS H
                   ON  H.[HotelID] = L.[HotelID]
                   AND H.[Active] = 1
    WHERE  JSON_QUERY(IIF(ISJSON(H.[Commons]) = 1, H.[Commons], N'{}'), '$.commonaddress.email') IS NOT NULL
    AND    ISNULL(JSON_VALUE(IIF(ISJSON(H.[Commons]) = 1, H.[Commons], N'{}'),
                             '$.commonaddress.email.reservation'), N'') = N''
    GROUP BY L.[HotelID];

    BEGIN TRY
        IF @Apply = 1
            UPDATE H
            SET    [Commons] = JSON_MODIFY(H.[Commons], '$.commonaddress.email.reservation', F.[Address]),
                   [UpdatedTerminal] = 'HVIMPORT', [UpdatedAt] = SYSUTCDATETIME()
            FROM   #Found AS F
                   INNER JOIN [common].[Hotels] AS H
                           ON H.[HotelID] = F.[HotelID];
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH;

    CREATE TABLE #Notes ([Note] varchar(12) NOT NULL, [HotelID] int NOT NULL, [Users] int NOT NULL,
                         [Rooms] int NOT NULL);

    WITH [Rooms] AS
    (
        SELECT R.[HotelID], COUNT(*) AS [Rooms]
        FROM   [booking].[BookingRooms] AS R
        WHERE  R.[Active] = 1
        AND    R.[Status] = 1
        AND    R.[DepartureDate] >= @Today
        GROUP BY R.[HotelID]
    )
    INSERT INTO #Notes ([Note], [HotelID], [Users], [Rooms])
    SELECT 'ManyUsers', F.[HotelID], F.[Users], ISNULL(R.[Rooms], 0)
    FROM   #Found AS F
           LEFT JOIN [Rooms] AS R
                  ON R.[HotelID] = F.[HotelID]
    WHERE  F.[Users] > 1
    UNION ALL
    SELECT 'NoAddress', R.[HotelID], 0, R.[Rooms]
    FROM   [Rooms] AS R
           CROSS APPLY [booking].[HotelMailAddresses](R.[HotelID]) AS A
    WHERE  A.[Recipients] = N''
    AND    NOT EXISTS (SELECT 1 FROM #Found AS F WHERE F.[HotelID] = R.[HotelID]);

    SELECT (SELECT COUNT(*) FROM #Found) AS [Hotels],
           (SELECT COUNT(*) FROM #Notes WHERE [Note] = 'ManyUsers') AS [ManyUsers],
           (SELECT COUNT(*) FROM #Notes WHERE [Note] = 'NoAddress') AS [NoAddress], @Apply AS [IsApplied];

    SELECT N.[Note], N.[HotelID], H.[HotelCode], N.[Users], N.[Rooms]
    FROM   #Notes AS N
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = N.[HotelID]
    ORDER BY N.[Note] DESC, N.[Rooms] DESC, N.[HotelID];
END
GO
