/* ============================================================================
   HappyVerse - [system].[SchemaVersions]: uygulanan SQL script'lerinin günlüğü (11.12.2026)
   Tekrar çalıştırılabilir. HVApiServer\Tools\RunSql.ps1 her çalıştırmada önce bu dosyayı çalıştırır,
   sonra günlükte olmayan numaralı script'leri sırayla uygular ve her birini buraya yazar.
     ScriptName : dosya adı (ör. 051_operation_operations.sql)
     Checksum   : dosyanın SHA-256 değeri (büyük harf hex). Uygulandıktan sonra değişen dosya uyarı verir.
     Kind       : V = numaralı script (bir kez), R = tekrar çalışan (R0nn_, her seferinde), B = baseline
                  (zaten uygulanmış kabul edildi, çalıştırılmadı)
   Tablo yalnızca çalıştırıcı ve DBA içindir; API ve istemci okumaz.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID(N'[system].[SchemaVersions]', N'U') IS NULL
BEGIN
    CREATE TABLE [system].[SchemaVersions]
    (
        [ScriptName] nvarchar(200) NOT NULL,
        [Checksum]   char(64)      NOT NULL,
        [Kind]       char(1)       NOT NULL,
        [AppliedAt]  datetime2(0)  NOT NULL CONSTRAINT [DF_SchemaVersions_AppliedAt] DEFAULT (SYSUTCDATETIME()),
        [AppliedBy]  nvarchar(128) NOT NULL CONSTRAINT [DF_SchemaVersions_AppliedBy] DEFAULT (SUSER_SNAME()),
        [DurationMs] int           NULL,
        CONSTRAINT [PK_SchemaVersions] PRIMARY KEY CLUSTERED ([ScriptName]),
        CONSTRAINT [CK_SchemaVersions_Kind] CHECK ([Kind] IN ('V', 'R', 'B'))
    );
END
GO

/* Çalıştırıcının kaydı yazdığı yordam. Aynı adla yeniden gelen kayıt güncellenir (R script'leri ve
   checksum'ı değişip yeniden uygulanan dosyalar). */
CREATE OR ALTER PROCEDURE [system].[SaveSchemaVersion]
(
    @ScriptName nvarchar(200),
    @Checksum   char(64),
    @Kind       char(1),
    @DurationMs int = NULL
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    MERGE [system].[SchemaVersions] WITH (HOLDLOCK) AS T
    USING (SELECT @ScriptName AS [ScriptName]) AS S
       ON T.[ScriptName] = S.[ScriptName]
    WHEN MATCHED THEN
        UPDATE SET [Checksum]   = @Checksum,
                   [Kind]       = @Kind,
                   [AppliedAt]  = SYSUTCDATETIME(),
                   [AppliedBy]  = SUSER_SNAME(),
                   [DurationMs] = @DurationMs
    WHEN NOT MATCHED THEN
        INSERT ([ScriptName], [Checksum], [Kind], [DurationMs])
        VALUES (@ScriptName, @Checksum, @Kind, @DurationMs);
END
GO
