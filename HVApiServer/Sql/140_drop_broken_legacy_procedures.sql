/* ============================================================================
   HappyVerse - Kaldırılan [tscommon] / [tssystem] şemalarını okuyan eski yordamların silinmesi (29.12.2026)
   Kullanıcı kararı 29.12.2026: 139'un "artık çalışmazlar" diye listelediği 35 yordam silinir. API, masaüstü, web ve
   script'lerde bunları çağıran yer yoktur.
   - Yalnızca metninde hâlâ bu şemaları kullananlar silinir. Yeni şemalara yönlendirilmiş olan silinmez, adı yazılır.
   - Silinecek bir yordamı listede olmayan bir nesne kullanıyorsa script durur ve hiçbir şey değişmez.
   Olmayan yordam atlanır. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @Names TABLE ([SchemaName] sysname COLLATE DATABASE_DEFAULT NOT NULL,
                      [ObjectName] sysname COLLATE DATABASE_DEFAULT NOT NULL,
                      PRIMARY KEY ([SchemaName], [ObjectName]));
DECLARE @Drops TABLE ([ObjectID] int NOT NULL PRIMARY KEY);
DECLARE @Count   int;
DECLARE @List    nvarchar(max);
DECLARE @Message nvarchar(2048);
DECLARE @Sql     nvarchar(max);

INSERT INTO @Names ([SchemaName], [ObjectName])
VALUES (N'common',    N'GetEDFHotels'),
       (N'common',    N'SaveEDFHotels'),
       (N'dbo',       N'tspCoreHelper'),
       (N'dbo',       N'tspLinesWebos'),
       (N'dbo',       N'tspTRestTours'),
       (N'excursion', N'GetCocktails'),
       (N'excursion', N'GetExcursionDetails'),
       (N'excursion', N'GetExcursionPickUps'),
       (N'excursion', N'GetGuideHotels'),
       (N'excursion', N'GetPickUpTimes'),
       (N'excursion', N'GetStops'),
       (N'excursion', N'WebGuideHotels'),
       (N'operation', N'CrudRegionHotels'),
       (N'operation', N'GetAirportRegions'),
       (N'operation', N'GetDefaults'),
       (N'operation', N'GetFlights'),
       (N'operation', N'GetGeoItems'),
       (N'operation', N'GetGeoMains'),
       (N'operation', N'GetOperations'),
       (N'operation', N'GetPersons'),
       (N'operation', N'GetRegionHotels'),
       (N'operation', N'GetRegions'),
       (N'operation', N'GetRouteHotels'),
       (N'operation', N'GetRouteRegions'),
       (N'operation', N'GetRouteSubRegions'),
       (N'operation', N'GetSubRegions'),
       (N'operation', N'GetVehicles'),
       (N'operation', N'SetRegions'),
       (N'shares',    N'GetCommonCaptions'),
       (N'shares',    N'GetCommonItems'),
       (N'shares',    N'GetHVItems'),
       (N'shares',    N'UpdateHotelsAndRooms'),
       (N'system',    N'GetModuleReports'),
       (N'system',    N'GetSystemParameters'),
       (N'system',    N'UpdateCaptions');

BEGIN TRANSACTION;

/* 1. Silinecekler: listede olup hâlâ kaldırılan şemaları kullananlar. */
INSERT INTO @Drops ([ObjectID])
SELECT O.[object_id]
FROM   @Names AS N
       INNER JOIN sys.objects AS O ON O.[schema_id] = SCHEMA_ID(N.[SchemaName]) AND O.[name] = N.[ObjectName]
WHERE  O.[type] IN ('P', 'V', 'FN', 'IF', 'TF')
AND    EXISTS (SELECT 1
               FROM   sys.sql_expression_dependencies AS D
               WHERE  D.[referencing_id] = O.[object_id]
               AND    D.[referenced_schema_name] IN (N'tscommon', N'tssystem')
               AND    D.[referenced_server_name] IS NULL
               AND    ISNULL(D.[referenced_database_name], DB_NAME()) = DB_NAME());

SELECT @List = STRING_AGG(CAST(N.[SchemaName] + N'.' + N.[ObjectName] AS nvarchar(max)), N', ')
FROM   @Names AS N
       INNER JOIN sys.objects AS O ON O.[schema_id] = SCHEMA_ID(N.[SchemaName]) AND O.[name] = N.[ObjectName]
WHERE  O.[object_id] NOT IN (SELECT [ObjectID] FROM @Drops);
IF @List IS NOT NULL
    PRINT N'140: silinmedi, artık eski şemaları kullanmıyor: ' + @List;

/* 2. Listede olmayan bir nesne kullanıyorsa dur. */
SET @List = NULL;
SELECT @List = STRING_AGG(CAST(X.[N] AS nvarchar(max)), N', ')
FROM  (SELECT DISTINCT OBJECT_SCHEMA_NAME(R.[object_id]) + N'.' + R.[name] + N' -> ' + T.[name] AS [N]
       FROM   @Drops AS B
              INNER JOIN sys.objects AS T ON T.[object_id] = B.[ObjectID]
              INNER JOIN sys.sql_expression_dependencies AS D
                      ON D.[referenced_entity_name] = T.[name]
                     AND ISNULL(NULLIF(D.[referenced_schema_name], N''), SCHEMA_NAME(T.[schema_id])) = SCHEMA_NAME(T.[schema_id])
                     AND D.[referenced_server_name] IS NULL
                     AND ISNULL(NULLIF(D.[referenced_database_name], N''), DB_NAME()) = DB_NAME()
              INNER JOIN sys.objects AS R ON R.[object_id] = D.[referencing_id]
       WHERE  R.[object_id] NOT IN (SELECT [ObjectID] FROM @Drops)) AS X;
IF @List IS NOT NULL
BEGIN
    SET @Message = LEFT(N'140: nothing was dropped; these objects still use the procedures: ' + @List, 2000);
    THROW 50000, @Message, 1;
END;

/* 3. Silme. */
SELECT @Count = COUNT(*),
       @Sql = STRING_AGG(CAST(N'DROP ' + CASE O.[type] WHEN 'P' THEN N'PROCEDURE ' WHEN 'V' THEN N'VIEW ' ELSE N'FUNCTION ' END
                              + QUOTENAME(SCHEMA_NAME(O.[schema_id])) + N'.' + QUOTENAME(O.[name]) + N';' AS nvarchar(max)), N' ')
FROM   @Drops AS B
       INNER JOIN sys.objects AS O ON O.[object_id] = B.[ObjectID];
IF @Sql IS NOT NULL
    EXEC sys.sp_executesql @Sql;

COMMIT TRANSACTION;
PRINT CONCAT(N'140: silinen eski yordam sayısı: ', @Count, N'.');
GO
