/* HappyVerse API Server - kimlik doğrulama saklı yordamları
   Hedef: HAPPYCORES (SQL Server 2022). 001_auth_schema.sql çalıştırılmış olmalıdır. Tekrar çalıştırılabilir.
   API tarafında SQL metni yoktur; servis yalnızca auth şemasındaki yordamları çağırır.
   Zaman karşılaştırmaları SYSUTCDATETIME() ile sunucuda yapılır.
   Kullanıcı tablosu ([system].[Users]) yalnızca auth.LoginUser görünümünde ve auth.GetLegacyUsers yordamında geçer;
   tablo taşınırsa değişecek yer bu ikisidir. */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER VIEW auth.LoginUser
AS
    SELECT U.UsersID, U.LoginName, U.FullName, U.LanguageCode, U.UserType, U.LevelID,
           C.PasswordHash, C.HashScheme, C.MustChange,
           CASE WHEN C.LockedUntil > SYSUTCDATETIME() THEN 1 ELSE 0 END AS IsLocked
    FROM   [system].[Users] AS U
    LEFT JOIN auth.UserCredential AS C ON C.UsersID = U.UsersID
    WHERE  U.[Status] = 1
    AND    U.[Active] = 1;
GO

CREATE OR ALTER PROCEDURE auth.GetUserByLogin
(
    @LoginName nvarchar(240)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (1) U.UsersID, U.LoginName, U.FullName, U.LanguageCode, U.UserType, U.LevelID,
           U.PasswordHash, U.HashScheme, U.MustChange, U.IsLocked
    FROM   auth.LoginUser AS U
    WHERE  U.LoginName = @LoginName
    ORDER BY U.UsersID;
END
GO

CREATE OR ALTER PROCEDURE auth.GetUserByID
(
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT U.UsersID, U.LoginName, U.FullName, U.LanguageCode, U.UserType, U.LevelID,
           U.PasswordHash, U.HashScheme, U.MustChange, U.IsLocked
    FROM   auth.LoginUser AS U
    WHERE  U.UsersID = @UsersID;
END
GO

/* Tek kullanıcı satırı: UPDATE etkilemezse INSERT. PK eşzamanlı çift eklemeyi engeller.
   @MustChange = 1: parolayı yönetici vermiştir ([system].[CrudUsers]); kullanıcı ilk girişte değiştirir.
   Kullanıcı kendi parolasını değiştirdiğinde 0 (varsayılan) gönderilir. */
CREATE OR ALTER PROCEDURE auth.SaveCredential
(
    @UsersID      int,
    @PasswordHash varchar(255),
    @HashScheme   tinyint,
    @MustChange   bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE auth.UserCredential
    SET    PasswordHash = @PasswordHash,
           HashScheme   = @HashScheme,
           MustChange   = ISNULL(@MustChange, 0),
           FailedCount  = 0,
           LockedUntil  = NULL,
           ChangedAt    = SYSUTCDATETIME()
    WHERE  UsersID = @UsersID;

    IF @@ROWCOUNT = 0
        INSERT INTO auth.UserCredential (UsersID, PasswordHash, HashScheme, MustChange)
        VALUES (@UsersID, @PasswordHash, @HashScheme, ISNULL(@MustChange, 0));
END
GO

/* Hatalı girişi sayar; eşik aşılınca hesabı @LockMinutes dakika kilitler ve sayacı sıfırlar. */
CREATE OR ALTER PROCEDURE auth.RegisterLoginFailure
(
    @UsersID     int,
    @Threshold   int,
    @LockMinutes int
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE auth.UserCredential
    SET    LockedUntil = CASE WHEN FailedCount + 1 >= @Threshold
                              THEN DATEADD(MINUTE, @LockMinutes, SYSUTCDATETIME()) ELSE LockedUntil END,
           FailedCount = CASE WHEN FailedCount + 1 >= @Threshold THEN 0 ELSE FailedCount + 1 END
    WHERE  UsersID = @UsersID;
END
GO

CREATE OR ALTER PROCEDURE auth.ResetLoginFailures
(
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE auth.UserCredential
    SET    FailedCount = 0,
           LockedUntil = NULL
    WHERE  UsersID = @UsersID
    AND    (FailedCount <> 0 OR LockedUntil IS NOT NULL);
END
GO

CREATE OR ALTER PROCEDURE auth.AddRefreshToken
(
    @UsersID         int,
    @TokenHash       char(64),
    @FamilyID        char(32),
    @ClientType      tinyint,
    @DeviceName      nvarchar(120),
    @IpAddress       varchar(45),
    @LifetimeMinutes int
)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO auth.RefreshToken (UsersID, TokenHash, FamilyID, ClientType, DeviceName, IpAddress, ExpiresAt)
    VALUES (@UsersID, @TokenHash, @FamilyID, @ClientType, @DeviceName, @IpAddress,
            DATEADD(MINUTE, @LifetimeMinutes, SYSUTCDATETIME()));
END
GO

CREATE OR ALTER PROCEDURE auth.GetRefreshToken
(
    @TokenHash char(64)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.RefreshTokenID, T.UsersID, T.FamilyID, T.ClientType, T.DeviceName,
           CASE WHEN T.UsedAt IS NOT NULL THEN 1 ELSE 0 END AS IsUsed,
           CASE WHEN T.RevokedAt IS NOT NULL THEN 1 ELSE 0 END AS IsRevoked,
           CASE WHEN T.ExpiresAt <= SYSUTCDATETIME() THEN 1 ELSE 0 END AS IsExpired
    FROM   auth.RefreshToken AS T
    WHERE  T.TokenHash = @TokenHash;
END
GO

/* Token'ı kullanılmış işaretler. AffectedRows = 0 ise token daha önce kullanılmış, iptal edilmiş
   ya da süresi dolmuştur. Koşullar tek UPDATE içinde olduğu için eşzamanlı iki istekten yalnızca biri 1 alır. */
CREATE OR ALTER PROCEDURE auth.UseRefreshToken
(
    @RefreshTokenID bigint
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE auth.RefreshToken
    SET    UsedAt = SYSUTCDATETIME()
    WHERE  RefreshTokenID = @RefreshTokenID
    AND    UsedAt IS NULL
    AND    RevokedAt IS NULL
    AND    ExpiresAt > SYSUTCDATETIME();

    SELECT @@ROWCOUNT AS AffectedRows;
END
GO

CREATE OR ALTER PROCEDURE auth.RevokeTokenFamily
(
    @FamilyID char(32)
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE auth.RefreshToken
    SET    RevokedAt = SYSUTCDATETIME()
    WHERE  FamilyID = @FamilyID
    AND    RevokedAt IS NULL;
END
GO

CREATE OR ALTER PROCEDURE auth.RevokeUserTokens
(
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE auth.RefreshToken
    SET    RevokedAt = SYSUTCDATETIME()
    WHERE  UsersID = @UsersID
    AND    RevokedAt IS NULL;
END
GO

/* @UsersID bilinmiyorsa (kullanıcı bulunamadı) NULL gönderilir. */
CREATE OR ALTER PROCEDURE auth.LogLoginAttempt
(
    @LoginName  nvarchar(240),
    @UsersID    int,
    @ClientType tinyint,
    @IpAddress  varchar(45),
    @Outcome    tinyint
)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO auth.LoginAttempt (LoginName, UsersID, ClientType, IpAddress, Outcome)
    VALUES (@LoginName, @UsersID, @ClientType, @IpAddress, @Outcome);
END
GO

/* Eski parolası olup auth.UserCredential kaydı bulunmayan kullanıcılar ("Import legacy passwords"). */
CREATE OR ALTER PROCEDURE auth.GetLegacyUsers
AS
BEGIN
    SET NOCOUNT ON;

    SELECT U.UsersID, U.[Password]
    FROM   [system].[Users] AS U
    WHERE  U.[Password] IS NOT NULL
    AND    U.[Password] <> N''
    AND    NOT EXISTS (SELECT 1 FROM auth.UserCredential AS C WHERE C.UsersID = U.UsersID);
END
GO

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin). Tablo yetkisi gerekmez:
GRANT EXECUTE ON SCHEMA::auth TO [hv_api];
*/
