/* ============================================================================
   HappyVerse - Liste ekranlarında toplu durum değişikliği (İ7b, 19.12.2026)
   Kullanıcı kararı 19.12.2026: çoklu seçimle seçilen kayıtların Status değeri tek istekte değişir.
   [system].[SetRecordStatus] tek ve set-based bir UPDATE yapar; tablolar temporal olduğu için her kaydın
   eski hâli tarihçeye kendiliğinden yazılır (geçmiş ekranında "Updated" görünür).
   - Yalnızca aşağıdaki listedeki tablolar desteklenir (tablo, anahtar ve tür kolonu bu listeden gelir,
     istemciden gelen ad doğrudan SQL'e girmez). Users ve UsersGrants bilerek yoktur.
   - Yetki, Crud yordamıyla aynı: seçilen kayıtların her türünün formunda ([system].[EntityFormID])
     Update (10442) yetkisi gerekir; biri eksikse hiçbir kayıt değişmez (403).
   - Silinmiş (Active <> 1) ya da bulunamayan kayıtlar atlanır; durumu zaten istenen değerde olan kayıt
     yeniden yazılmaz. Sonuç: UpdatedCount, SkippedCount, RequestResult = 1.
   Tekrar çalıştırılabilir.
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

/* @Entity: Crud yordamının adı "Crud" olmadan (Commons, Hotels ...); API, entity adından çözer.
   @IdsJson: kayıt numaraları, JSON dizi ([12, 15, 40]); en çok 500.
   @Status : 0 pasif, 1 aktif. */
CREATE OR ALTER PROCEDURE [system].[SetRecordStatus]
(
    @Entity       varchar(40),
    @IdsJson      nvarchar(max),
    @Status       tinyint,
    @UserId       int,
    @UserTerminal nvarchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @MaxIds    int = 500;
    DECLARE @Schema    sysname;
    DECLARE @Table     sysname;
    DECLARE @KeyColumn sysname;
    DECLARE @TypeExpr  nvarchar(200);
    DECLARE @Source    nvarchar(400);
    DECLARE @Sql       nvarchar(max);
    DECLARE @Requested int;
    DECLARE @Updated   int = 0;

    -- Desteklenen tablolar. TypeColumn: yetkinin formunu belirleyen tür kolonu (Crud yordamındakiyle aynı;
    -- NULL = tür yok, form EntityFormID(@Entity, 0)); TypeDefault: kolon NULL ise kullanılan tür.
    SELECT @Schema    = V.[SchemaName],
           @Table     = V.[TableName],
           @KeyColumn = V.[KeyColumn],
           @TypeExpr  = CASE WHEN V.[TypeColumn] IS NULL THEN N'0'
                             ELSE N'ISNULL(T.' + QUOTENAME(V.[TypeColumn]) + N', '
                                  + CAST(V.[TypeDefault] AS nvarchar(10)) + N')'
                        END
    FROM  (VALUES
             ('System',      'system',    'System',      'SystemID',     'Type',           0),
             ('Commons',     'system',    'Commons',     'CommonID',     'CommonType',     0),
             ('Geographics', 'system',    'Geographics', 'GeographicID', 'GeographicType', 0),
             ('Financials',  'system',    'Financials',  'FinancialID',  'FinancialType',  0),
             ('Hotels',      'common',    'Hotels',      'HotelID',      NULL,             0),
             ('Operators',   'common',    'Operators',   'OperatorID',   NULL,             0),
             ('Rooms',       'common',    'Rooms',       'RoomID',       NULL,             0),
             ('Compania',    'common',    'Compania',    'CompanyID',    NULL,             0),
             ('Company',     'common',    'Company',     'CompanyID',    'Category',       1),
             ('Excursions',  'common',    'Excursions',  'ExcursionID',  'CategoryID',     0),
             ('Operations',  'operation', 'Operations',  'OperationID',  'Types',          0),
             ('Persons',     'operation', 'Persons',     'PersonID',     'TypeID',         0),
             ('Vehicles',    'operation', 'Vehicles',    'VehiclesID',   NULL,             0)
          ) AS V ([Entity], [SchemaName], [TableName], [KeyColumn], [TypeColumn], [TypeDefault])
    WHERE  V.[Entity] = @Entity;

    IF @Table IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Bulk status change is not supported for this list.';

    IF @Status IS NULL OR @Status NOT IN (0, 1)
        EXECUTE [system].[RaiseError] 400, 0, N'Status must be 0 or 1.';

    IF ISJSON(@IdsJson) = 0
        EXECUTE [system].[RaiseError] 400, 0, N'Ids must be a JSON array.';

    CREATE TABLE #Ids ([Id] int NOT NULL PRIMARY KEY);
    CREATE TABLE #Rows ([Id] int NOT NULL PRIMARY KEY, [RowType] int NOT NULL, [RowStatus] int NULL);

    INSERT INTO #Ids ([Id])
    SELECT DISTINCT TRY_CAST(J.[value] AS int)
    FROM   OPENJSON(@IdsJson) AS J
    WHERE  J.[type] = 2
    AND    TRY_CAST(J.[value] AS int) > 0;

    SET @Requested = @@ROWCOUNT;

    IF @Requested = 0
        EXECUTE [system].[RaiseError] 400, 0, N'No record is selected.';

    IF @Requested > @MaxIds
        EXECUTE [system].[RaiseError] 400, 0, N'At most 500 records can be changed at once.';

    SET @Source = QUOTENAME(@Schema) + N'.' + QUOTENAME(@Table);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Seçilen etkin kayıtlar kilitlenerek okunur: yetki denetimi ile yazma arasında türleri değişmez.
        SET @Sql = N'INSERT INTO #Rows ([Id], [RowType], [RowStatus])
                     SELECT T.' + QUOTENAME(@KeyColumn) + N', ' + @TypeExpr + N', T.[Status]
                     FROM   ' + @Source + N' AS T WITH (UPDLOCK, ROWLOCK)
                            INNER JOIN #Ids AS I
                                    ON I.[Id] = T.' + QUOTENAME(@KeyColumn) + N'
                     WHERE  T.[Active] = 1;';
        EXECUTE sys.sp_executesql @Sql;

        -- Yetki: kayıtların her türünün formunda Update ya da daha yetkili seviye ([system].[RequireGrant]
        -- ile aynı kural, set-based). Tam yetkili kullanıcı denetlenmez.
        IF [system].[IsSuperUser](@UserId) = 0
           AND EXISTS (SELECT 1
                       FROM  (SELECT DISTINCT [system].[EntityFormID](@Entity, R.[RowType]) AS [FormID]
                              FROM   #Rows AS R) AS F
                       WHERE  F.[FormID] <= 0
                       OR     NOT EXISTS (SELECT 1
                                          FROM   [system].[UserGrantRows](@UserId) AS G
                                          WHERE  G.[Form] = F.[FormID]
                                          AND    G.[Grants] BETWEEN 10439 AND 10442))
            EXECUTE [system].[RaiseError] 403, 0, N'You are not authorized for this operation.';

        SET @Sql = N'UPDATE T
                     SET    T.[Status]          = @Status,
                            T.[UpdatedBy]       = @UserId,
                            T.[UpdatedTerminal] = @UserTerminal,
                            T.[UpdatedAt]       = SYSUTCDATETIME()
                     FROM   ' + @Source + N' AS T
                            INNER JOIN #Rows AS R
                                    ON R.[Id] = T.' + QUOTENAME(@KeyColumn) + N'
                     WHERE  ISNULL(R.[RowStatus], -1) <> @Status;
                     SET @Updated = @@ROWCOUNT;';
        EXECUTE sys.sp_executesql @Sql,
            N'@Status tinyint, @UserId int, @UserTerminal nvarchar(60), @Updated int OUTPUT',
            @Status = @Status, @UserId = @UserId, @UserTerminal = @UserTerminal, @Updated = @Updated OUTPUT;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
        BEGIN
            ROLLBACK TRANSACTION;
        END;
        THROW;
    END CATCH

    SELECT @Updated AS [UpdatedCount], @Requested - @Updated AS [SkippedCount], 1 AS [RequestResult];
END
GO
