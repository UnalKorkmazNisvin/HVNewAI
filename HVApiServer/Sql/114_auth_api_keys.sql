/* ============================================================================
   HappyVerse - Operatöre özel API anahtarları (karar 26.12.2026)
   Tekrar çalıştırılabilir. Önce 001, 004 ve 014 çalışmış olmalıdır.

   [auth].[ApiKey]            Entegratörün anahtarı bir operatöre bağlıdır; POST integration/search yalnızca o
                              operatörün satış fiyatlarını döndürür.
   Anahtarın kendisi saklanmaz: HVApiManager üretir, bir kez gösterir ve SHA-256 özetini gönderir. Anahtar 256 bit
   rastgele olduğu için özet yeterlidir (parola gibi tahmin edilemez).
   İptal ve süre sonu HVApiServer'a en geç 30 saniyede yansır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[auth].[ApiKey]', N'U') IS NULL
BEGIN
    CREATE TABLE [auth].[ApiKey]
    (
        [ApiKeyID]   int IDENTITY(1, 1) NOT NULL,
        [OperatorID] int           NOT NULL,
        [KeyName]    nvarchar(100) NOT NULL,
        [KeyHint]    varchar(12)   NOT NULL,   -- anahtarın başı; listede tanımak için
        [KeyHash]    char(64)      NOT NULL,   -- SHA-256(anahtar) hex
        [PerMinute]  int           NOT NULL,   -- dakikadaki en çok istek
        [ExpiresAt]  datetime2(3)  NULL,
        [CreatedAt]  datetime2(3)  NOT NULL CONSTRAINT [DF_auth_ApiKey_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [CreatedBy]  nvarchar(120) NOT NULL,   -- HVApiManager'ı çalıştıran Windows kullanıcısı
        [LastUsedAt] datetime2(3)  NULL,
        [RevokedAt]  datetime2(3)  NULL,
        [RevokedBy]  nvarchar(120) NULL,
        CONSTRAINT [PK_auth_ApiKey] PRIMARY KEY CLUSTERED ([ApiKeyID]),
        CONSTRAINT [UQ_auth_ApiKey_KeyHash] UNIQUE ([KeyHash]),
        CONSTRAINT [FK_auth_ApiKey_Operators] FOREIGN KEY ([OperatorID]) REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [CK_auth_ApiKey_PerMinute] CHECK ([PerMinute] BETWEEN 1 AND 1000000)
    );

    CREATE NONCLUSTERED INDEX [IX_auth_ApiKey_Operator] ON [auth].[ApiKey] ([OperatorID]);
END
GO

/* HVApiServer'ın belleğe aldığı geçerli anahtarlar */
CREATE OR ALTER PROCEDURE [auth].[GetActiveApiKeys]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT K.[ApiKeyID], K.[OperatorID], K.[PerMinute], K.[KeyHash]
    FROM   [auth].[ApiKey] AS K
    WHERE  K.[RevokedAt] IS NULL
    AND    (K.[ExpiresAt] IS NULL OR K.[ExpiresAt] > SYSUTCDATETIME());
END
GO

/* HVApiManager listesi. [State]: 0 geçerli, 1 iptal, 2 süresi doldu */
CREATE OR ALTER PROCEDURE [auth].[GetApiKeyList]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT K.[ApiKeyID], K.[OperatorID], N.[TextEN] AS [OperatorName], K.[KeyName], K.[KeyHint], K.[PerMinute],
           K.[CreatedAt], K.[ExpiresAt], K.[LastUsedAt],
           CASE WHEN K.[RevokedAt] IS NOT NULL THEN 1
                WHEN K.[ExpiresAt] <= SYSUTCDATETIME() THEN 2
                ELSE 0
           END AS [State]
    FROM   [auth].[ApiKey] AS K
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = K.[OperatorID]
           CROSS APPLY [system].[CaptionTexts](O.[OperatorName], 'EN') AS N
    ORDER BY [State], N.[TextEN], K.[ApiKeyID];
END
GO

/* Anahtar verilebilecek operatörler */
CREATE OR ALTER PROCEDURE [auth].[GetApiKeyOperators]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT O.[OperatorID], N.[TextEN] AS [OperatorName]
    FROM   [common].[Operators] AS O
           CROSS APPLY [system].[CaptionTexts](O.[OperatorName], 'EN') AS N
    WHERE  O.[Active] = 1
    AND    O.[Status] = 1
    ORDER BY N.[TextEN], O.[OperatorID];
END
GO

CREATE OR ALTER PROCEDURE [auth].[CreateApiKey]
(
    @OperatorID int,
    @KeyName    nvarchar(100),
    @KeyHint    varchar(12),
    @KeyHash    char(64),
    @PerMinute  int,
    @ExpiresAt  datetime2(3) = NULL,
    @CreatedBy  nvarchar(120)
)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        SET @KeyName = LTRIM(RTRIM(ISNULL(@KeyName, N'')));

        IF @KeyName = N'' OR ISNULL(@PerMinute, 0) NOT BETWEEN 1 AND 1000000
            EXECUTE [system].[RaiseError] 422, 0, N'Name and requests per minute (1 - 1000000) are required.';

        IF LEN(ISNULL(@KeyHash, '')) <> 64
            EXECUTE [system].[RaiseError] 422, 0, N'The key hash is not valid.';

        IF @ExpiresAt <= SYSUTCDATETIME()
            EXECUTE [system].[RaiseError] 422, 0, N'The expiry date must be in the future.';

        IF NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O WHERE O.[OperatorID] = @OperatorID AND O.[Active] = 1)
            EXECUTE [system].[RaiseError] 422, 0, N'The operator was not found.';

        INSERT INTO [auth].[ApiKey]
               ([OperatorID], [KeyName], [KeyHint], [KeyHash], [PerMinute], [ExpiresAt], [CreatedBy])
        VALUES (@OperatorID, @KeyName, @KeyHint, @KeyHash, @PerMinute, @ExpiresAt, @CreatedBy);

        SELECT CONVERT(int, SCOPE_IDENTITY()) AS [ItemID], 1 AS [RequestResult];
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* Satır silinmez: hangi anahtarın kime verildiği ve ne zaman iptal edildiği kalır. */
CREATE OR ALTER PROCEDURE [auth].[RevokeApiKey]
(
    @ApiKeyID  int,
    @RevokedBy nvarchar(120)
)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        UPDATE [auth].[ApiKey]
        SET    [RevokedAt] = SYSUTCDATETIME(),
               [RevokedBy] = @RevokedBy
        WHERE  [ApiKeyID] = @ApiKeyID
        AND    [RevokedAt] IS NULL;

        IF @@ROWCOUNT = 0
            EXECUTE [system].[RaiseError] 404, 0, N'The key was not found or is already revoked.';

        SELECT @ApiKeyID AS [ItemID], 1 AS [RequestResult];
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* Son okumadan beri kullanılan anahtarlar (virgülle). İstek başına değil, 30 saniyede bir yazılır. */
CREATE OR ALTER PROCEDURE [auth].[TouchApiKeys]
(
    @ApiKeyIDs varchar(max)
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE K
    SET    K.[LastUsedAt] = SYSUTCDATETIME()
    FROM   [auth].[ApiKey] AS K
           INNER JOIN STRING_SPLIT(@ApiKeyIDs, ',') AS V
                   ON TRY_CONVERT(int, V.[value]) = K.[ApiKeyID];
END
GO
