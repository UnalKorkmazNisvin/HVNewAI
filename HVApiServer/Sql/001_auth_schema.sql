/* HappyVerse API Server - kimlik doğrulama şeması
   Hedef: HAPPYCORES (SQL Server 2022). Tekrar çalıştırılabilir.
   Kimlik bilgisi [system].[Users] dışında tutulur: o tablo temporal olduğundan
   hash orada durursa her değişiklikte UsersHistory'ye kopyalanır. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
IF SCHEMA_ID(N'auth') IS NULL
    EXEC (N'CREATE SCHEMA auth AUTHORIZATION dbo;');
GO
IF OBJECT_ID(N'auth.UserCredential', N'U') IS NULL
BEGIN
    CREATE TABLE auth.UserCredential
    (
        UsersID       int            NOT NULL,
        PasswordHash  varchar(255)   NOT NULL,   -- $pbkdf2-sha256$i=..$salt$hash
        HashScheme    tinyint        NOT NULL,   -- 1 = PBKDF2(eski MD5 metni), 2 = PBKDF2(parola)
        MustChange    bit            NOT NULL CONSTRAINT DF_auth_UserCredential_MustChange DEFAULT (0),
        FailedCount   smallint       NOT NULL CONSTRAINT DF_auth_UserCredential_FailedCount DEFAULT (0),
        LockedUntil   datetime2(3)   NULL,
        TotpSecretEnc varbinary(256) NULL,       -- 2FA için ayrıldı; henüz kullanılmıyor
        TotpEnabled   bit            NOT NULL CONSTRAINT DF_auth_UserCredential_TotpEnabled DEFAULT (0),
        ChangedAt     datetime2(3)   NOT NULL CONSTRAINT DF_auth_UserCredential_ChangedAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_auth_UserCredential PRIMARY KEY CLUSTERED (UsersID),
        CONSTRAINT FK_auth_UserCredential_Users FOREIGN KEY (UsersID) REFERENCES [system].[Users] (UsersID),
        CONSTRAINT CK_auth_UserCredential_HashScheme CHECK (HashScheme IN (1, 2))
    );
END;
GO
IF OBJECT_ID(N'auth.RefreshToken', N'U') IS NULL
BEGIN
    CREATE TABLE auth.RefreshToken
    (
        RefreshTokenID bigint IDENTITY(1,1) NOT NULL,
        UsersID        int           NOT NULL,
        TokenHash      char(64)      NOT NULL,   -- SHA-256(token) hex; token'ın kendisi saklanmaz
        FamilyID       char(32)      NOT NULL,   -- aynı oturumun rotasyon zinciri
        ClientType     tinyint       NOT NULL,   -- 1 desktop, 2 web, 3 mobil
        DeviceName     nvarchar(120) NULL,
        IpAddress      varchar(45)   NULL,
        CreatedAt      datetime2(3)  NOT NULL CONSTRAINT DF_auth_RefreshToken_CreatedAt DEFAULT (SYSUTCDATETIME()),
        ExpiresAt      datetime2(3)  NOT NULL,
        UsedAt         datetime2(3)  NULL,
        RevokedAt      datetime2(3)  NULL,
        CONSTRAINT PK_auth_RefreshToken PRIMARY KEY CLUSTERED (RefreshTokenID),
        CONSTRAINT FK_auth_RefreshToken_Users FOREIGN KEY (UsersID) REFERENCES [system].[Users] (UsersID),
        CONSTRAINT UQ_auth_RefreshToken_TokenHash UNIQUE (TokenHash),
        CONSTRAINT CK_auth_RefreshToken_ClientType CHECK (ClientType IN (1, 2, 3))
    );
    CREATE NONCLUSTERED INDEX IX_auth_RefreshToken_Users
        ON auth.RefreshToken (UsersID) WHERE RevokedAt IS NULL;
    CREATE NONCLUSTERED INDEX IX_auth_RefreshToken_Family
        ON auth.RefreshToken (FamilyID) WHERE RevokedAt IS NULL;
END;
GO
IF OBJECT_ID(N'auth.LoginAttempt', N'U') IS NULL
BEGIN
    CREATE TABLE auth.LoginAttempt
    (
        LoginAttemptID bigint IDENTITY(1,1) NOT NULL,
        AttemptAt      datetime2(3)  NOT NULL CONSTRAINT DF_auth_LoginAttempt_AttemptAt DEFAULT (SYSUTCDATETIME()),
        LoginName      nvarchar(240) NOT NULL,
        UsersID        int           NULL,
        ClientType     tinyint       NOT NULL,
        IpAddress      varchar(45)   NULL,
        Outcome        tinyint       NOT NULL,   -- 1 başarılı, 2 hatalı parola, 3 kilitli, 4 bilinmeyen kullanıcı, 5 kimlik kaydı yok, 6 bu girişi kullanamaz
        CONSTRAINT PK_auth_LoginAttempt PRIMARY KEY CLUSTERED (LoginAttemptID)
    );
    CREATE NONCLUSTERED INDEX IX_auth_LoginAttempt_Name_At ON auth.LoginAttempt (LoginName, AttemptAt);
END;
GO
/* Servis hesabına verilecek en dar yetki (hesap adını kendi ortamınıza göre değiştirin):
Yetkiler 004_auth_procedures.sql dosyasının sonundadır; tablo yetkisi gerekmez.
*/
