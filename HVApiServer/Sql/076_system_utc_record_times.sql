/* ============================================================================
   HappyVerse - Kayıt anları UTC (Ö4, 15.12.2026)
   Bir kez çalışır (numaralı script). Yarıda kalırsa yeniden çalıştırılabilir: çevrilen tablolar
   [system].[UtcConversions] tablosuna yazılır ve bir daha çevrilmez.

   Kullanıcı kararı (15.12.2026): kayıt anları UTC, iş saatleri yerel saat + yerin saat dilimi.
     - UTC tutulan kolonlar (adı sabit liste): CreatedAt, UpdatedAt, DeletedAt, ReadAt, DispatchedAt, LastMessageAt,
       EditedAt, CompletedAt, GeneratedAt. auth şeması ve SchemaVersions zaten UTC'ydi.
     - Yerel kalanlar: tarih kolonları (DateFrom, Date ...), günün saati kolonları (Time, MeetTimeArrival ...),
       takvim etkinliği ve görev saatleri (Events.StartAt / EndAt, Tasks.StartAt / DueAt, Notifications.OccursAt:
       kullanıcının duvar saatidir), eski sistemin log kolonları (NotesTime, LoginDate, ActionTime, ErrorTime).
     1. Mevcut değerler sunucunun saat diliminden (CURRENT_TIMEZONE_ID()) UTC'ye çevrilir. Temporal tablolarda
        sürümleme geçici olarak kapatılır; geçmiş tablosu da çevrilir, sürümleme aynı ayarlarla yeniden açılır.
        Her tablo ayrı transaction'dadır.
     2. CreatedAt / UpdatedAt / GeneratedAt varsayılanları GETDATE() yerine SYSUTCDATETIME() olur.
     3. Bu kolonları yazan yordamlar kendi script'lerinde SYSUTCDATETIME() kullanır (proje kuralı: yordam kendi
        script'inde değişir, RunSql -Reapply ile uygulanır; bu script yordam tanımlamaz).
   Sunucu bu kolonları JSON'da "Z" ekiyle döndürür; masaüstü yerel saate çevirerek gösterir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[system].[UtcConversions]', N'U') IS NULL
    CREATE TABLE [system].[UtcConversions]
    (
        [TableName]   nvarchar(260) NOT NULL CONSTRAINT [PK_system_UtcConversions] PRIMARY KEY,
        [TimeZone]    nvarchar(60)  NOT NULL,
        [Columns]     nvarchar(400) NOT NULL,
        [ConvertedAt] datetime2(0)  NOT NULL CONSTRAINT [DF_system_UtcConversions_ConvertedAt] DEFAULT (SYSUTCDATETIME())
    );
GO

/* 1. Mevcut değerleri UTC'ye çevir. UPDATE'ler iç sp_executesql ile çalışır: aynı batch'te derlenirse geçmiş
      tablosu henüz geçmiş tablosu sayılır ve 13561 hatası verir (sürümleme kapatılmadan önce derlenir). */
DECLARE @Zone nvarchar(60) = CURRENT_TIMEZONE_ID();
DECLARE @Sql  nvarchar(max);

IF @Zone IS NULL OR NOT EXISTS (SELECT 1 FROM sys.time_zone_info WHERE [name] = @Zone)
    THROW 50000, N'076: the server time zone could not be determined.', 1;

WITH [Cols] AS
(
    SELECT T.[object_id], C.[name] COLLATE DATABASE_DEFAULT AS [Col],
           CASE WHEN TYPE_NAME(C.[user_type_id]) = 'datetime2'
                THEN CONCAT('datetime2(', C.[scale], ')') ELSE TYPE_NAME(C.[user_type_id]) END AS [Typ]
    FROM   sys.tables AS T
           INNER JOIN sys.columns AS C ON C.[object_id] = T.[object_id]
    WHERE  T.[temporal_type] IN (0, 2)
    AND    SCHEMA_NAME(T.[schema_id]) IN ('common', 'core', 'excursion', 'operation', 'system', 'workspace')
    AND    T.[name] <> 'UtcConversions'
    AND    C.[name] IN ('CreatedAt', 'UpdatedAt', 'DeletedAt', 'ReadAt', 'DispatchedAt', 'LastMessageAt', 'EditedAt',
                        'CompletedAt', 'GeneratedAt')
    AND    C.[generated_always_type] = 0
    AND    TYPE_NAME(C.[user_type_id]) IN ('datetime', 'datetime2', 'smalldatetime')
),
[Tabs] AS
(
    SELECT T.[object_id],
           (QUOTENAME(SCHEMA_NAME(T.[schema_id])) + '.' + QUOTENAME(T.[name])) COLLATE DATABASE_DEFAULT AS [Tbl],
           T.[temporal_type],
           (QUOTENAME(OBJECT_SCHEMA_NAME(T.[history_table_id])) + '.' + QUOTENAME(OBJECT_NAME(T.[history_table_id]))) COLLATE DATABASE_DEFAULT AS [Hist],
           CASE WHEN T.[history_retention_period] IS NULL OR T.[history_retention_period] < 0
                THEN '' ELSE CONCAT(', HISTORY_RETENTION_PERIOD = ', T.[history_retention_period], ' ',
                                    T.[history_retention_period_unit_desc] COLLATE DATABASE_DEFAULT, 'S') END AS [Retention],
           (SELECT STRING_AGG(CAST(CONCAT(QUOTENAME(C.[Col]), ' = CAST(', QUOTENAME(C.[Col]),
                                          ' AT TIME ZONE @Zone AT TIME ZONE ''UTC'' AS ', C.[Typ], ')') AS nvarchar(max)) COLLATE DATABASE_DEFAULT, ', ')
            FROM [Cols] AS C WHERE C.[object_id] = T.[object_id]) AS [SetList],
           (SELECT STRING_AGG(CAST(C.[Col] AS nvarchar(max)) COLLATE DATABASE_DEFAULT, ',') FROM [Cols] AS C WHERE C.[object_id] = T.[object_id]) AS [ColList]
    FROM   sys.tables AS T
    WHERE  EXISTS (SELECT 1 FROM [Cols] AS C WHERE C.[object_id] = T.[object_id])
)
SELECT @Sql = STRING_AGG(CAST(CONCAT(
           N'BEGIN TRANSACTION;', NCHAR(10),
           IIF(X.[temporal_type] = 2, CONCAT(N'ALTER TABLE ', X.[Tbl], N' SET (SYSTEM_VERSIONING = OFF);', NCHAR(10)), N''),
           N'EXECUTE sys.sp_executesql N''', REPLACE(CONCAT(N'UPDATE ', X.[Tbl], N' SET ', X.[SetList], N';'), N'''', N''''''),
           N''', N''@Zone nvarchar(60)'', @Zone = @Zone;', NCHAR(10),
           IIF(X.[temporal_type] = 2, CONCAT(
               N'EXECUTE sys.sp_executesql N''', REPLACE(CONCAT(N'UPDATE ', X.[Hist], N' SET ', X.[SetList], N';'), N'''', N''''''),
               N''', N''@Zone nvarchar(60)'', @Zone = @Zone;', NCHAR(10),
               N'ALTER TABLE ', X.[Tbl], N' SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = ', X.[Hist],
               N', DATA_CONSISTENCY_CHECK = ON', X.[Retention], N'));', NCHAR(10)), N''),
           N'INSERT INTO [system].[UtcConversions] ([TableName], [TimeZone], [Columns]) VALUES (N''',
           REPLACE(X.[Tbl], '''', ''''''), N''', @Zone, N''', X.[ColList], N''');', NCHAR(10),
           N'COMMIT TRANSACTION;') AS nvarchar(max)) COLLATE DATABASE_DEFAULT, NCHAR(10))
FROM   [Tabs] AS X
WHERE  NOT EXISTS (SELECT 1 FROM [system].[UtcConversions] AS U WHERE U.[TableName] = X.[Tbl]);

IF @Sql IS NOT NULL
    EXECUTE sys.sp_executesql @Sql, N'@Zone nvarchar(60)', @Zone = @Zone;
GO

/* 2. Varsayılanlar: GETDATE() -> SYSUTCDATETIME(). Sistemin verdiği adlar DF_<şema>_<tablo>_<kolon> olur. */
DECLARE @Sql nvarchar(max);

SELECT @Sql = STRING_AGG(CAST(CONCAT(
           N'ALTER TABLE ', QUOTENAME(SCHEMA_NAME(T.[schema_id])), N'.', QUOTENAME(T.[name]),
           N' DROP CONSTRAINT ', QUOTENAME(D.[name]), N';', NCHAR(10),
           N'ALTER TABLE ', QUOTENAME(SCHEMA_NAME(T.[schema_id])), N'.', QUOTENAME(T.[name]),
           N' ADD CONSTRAINT ',
           QUOTENAME(IIF(D.[is_system_named] = 1,
                         CONCAT('DF_', SCHEMA_NAME(T.[schema_id]), '_', T.[name], '_', C.[name]), D.[name])),
           N' DEFAULT (SYSUTCDATETIME()) FOR ', QUOTENAME(C.[name]), N';') AS nvarchar(max)) COLLATE DATABASE_DEFAULT, NCHAR(10))
FROM   sys.default_constraints AS D
       INNER JOIN sys.tables AS T ON T.[object_id] = D.[parent_object_id]
       INNER JOIN sys.columns AS C ON C.[object_id] = D.[parent_object_id] AND C.[column_id] = D.[parent_column_id]
WHERE  SCHEMA_NAME(T.[schema_id]) IN ('common', 'core', 'excursion', 'operation', 'system', 'workspace')
AND    C.[name] IN ('CreatedAt', 'UpdatedAt', 'GeneratedAt')
AND    LOWER(REPLACE(REPLACE(REPLACE(D.[definition], ' ', ''), '(', ''), ')', '')) = 'getdate';

IF @Sql IS NOT NULL
    EXECUTE sys.sp_executesql @Sql;
GO

/* Kontrol: çevrilen tablo sayısı (beklenen 57) ve GETDATE() varsayılanı kalan kayıt zamanı kolonu (beklenen 0). */
SELECT (SELECT COUNT(*) FROM [system].[UtcConversions]) AS [ConvertedTables],
       (SELECT COUNT(*)
        FROM   sys.default_constraints AS D
               INNER JOIN sys.columns AS C ON C.[object_id] = D.[parent_object_id] AND C.[column_id] = D.[parent_column_id]
        WHERE  C.[name] IN ('CreatedAt', 'UpdatedAt', 'GeneratedAt')
        AND    OBJECT_SCHEMA_NAME(D.[parent_object_id]) IN ('common', 'core', 'excursion', 'operation', 'system', 'workspace')
        AND    D.[definition] LIKE '%getdate%') AS [GetDateDefaults];
GO
