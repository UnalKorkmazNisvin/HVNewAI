/* ============================================================================
   HappyVerse - SQL kabul testi T031: Entegratör anahtarları (Sql\114)
   Kalıcı değişiklik bırakmaz: anahtar transaction içinde üretilir ve ROLLBACK ile geri alınır (yalnızca identity
   ilerler). Hash uydurmadır; gerçek bir anahtara karşılık gelmez.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T031_auth_api_keys.sql
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Results TABLE
(
    [TestNo] int IDENTITY(1, 1) NOT NULL,
    [Test]   nvarchar(200)      NOT NULL,
    [Passed] bit                NOT NULL
);
DECLARE @Active TABLE ([ApiKeyID] int, [OperatorID] int, [PerMinute] int, [KeyHash] char(64));
DECLARE @Reply  TABLE ([ItemID] int, [RequestResult] int);

DECLARE @Hash     char(64) = LOWER(CONVERT(char(64), HASHBYTES('SHA2_256', CONVERT(varchar(36), NEWID())), 2));
DECLARE @Operator int = (SELECT MIN(O.[OperatorID]) FROM [common].[Operators] AS O WHERE O.[Active] = 1);
DECLARE @KeyID    int;

BEGIN TRANSACTION;

INSERT @Reply EXECUTE [auth].[CreateApiKey] @OperatorID = @Operator, @KeyName = N' T031 ', @KeyHint = 'hv_T031',
       @KeyHash = @Hash, @PerMinute = 600, @ExpiresAt = NULL, @CreatedBy = N'T031';
SELECT @KeyID = R.[ItemID] FROM @Reply AS R;

INSERT @Active EXECUTE [auth].[GetActiveApiKeys];
INSERT @Results SELECT N'A new key is active with its operator and limit',
       IIF(EXISTS (SELECT 1 FROM @Active AS A WHERE A.[ApiKeyID] = @KeyID AND A.[OperatorID] = @Operator
                   AND A.[PerMinute] = 600 AND A.[KeyHash] = @Hash), 1, 0);
INSERT @Results SELECT N'The name is trimmed',
       IIF(EXISTS (SELECT 1 FROM [auth].[ApiKey] AS K WHERE K.[ApiKeyID] = @KeyID AND K.[KeyName] = N'T031'), 1, 0);

DECLARE @IDs varchar(max) = CONVERT(varchar(20), @KeyID);
EXECUTE [auth].[TouchApiKeys] @ApiKeyIDs = @IDs;
INSERT @Results SELECT N'TouchApiKeys writes the last use',
       IIF(EXISTS (SELECT 1 FROM [auth].[ApiKey] AS K WHERE K.[ApiKeyID] = @KeyID AND K.[LastUsedAt] IS NOT NULL),
           1, 0);

/* Süresi dolan anahtar */
UPDATE [auth].[ApiKey] SET [ExpiresAt] = DATEADD(SECOND, -1, SYSUTCDATETIME()) WHERE [ApiKeyID] = @KeyID;
DELETE FROM @Active;
INSERT @Active EXECUTE [auth].[GetActiveApiKeys];
INSERT @Results SELECT N'An expired key is not active',
       IIF(EXISTS (SELECT 1 FROM @Active AS A WHERE A.[ApiKeyID] = @KeyID), 0, 1);

/* İptal */
UPDATE [auth].[ApiKey] SET [ExpiresAt] = NULL WHERE [ApiKeyID] = @KeyID;
DELETE FROM @Reply;
INSERT @Reply EXECUTE [auth].[RevokeApiKey] @ApiKeyID = @KeyID, @RevokedBy = N'T031';
DELETE FROM @Active;
INSERT @Active EXECUTE [auth].[GetActiveApiKeys];
INSERT @Results SELECT N'A revoked key is not active',
       IIF(EXISTS (SELECT 1 FROM @Active AS A WHERE A.[ApiKeyID] = @KeyID), 0, 1);

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;

/* ---------- Reddedilen değerler ---------- */
DECLARE @Refused int = 0;
BEGIN TRY
    EXECUTE [auth].[CreateApiKey] @OperatorID = -1, @KeyName = N'T031', @KeyHint = 'x', @KeyHash = @Hash,
            @PerMinute = 1, @CreatedBy = N'T031';
END TRY
BEGIN CATCH
    SET @Refused += 1;
END CATCH
BEGIN TRY
    EXECUTE [auth].[CreateApiKey] @OperatorID = @Operator, @KeyName = N'T031', @KeyHint = 'x', @KeyHash = @Hash,
            @PerMinute = 0, @CreatedBy = N'T031';
END TRY
BEGIN CATCH
    SET @Refused += 1;
END CATCH
BEGIN TRY
    EXECUTE [auth].[RevokeApiKey] @ApiKeyID = -1, @RevokedBy = N'T031';
END TRY
BEGIN CATCH
    SET @Refused += 1;
END CATCH
INSERT @Results SELECT N'Unknown operator, zero limit and unknown key are refused', IIF(@Refused = 3, 1, 0);
INSERT @Results SELECT N'Nothing is left behind',
       IIF(EXISTS (SELECT 1 FROM [auth].[ApiKey] AS K WHERE K.[KeyHash] = @Hash), 0, 1);

SELECT R.[TestNo], R.[Test], R.[Passed] FROM @Results AS R ORDER BY R.[Passed], R.[TestNo];

DECLARE @Message nvarchar(400);
DECLARE @Failed  int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total   int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T031: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T031: all ', @Total, N' tests passed.');
GO
