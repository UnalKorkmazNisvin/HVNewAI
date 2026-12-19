/* ============================================================================
   L001 - Eski login yordamının sıkılaştırılması (eski canlı sistem için ayrı yama)

   Kapatılanlar:
     1. 'happyverse.admin' adı / 'AdminLogin' isteği parola kontrolü yapılmadan oturum açıyordu.
        Dal kaldırıldı; bu kullanıcı artık [tssystem].[Users] içindeki kaydı ve parolasıyla girer.
     2. Girilen parola her denemede [UsersLogins].[LoginPassword] kolonuna yazılıyordu.
        Artık boş metin yazılır (kolon ve şema değişmez).
     3. Başarılı login sonucu parolayı [UserPassword] kolonunda istemciye geri döndürüyordu.
        Kolon sonuçta kalır (istemci uyumu için) ama boş döner.
     4. Kullanıcı numarasını yazan PRINT kaldırıldı; @@IDENTITY yerine SCOPE_IDENTITY().

   Kapatılmayan (istemci değişikliği ister): parola istemcide tuzsuz MD5'e çevrilip olduğu gibi
   karşılaştırılıyor. Yeni sistem (auth şeması, PBKDF2) bu yordamı kullanmaz.

   Diğer davranışlar (istek adları, sonuç kolonları ve sırası, kilitleme, token üretimi) aynıdır.

   Hedef yordam adı sqlcmd değişkeniyle verilir; verilmezse sqlcmd çalışmaz:
     HAPPYCORES kopyası : -v ProcName="[system].[UserLogin]"
     Eski canlı sistem  : yordamın oradaki adı (rapordaki ad: [tssystem].[tspUsersLogins]).
                          Önce canlıdaki metnin bu dosyadaki eski metinle aynı olduğunu karşılaştırın.

   sqlcmd -S <sunucu> -d <veritabanı> -E -C -b -v ProcName="[system].[UserLogin]" -i L001_userlogin_hardening.sql
   ============================================================================ */
SET NOCOUNT ON;
GO
IF (OBJECT_ID(N'$(ProcName)', N'P') IS NULL)
  OR (OBJECT_DEFINITION(OBJECT_ID(N'$(ProcName)')) NOT LIKE N'%CheckAuthorizationApi%')
BEGIN
  THROW 50000, N'L001: hedef yordam bulunamadı ya da beklenen eski login yordamı değil.', 1;
END
GO
ALTER PROCEDURE $(ProcName)
  (
    @UserName  [nvarchar] (120),
    @Password  [nvarchar] (120),
    @Apikey    [varchar] (120),
    @Source    [nvarchar] (120),
    @Session   [integer],
    @Token     [varchar] (256),
    @Request   [varchar] (40)
  )
WITH EXECUTE AS CALLER
AS
BEGIN
  SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
  BEGIN TRY
    BEGIN TRANSACTION
    DECLARE @UserID [int] = 0
    DECLARE @SessionID [int] = 0
    DECLARE @FalseCount [int] = 0
    DECLARE @Status [tinyint] = 1
    DECLARE @Result [smallint] = 0
    DECLARE @LoginName [nvarchar] (120) = ''
    DECLARE @PhoneNumber [varchar] (120) = ''
    DECLARE @EmailAddress [varchar] (120) = ''

    DECLARE @ProfileID [int] = 0
    DECLARE @DepartmentID [int] = 0
    DECLARE @TruvaID [int] = 0
    DECLARE @FullName [varchar] (120) = ''
    DECLARE @LanguageID [int] = 0
    DECLARE @Icon [smallint] = 0
    DECLARE @Category [tinyint] = 1
    DECLARE @Theme [varchar] (40) = ''
    DECLARE @LanguageCode [varchar] (3) = ''
    DECLARE @BirthDate [date]
    DECLARE @LoginDate [datetime] = GETDATE()
    DECLARE @ApiToken VARCHAR(64) = ''
    DECLARE @UserType SMALLINT
    DECLARE @TokenEx VARCHAR(64) = ''
    DECLARE @TokenUi uniqueidentifier = NEWID()
    SELECT  @TokenEx = CONVERT(VARCHAR(120), @TokenUi)

    IF (@Request = 'UserLogin') OR (@Request = 'ApiUserLogin')
    BEGIN
      SELECT  @Token = ''
      SELECT  @UserID = -1
      SELECT  @Status = 1
      SELECT  @UserID      = ISNULL([UsersID], -1),
              @UserType    = [UserType],
              @Token       = [Token]
              FROM [tssystem].[Users]
      WHERE   [LoginName]  = @UserName
      AND     [Password]   = @Password
      AND     [Status]     = 1
      AND     [IsActive]   = 1
      IF    (@Request = 'ApiUserLogin') AND (@UserType NOT IN (1037,1035))  --1037-OperatorApi, 1035-RezervasyonApi
      BEGIN
        SET    @UserID = -1
      END

      SELECT @SessionID = -1
      IF @UserID = -1 SELECT @Status = 3
      IF @Status = 1
      BEGIN
        IF @Token = ''
        BEGIN
          SELECT  @Token = UPPER(SUBSTRING(CAST(master.dbo.fn_varbintohexstr(CRYPT_GEN_RANDOM(66)) AS VARCHAR(65)), 3, 65))
          SELECT  @Token = @Token + '-' + @TokenEx
        END
        SELECT  @ProfileID    = [ProfileID],
                @FullName     = [FullName],
                @LoginName    = [LoginName],
                @LanguageID   = [LanguageID],
                @TruvaID      = [TruvaID],
                @Icon         = [IconID],
                @Category     = [Category],
                @PhoneNumber  = [PhoneNumber],
                @EmailAddress = [EmailAddress],
                @LanguageCode = [LanguageCode],
                @Theme        = [Theme],
                @BirthDate    = [BirthDate],
                @DepartmentID = [DepartmentID],
                @ApiToken     = [Token]
                FROM [tssystem].[Users]
        WHERE   [UsersID]   = @UserID
        AND     [Status]    = 1
        AND     [IsActive]  = 1

        IF (@ApiToken = '') AND (@Request = 'ApiUserLogin')
        BEGIN
          SET @ApiToken = @Token
          UPDATE [tssystem].[Users] SET
                 [Token]    = @ApiToken
          WHERE  [UsersID]  = @UserID
          AND    [Status]   = 1
          AND    [IsActive] = 1
        END

        INSERT INTO [tssystem].[UsersLogins]
           (
            [UsersID]
           ,[LoginSource]
           ,[LoginToken]
           ,[LoginName]
           ,[LoginPassword]
           ,[LoginStatus]
           )
           VALUES
           (
            @UserID,
            @Source,
            IIF(@Request = 'ApiUserLogin', @ApiToken, @Token),
            @UserName,
            N'',
            @Status
           )
        SELECT @SessionID = SCOPE_IDENTITY()
        SELECT @LoginDate = GETDATE()

        SELECT  @SessionID AS SessionID,
                IIF(@Request = 'ApiUserLogin', @ApiToken, @Token) AS UserToken,
                @UserID AS UserID,
                @TruvaID AS TruvaID,
                @ProfileID AS ProfileID,
                @FullName AS UserFullName,
                @LoginName AS UserLoginName,
                N'' AS UserPassword,
                @LoginDate AS LoginTime,
                @LanguageCode AS LanguageCode,
                @LanguageID AS LanguageID,
                @EmailAddress AS EmailAddress,
                @Icon AS UserIcon,
                @Category AS UserCategory,
                @Theme AS UserTheme,
                1 AS LoginStatus,
                @BirthDate AS UserBirthDate
      END ELSE
      BEGIN
        INSERT INTO [tssystem].[UsersLogins]
           (
            [UsersID]
           ,[LoginSource]
           ,[LoginToken]
           ,[LoginName]
           ,[LoginPassword]
           ,[LoginStatus]
           )
           VALUES
           (
            @UserID,
            @Source,
            @Token,
            @UserName,
            N'',
            @Status
           )

        SELECT @FalseCount = COUNT([LoginID])
               FROM [tssystem].[UsersLogins]
        WHERE   [LoginName]    = @UserName
        AND     [LoginDate]   >= DATEADD(MINUTE, -5, GETDATE())
        AND     [LoginStatus]  = 3

        IF @FalseCount > 3
        BEGIN
          SELECT @Status = 5
          UPDATE  [tssystem].[Users] SET
                  [Status]     = 5
          WHERE   [LoginName]  = @UserName
          AND     [IsActive]   = 1
        END ELSE SELECT @Status = 0

        SELECT  -1 AS SessionID,
                '' AS UserToken,
                -1 AS UserID,
                -1 AS TruvaID,
                -1 AS ProfileID,
                @UserName AS UserLoginName,
                '' AS UserFullName,
                '' AS UserPassword,
                @LoginDate AS LoginTime,
                '' AS EmailAddress,
                 0 AS LanguageID,
                '' AS LanguageCode,
                -1 AS UserIcon,
                @Status AS LoginStatus,
                 0 AS UserCategory,
                '' AS UserTheme,
                '' AS UserBirthDate
      END
    END ELSE IF @Request = 'SesionLogout'
    BEGIN
      UPDATE [tssystem].[UsersLogins] SET
             [LoginStatus] = 9,
             [LogoutDate]  = GETDATE()
      WHERE  [LoginID] = @Session
      SELECT 9 AS LoginStatus
    END ELSE IF @Request = 'UserLogout'
    BEGIN
      UPDATE [tssystem].[UsersLogins] SET
             [LoginStatus] = 9,
             [LogoutDate]  = GETDATE()
      WHERE  [UsersID] = @Session
      SELECT 9 AS LoginStatus
    END ELSE IF @Request = 'TokenLogout'
    BEGIN
      UPDATE [tssystem].[UsersLogins] SET
             [LoginStatus] = 9,
             [LogoutDate]  = GETDATE()
      WHERE  [LoginToken]  = @Token
      SELECT 9 AS LoginStatus
    END ELSE IF @Request = 'CheckAuthorization'
    BEGIN
      SELECT
             [LoginID] AS SessionID,
             [UsersID],
             [LoginSource],
             [LoginName],
             [LoginLanguage],
             [LoginStatus],
             [LoginDate]
             FROM [tssystem].[UsersLogins]
      WHERE  [LoginToken]  = @Token
      AND    [LoginStatus] = 1
      ORDER BY [LoginID] DESC
    END ELSE IF @Request = 'CheckAuthorizationApi'
    BEGIN
      SELECT @Result = -1
      SELECT @Result = ISNULL([Status], 0 ),
             @DepartmentID = ISNULL(DepartmentID, 0 ),
             @UserID = ISNULL([UsersID], 0 )
             FROM [tssystem].[Users]
      WHERE [Token] = @Token

      SELECT @Result AS [LoginStatus],
             @DepartmentID AS [DepartmentID],
             @UserID AS [UserID],
             @Token as [UserToken]
    END
    IF (@@TRANCOUNT > 0) COMMIT TRANSACTION
  END TRY
  BEGIN CATCH
    IF @@TRANCOUNT > 0
    BEGIN
      ROLLBACK TRANSACTION
    END
    EXECUTE [tssystem].[tspCoreLoger]
  END CATCH
END
GO
