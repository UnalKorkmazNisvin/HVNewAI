/* ============================================================================
   HappyVerse - Otel portalının hesabı: maile tek kullanımlık bağlantıyla parola (28.12.2026)
   Tekrar çalıştırılabilir. Önce 001, 004, 079 ve 136 çalışmış olmalıdır; sunucunun bu dalı kurulmadan ÖNCE çalıştırılır.
   'PortalPasswordMail' 0 ile kurulur: 1 yapılana kadar bağlantı maili çıkmaz. Teyit maillerinin anahtarından
   ('BookingConfirmationMail') bağımsızdır. [system].[Users] ve [auth].[UserCredential] değişmez.

   Tablolar  : [auth].[PortalAccounts]        e-posta adresi başına bir portal hesabı ve parolasının özeti
               [auth].[PortalPasswordLinks]   gönderilen bağlantılar; yalnızca SHA-256 özeti saklanır
   Yordamlar : GetPortalLogin            adresin ya da kullanıcının hesabı (kolonlar [GetUserByLogin] ile aynı)
               RegisterPortalFailure     hatalı girişi sayar, eşikte kilitler
               ResetPortalFailures       başarılı girişte sayacı sıfırlar
               SavePortalPassword        oturum açmış kullanıcının yeni parolası
               GetPortalMailState        bağlantı maili açık mı
               AddPortalPasswordLink     bağlantıyı yazar; adres kayıtlı değilse ya da sınır aşıldıysa boş döner
               FinishPortalPasswordLink  mailin sonucu
               GetPortalPasswordLink     bağlantı hâlâ geçerliyse adresi
               UsePortalPasswordLink     parolayı koyar, bağlantıyı bitirir, açık oturumları kapatır

   Kurallar
     - Eski parola ve personelin verdiği parola portalda geçmez: giriş yalnızca [PortalAccounts] ile yapılır.
     - Hesap adrestir (136 [PortalUsers].[EmailKey]). Aynı adresteki kullanıcılar tek parolayla girer ve otellerini birlikte
       görür; kayıtlara numarası en küçük etkin kullanıcı yazılır.
     - Bağlantı tek kullanımlıktır, süresi sunucudan gelir. Yenisi istenince eskisi geçersiz olmaz; biri kullanılınca hepsi
       biter.
     - Bir adresin en çok 5 geçerli bağlantısı olur; bunların en çok 2'si aynı IP'den istenmiştir. Sınırı başkası
       doldurduysa otelin posta kutusunda zaten geçerli bağlantı vardır: kullanılmış, süresi dolmuş ve gidemeyen
       bağlantılar sayılmaz. Toplamda saatte 'PortalPasswordMailPerHour' (200) bağlantı çıkar.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[auth].[PortalUsers]', N'IF') IS NULL
    THROW 50422, N'Run script 136 first: [auth].[PortalUsers] is missing.', 1;
GO

IF OBJECT_ID(N'[auth].[PortalAccounts]', N'U') IS NULL
    CREATE TABLE [auth].[PortalAccounts]
    (
        [PortalAccountID] int           IDENTITY(1, 1) NOT NULL,
        [EmailKey]        nvarchar(240) COLLATE Latin1_General_100_BIN2 NOT NULL,
        [PasswordHash]    varchar(255)  NOT NULL,
        [FailedCount]     smallint      NOT NULL CONSTRAINT [DF_auth_PortalAccounts_FailedCount] DEFAULT ((0)),
        [LockedUntil]     datetime2(3)  NULL,
        [CreatedAt]       datetime2(3)  NOT NULL CONSTRAINT [DF_auth_PortalAccounts_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [ChangedAt]       datetime2(3)  NOT NULL CONSTRAINT [DF_auth_PortalAccounts_ChangedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_auth_PortalAccounts] PRIMARY KEY CLUSTERED ([PortalAccountID]),
        CONSTRAINT [UQ_auth_PortalAccounts_EmailKey] UNIQUE ([EmailKey])
    );
GO

IF OBJECT_ID(N'[auth].[PortalPasswordLinks]', N'U') IS NULL
    CREATE TABLE [auth].[PortalPasswordLinks]
    (
        [LinkID]     int           IDENTITY(1, 1) NOT NULL,
        [EmailKey]   nvarchar(240) COLLATE Latin1_General_100_BIN2 NOT NULL,
        [TokenHash]  char(64)      NOT NULL,
        [IpAddress]  varchar(45)   NULL,
        [CreatedAt]  datetime2(3)  NOT NULL CONSTRAINT [DF_auth_PortalPasswordLinks_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [ExpiresAt]  datetime2(3)  NOT NULL,
        [UsedAt]     datetime2(3)  NULL,
        -- 0 gönderilmedi, 1 gitti, 2 gidemedi, 3 sonucu bilinmiyor (uBookingMailer)
        [MailStatus] tinyint       NOT NULL CONSTRAINT [DF_auth_PortalPasswordLinks_MailStatus] DEFAULT ((0)),
        [ProviderID] varchar(60)   NOT NULL CONSTRAINT [DF_auth_PortalPasswordLinks_ProviderID] DEFAULT (''),
        [ErrorText]  nvarchar(400) NOT NULL CONSTRAINT [DF_auth_PortalPasswordLinks_ErrorText] DEFAULT (N''),
        CONSTRAINT [PK_auth_PortalPasswordLinks] PRIMARY KEY CLUSTERED ([LinkID]),
        CONSTRAINT [UQ_auth_PortalPasswordLinks_TokenHash] UNIQUE ([TokenHash])
    );
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[auth].[PortalPasswordLinks]')
               AND   [name] = N'IX_auth_PortalPasswordLinks_Created')
    CREATE NONCLUSTERED INDEX [IX_auth_PortalPasswordLinks_Created]
        ON [auth].[PortalPasswordLinks] ([CreatedAt]) INCLUDE ([EmailKey], [MailStatus]);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[auth].[PortalPasswordLinks]')
               AND   [name] = N'IX_auth_PortalPasswordLinks_Email')
    CREATE NONCLUSTERED INDEX [IX_auth_PortalPasswordLinks_Email]
        ON [auth].[PortalPasswordLinks] ([EmailKey]) WHERE [UsedAt] IS NULL;
GO

-- Eksikse eklenir; var olan değer korunur.
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT V.[Code], V.[IntValue], V.[Notes]
FROM  (VALUES ('PortalPasswordMail', 0, N'1: the hotel portal mails links to set a password'),
              ('PortalPasswordMailPerHour', 200, N'Most password links of the hotel portal in an hour'))
       AS V ([Code], [IntValue], [Notes])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = V.[Code]);
GO

/* @UsersID 0: adresle giriş; adresin numarası en küçük etkin kullanıcısı döner. Doluysa o kullanıcı döner (yenileme ve
   parola değiştirme). [PasswordHash] NULL: adres kayıtlı ama portal parolası konmamış. */
CREATE OR ALTER PROCEDURE [auth].[GetPortalLogin]
(
    @Email   nvarchar(240),
    @UsersID int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Key nvarchar(240) = LOWER(TRANSLATE(TRIM(ISNULL(@Email, N'')) COLLATE Latin1_General_100_BIN2,
                                                 N'İıI', N'iii'));

    SELECT TOP (1) U.[UsersID], U.[LoginName], U.[FullName], U.[LanguageCode], U.[UserType], U.[LevelID],
           A.[PasswordHash], 2 AS [HashScheme], CONVERT(bit, 0) AS [MustChange],
           IIF(A.[LockedUntil] > SYSUTCDATETIME(), 1, 0) AS [IsLocked]
    FROM   [auth].[PortalUsers]() AS P
           INNER JOIN [system].[Users] AS U
                   ON U.[UsersID] = P.[UsersID]
           LEFT JOIN [auth].[PortalAccounts] AS A
                  ON A.[EmailKey] = P.[EmailKey]
    WHERE  P.[EmailKey] <> N''
    AND   (P.[UsersID] = @UsersID OR (@UsersID = 0 AND P.[EmailKey] = @Key))
    ORDER BY U.[UsersID];
END
GO

CREATE OR ALTER PROCEDURE [auth].[RegisterPortalFailure]
(
    @UsersID     int,
    @Threshold   int,
    @LockMinutes int
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE A
    SET    [LockedUntil] = IIF(A.[FailedCount] + 1 >= @Threshold,
                               DATEADD(MINUTE, @LockMinutes, SYSUTCDATETIME()), A.[LockedUntil]),
           [FailedCount] = IIF(A.[FailedCount] + 1 >= @Threshold, 0, A.[FailedCount] + 1)
    FROM   [auth].[PortalAccounts] AS A
    WHERE  A.[EmailKey] = (SELECT P.[EmailKey] FROM [auth].[PortalUsers]() AS P WHERE P.[UsersID] = @UsersID);
END
GO

CREATE OR ALTER PROCEDURE [auth].[ResetPortalFailures]
(
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE A
    SET    [FailedCount] = 0, [LockedUntil] = NULL
    FROM   [auth].[PortalAccounts] AS A
    WHERE  A.[EmailKey] = (SELECT P.[EmailKey] FROM [auth].[PortalUsers]() AS P WHERE P.[UsersID] = @UsersID)
    AND   (A.[FailedCount] <> 0 OR A.[LockedUntil] IS NOT NULL);
END
GO

/* Oturum açmış kullanıcının yeni parolası; şimdiki parolayı sunucu denetlemiştir. Hesap yoksa hiçbir şey yazılmaz.
   Adresin bütün oturumları kapanır, kullanılmamış bağlantıları biter. */
CREATE OR ALTER PROCEDURE [auth].[SavePortalPassword]
(
    @UsersID      int,
    @PasswordHash varchar(255)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(3) = SYSUTCDATETIME();
    DECLARE @Key nvarchar(240) = (SELECT P.[EmailKey] FROM [auth].[PortalUsers]() AS P WHERE P.[UsersID] = @UsersID);

    BEGIN TRANSACTION;

    UPDATE [auth].[PortalAccounts]
    SET    [PasswordHash] = @PasswordHash, [FailedCount] = 0, [LockedUntil] = NULL, [ChangedAt] = @Now
    WHERE  [EmailKey] = @Key;

    UPDATE [auth].[PortalPasswordLinks]
    SET    [UsedAt] = @Now
    WHERE  [EmailKey] = @Key
    AND    [UsedAt] IS NULL;

    UPDATE T
    SET    [RevokedAt] = @Now
    FROM   [auth].[RefreshToken] AS T
    WHERE  T.[UsersID] IN (SELECT P.[UsersID] FROM [auth].[PortalUsers]() AS P WHERE P.[EmailKey] = @Key)
    AND    T.[RevokedAt] IS NULL;

    COMMIT TRANSACTION;
END
GO

CREATE OR ALTER PROCEDURE [auth].[GetPortalMailState]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT IIF(EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                       WHERE P.[Code] = 'PortalPasswordMail' AND P.[IntValue] = 1), 1, 0) AS [IsOpen];
END
GO

/* Bağlantıyı mail gönderilmeden önce yazar. Sonuç boşsa mail gönderilmez: adres kayıtlı değildir, mail kapalıdır ya da
   sınır aşılmıştır. Çağıran bunu istemciye söylemez. Gidemeyen mail (2) sınıra sayılmaz. Adresin sınırı geçerli
   bağlantılarla sayılır: sınır doluysa adresin sahibinde kullanabileceği bağlantılar vardır. */
CREATE OR ALTER PROCEDURE [auth].[AddPortalPasswordLink]
(
    @Email           nvarchar(240),
    @TokenHash       char(64),
    @IpAddress       varchar(45),
    @LifetimeMinutes int
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(3) = SYSUTCDATETIME();
    DECLARE @Key nvarchar(240) = LOWER(TRANSLATE(TRIM(ISNULL(@Email, N'')) COLLATE Latin1_General_100_BIN2,
                                                 N'İıI', N'iii'));
    DECLARE @PerHour int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                   WHERE P.[Code] = 'PortalPasswordMailPerHour'), 200);

    BEGIN TRANSACTION;

    INSERT INTO [auth].[PortalPasswordLinks] ([EmailKey], [TokenHash], [IpAddress], [CreatedAt], [ExpiresAt])
    SELECT @Key, @TokenHash, @IpAddress, @Now, DATEADD(MINUTE, @LifetimeMinutes, @Now)
    FROM  (SELECT COUNT(*) AS [All],
                  COUNT(IIF(L.[EmailKey] = @Key AND L.[UsedAt] IS NULL AND L.[ExpiresAt] > @Now, 1, NULL)) AS [Own],
                  COUNT(IIF(L.[EmailKey] = @Key AND L.[UsedAt] IS NULL AND L.[ExpiresAt] > @Now
                            AND L.[IpAddress] = @IpAddress, 1, NULL)) AS [SameIp]
           FROM   [auth].[PortalPasswordLinks] AS L WITH (UPDLOCK, HOLDLOCK)
           WHERE  L.[CreatedAt] > DATEADD(HOUR, -1, @Now)
           AND    L.[MailStatus] <> 2) AS N
    WHERE  N.[All] < @PerHour
    AND    N.[Own] < 5
    AND    N.[SameIp] < 2
    -- Tek ve düz bir adres olmalı: boşluk, ayraç ya da ASCII dışı harf içeren kayda mail gitmez (anahtar küçük harftir).
    AND    @Key LIKE N'_%@_%._%'
    AND    @Key NOT LIKE N'%[^a-z0-9@._+-]%'
    AND    @Key NOT LIKE N'%@%@%'
    AND    EXISTS (SELECT 1 FROM [auth].[PortalUsers]() AS P WHERE P.[EmailKey] = @Key)
    AND    EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'PortalPasswordMail' AND P.[IntValue] = 1);

    COMMIT TRANSACTION;

    SELECT L.[LinkID], L.[EmailKey] AS [MailTo]
    FROM   [auth].[PortalPasswordLinks] AS L
    WHERE  L.[TokenHash] = @TokenHash;
END
GO

/* Gidemeyen mailin bağlantısı da biter. */
CREATE OR ALTER PROCEDURE [auth].[FinishPortalPasswordLink]
(
    @LinkID     int,
    @MailStatus tinyint,
    @ProviderID varchar(60),
    @ErrorText  nvarchar(400)
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE [auth].[PortalPasswordLinks]
    SET    [MailStatus] = IIF(@MailStatus = 0, 2, @MailStatus), [ProviderID] = ISNULL(@ProviderID, ''),
           [ErrorText] = ISNULL(@ErrorText, N''),
           [ExpiresAt] = IIF(@MailStatus IN (0, 2), [CreatedAt], [ExpiresAt])
    WHERE  [LinkID] = @LinkID;
END
GO

CREATE OR ALTER PROCEDURE [auth].[GetPortalPasswordLink]
(
    @TokenHash char(64)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT L.[EmailKey]
    FROM   [auth].[PortalPasswordLinks] AS L
    WHERE  L.[TokenHash] = @TokenHash
    AND    L.[UsedAt] IS NULL
    AND    L.[ExpiresAt] > SYSUTCDATETIME()
    AND    EXISTS (SELECT 1 FROM [auth].[PortalUsers]() AS P WHERE P.[EmailKey] = L.[EmailKey]);
END
GO

/* [AffectedRows] 0: bağlantı yok, kullanılmış ya da süresi dolmuş. Koşullar tek UPDATE içindedir; aynı anda gelen iki
   istekten yalnızca biri 1 alır. */
CREATE OR ALTER PROCEDURE [auth].[UsePortalPasswordLink]
(
    @TokenHash    char(64),
    @PasswordHash varchar(255)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now datetime2(3) = SYSUTCDATETIME(), @Key nvarchar(240);
    DECLARE @Used TABLE ([EmailKey] nvarchar(240) COLLATE Latin1_General_100_BIN2 NOT NULL);

    BEGIN TRANSACTION;

    UPDATE L
    SET    [UsedAt] = @Now
    OUTPUT INSERTED.[EmailKey] INTO @Used ([EmailKey])
    FROM   [auth].[PortalPasswordLinks] AS L
    WHERE  L.[TokenHash] = @TokenHash
    AND    L.[UsedAt] IS NULL
    AND    L.[ExpiresAt] > @Now
    AND    EXISTS (SELECT 1 FROM [auth].[PortalUsers]() AS P WHERE P.[EmailKey] = L.[EmailKey]);

    SELECT @Key = [EmailKey] FROM @Used;

    IF @Key IS NOT NULL
    BEGIN
        UPDATE [auth].[PortalAccounts] WITH (UPDLOCK, HOLDLOCK)
        SET    [PasswordHash] = @PasswordHash, [FailedCount] = 0, [LockedUntil] = NULL, [ChangedAt] = @Now
        WHERE  [EmailKey] = @Key;

        IF @@ROWCOUNT = 0
            INSERT INTO [auth].[PortalAccounts] ([EmailKey], [PasswordHash]) VALUES (@Key, @PasswordHash);

        UPDATE [auth].[PortalPasswordLinks]
        SET    [UsedAt] = @Now
        WHERE  [EmailKey] = @Key
        AND    [UsedAt] IS NULL;

        UPDATE T
        SET    [RevokedAt] = @Now
        FROM   [auth].[RefreshToken] AS T
        WHERE  T.[UsersID] IN (SELECT P.[UsersID] FROM [auth].[PortalUsers]() AS P WHERE P.[EmailKey] = @Key)
        AND    T.[RevokedAt] IS NULL;
    END;

    COMMIT TRANSACTION;

    SELECT IIF(@Key IS NULL, 0, 1) AS [AffectedRows];
END
GO

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin). Tablo yetkisi gerekmez:
GRANT EXECUTE ON SCHEMA::auth TO [hv_api];
*/
