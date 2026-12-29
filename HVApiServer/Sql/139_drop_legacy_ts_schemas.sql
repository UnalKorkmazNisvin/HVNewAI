/* ============================================================================
   HappyVerse - Eski [tscommon] ve [tssystem] şemalarının kaldırılması (29.12.2026)
   Kullanıcı kararı 29.12.2026: [tssystem] [system]'e, [tscommon] [common]'a taşındı; iki şema, altındaki bütün
   nesneler ve satırlarla birlikte silinir. Satır bulunan tabloların adı yazılır, silmeyi durdurmaz.
   [tssystem]'e SCHEMABINDING ile bağlı eski [dbo].[vw_SystemLabels_Optimized] görünümü de silinir (kullanıcı onayı
   29.12.2026).
   Her şey tek işlemde yapılır; aşağıdakilerden biri varsa script durur ve hiçbir şey değişmez:
     - bu şemalara dışarıdan bağlı yabancı anahtar, şemaya bağlı (SCHEMABINDING) nesne, varsayılan değer,
       eş anlamlı ad ya da geçmiş tablosu,
     - auth, booking, contract, core ya da workspace şemasında bu şemaları kullanan nesne.
   Öteki şemalarda bu şemaları okuyan eski yordamlar silinmez; adları listelenir, silmeden sonra hata verirler.
   Şemalar yoksa script bir şey yapmaz. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @Schemas TABLE ([SchemaID] int NOT NULL PRIMARY KEY);
DECLARE @Objects TABLE ([ObjectID] int NOT NULL PRIMARY KEY);
DECLARE @Refs    TABLE ([ObjectID] int NOT NULL PRIMARY KEY);
DECLARE @Count   int;
DECLARE @List    nvarchar(max);
DECLARE @Message nvarchar(2048);
DECLARE @ObjID   int;
DECLARE @Sql     nvarchar(max);

INSERT INTO @Schemas ([SchemaID])
SELECT S.[schema_id] FROM sys.schemas AS S WHERE S.[name] IN (N'tscommon', N'tssystem');

IF @@ROWCOUNT = 0
BEGIN
    PRINT N'139: [tscommon] ve [tssystem] yok; yapılacak iş yok.';
    RETURN;
END;

BEGIN TRANSACTION;

/* 0. [tssystem]'e bağlı eski görünüm. */
DROP VIEW IF EXISTS [dbo].[vw_SystemLabels_Optimized];

INSERT INTO @Objects ([ObjectID])
SELECT O.[object_id]
FROM   sys.objects AS O
WHERE  O.[schema_id] IN (SELECT [SchemaID] FROM @Schemas)
AND    O.[parent_object_id] = 0;

/* 1. Satır bulunan tablolar (bilgi). */
SET @Sql = NULL;
SELECT @Sql = STRING_AGG(CAST(N'SELECT N''' + REPLACE(X.[FullName], N'''', N'''''') + N''' AS [T] WHERE EXISTS (SELECT 1 FROM '
                              + X.[FullName] + N' WITH (TABLOCKX, HOLDLOCK))' AS nvarchar(max)), N' UNION ALL ')
FROM  (SELECT QUOTENAME(SCHEMA_NAME(T.[schema_id])) + N'.' + QUOTENAME(T.[name]) AS [FullName]
       FROM   sys.tables AS T
       WHERE  T.[object_id] IN (SELECT [ObjectID] FROM @Objects)) AS X;

SET @List = NULL;
IF @Sql IS NOT NULL
BEGIN
    SET @Sql = N'SELECT @L = STRING_AGG(CAST(D.[T] AS nvarchar(max)), N'', '') FROM (' + @Sql + N') AS D;';
    EXEC sys.sp_executesql @Sql, N'@L nvarchar(max) OUTPUT', @L = @List OUTPUT;
END;
IF @List IS NOT NULL
    PRINT N'139: satır bulunan tablolar (satırlarıyla silinir): ' + @List;

/* 2. Silmeyi engelleyen dış bağlantılar. */
SET @List = NULL;
SELECT @List = STRING_AGG(CAST(X.[N] AS nvarchar(max)), N', ')
FROM  (SELECT OBJECT_SCHEMA_NAME(F.[parent_object_id]) + N'.' + F.[name] AS [N]
       FROM   sys.foreign_keys AS F
       WHERE  F.[referenced_object_id] IN (SELECT [ObjectID] FROM @Objects)
       AND    F.[parent_object_id] NOT IN (SELECT [ObjectID] FROM @Objects)
       UNION
       SELECT OBJECT_SCHEMA_NAME(T.[object_id]) + N'.' + T.[name]
       FROM   sys.tables AS T
       WHERE  T.[history_table_id] IN (SELECT [ObjectID] FROM @Objects)
       AND    T.[object_id] NOT IN (SELECT [ObjectID] FROM @Objects)
       UNION
       SELECT SCHEMA_NAME(Y.[schema_id]) + N'.' + Y.[name]
       FROM   sys.synonyms AS Y
       -- Başka veritabanına bakan adlar sayılmaz: oradaki nesne numarası buradakiyle çakışabilir.
       WHERE  ISNULL(PARSENAME(Y.[base_object_name], 3), DB_NAME()) = DB_NAME()
       AND    PARSENAME(Y.[base_object_name], 4) IS NULL
       AND    OBJECT_ID(Y.[base_object_name]) IN (SELECT [ObjectID] FROM @Objects)
       AND    Y.[object_id] NOT IN (SELECT [ObjectID] FROM @Objects)
       UNION
       SELECT OBJECT_SCHEMA_NAME(O.[object_id]) + N'.' + O.[name]
       FROM   sys.sql_expression_dependencies AS D
              INNER JOIN sys.objects AS O ON O.[object_id] = D.[referencing_id]
       WHERE  D.[is_schema_bound_reference] = 1
       AND    D.[referenced_id] IN (SELECT [ObjectID] FROM @Objects)
       AND    O.[object_id] NOT IN (SELECT [ObjectID] FROM @Objects)
       AND    O.[parent_object_id] NOT IN (SELECT [ObjectID] FROM @Objects)) AS X;
IF @List IS NOT NULL
BEGIN
    SET @Message = LEFT(N'139: nothing was dropped; these objects outside the schemas are bound to them: ' + @List, 2000);
    THROW 50000, @Message, 1;
END;

/* 3. Bu şemaları kullanan öteki nesneler (başka veritabanındaki aynı adlı şemalar sayılmaz). */
INSERT INTO @Refs ([ObjectID])
SELECT DISTINCT D.[referencing_id]
FROM   sys.sql_expression_dependencies AS D
       INNER JOIN sys.objects AS O ON O.[object_id] = D.[referencing_id]
WHERE (D.[referenced_schema_name] IN (N'tscommon', N'tssystem')
       OR D.[referenced_entity_name] = N'vw_SystemLabels_Optimized')
AND    D.[referenced_server_name] IS NULL
AND    ISNULL(D.[referenced_database_name], DB_NAME()) = DB_NAME()
AND    O.[schema_id] NOT IN (SELECT [SchemaID] FROM @Schemas);

SET @List = NULL;
SELECT @List = STRING_AGG(CAST(OBJECT_SCHEMA_NAME([ObjectID]) + N'.' + OBJECT_NAME([ObjectID]) AS nvarchar(max)), N', ')
FROM   @Refs
WHERE  OBJECT_SCHEMA_NAME([ObjectID]) IN (N'auth', N'booking', N'contract', N'core', N'workspace');
IF @List IS NOT NULL
BEGIN
    SET @Message = LEFT(N'139: nothing was dropped; the new system still uses the schemas: ' + @List, 2000);
    THROW 50000, @Message, 1;
END;

SELECT @List = STRING_AGG(CAST(OBJECT_SCHEMA_NAME([ObjectID]) + N'.' + OBJECT_NAME([ObjectID]) AS nvarchar(max)), N', ')
               WITHIN GROUP (ORDER BY OBJECT_SCHEMA_NAME([ObjectID]), OBJECT_NAME([ObjectID]))
FROM   @Refs;
IF @List IS NOT NULL
    PRINT N'139: bu şemaları ya da görünümü okuyan eski nesneler (silinmedi, artık çalışmazlar): ' + @List;

/* 4. Yabancı anahtarlar. */
SET @Sql = NULL;
SELECT @Sql = STRING_AGG(CAST(N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(F.[parent_object_id])) + N'.'
                              + QUOTENAME(OBJECT_NAME(F.[parent_object_id])) + N' DROP CONSTRAINT ' + QUOTENAME(F.[name]) + N';'
                              AS nvarchar(max)), N' ')
FROM   sys.foreign_keys AS F
WHERE  F.[parent_object_id] IN (SELECT [ObjectID] FROM @Objects);
IF @Sql IS NOT NULL
    EXEC sys.sp_executesql @Sql;

/* 5. Nesneler: her adımda, kalanlardan hiçbirinin şemaya bağlı olarak kullanmadığı bir nesne silinir.
      Sürümlü tablonun sürümlemesi silinmeden hemen önce kapatılır; geçmiş tablosu ondan sonra sıraya girer. */
SELECT @Count = COUNT(*) FROM @Objects;
WHILE EXISTS (SELECT 1 FROM @Objects)
BEGIN
    SET @ObjID = NULL;
    SELECT TOP (1) @ObjID = B.[ObjectID]
    FROM   @Objects AS B
    WHERE  NOT EXISTS (SELECT 1
                       FROM   sys.sql_expression_dependencies AS D
                              INNER JOIN sys.objects AS O ON O.[object_id] = D.[referencing_id]
                       WHERE  D.[is_schema_bound_reference] = 1
                       AND    D.[referenced_id] = B.[ObjectID]
                       AND    O.[object_id] <> B.[ObjectID]
                       AND    O.[parent_object_id] <> B.[ObjectID])
    AND    NOT EXISTS (SELECT 1 FROM sys.tables AS T
                       WHERE T.[object_id] = B.[ObjectID] AND T.[temporal_type] = 1)
    ORDER BY B.[ObjectID];

    SET @Sql = NULL;
    SELECT @Sql = CASE WHEN OBJECTPROPERTY(O.[object_id], 'TableTemporalType') = 2
                       THEN N'ALTER TABLE ' + QUOTENAME(SCHEMA_NAME(O.[schema_id])) + N'.' + QUOTENAME(O.[name])
                            + N' SET (SYSTEM_VERSIONING = OFF); '
                       ELSE N'' END
                  + N'DROP ' + CASE WHEN O.[type] = 'U'  THEN N'TABLE '
                                  WHEN O.[type] = 'V'  THEN N'VIEW '
                                  WHEN O.[type] IN ('P', 'PC') THEN N'PROCEDURE '
                                  WHEN O.[type] IN ('FN', 'IF', 'TF', 'FS', 'FT', 'AF') THEN
                                       CASE WHEN O.[type] = 'AF' THEN N'AGGREGATE ' ELSE N'FUNCTION ' END
                                  WHEN O.[type] = 'SO' THEN N'SEQUENCE '
                                  WHEN O.[type] = 'SN' THEN N'SYNONYM ' END
                  + QUOTENAME(SCHEMA_NAME(O.[schema_id])) + N'.' + QUOTENAME(O.[name]) + N';'
    FROM   sys.objects AS O
    WHERE  O.[object_id] = @ObjID;
    IF @Sql IS NULL
        THROW 50000, N'139: nothing was dropped; an object could not be dropped (unknown type or circular dependency).', 1;

    EXEC sys.sp_executesql @Sql;
    DELETE FROM @Objects WHERE [ObjectID] = @ObjID;
END;

/* 6. Türler ve şemalar. */
SET @Sql = NULL;
SELECT @Sql = STRING_AGG(CAST(N'DROP TYPE ' + QUOTENAME(SCHEMA_NAME(T.[schema_id])) + N'.' + QUOTENAME(T.[name]) + N';'
                              AS nvarchar(max)), N' ')
FROM   sys.types AS T
WHERE  T.[is_user_defined] = 1
AND    T.[schema_id] IN (SELECT [SchemaID] FROM @Schemas);
IF @Sql IS NOT NULL
    EXEC sys.sp_executesql @Sql;

SELECT @Sql = STRING_AGG(CAST(N'DROP SCHEMA ' + QUOTENAME(SCHEMA_NAME([SchemaID])) + N';' AS nvarchar(max)), N' ')
FROM   @Schemas;
EXEC sys.sp_executesql @Sql;

COMMIT TRANSACTION;
PRINT CONCAT(N'139: [tscommon] ve [tssystem] kaldırıldı; silinen nesne sayısı: ', @Count, N'.');
GO
