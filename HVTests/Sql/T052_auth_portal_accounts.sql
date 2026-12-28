/* ============================================================================
   HappyVerse - SQL kabul testi T052: otel portalının hesabı ve parola bağlantıları (Sql\137)
   Kalıcı değişiklik bırakmaz: hepsi tek transaction içindedir ve ROLLBACK ile geri alınır. Kullanıcıları test kendisi
   yazar, adresler test.invalid'dir; gerçek hesaba dokunmaz, mail göndermez. Yalnızca sıra numaraları ilerler.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T052_auth_portal_accounts.sql
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 10000;
GO
DROP TABLE IF EXISTS #Login, #Link, #Key, #Rows;
GO
CREATE TABLE #Login
(
    [UsersID] int, [LoginName] nvarchar(240), [FullName] nvarchar(400), [LanguageCode] varchar(10), [UserType] int,
    [LevelID] int, [PasswordHash] varchar(255), [HashScheme] int, [MustChange] bit, [IsLocked] int
);
CREATE TABLE #Link ([LinkID] int, [MailTo] nvarchar(240) COLLATE DATABASE_DEFAULT);
CREATE TABLE #Key ([EmailKey] nvarchar(240) COLLATE DATABASE_DEFAULT);
CREATE TABLE #Rows ([AffectedRows] int);
GO

DECLARE @R TABLE ([No] int IDENTITY(1, 1), [Test] nvarchar(200), [Expected] nvarchar(200), [Actual] nvarchar(200));
DECLARE @User int, @X nvarchar(200), @Link int;
DECLARE @T1 char(64) = REPLICATE('1', 64), @T2 char(64) = REPLICATE('2', 64), @T3 char(64) = REPLICATE('3', 64),
        @T4 char(64) = REPLICATE('4', 64), @T5 char(64) = REPLICATE('5', 64), @T6 char(64) = REPLICATE('6', 64),
        @T7 char(64) = REPLICATE('7', 64), @T8 char(64) = REPLICATE('8', 64);

BEGIN TRANSACTION;

SELECT @User = MAX([UsersID]) FROM [system].[Users];
-- İki otel kullanıcısı aynı adreste (yazılışı farklı), bir personel aynı adreste, bir otel kullanıcısı bozuk adreste.
INSERT INTO [system].[Users] ([UsersID], [FirstName], [LastName], [FullName], [LoginName], [EmailAddress], [UserType],
                              [ProfileID], [Status], [Active])
VALUES (@User + 1, N'T052', N'STAFF', N'T052 STAFF', N't052-staff', N'info-t052@test.invalid', 1031, 11133, 1, 1),
       (@User + 2, N'T052', N'ONE', N'T052 ONE', N't052-one', N'INFO-T052@TEST.INVALID', 1033, 11186, 1, 1),
       (@User + 3, N'T052', N'TWO', N'T052 TWO', N't052-two', N'info-t052@test.invalid', 1033, 11186, 1, 1),
       (@User + 4, N'T052', N'BAD', N'T052 BAD', N't052-bad', N't052@test.invalid;x@test.invalid', 1033, 11186, 1, 1);
UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'PortalPasswordMail';
UPDATE [system].[SystemParameters] SET [IntValue] = 100000 WHERE [Code] = 'PortalPasswordMailPerHour';

INSERT INTO #Login EXECUTE [auth].[GetPortalLogin] N' İnfo-T052@test.INVALID ';
SET @X = (SELECT CONCAT(COUNT(*), N' ', MAX([UsersID]) - @User, IIF(MAX([PasswordHash]) IS NULL, N' none', N' set')) FROM #Login);
INSERT INTO @R VALUES (N'Login: the first hotel user of the address, no old password', N'1 2 none', @X);

INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T1, '10.0.0.1', 60;
SET @X = (SELECT COUNT(*) FROM #Link);
INSERT INTO @R VALUES (N'Link: none while the mail is switched off', N'0', @X);

UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'PortalPasswordMail';
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'nobody-t052@test.invalid', @T1, '10.0.0.1', 60;
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N't052@test.invalid;x@test.invalid', @T1, '10.0.0.1', 60;
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'', @T1, '10.0.0.1', 60;
SET @X = (SELECT COUNT(*) FROM #Link);
INSERT INTO @R VALUES (N'Link: unknown, broken and empty addresses', N'0', @X);

INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'INFO-T052@test.invalid', @T1, '10.0.0.1', 60;
SET @X = (SELECT CONCAT(COUNT(*), N' ', MAX([MailTo])) FROM #Link);
INSERT INTO @R VALUES (N'Link: mailed to the plain address', N'1 info-t052@test.invalid', @X);

INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T2, '10.0.0.1', 60;
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T3, '10.0.0.1', 60;
SET @X = (SELECT COUNT(*) FROM #Link);
INSERT INTO @R VALUES (N'Link: at most two for one IP address', N'2', @X);
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T3, '10.0.0.2', 60;
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T4, '10.0.0.2', 60;
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T7, '10.0.0.3', 60;
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T8, '10.0.0.4', 60;
SET @X = (SELECT COUNT(*) FROM #Link);
INSERT INTO @R VALUES (N'Link: at most five valid ones for an address', N'5', @X);
TRUNCATE TABLE #Key;
INSERT INTO #Key EXECUTE [auth].[GetPortalPasswordLink] @T1;
SET @X = (SELECT COUNT(*) FROM #Key);
INSERT INTO @R VALUES (N'Link: the earlier ones stay valid when the limit is reached', N'1', @X);
TRUNCATE TABLE #Key;

SET @Link = (SELECT [LinkID] FROM [auth].[PortalPasswordLinks] WHERE [TokenHash] = @T3);
EXECUTE [auth].[FinishPortalPasswordLink] @Link, 2, '', N'refused';
INSERT INTO #Key EXECUTE [auth].[GetPortalPasswordLink] @T3;
SET @X = (SELECT COUNT(*) FROM #Key);
INSERT INTO @R VALUES (N'Link: a failed mail ends its link', N'0', @X);
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T5, '10.0.0.5', 60;
SET @X = (SELECT COUNT(*) FROM [auth].[PortalPasswordLinks] WHERE [TokenHash] = @T5);
INSERT INTO @R VALUES (N'Link: a failed mail does not count', N'1', @X);

INSERT INTO [auth].[RefreshToken] ([UsersID], [TokenHash], [FamilyID], [ClientType], [ExpiresAt])
VALUES (@User + 1, REPLICATE('a', 64), REPLICATE('a', 32), 2, DATEADD(HOUR, 1, SYSUTCDATETIME())),
       (@User + 2, REPLICATE('b', 64), REPLICATE('b', 32), 2, DATEADD(HOUR, 1, SYSUTCDATETIME())),
       (@User + 3, REPLICATE('c', 64), REPLICATE('c', 32), 2, DATEADD(HOUR, 1, SYSUTCDATETIME()));

INSERT INTO #Rows EXECUTE [auth].[UsePortalPasswordLink] @T1, 'hash-1';
INSERT INTO #Rows EXECUTE [auth].[UsePortalPasswordLink] @T1, 'hash-2';
INSERT INTO #Rows EXECUTE [auth].[UsePortalPasswordLink] @T2, 'hash-2';
INSERT INTO #Rows EXECUTE [auth].[UsePortalPasswordLink] @T6, 'hash-2';
SET @X = (SELECT CONCAT(COUNT(*), N' ', SUM([AffectedRows])) FROM #Rows);
INSERT INTO @R VALUES (N'Use: once; the other links of the address end too', N'4 1', @X);
SET @X = (SELECT STRING_AGG(CONVERT(nvarchar(10), T.[UsersID] - @User), N' ') FROM [auth].[RefreshToken] AS T
          WHERE T.[UsersID] > @User AND T.[RevokedAt] IS NULL);
INSERT INTO @R VALUES (N'Use: closes the sessions of the hotel users only', N'1', @X);
INSERT INTO #Link EXECUTE [auth].[AddPortalPasswordLink] N'info-t052@test.invalid', @T8, '10.0.0.1', 60;
SET @X = (SELECT COUNT(*) FROM [auth].[PortalPasswordLinks] WHERE [TokenHash] = @T8);
INSERT INTO @R VALUES (N'Link: used ones do not count', N'1', @X);

TRUNCATE TABLE #Login;
INSERT INTO #Login EXECUTE [auth].[GetPortalLogin] N'info-t052@test.invalid';
INSERT INTO #Login EXECUTE [auth].[GetPortalLogin] N'', 0;
SET @X = (SELECT CONCAT(COUNT(*), N' ', MAX([UsersID]) - @User, N' ', MAX([PasswordHash]), N' ', MAX([IsLocked])) FROM #Login);
INSERT INTO @R VALUES (N'Login: the password of the link', N'1 2 hash-1 0', @X);

SET @Link = @User + 3;
EXECUTE [auth].[RegisterPortalFailure] @Link, 2, 15;
EXECUTE [auth].[RegisterPortalFailure] @Link, 2, 15;
TRUNCATE TABLE #Login;
INSERT INTO #Login EXECUTE [auth].[GetPortalLogin] N'', @Link;
SET @X = (SELECT CONCAT(MAX([UsersID]) - @User, N' ', MAX([IsLocked])) FROM #Login);
INSERT INTO @R VALUES (N'Login: failures lock the address', N'3 1', @X);
EXECUTE [auth].[ResetPortalFailures] @Link;
EXECUTE [auth].[SavePortalPassword] @Link, 'hash-3';
TRUNCATE TABLE #Login;
INSERT INTO #Login EXECUTE [auth].[GetPortalLogin] N'info-t052@test.invalid';
SET @X = (SELECT CONCAT(MAX([PasswordHash]), N' ', MAX([IsLocked])) FROM #Login);
INSERT INTO @R VALUES (N'Change: one password for the address', N'hash-3 0', @X);

SET @Link = @User + 1;
TRUNCATE TABLE #Login;
INSERT INTO #Login EXECUTE [auth].[GetPortalLogin] N'', @Link;
SET @X = (SELECT COUNT(*) FROM #Login);
INSERT INTO @R VALUES (N'Login: staff has no portal account', N'0', @X);

ROLLBACK TRANSACTION;

SELECT IIF([Expected] = [Actual], N'OK', N'FAILED') AS [Result], [Test], [Expected], [Actual] FROM @R ORDER BY [No];
DECLARE @Count int = (SELECT COUNT(*) FROM @R);
DECLARE @Failed int = (SELECT COUNT(*) FROM @R WHERE ISNULL([Actual], N'(null)') <> [Expected]);
IF @Failed > 0 OR @Count <> 16
    RAISERROR(N'T052: %d of %d tests failed.', 16, 1, @Failed, @Count);
ELSE
    PRINT CONCAT(N'T052: all ', @Count, N' tests passed.');
GO
