/* ============================================================================
   HappyVerse - Ekranların tek noktadan yönetimi: System > Forms (15.12.2026)
   Bir kez çalışır (numaralı script). Önce 073 ve 074 çalışmış olmalıdır. Adımlar tekrar çalıştırılabilir: yarıda
   kalırsa script yeniden çalıştırılır.

   Kullanıcı kararı (15.12.2026): modül, menü, form ve ekran tanımları tek yerden, System > Forms giriş formundan
   yönetilir; tanımlar tablolarda kalır.
     - Form -> ekran eşlemesi form kaydının Details JSON'una taşınır:
         {"screen": {"source": "cores", "entity": "commons", "type": 1151}}
       source: sunucudaki bağlantı tanımının mantıksal adı (bugün yalnızca "cores" = HAPPYCORES; yazılmamışsa
       "cores"). Şema form kaydına yazılmaz: sunucudaki entity kaydındadır. [system].[ScreenPages] tablosu, yordamları
       ve Screen Pages ekranı kaldırılır ([system].[FormScreens] fonksiyonu ekran listesini Details'ten okur;
       [system].[GetScreenDefs] çıktısı değişmez).
     - ScreenColumns, ScreenFilterOptions ve ScreenLookups tablolarına FormID kolonu eklenir (ScreenDefs'te vardı):
       tanımın / bağlantının sahibi olan form kaydı. Doldurma: tanımı açan formlardan en küçük numaralı olan;
       bağlantılarda tablonun temel tanımının formu. Sütun ve seçeneklerin FormID'si tanımınkiyle aynı tutulur.
     - [system].[SaveScreenDef] (JSON ile tanım + sütunlar + seçenekler) ve [system].[SaveScreenLookups] (tablonun
       bütün bağlantıları) iç yordamlardır; CrudScreenDefs ve CrudSystem ikisini de kullanır.
     - [system].[CrudSystem] form kaydında ekranı (Details.screen), liste tanımını (@ScreenDefJson) ve arama
       bağlantılarını (@LookupsJson) aynı transaction'da yazar. [system].[GetSystemItem] bunları (Screen*, Def*,
       ColumnsJson, OptionsJson, LookupsJson, ScreenSharedBy) döndürür.
   Ekran ve tanım yazması yalnızca tam yetkili profile açıktır (System modülü yalnızca HVAdmin'e açık; 073 kuralı).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

/* 1. FormID kolonları */
IF COL_LENGTH(N'[system].[ScreenColumns]', N'FormID') IS NULL
    ALTER TABLE [system].[ScreenColumns] ADD [FormID] int NOT NULL
        CONSTRAINT [DF_system_ScreenColumns_FormID] DEFAULT ((0));
IF COL_LENGTH(N'[system].[ScreenFilterOptions]', N'FormID') IS NULL
    ALTER TABLE [system].[ScreenFilterOptions] ADD [FormID] int NOT NULL
        CONSTRAINT [DF_system_ScreenFilterOptions_FormID] DEFAULT ((0));
IF COL_LENGTH(N'[system].[ScreenLookups]', N'FormID') IS NULL
    ALTER TABLE [system].[ScreenLookups] ADD [FormID] int NOT NULL
        CONSTRAINT [DF_system_ScreenLookups_FormID] DEFAULT ((0));
GO

/* 2. Ekran listesini form kayıtlarının Details JSON'una taşı (Screen Pages ekranının kendi satırı hariç: ekran
   kaldırılıyor). Form kayıtlarının Details'i bu script yazılırken boştu; JSON değilse '{}' kabul edilir. */
IF OBJECT_ID(N'[system].[ScreenPages]', N'U') IS NOT NULL
BEGIN
    UPDATE S
    SET    S.[Details] = JSON_MODIFY(IIF(ISJSON(S.[Details]) = 1, S.[Details], '{}'), '$.screen',
                                     JSON_QUERY((SELECT 'cores' AS [source], P.[Entity] AS [entity], P.[RecordType] AS [type]
                                                 FOR JSON PATH, WITHOUT_ARRAY_WRAPPER))),
           S.[UpdatedBy]       = 0,
           S.[UpdatedTerminal] = 'HVSERVER',
           S.[UpdatedAt]       = GETDATE()
    FROM   [system].[System] AS S
           INNER JOIN [system].[ScreenPages] AS P
                   ON  P.[FormID] = S.[SystemID]
                   AND P.[Active] = 1
    WHERE  S.[Type] = 1013
    AND    S.[Active] = 1
    AND    P.[Entity] <> 'screenpages'
    AND    ISNULL(JSON_VALUE(IIF(ISJSON(S.[Details]) = 1, S.[Details], '{}'), '$.screen.entity'), '') = '';
END;
GO

/* 3. Form -> ekran (Details.screen). Yalnızca aktif form kayıtları (Type 1013) ve tablo adı dolu olanlar. */
CREATE OR ALTER FUNCTION [system].[FormScreens]()
RETURNS TABLE
AS
RETURN
    -- JSON olmayan Details '{}' sayılır. CASE şarttır: WHERE'deki ISJSON süzgeci JSON_VALUE'dan önce
    -- değerlendirilmeyebilir (sorgu planı sırayı değiştirir; JSON olmayan satırda 13609 hatası).
    SELECT X.[FormID],
           ISNULL(NULLIF(JSON_VALUE(X.[Details], '$.screen.source'), ''), 'cores') AS [Source],
           CAST(JSON_VALUE(X.[Details], '$.screen.entity') AS varchar(50)) AS [Entity],
           ISNULL(TRY_CAST(JSON_VALUE(X.[Details], '$.screen.type') AS int), 0) AS [RecordType]
    FROM  (SELECT S.[SystemID] AS [FormID],
                  CASE WHEN ISJSON(S.[Details]) = 1 THEN S.[Details] ELSE '{}' END AS [Details]
           FROM   [system].[System] AS S
           WHERE  S.[Type] = 1013
           AND    S.[Active] = 1) AS X
    WHERE  ISNULL(JSON_VALUE(X.[Details], '$.screen.entity'), '') <> '';
GO

/* 4. Taşıma tuttuysa ScreenPages'i kaldır; tutmuyorsa script durur. */
IF OBJECT_ID(N'[system].[ScreenPages]', N'U') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1
               FROM   [system].[ScreenPages] AS P
               WHERE  P.[Active] = 1
               AND    P.[Entity] <> 'screenpages'
               AND    NOT EXISTS (SELECT 1 FROM [system].[FormScreens]() AS F
                                  WHERE F.[FormID] = P.[FormID] AND F.[Entity] = P.[Entity]
                                  AND   F.[RecordType] = P.[RecordType]))
        THROW 50000, N'075: some screen list rows were not moved to the form records; [system].[ScreenPages] was kept.', 1;

    DROP PROCEDURE IF EXISTS [system].[GetScreenPageList];
    DROP PROCEDURE IF EXISTS [system].[GetScreenPageItem];
    DROP PROCEDURE IF EXISTS [system].[CrudScreenPages];
    ALTER TABLE [system].[ScreenPages] SET (SYSTEM_VERSIONING = OFF);
    DROP TABLE [system].[ScreenPages];
    DROP TABLE [system].[ScreenPagesHistory];
    DROP SEQUENCE IF EXISTS [system].[ScreenPageID];
END;
GO

/* Screen Pages ekranının tanımı (073) silinmiş işaretlenir. Form kaydı (11934) System > Forms'tan silinir. */
UPDATE C
SET    C.[Active] = 9, C.[UpdatedTerminal] = 'HVSERVER', C.[UpdatedAt] = GETDATE()
FROM   [system].[ScreenColumns] AS C
       INNER JOIN [system].[ScreenDefs] AS D ON D.[ScreenDefID] = C.[ScreenDefID]
WHERE  D.[Entity] = 'screenpages' AND C.[Active] = 1;

UPDATE [system].[ScreenDefs]
SET    [Active] = 9, [UpdatedTerminal] = 'HVSERVER', [UpdatedAt] = GETDATE()
WHERE  [Entity] = 'screenpages' AND [Active] = 1;

UPDATE [system].[ScreenLookups]
SET    [Active] = 9, [UpdatedTerminal] = 'HVSERVER', [UpdatedAt] = GETDATE()
WHERE  [Entity] = 'screenpages' AND [Active] = 1;
GO

/* 5. FormID'leri doldur. Tanım: onu açan formlardan en küçük numaralı olan (form, türün kendi tanımını, yoksa
   tablonun temel tanımını açar). Bulunamazsa mevcut değer kalır. */
WITH [Owners] AS
(
    SELECT D.[ScreenDefID], MIN(F.[FormID]) AS [FormID]
    FROM   [system].[FormScreens]() AS F
           CROSS APPLY (SELECT TOP (1) X.[ScreenDefID]
                        FROM   [system].[ScreenDefs] AS X
                        WHERE  X.[Active] = 1
                        AND    X.[Entity] = F.[Entity]
                        AND    X.[TypeValue] IN (F.[RecordType], 0)
                        ORDER BY X.[TypeValue] DESC) AS D
    GROUP BY D.[ScreenDefID]
)
UPDATE D
SET    D.[FormID] = O.[FormID], D.[UpdatedTerminal] = 'HVSERVER', D.[UpdatedAt] = GETDATE()
FROM   [system].[ScreenDefs] AS D
       INNER JOIN [Owners] AS O ON O.[ScreenDefID] = D.[ScreenDefID]
WHERE  D.[FormID] <> O.[FormID];

UPDATE C
SET    C.[FormID] = D.[FormID]
FROM   [system].[ScreenColumns] AS C
       INNER JOIN [system].[ScreenDefs] AS D ON D.[ScreenDefID] = C.[ScreenDefID]
WHERE  C.[FormID] <> D.[FormID];

UPDATE O
SET    O.[FormID] = D.[FormID]
FROM   [system].[ScreenFilterOptions] AS O
       INNER JOIN [system].[ScreenDefs] AS D ON D.[ScreenDefID] = O.[ScreenDefID]
WHERE  O.[FormID] <> D.[FormID];

-- Bağlantı: tablonun temel tanımının formu, o yoksa tabloyu açan en küçük numaralı form.
UPDATE L
SET    L.[FormID] = ISNULL(NULLIF(B.[FormID], 0), P.[FormID])
FROM   [system].[ScreenLookups] AS L
       OUTER APPLY (SELECT TOP (1) D.[FormID] FROM [system].[ScreenDefs] AS D
                    WHERE D.[Active] = 1 AND D.[Entity] = L.[Entity] AND D.[TypeValue] = 0) AS B
       OUTER APPLY (SELECT MIN(F.[FormID]) AS [FormID] FROM [system].[FormScreens]() AS F
                    WHERE F.[Entity] = L.[Entity]) AS P
WHERE  L.[Active] = 1
AND    ISNULL(NULLIF(B.[FormID], 0), P.[FormID]) IS NOT NULL
AND    L.[FormID] <> ISNULL(NULLIF(B.[FormID], 0), P.[FormID]);
GO

/* 6. İstemcinin okuduğu yordam: ekran listesi form kayıtlarından; çıktı 073'tekiyle aynı. */
CREATE OR ALTER PROCEDURE [system].[GetScreenDefs]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT F.[FormID], F.[Entity], F.[RecordType]
    FROM   [system].[FormScreens]() AS F
    ORDER BY F.[FormID];

    SELECT D.[Entity], D.[TypeValue], D.[Title], D.[FormID], D.[KeyField], D.[TypeFilter], D.[HasLanguage],
           D.[HasSubTypes], D.[ServerOrder], D.[SideEntity], D.[SideCaptionID], D.[SideTitle], D.[SideTypeField],
           D.[SideTypeValue], D.[SideKeyField], D.[SideFilterField], D.[SideFlat], D.[FilterField],
           D.[FilterCaptionID], D.[FilterTitle], D.[FilterLabelSet], D.[FilterEntity], D.[FilterEntityType],
           D.[FilterDefault], D.[FilterApplyToSide]
    FROM   [system].[ScreenDefs] AS D
    WHERE  D.[Active] = 1
    ORDER BY D.[Entity], D.[TypeValue];

    SELECT D.[Entity], D.[TypeValue], C.[FieldName], C.[Title], C.[Width], C.[CaptionID]
    FROM   [system].[ScreenColumns] AS C
           INNER JOIN [system].[ScreenDefs] AS D
                   ON D.[ScreenDefID] = C.[ScreenDefID] AND D.[Active] = 1
    WHERE  C.[Active] = 1
    ORDER BY D.[Entity], D.[TypeValue], C.[ColumnOrder];

    SELECT D.[Entity], D.[TypeValue], O.[Value], O.[CaptionID], O.[Text]
    FROM   [system].[ScreenFilterOptions] AS O
           INNER JOIN [system].[ScreenDefs] AS D
                   ON D.[ScreenDefID] = O.[ScreenDefID] AND D.[Active] = 1
    WHERE  O.[Active] = 1
    ORDER BY D.[Entity], D.[TypeValue], O.[OptionOrder];

    SELECT L.[Entity], L.[Field], L.[RecordType], L.[TargetEntity], L.[TargetType], L.[FilterField],
           L.[FilterValue], L.[LabelSets]
    FROM   [system].[ScreenLookups] AS L
    WHERE  L.[Active] = 1
    ORDER BY L.[Entity], L.[Field], L.[RecordType];
END
GO

/* Screens listesi: PageCount artık tanımı açan form kaydı sayısıdır. */
CREATE OR ALTER PROCEDURE [system].[GetScreenDefList]
(
    @UserId int,
    @Entity varchar(50) = ''
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT D.[ScreenDefID], D.[Entity], D.[TypeValue], D.[Title], D.[FormID], D.[KeyField], D.[SideEntity],
           D.[FilterField], ISNULL(C.[ColumnCount], 0) AS [ColumnCount], ISNULL(O.[OptionCount], 0) AS [OptionCount],
           ISNULL(P.[PageCount], 0) AS [PageCount]
    FROM   [system].[ScreenDefs] AS D
           LEFT JOIN (SELECT X.[ScreenDefID], COUNT(*) AS [ColumnCount]
                      FROM   [system].[ScreenColumns] AS X
                      WHERE  X.[Active] = 1
                      GROUP BY X.[ScreenDefID]) AS C
                  ON C.[ScreenDefID] = D.[ScreenDefID]
           LEFT JOIN (SELECT X.[ScreenDefID], COUNT(*) AS [OptionCount]
                      FROM   [system].[ScreenFilterOptions] AS X
                      WHERE  X.[Active] = 1
                      GROUP BY X.[ScreenDefID]) AS O
                  ON O.[ScreenDefID] = D.[ScreenDefID]
           LEFT JOIN (SELECT F.[Entity], F.[RecordType], COUNT(*) AS [PageCount]
                      FROM   [system].[FormScreens]() AS F
                      GROUP BY F.[Entity], F.[RecordType]) AS P
                  ON P.[Entity] = D.[Entity] AND P.[RecordType] = D.[TypeValue]
    WHERE  D.[Active] = 1
    AND    (ISNULL(@Entity, '') = '' OR D.[Entity] = @Entity)
    ORDER BY D.[Entity], D.[TypeValue]
    OPTION (RECOMPILE);
END
GO

/* ============================================================================
   7. Ortak kaydetme yordamları (yetki ve transaction çağırandadır)
   ============================================================================ */

/* Liste ekranı tanımını yazar. @DefJson: {"ScreenDefID", "Entity", "TypeValue", "Title", "FormID", "KeyField",
   "TypeFilter", "HasLanguage", "HasSubTypes", "ServerOrder", "Side*", "Filter*", "Columns": [{"FieldName","Title",
   "Width","CaptionID"}], "Options": [{"Value","CaptionID","Text"}]}.
   - Kayıt ScreenDefID ile, yoksa (Entity, TypeValue) ile aranır. Bulunursa güncellenir: JSON'da olmayan (ya da
     null) alan kaydın değeriyle kalır; Columns / Options yoksa sütunlara / seçeneklere dokunulmaz.
   - Bulunamazsa eklenir: Entity, KeyField ve en az bir sütun zorunludur. @SkipIncomplete = 1 iken KeyField boşsa
     hata verilmez, hiçbir şey yazılmaz (@ScreenDefID = 0): kendi ekranı olan tablolar (captions, usersgrants ...)
     liste tanımı istemez.
   - FormID: JSON'da varsa o; yoksa kaydınki, o da 0 ise @DefaultFormID. Sütun ve seçeneklerin FormID'si tanımınkiyle
     aynı tutulur.
   - Sütun / seçenek listesi: dizideki sıra = ColumnOrder / OptionOrder; değişen satır güncellenir, fazlası
     Active = 9, yenisi eklenir. Doğrulama hataları 400, (Entity, TypeValue) çakışması 409. */
CREATE OR ALTER PROCEDURE [system].[SaveScreenDef]
(
    @DefJson        nvarchar(max),
    @DefaultFormID  int          = 0,
    @SkipIncomplete bit          = 0,
    @UserId         int,
    @UserTerminal   nvarchar(60),
    @ScreenDefID    int          OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found bit = 0;
    DECLARE @InID int, @Entity varchar(100), @TypeValue int, @Title nvarchar(200), @FormID int, @KeyField varchar(100),
            @TypeFilter varchar(100), @HasLanguage bit, @HasSubTypes bit, @ServerOrder bit, @SideEntity varchar(100),
            @SideCaptionID int, @SideTitle nvarchar(200), @SideTypeField varchar(100), @SideTypeValue int,
            @SideKeyField varchar(100), @SideFilterField varchar(100), @SideFlat bit, @FilterField varchar(100),
            @FilterCaptionID int, @FilterTitle nvarchar(200), @FilterLabelSet varchar(100), @FilterEntity varchar(100),
            @FilterEntityType int, @FilterDefault int, @FilterApplyToSide bit, @ColumnsJson nvarchar(max),
            @OptionsJson nvarchar(max);
    DECLARE @Columns TABLE
    (
        [ColumnOrder] smallint       NOT NULL PRIMARY KEY,
        [FieldName]   nvarchar(4000) NOT NULL,
        [Title]       nvarchar(4000) NOT NULL,
        [Width]       int            NOT NULL,
        [CaptionID]   int            NOT NULL
    );
    DECLARE @Options TABLE
    (
        [OptionOrder] smallint       NOT NULL PRIMARY KEY,
        [Value]       int            NULL,
        [CaptionID]   int            NOT NULL,
        [Text]        nvarchar(4000) NOT NULL
    );

    SET @ScreenDefID = 0;

    IF ISJSON(@DefJson) = 0 OR LEFT(LTRIM(@DefJson), 1) <> N'{'
        EXECUTE [system].[RaiseError] 400, 0, N'The screen definition is not valid.';

    SELECT @InID = J.[ScreenDefID], @Entity = J.[Entity], @TypeValue = J.[TypeValue], @Title = J.[Title],
           @FormID = J.[FormID], @KeyField = J.[KeyField], @TypeFilter = J.[TypeFilter], @HasLanguage = J.[HasLanguage],
           @HasSubTypes = J.[HasSubTypes], @ServerOrder = J.[ServerOrder], @SideEntity = J.[SideEntity],
           @SideCaptionID = J.[SideCaptionID], @SideTitle = J.[SideTitle], @SideTypeField = J.[SideTypeField],
           @SideTypeValue = J.[SideTypeValue], @SideKeyField = J.[SideKeyField], @SideFilterField = J.[SideFilterField],
           @SideFlat = J.[SideFlat], @FilterField = J.[FilterField], @FilterCaptionID = J.[FilterCaptionID],
           @FilterTitle = J.[FilterTitle], @FilterLabelSet = J.[FilterLabelSet], @FilterEntity = J.[FilterEntity],
           @FilterEntityType = J.[FilterEntityType], @FilterDefault = J.[FilterDefault],
           @FilterApplyToSide = J.[FilterApplyToSide], @ColumnsJson = J.[Columns], @OptionsJson = J.[Options]
    FROM   OPENJSON(@DefJson)
               WITH ([ScreenDefID] int, [Entity] varchar(100), [TypeValue] int, [Title] nvarchar(200), [FormID] int,
                     [KeyField] varchar(100), [TypeFilter] varchar(100), [HasLanguage] bit, [HasSubTypes] bit,
                     [ServerOrder] bit, [SideEntity] varchar(100), [SideCaptionID] int, [SideTitle] nvarchar(200),
                     [SideTypeField] varchar(100), [SideTypeValue] int, [SideKeyField] varchar(100),
                     [SideFilterField] varchar(100), [SideFlat] bit, [FilterField] varchar(100),
                     [FilterCaptionID] int, [FilterTitle] nvarchar(200), [FilterLabelSet] varchar(100),
                     [FilterEntity] varchar(100), [FilterEntityType] int, [FilterDefault] int,
                     [FilterApplyToSide] bit, [Columns] nvarchar(max) AS JSON, [Options] nvarchar(max) AS JSON) AS J;

    SET @Entity = LOWER(LTRIM(RTRIM(@Entity)));

    -- Mevcut kayıt: numarayla, yoksa tablo + türle.
    IF ISNULL(@InID, 0) > 0
        SELECT @Found = 1, @ScreenDefID = D.[ScreenDefID]
        FROM   [system].[ScreenDefs] AS D WITH (UPDLOCK, HOLDLOCK)
        WHERE  D.[ScreenDefID] = @InID
        AND    D.[Active] = 1;
    ELSE
        SELECT @Found = 1, @ScreenDefID = D.[ScreenDefID]
        FROM   [system].[ScreenDefs] AS D WITH (UPDLOCK, HOLDLOCK)
        WHERE  D.[Entity] = @Entity
        AND    D.[TypeValue] = ISNULL(@TypeValue, 0)
        AND    D.[Active] = 1;

    IF ISNULL(@InID, 0) > 0 AND @Found = 0
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    IF @Found = 1
        SELECT @Entity            = ISNULL(NULLIF(@Entity, ''), D.[Entity]),
               @TypeValue         = ISNULL(@TypeValue, D.[TypeValue]),
               @Title             = ISNULL(@Title, D.[Title]),
               @FormID            = ISNULL(@FormID, IIF(D.[FormID] = 0, ISNULL(@DefaultFormID, 0), D.[FormID])),
               @KeyField          = ISNULL(@KeyField, D.[KeyField]),
               @TypeFilter        = ISNULL(@TypeFilter, D.[TypeFilter]),
               @HasLanguage       = ISNULL(@HasLanguage, D.[HasLanguage]),
               @HasSubTypes       = ISNULL(@HasSubTypes, D.[HasSubTypes]),
               @ServerOrder       = ISNULL(@ServerOrder, D.[ServerOrder]),
               @SideEntity        = ISNULL(@SideEntity, D.[SideEntity]),
               @SideCaptionID     = ISNULL(@SideCaptionID, D.[SideCaptionID]),
               @SideTitle         = ISNULL(@SideTitle, D.[SideTitle]),
               @SideTypeField     = ISNULL(@SideTypeField, D.[SideTypeField]),
               @SideTypeValue     = ISNULL(@SideTypeValue, D.[SideTypeValue]),
               @SideKeyField      = ISNULL(@SideKeyField, D.[SideKeyField]),
               @SideFilterField   = ISNULL(@SideFilterField, D.[SideFilterField]),
               @SideFlat          = ISNULL(@SideFlat, D.[SideFlat]),
               @FilterField       = ISNULL(@FilterField, D.[FilterField]),
               @FilterCaptionID   = ISNULL(@FilterCaptionID, D.[FilterCaptionID]),
               @FilterTitle       = ISNULL(@FilterTitle, D.[FilterTitle]),
               @FilterLabelSet    = ISNULL(@FilterLabelSet, D.[FilterLabelSet]),
               @FilterEntity      = ISNULL(@FilterEntity, D.[FilterEntity]),
               @FilterEntityType  = ISNULL(@FilterEntityType, D.[FilterEntityType]),
               @FilterDefault     = ISNULL(@FilterDefault, D.[FilterDefault]),
               @FilterApplyToSide = ISNULL(@FilterApplyToSide, D.[FilterApplyToSide])
        FROM   [system].[ScreenDefs] AS D
        WHERE  D.[ScreenDefID] = @ScreenDefID;
    ELSE IF @SkipIncomplete = 1 AND LTRIM(RTRIM(ISNULL(@KeyField, ''))) = ''
    BEGIN
        SET @ScreenDefID = 0;
        RETURN;
    END;

    SELECT @Entity            = ISNULL(@Entity, ''),
           @TypeValue         = ISNULL(@TypeValue, 0),
           @Title             = LTRIM(RTRIM(ISNULL(@Title, N''))),
           @FormID            = ISNULL(@FormID, ISNULL(@DefaultFormID, 0)),
           @KeyField          = LTRIM(RTRIM(ISNULL(@KeyField, ''))),
           @TypeFilter        = LTRIM(RTRIM(ISNULL(@TypeFilter, ''))),
           @HasLanguage       = ISNULL(@HasLanguage, 0),
           @HasSubTypes       = ISNULL(@HasSubTypes, 0),
           @ServerOrder       = ISNULL(@ServerOrder, 0),
           @SideEntity        = LOWER(LTRIM(RTRIM(ISNULL(@SideEntity, '')))),
           @SideCaptionID     = ISNULL(@SideCaptionID, 0),
           @SideTitle         = LTRIM(RTRIM(ISNULL(@SideTitle, N''))),
           @SideTypeField     = LTRIM(RTRIM(ISNULL(@SideTypeField, ''))),
           @SideTypeValue     = ISNULL(@SideTypeValue, 0),
           @SideKeyField      = LTRIM(RTRIM(ISNULL(@SideKeyField, ''))),
           @SideFilterField   = LTRIM(RTRIM(ISNULL(@SideFilterField, ''))),
           @SideFlat          = ISNULL(@SideFlat, 0),
           @FilterField       = LTRIM(RTRIM(ISNULL(@FilterField, ''))),
           @FilterCaptionID   = ISNULL(@FilterCaptionID, 0),
           @FilterTitle       = LTRIM(RTRIM(ISNULL(@FilterTitle, N''))),
           @FilterLabelSet    = LTRIM(RTRIM(ISNULL(@FilterLabelSet, ''))),
           @FilterEntity      = LOWER(LTRIM(RTRIM(ISNULL(@FilterEntity, '')))),
           @FilterEntityType  = ISNULL(@FilterEntityType, 0),
           @FilterDefault     = ISNULL(@FilterDefault, 0),
           @FilterApplyToSide = ISNULL(@FilterApplyToSide, 0);

    IF @Entity = ''
        EXECUTE [system].[RaiseError] 400, 0, N'The entity name is required.';

    IF @KeyField = ''
        EXECUTE [system].[RaiseError] 400, 0, N'The key field is required.';

    IF @TypeValue < 0 OR @FormID < 0
        EXECUTE [system].[RaiseError] 400, 0, N'The type and the form number cannot be negative.';

    IF LEN(@Entity) > 50 OR LEN(@KeyField) > 50 OR LEN(@TypeFilter) > 50 OR LEN(@SideEntity) > 50
    OR LEN(@SideTypeField) > 50 OR LEN(@SideKeyField) > 50 OR LEN(@SideFilterField) > 50 OR LEN(@FilterField) > 50
    OR LEN(@FilterLabelSet) > 50 OR LEN(@FilterEntity) > 50 OR LEN(@Title) > 100 OR LEN(@SideTitle) > 100
    OR LEN(@FilterTitle) > 100
        EXECUTE [system].[RaiseError] 400, 0, N'Names are limited to 50 characters, titles to 100 characters.';

    IF @ColumnsJson IS NOT NULL
    BEGIN
        INSERT INTO @Columns ([ColumnOrder], [FieldName], [Title], [Width], [CaptionID])
        SELECT CAST(J.[key] AS int) + 1, LTRIM(RTRIM(ISNULL(C.[FieldName], N''))),
               LTRIM(RTRIM(ISNULL(C.[Title], N''))), ISNULL(C.[Width], 0), ISNULL(C.[CaptionID], 0)
        FROM   OPENJSON(@ColumnsJson) AS J
               CROSS APPLY OPENJSON(J.[value])
                   WITH ([FieldName] nvarchar(4000) N'$.FieldName',
                         [Title]     nvarchar(4000) N'$.Title',
                         [Width]     int            N'$.Width',
                         [CaptionID] int            N'$.CaptionID') AS C
        WHERE  J.[type] = 5;

        IF NOT EXISTS (SELECT 1 FROM @Columns)
            EXECUTE [system].[RaiseError] 400, 0, N'At least one column is required.';

        IF EXISTS (SELECT 1 FROM @Columns WHERE [FieldName] = N'' OR LEN([FieldName]) > 50
                   OR LEN([Title]) > 100 OR [Width] NOT BETWEEN 0 AND 2000 OR [CaptionID] < 0)
            EXECUTE [system].[RaiseError] 400, 0, N'Every column needs a field name (at most 50 characters), a title of at most 100 characters and a width between 0 and 2000.';

        IF EXISTS (SELECT 1 FROM @Columns GROUP BY [FieldName] HAVING COUNT(*) > 1)
            EXECUTE [system].[RaiseError] 400, 0, N'A field can be listed only once.';
    END
    ELSE IF @Found = 0
        EXECUTE [system].[RaiseError] 400, 0, N'At least one column is required.';

    IF @OptionsJson IS NOT NULL
    BEGIN
        INSERT INTO @Options ([OptionOrder], [Value], [CaptionID], [Text])
        SELECT CAST(J.[key] AS int) + 1, O.[Value], ISNULL(O.[CaptionID], 0), LTRIM(RTRIM(ISNULL(O.[Text], N'')))
        FROM   OPENJSON(@OptionsJson) AS J
               CROSS APPLY OPENJSON(J.[value])
                   WITH ([Value]     int            N'$.Value',
                         [CaptionID] int            N'$.CaptionID',
                         [Text]      nvarchar(4000) N'$.Text') AS O
        WHERE  J.[type] = 5;

        IF EXISTS (SELECT 1 FROM @Options WHERE [Value] IS NULL OR LEN([Text]) > 100 OR [CaptionID] < 0)
            EXECUTE [system].[RaiseError] 400, 0, N'Every option needs a value and a text of at most 100 characters.';

        IF EXISTS (SELECT 1 FROM @Options GROUP BY [Value] HAVING COUNT(*) > 1)
            EXECUTE [system].[RaiseError] 400, 0, N'An option value can be listed only once.';
    END;

    IF EXISTS (SELECT 1
               FROM   [system].[ScreenDefs] AS D WITH (UPDLOCK, HOLDLOCK)
               WHERE  D.[Active] = 1
               AND    D.[Entity] = @Entity
               AND    D.[TypeValue] = @TypeValue
               AND    D.[ScreenDefID] <> @ScreenDefID)
        EXECUTE [system].[RaiseError] 409, 0, N'This entity already has a screen definition for this type.';

    IF @Found = 0
    BEGIN
        SET @ScreenDefID = NEXT VALUE FOR [system].[ScreenDefID];

        INSERT INTO [system].[ScreenDefs]
            ([ScreenDefID], [Entity], [TypeValue], [Title], [FormID], [KeyField], [TypeFilter], [HasLanguage],
             [HasSubTypes], [ServerOrder], [SideEntity], [SideCaptionID], [SideTitle], [SideTypeField],
             [SideTypeValue], [SideKeyField], [SideFilterField], [SideFlat], [FilterField], [FilterCaptionID],
             [FilterTitle], [FilterLabelSet], [FilterEntity], [FilterEntityType], [FilterDefault],
             [FilterApplyToSide], [Active], [CreatedBy], [CreatedTerminal])
        VALUES
            (@ScreenDefID, @Entity, @TypeValue, @Title, @FormID, @KeyField, @TypeFilter, @HasLanguage,
             @HasSubTypes, @ServerOrder, @SideEntity, @SideCaptionID, @SideTitle, @SideTypeField,
             @SideTypeValue, @SideKeyField, @SideFilterField, @SideFlat, @FilterField, @FilterCaptionID,
             @FilterTitle, @FilterLabelSet, @FilterEntity, @FilterEntityType, @FilterDefault,
             @FilterApplyToSide, 1, @UserId, @UserTerminal);
    END
    ELSE
    BEGIN
        UPDATE [system].[ScreenDefs]
        SET    [Entity]            = @Entity,
               [TypeValue]         = @TypeValue,
               [Title]             = @Title,
               [FormID]            = @FormID,
               [KeyField]          = @KeyField,
               [TypeFilter]        = @TypeFilter,
               [HasLanguage]       = @HasLanguage,
               [HasSubTypes]       = @HasSubTypes,
               [ServerOrder]       = @ServerOrder,
               [SideEntity]        = @SideEntity,
               [SideCaptionID]     = @SideCaptionID,
               [SideTitle]         = @SideTitle,
               [SideTypeField]     = @SideTypeField,
               [SideTypeValue]     = @SideTypeValue,
               [SideKeyField]      = @SideKeyField,
               [SideFilterField]   = @SideFilterField,
               [SideFlat]          = @SideFlat,
               [FilterField]       = @FilterField,
               [FilterCaptionID]   = @FilterCaptionID,
               [FilterTitle]       = @FilterTitle,
               [FilterLabelSet]    = @FilterLabelSet,
               [FilterEntity]      = @FilterEntity,
               [FilterEntityType]  = @FilterEntityType,
               [FilterDefault]     = @FilterDefault,
               [FilterApplyToSide] = @FilterApplyToSide,
               [UpdatedBy]         = @UserId,
               [UpdatedTerminal]   = @UserTerminal,
               [UpdatedAt]         = SYSUTCDATETIME()
        WHERE  [ScreenDefID] = @ScreenDefID
        AND    [Active] = 1;
    END;

    IF @ColumnsJson IS NOT NULL
    BEGIN
        UPDATE C
        SET    C.[Active] = 9, C.[UpdatedBy] = @UserId, C.[UpdatedTerminal] = @UserTerminal, C.[UpdatedAt] = SYSUTCDATETIME()
        FROM   [system].[ScreenColumns] AS C
        WHERE  C.[ScreenDefID] = @ScreenDefID
        AND    C.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM @Columns AS S WHERE S.[ColumnOrder] = C.[ColumnOrder]);

        UPDATE C
        SET    C.[FieldName]       = S.[FieldName],
               C.[Title]           = S.[Title],
               C.[Width]           = S.[Width],
               C.[CaptionID]       = S.[CaptionID],
               C.[FormID]          = @FormID,
               C.[UpdatedBy]       = @UserId,
               C.[UpdatedTerminal] = @UserTerminal,
               C.[UpdatedAt]       = SYSUTCDATETIME()
        FROM   [system].[ScreenColumns] AS C
               INNER JOIN @Columns AS S
                       ON S.[ColumnOrder] = C.[ColumnOrder]
        WHERE  C.[ScreenDefID] = @ScreenDefID
        AND    C.[Active] = 1
        AND   (CAST(C.[FieldName] AS varbinary(200)) <> CAST(CAST(S.[FieldName] AS varchar(50)) AS varbinary(200))
               OR CAST(C.[Title] AS varbinary(400)) <> CAST(CAST(S.[Title] AS nvarchar(100)) AS varbinary(400))
               OR C.[Width] <> S.[Width]
               OR C.[CaptionID] <> S.[CaptionID]
               OR C.[FormID] <> @FormID);

        INSERT INTO [system].[ScreenColumns]
            ([ScreenDefID], [ColumnOrder], [FieldName], [Title], [Width], [CaptionID], [FormID], [Active], [CreatedBy],
             [CreatedTerminal])
        SELECT @ScreenDefID, S.[ColumnOrder], S.[FieldName], S.[Title], S.[Width], S.[CaptionID], @FormID, 1, @UserId,
               @UserTerminal
        FROM   @Columns AS S
        WHERE  NOT EXISTS (SELECT 1
                           FROM   [system].[ScreenColumns] AS C
                           WHERE  C.[ScreenDefID] = @ScreenDefID
                           AND    C.[ColumnOrder] = S.[ColumnOrder]
                           AND    C.[Active] = 1)
        ORDER BY S.[ColumnOrder];
    END;

    IF @OptionsJson IS NOT NULL
    BEGIN
        UPDATE O
        SET    O.[Active] = 9, O.[UpdatedBy] = @UserId, O.[UpdatedTerminal] = @UserTerminal, O.[UpdatedAt] = SYSUTCDATETIME()
        FROM   [system].[ScreenFilterOptions] AS O
        WHERE  O.[ScreenDefID] = @ScreenDefID
        AND    O.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM @Options AS S WHERE S.[OptionOrder] = O.[OptionOrder]);

        UPDATE O
        SET    O.[Value]           = S.[Value],
               O.[CaptionID]       = S.[CaptionID],
               O.[Text]            = S.[Text],
               O.[FormID]          = @FormID,
               O.[UpdatedBy]       = @UserId,
               O.[UpdatedTerminal] = @UserTerminal,
               O.[UpdatedAt]       = SYSUTCDATETIME()
        FROM   [system].[ScreenFilterOptions] AS O
               INNER JOIN @Options AS S
                       ON S.[OptionOrder] = O.[OptionOrder]
        WHERE  O.[ScreenDefID] = @ScreenDefID
        AND    O.[Active] = 1
        AND   (O.[Value] <> S.[Value]
               OR O.[CaptionID] <> S.[CaptionID]
               OR CAST(O.[Text] AS varbinary(400)) <> CAST(CAST(S.[Text] AS nvarchar(100)) AS varbinary(400))
               OR O.[FormID] <> @FormID);

        INSERT INTO [system].[ScreenFilterOptions]
            ([ScreenDefID], [OptionOrder], [Value], [CaptionID], [Text], [FormID], [Active], [CreatedBy], [CreatedTerminal])
        SELECT @ScreenDefID, S.[OptionOrder], S.[Value], S.[CaptionID], S.[Text], @FormID, 1, @UserId, @UserTerminal
        FROM   @Options AS S
        WHERE  NOT EXISTS (SELECT 1
                           FROM   [system].[ScreenFilterOptions] AS O
                           WHERE  O.[ScreenDefID] = @ScreenDefID
                           AND    O.[OptionOrder] = S.[OptionOrder]
                           AND    O.[Active] = 1)
        ORDER BY S.[OptionOrder];
    END;

    -- Tanımın formu değiştiyse dokunulmayan sütun ve seçenekler de aynı forma bağlanır.
    UPDATE [system].[ScreenColumns]
    SET    [FormID] = @FormID, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    WHERE  [ScreenDefID] = @ScreenDefID AND [Active] = 1 AND [FormID] <> @FormID;

    UPDATE [system].[ScreenFilterOptions]
    SET    [FormID] = @FormID, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
    WHERE  [ScreenDefID] = @ScreenDefID AND [Active] = 1 AND [FormID] <> @FormID;
END
GO

/* Bir tablonun bütün arama bağlantılarını @LookupsJson listesiyle değiştirir: [{"Field","RecordType",
   "TargetEntity","TargetType","FilterField","FilterValue","LabelSets"}]. Anahtar (Field, RecordType): değişen satır
   güncellenir, listede olmayan Active = 9, yenisi eklenir. Yeni satırın ve FormID'si 0 olan satırın FormID'si
   @FormID olur; sahibi olan satırın FormID'si değişmez (paylaşılan tabloyu son kaydeden form sahiplenmez). */
CREATE OR ALTER PROCEDURE [system].[SaveScreenLookups]
(
    @Entity       varchar(50),
    @LookupsJson  nvarchar(max),
    @FormID       int = 0,
    @UserId       int,
    @UserTerminal nvarchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Rows TABLE
    (
        [Field]        nvarchar(4000) NOT NULL,
        [RecordType]   int            NOT NULL,
        [TargetEntity] nvarchar(4000) NOT NULL,
        [TargetType]   int            NOT NULL,
        [FilterField]  nvarchar(4000) NOT NULL,
        [FilterValue]  int            NOT NULL,
        [LabelSets]    nvarchar(4000) NOT NULL
    );

    SET @Entity = LOWER(LTRIM(RTRIM(ISNULL(@Entity, ''))));
    SET @FormID = ISNULL(@FormID, 0);

    IF @Entity = ''
        EXECUTE [system].[RaiseError] 400, 0, N'The entity name is required.';

    IF ISJSON(@LookupsJson) = 0 OR LEFT(LTRIM(@LookupsJson), 1) <> N'['
        EXECUTE [system].[RaiseError] 400, 0, N'The lookup list is not valid.';

    INSERT INTO @Rows ([Field], [RecordType], [TargetEntity], [TargetType], [FilterField], [FilterValue], [LabelSets])
    SELECT LTRIM(RTRIM(ISNULL(L.[Field], N''))), ISNULL(L.[RecordType], 0),
           LOWER(LTRIM(RTRIM(ISNULL(L.[TargetEntity], N'')))), ISNULL(L.[TargetType], 0),
           LTRIM(RTRIM(ISNULL(L.[FilterField], N''))), ISNULL(L.[FilterValue], 0),
           REPLACE(LTRIM(RTRIM(ISNULL(L.[LabelSets], N''))), N' ', N'')
    FROM   OPENJSON(@LookupsJson) AS J
           CROSS APPLY OPENJSON(J.[value])
               WITH ([Field]        nvarchar(4000) N'$.Field',
                     [RecordType]   int            N'$.RecordType',
                     [TargetEntity] nvarchar(4000) N'$.TargetEntity',
                     [TargetType]   int            N'$.TargetType',
                     [FilterField]  nvarchar(4000) N'$.FilterField',
                     [FilterValue]  int            N'$.FilterValue',
                     [LabelSets]    nvarchar(4000) N'$.LabelSets') AS L
    WHERE  J.[type] = 5;

    IF EXISTS (SELECT 1 FROM @Rows WHERE [Field] = N'' OR ([TargetEntity] = N'' AND [LabelSets] = N''))
        EXECUTE [system].[RaiseError] 400, 0, N'Every lookup needs a field and either a target entity or label sets.';

    IF EXISTS (SELECT 1 FROM @Rows WHERE LEN([Field]) > 50 OR LEN([TargetEntity]) > 50 OR LEN([FilterField]) > 50
               OR LEN([LabelSets]) > 200 OR [RecordType] < 0 OR [TargetType] < 0)
        EXECUTE [system].[RaiseError] 400, 0, N'One of the lookup values is too long or negative.';

    IF EXISTS (SELECT 1 FROM @Rows GROUP BY [Field], [RecordType] HAVING COUNT(*) > 1)
        EXECUTE [system].[RaiseError] 400, 0, N'A field can have only one lookup for each record type.';

    UPDATE L
    SET    L.[Active] = 9, L.[UpdatedBy] = @UserId, L.[UpdatedTerminal] = @UserTerminal, L.[UpdatedAt] = SYSUTCDATETIME()
    FROM   [system].[ScreenLookups] AS L WITH (UPDLOCK, HOLDLOCK)
    WHERE  L.[Entity] = @Entity
    AND    L.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM @Rows AS R
                       WHERE R.[Field] = L.[Field] AND R.[RecordType] = L.[RecordType]);

    UPDATE L
    SET    L.[TargetEntity]    = R.[TargetEntity],
           L.[TargetType]      = R.[TargetType],
           L.[FilterField]     = R.[FilterField],
           L.[FilterValue]     = R.[FilterValue],
           L.[LabelSets]       = R.[LabelSets],
           L.[FormID]          = IIF(L.[FormID] = 0 AND @FormID > 0, @FormID, L.[FormID]),
           L.[UpdatedBy]       = @UserId,
           L.[UpdatedTerminal] = @UserTerminal,
           L.[UpdatedAt]       = SYSUTCDATETIME()
    FROM   [system].[ScreenLookups] AS L
           INNER JOIN @Rows AS R
                   ON R.[Field] = L.[Field] AND R.[RecordType] = L.[RecordType]
    WHERE  L.[Entity] = @Entity
    AND    L.[Active] = 1
    AND   (L.[TargetEntity] <> R.[TargetEntity] OR L.[TargetType] <> R.[TargetType]
           OR L.[FilterField] <> R.[FilterField] OR L.[FilterValue] <> R.[FilterValue]
           OR L.[LabelSets] <> R.[LabelSets] OR (@FormID > 0 AND L.[FormID] = 0));

    INSERT INTO [system].[ScreenLookups]
        ([Entity], [Field], [RecordType], [TargetEntity], [TargetType], [FilterField], [FilterValue], [LabelSets],
         [FormID], [Active], [CreatedBy], [CreatedTerminal])
    SELECT @Entity, R.[Field], R.[RecordType], R.[TargetEntity], R.[TargetType], R.[FilterField], R.[FilterValue],
           R.[LabelSets], @FormID, 1, @UserId, @UserTerminal
    FROM   @Rows AS R
    WHERE  NOT EXISTS (SELECT 1 FROM [system].[ScreenLookups] AS L
                       WHERE L.[Entity] = @Entity AND L.[Field] = R.[Field] AND L.[RecordType] = R.[RecordType]
                       AND   L.[Active] = 1);
END
GO

/* ============================================================================
   8. Screens ekranı (CrudScreenDefs): parametreleri 073'teki gibi; yazma [system].[SaveScreenDef] ile.
   ============================================================================ */

/* @Request: CREATE | UPDATE | DELETE. Yalnızca tam yetkili profil ([system].[RequireGrant] @UserId, 0, ...).
   - Kurallar [system].[SaveScreenDef]'tedir: Entity küçük harfe çevrilir; Entity, KeyField ve yeni tanımda en az bir
     sütun zorunludur (400); (Entity, TypeValue) aktif tanımlar arasında tekildir (409). Güncellemede gönderilmeyen
     (NULL) alanlar ve sütun / seçenek listeleri kaydın değerleriyle kalır.
   - Eşzamanlı düzenleme: @RowVersion kaydın okunduğu sürümdür; arada değiştiyse yazılmaz (409). NULL: denetlenmez.
   - DELETE: tanım, sütunları ve seçenekleri silinmiş işaretlenir (Active = 9). Tablonun temel tanımı (TypeValue 0)
     bir form kaydının ekranıysa (Details.screen) silinmez (422). */
CREATE OR ALTER PROCEDURE [system].[CrudScreenDefs]
(
    @ScreenDefID       int,
    @Entity            varchar(50)   = NULL,
    @TypeValue         int           = NULL,
    @Title             nvarchar(100) = NULL,
    @FormID            int           = NULL,
    @KeyField          varchar(50)   = NULL,
    @TypeFilter        varchar(50)   = NULL,
    @HasLanguage       bit           = NULL,
    @HasSubTypes       bit           = NULL,
    @ServerOrder       bit           = NULL,
    @SideEntity        varchar(50)   = NULL,
    @SideCaptionID     int           = NULL,
    @SideTitle         nvarchar(100) = NULL,
    @SideTypeField     varchar(50)   = NULL,
    @SideTypeValue     int           = NULL,
    @SideKeyField      varchar(50)   = NULL,
    @SideFilterField   varchar(50)   = NULL,
    @SideFlat          bit           = NULL,
    @FilterField       varchar(50)   = NULL,
    @FilterCaptionID   int           = NULL,
    @FilterTitle       nvarchar(100) = NULL,
    @FilterLabelSet    varchar(50)   = NULL,
    @FilterEntity      varchar(50)   = NULL,
    @FilterEntityType  int           = NULL,
    @FilterDefault     int           = NULL,
    @FilterApplyToSide bit           = NULL,
    @ColumnsJson       nvarchar(max) = NULL,
    @OptionsJson       nvarchar(max) = NULL,
    @RowVersion        bigint        = NULL,
    @UserId            int,
    @UserTerminal      nvarchar(60),
    @Request           varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @Found      bit = 0;
    DECLARE @CurrentVer bigint;
    DECLARE @RowEntity  varchar(50);
    DECLARE @RowType    int;
    DECLARE @DefJson    nvarchar(max);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443
                                    WHEN 'UPDATE' THEN 10442
                                    WHEN 'DELETE' THEN 10441
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    -- Form numarası 0: yalnızca tam yetkili profil.
    EXECUTE [system].[RequireGrant] @UserId, 0, @GrantLevel;

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            IF @ColumnsJson IS NOT NULL AND (ISJSON(@ColumnsJson) = 0 OR LEFT(LTRIM(@ColumnsJson), 1) <> N'[')
                EXECUTE [system].[RaiseError] 400, 0, N'The column list is not valid.';

            IF @OptionsJson IS NOT NULL AND (ISJSON(@OptionsJson) = 0 OR LEFT(LTRIM(@OptionsJson), 1) <> N'[')
                EXECUTE [system].[RaiseError] 400, 0, N'The option list is not valid.';

            IF @Request = 'CREATE' AND @ColumnsJson IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'At least one column is required.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @CurrentVer = CONVERT(bigint, D.[Version]),
                   @RowEntity  = D.[Entity],
                   @RowType    = D.[TypeValue]
            FROM   [system].[ScreenDefs] AS D WITH (UPDLOCK, ROWLOCK)
            WHERE  D.[ScreenDefID] = @ScreenDefID
            AND    D.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @CurrentVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            -- Yeni tanım: aynı (Entity, TypeValue) varsa SaveScreenDef onu güncellerdi; burada çakışmadır.
            IF EXISTS (SELECT 1
                       FROM   [system].[ScreenDefs] AS D WITH (UPDLOCK, HOLDLOCK)
                       WHERE  D.[Active] = 1
                       AND    D.[Entity] = LOWER(LTRIM(RTRIM(ISNULL(@Entity, ''))))
                       AND    D.[TypeValue] = ISNULL(@TypeValue, 0))
                EXECUTE [system].[RaiseError] 409, 0, N'This entity already has a screen definition for this type.';

            SET @ScreenDefID = NULL;
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @DefJson = (SELECT @ScreenDefID AS [ScreenDefID], @Entity AS [Entity], @TypeValue AS [TypeValue],
                                   @Title AS [Title], @FormID AS [FormID], @KeyField AS [KeyField],
                                   @TypeFilter AS [TypeFilter], @HasLanguage AS [HasLanguage],
                                   @HasSubTypes AS [HasSubTypes], @ServerOrder AS [ServerOrder],
                                   @SideEntity AS [SideEntity], @SideCaptionID AS [SideCaptionID],
                                   @SideTitle AS [SideTitle], @SideTypeField AS [SideTypeField],
                                   @SideTypeValue AS [SideTypeValue], @SideKeyField AS [SideKeyField],
                                   @SideFilterField AS [SideFilterField], @SideFlat AS [SideFlat],
                                   @FilterField AS [FilterField], @FilterCaptionID AS [FilterCaptionID],
                                   @FilterTitle AS [FilterTitle], @FilterLabelSet AS [FilterLabelSet],
                                   @FilterEntity AS [FilterEntity], @FilterEntityType AS [FilterEntityType],
                                   @FilterDefault AS [FilterDefault], @FilterApplyToSide AS [FilterApplyToSide],
                                   JSON_QUERY(@ColumnsJson) AS [Columns], JSON_QUERY(@OptionsJson) AS [Options]
                            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

            EXECUTE [system].[SaveScreenDef] @DefJson        = @DefJson,
                                             @DefaultFormID  = 0,
                                             @SkipIncomplete = 0,
                                             @UserId         = @UserId,
                                             @UserTerminal   = @UserTerminal,
                                             @ScreenDefID    = @ScreenDefID OUTPUT;
        END
        ELSE
        BEGIN
            IF @RowType = 0
            AND EXISTS (SELECT 1 FROM [system].[FormScreens]() AS F WHERE F.[Entity] = @RowEntity)
                EXECUTE [system].[RaiseError] 422, 0, N'This screen definition is the screen of a form. Remove the screen from the form first.';

            UPDATE [system].[ScreenColumns]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ScreenDefID] = @ScreenDefID
            AND    [Active] = 1;

            UPDATE [system].[ScreenFilterOptions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ScreenDefID] = @ScreenDefID
            AND    [Active] = 1;

            UPDATE [system].[ScreenDefs]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ScreenDefID] = @ScreenDefID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @ScreenDefID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2601 / 2627: tekil indeks (aynı anda iki oturum aynı tanımı ekledi).
        IF ERROR_NUMBER() IN (2601, 2627)
            EXECUTE [system].[RaiseError] 409, 0, N'This entity already has a screen definition for this type.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* ============================================================================
   9. Screen Lookups ekranı: FormID kolonu eklendi; gövde 073'teki gibi.
   ============================================================================ */

CREATE OR ALTER PROCEDURE [system].[GetScreenLookupList]
(
    @UserId int,
    @Entity varchar(50) = ''
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT L.[ScreenLookupID], L.[Entity], L.[Field], L.[RecordType], L.[TargetEntity], L.[TargetType],
           L.[FilterField], L.[FilterValue], L.[LabelSets], L.[FormID]
    FROM   [system].[ScreenLookups] AS L
    WHERE  L.[Active] = 1
    AND    (ISNULL(@Entity, '') = '' OR L.[Entity] = @Entity)
    ORDER BY L.[Entity], L.[Field], L.[RecordType]
    OPTION (RECOMPILE);
END
GO

CREATE OR ALTER PROCEDURE [system].[GetScreenLookupItem]
(
    @UserId         int,
    @ScreenLookupID int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT L.[ScreenLookupID], L.[Entity], L.[Field], L.[RecordType], L.[TargetEntity], L.[TargetType],
           L.[FilterField], L.[FilterValue], L.[LabelSets], L.[FormID], CONVERT(bigint, L.[Version]) AS [RowVersion],
           L.[CreatedBy], L.[CreatedTerminal], L.[CreatedAt], L.[UpdatedBy], L.[UpdatedTerminal], L.[UpdatedAt]
    FROM   [system].[ScreenLookups] AS L
    WHERE  L.[ScreenLookupID] = @ScreenLookupID
    AND    L.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yalnızca tam yetkili profil.
   - Entity ve Field zorunludur; TargetEntity (seçilecek tablo) ya da LabelSets (seçim listeleri, virgülle) en az
     biri verilmelidir (400). (Entity, Field, RecordType) aktif satırlar arasında tekildir (409).
     RecordType 0: kaydın her türünde geçerli; > 0: yalnızca o türde (istemci önce türün kendi satırını arar).
   - FormID: bağlantının sahibi olan form kaydı (075; başvuru içindir, 0 = belirsiz).
   - Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle kalır. @RowVersion: bkz. CrudScreenDefs. */
CREATE OR ALTER PROCEDURE [system].[CrudScreenLookups]
(
    @ScreenLookupID int,
    @Entity         varchar(50)  = NULL,
    @Field          varchar(50)  = NULL,
    @RecordType     int          = NULL,
    @TargetEntity   varchar(50)  = NULL,
    @TargetType     int          = NULL,
    @FilterField    varchar(50)  = NULL,
    @FilterValue    int          = NULL,
    @LabelSets      varchar(200) = NULL,
    @FormID         int          = NULL,
    @RowVersion     bigint       = NULL,
    @UserId         int,
    @UserTerminal   nvarchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @Found      bit = 0;
    DECLARE @CurrentVer bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443
                                    WHEN 'UPDATE' THEN 10442
                                    WHEN 'DELETE' THEN 10441
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, 0, @GrantLevel;

    BEGIN TRY
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found        = 1,
                   @Entity       = ISNULL(@Entity, L.[Entity]),
                   @Field        = ISNULL(@Field, L.[Field]),
                   @RecordType   = ISNULL(@RecordType, L.[RecordType]),
                   @TargetEntity = ISNULL(@TargetEntity, L.[TargetEntity]),
                   @TargetType   = ISNULL(@TargetType, L.[TargetType]),
                   @FilterField  = ISNULL(@FilterField, L.[FilterField]),
                   @FilterValue  = ISNULL(@FilterValue, L.[FilterValue]),
                   @LabelSets    = ISNULL(@LabelSets, L.[LabelSets]),
                   @FormID       = ISNULL(@FormID, L.[FormID])
            FROM   [system].[ScreenLookups] AS L
            WHERE  L.[ScreenLookupID] = @ScreenLookupID
            AND    L.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Entity       = LOWER(LTRIM(RTRIM(ISNULL(@Entity, '')))),
                   @Field        = LTRIM(RTRIM(ISNULL(@Field, ''))),
                   @RecordType   = ISNULL(@RecordType, 0),
                   @TargetEntity = LOWER(LTRIM(RTRIM(ISNULL(@TargetEntity, '')))),
                   @TargetType   = ISNULL(@TargetType, 0),
                   @FilterField  = LTRIM(RTRIM(ISNULL(@FilterField, ''))),
                   @FilterValue  = ISNULL(@FilterValue, 0),
                   @LabelSets    = REPLACE(LTRIM(RTRIM(ISNULL(@LabelSets, ''))), ' ', ''),
                   @FormID       = ISNULL(@FormID, 0);

            IF @Entity = '' OR @Field = ''
                EXECUTE [system].[RaiseError] 400, 0, N'The entity and the field are required.';

            IF @TargetEntity = '' AND @LabelSets = ''
                EXECUTE [system].[RaiseError] 400, 0, N'Either the target entity or the label sets are required.';

            IF @RecordType < 0 OR @TargetType < 0 OR @FormID < 0
                EXECUTE [system].[RaiseError] 400, 0, N'The record type, the target type and the form number cannot be negative.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @CurrentVer = CONVERT(bigint, L.[Version])
            FROM   [system].[ScreenLookups] AS L WITH (UPDLOCK, ROWLOCK)
            WHERE  L.[ScreenLookupID] = @ScreenLookupID
            AND    L.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @CurrentVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        AND EXISTS (SELECT 1
                    FROM   [system].[ScreenLookups] AS L WITH (UPDLOCK, HOLDLOCK)
                    WHERE  L.[Active] = 1
                    AND    L.[Entity] = @Entity
                    AND    L.[Field] = @Field
                    AND    L.[RecordType] = @RecordType
                    AND    L.[ScreenLookupID] <> ISNULL(@ScreenLookupID, 0))
            EXECUTE [system].[RaiseError] 409, 0, N'This field already has a lookup for this record type.';

        IF @Request = 'CREATE'
        BEGIN
            SET @ScreenLookupID = NEXT VALUE FOR [system].[ScreenLookupID];

            INSERT INTO [system].[ScreenLookups]
                ([ScreenLookupID], [Entity], [Field], [RecordType], [TargetEntity], [TargetType], [FilterField],
                 [FilterValue], [LabelSets], [FormID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@ScreenLookupID, @Entity, @Field, @RecordType, @TargetEntity, @TargetType, @FilterField,
                 @FilterValue, @LabelSets, @FormID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[ScreenLookups]
            SET    [Entity]          = @Entity,
                   [Field]           = @Field,
                   [RecordType]      = @RecordType,
                   [TargetEntity]    = @TargetEntity,
                   [TargetType]      = @TargetType,
                   [FilterField]     = @FilterField,
                   [FilterValue]     = @FilterValue,
                   [LabelSets]       = @LabelSets,
                   [FormID]          = @FormID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ScreenLookupID] = @ScreenLookupID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[ScreenLookups]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ScreenLookupID] = @ScreenLookupID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @ScreenLookupID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2601, 2627)
            EXECUTE [system].[RaiseError] 409, 0, N'This field already has a lookup for this record type.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* ============================================================================
   10. Form kaydı: [system].[GetSystemItem] ve [system].[CrudSystem] (074'teki gövde; ScreenPages yerine
       Details.screen, liste tanımı ve bağlantılar).
   ============================================================================ */
CREATE OR ALTER PROCEDURE [system].[GetSystemItem]
(
    @SystemID      int,
    @Language      varchar(3),
    @UserId        int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    SELECT T.[SystemID], T.[Type], T.[Code], T.[Details], T.[Group], T.[Lines], T.[Order], T.[Product], T.[Module],
           T.[Category], T.[Grants], T.[Delete], T.[Method], T.[Upper], T.[Refer], T.[TruvaID], T.[AlterCode],
           T.[Level], T.[Status], CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser, T.[Name] AS NamesJson, T.[Hint] AS HintsJson,
           ISNULL(F.[Entity], '') AS [ScreenEntity], ISNULL(F.[RecordType], 0) AS [ScreenRecordType],
           ISNULL(D.[TypeValue], 0) AS [DefTypeValue], ISNULL(D.[Title], N'') AS [DefTitle],
           ISNULL(D.[KeyField], '') AS [DefKeyField], ISNULL(D.[TypeFilter], '') AS [DefTypeFilter],
           CAST(IIF(D.[HasLanguage] = 1, 1, 0) AS bit) AS [DefHasLanguage],
           CAST(IIF(D.[HasSubTypes] = 1, 1, 0) AS bit) AS [DefHasSubTypes],
           CAST(IIF(D.[ServerOrder] = 1, 1, 0) AS bit) AS [DefServerOrder],
           ISNULL(D.[SideEntity], '') AS [DefSideEntity], ISNULL(D.[SideCaptionID], 0) AS [DefSideCaptionID],
           ISNULL(D.[SideTitle], N'') AS [DefSideTitle], ISNULL(D.[SideTypeField], '') AS [DefSideTypeField],
           ISNULL(D.[SideTypeValue], 0) AS [DefSideTypeValue], ISNULL(D.[SideKeyField], '') AS [DefSideKeyField],
           ISNULL(D.[SideFilterField], '') AS [DefSideFilterField],
           CAST(IIF(D.[SideFlat] = 1, 1, 0) AS bit) AS [DefSideFlat],
           ISNULL(D.[FilterField], '') AS [DefFilterField], ISNULL(D.[FilterCaptionID], 0) AS [DefFilterCaptionID],
           ISNULL(D.[FilterTitle], N'') AS [DefFilterTitle], ISNULL(D.[FilterLabelSet], '') AS [DefFilterLabelSet],
           ISNULL(D.[FilterEntity], '') AS [DefFilterEntity], ISNULL(D.[FilterEntityType], 0) AS [DefFilterEntityType],
           ISNULL(D.[FilterDefault], 0) AS [DefFilterDefault],
           CAST(IIF(D.[FilterApplyToSide] = 1, 1, 0) AS bit) AS [DefFilterApplyToSide],
           ISNULL((SELECT C.[FieldName], C.[Title], C.[Width], C.[CaptionID]
                   FROM   [system].[ScreenColumns] AS C
                   WHERE  C.[ScreenDefID] = D.[ScreenDefID]
                   AND    C.[Active] = 1
                   ORDER BY C.[ColumnOrder]
                   FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]') AS [ColumnsJson],
           ISNULL((SELECT O.[Value], O.[CaptionID], O.[Text]
                   FROM   [system].[ScreenFilterOptions] AS O
                   WHERE  O.[ScreenDefID] = D.[ScreenDefID]
                   AND    O.[Active] = 1
                   ORDER BY O.[OptionOrder]
                   FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]') AS [OptionsJson],
           ISNULL((SELECT L.[Field], L.[RecordType], L.[TargetEntity], L.[TargetType], L.[FilterField],
                          L.[FilterValue], L.[LabelSets]
                   FROM   [system].[ScreenLookups] AS L
                   WHERE  L.[Entity] = F.[Entity]
                   AND    L.[Active] = 1
                   ORDER BY L.[Field], L.[RecordType]
                   FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]') AS [LookupsJson],
           ISNULL((SELECT STRING_AGG(CAST(CONCAT(O.[FormID], N' ', ON1.[TextEN]) AS nvarchar(max)), N', ')
                              WITHIN GROUP (ORDER BY O.[FormID])
                   FROM   [system].[FormScreens]() AS O
                          INNER JOIN [system].[System] AS OS ON OS.[SystemID] = O.[FormID]
                          CROSS APPLY [system].[CaptionTexts](OS.[Name], 'EN') AS ON1
                          CROSS APPLY (SELECT TOP (1) X.[ScreenDefID]
                                       FROM   [system].[ScreenDefs] AS X
                                       WHERE  X.[Active] = 1
                                       AND    X.[Entity] = O.[Entity]
                                       AND    X.[TypeValue] IN (O.[RecordType], 0)
                                       ORDER BY X.[TypeValue] DESC) AS R
                   WHERE  R.[ScreenDefID] = D.[ScreenDefID]
                   AND    O.[FormID] <> T.[SystemID]), N'') AS [ScreenSharedBy],
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [system].[System] AS T
    -- Form kaydının ekranı (Details.screen) ve açtığı liste tanımı: türün kendi tanımı, yoksa tablonun temel tanımı.
    OUTER APPLY (SELECT X.[Entity], X.[RecordType]
                 FROM   [system].[FormScreens]() AS X
                 WHERE  X.[FormID] = T.[SystemID]) AS F
    OUTER APPLY (SELECT TOP (1) X.*
                 FROM   [system].[ScreenDefs] AS X
                 WHERE  X.[Active] = 1
                 AND    X.[Entity] = F.[Entity]
                 AND    X.[TypeValue] IN (F.[RecordType], 0)
                 ORDER BY X.[TypeValue] DESC) AS D
    CROSS APPLY [system].[CaptionTexts](T.[Name], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[Hint], @Language) AS H
    WHERE  T.[SystemID] = @SystemID
    AND    T.[Active] = 1
    AND    (@IsSuper = 1 OR NOT (T.[Type] = 1021 AND T.[SystemID] = @SuperProfile));
END
GO
CREATE OR ALTER PROCEDURE [system].[CrudSystem]
(
    @SystemID      int,
    @Language      varchar(3),
    @NameEN        nvarchar(max),
    @NameTR        nvarchar(max),
    @NameUser      nvarchar(max),
    @HintEN        nvarchar(max),
    @HintTR        nvarchar(max),
    @HintUser      nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson     nvarchar(max) = NULL,
    @HintsJson     nvarchar(max) = NULL,
    @Type          int,
    @Code          nvarchar(10),
    @Details       varchar(4000),
    @Group         smallint,
    @Lines         smallint,
    @Order         smallint,
    @Product       int,
    @Module        int,
    @Category      int,
    @Grants        int,
    @Delete        int,
    @Method        int,
    @Upper         int,
    @Refer         int,
    @TruvaID       int,
    @AlterCode     varchar(40),
    @Level         tinyint,
    @Status        tinyint,
    @IsDefault     tinyint,
    @IsSpecial     tinyint,
    @IconID        int,
    -- Form kaydının açtığı ekran (Details.screen; yalnızca Type 1013). NULL = dokunulmaz, '' = kaldırılır.
    @ScreenEntity     varchar(50)   = NULL,
    @ScreenRecordType int           = NULL,
    -- Ekranın liste tanımı (SaveScreenDef JSON'u; Entity ekrandan alınır) ve tablonun arama bağlantıları
    -- (SaveScreenLookups listesi). NULL / '' = dokunulmaz. Yalnızca Type 1013 ve ekran tablosu doluysa.
    @ScreenDefJson    nvarchar(max) = NULL,
    @LookupsJson      nvarchar(max) = NULL,
    @UserId        int,
    @UserTerminal  nvarchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @NameJson   nvarchar(max);
    DECLARE @HintJson   nvarchar(max);
    DECLARE @Found      bit = 0;
    DECLARE @RowType    int;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @OldDetails varchar(4000);
    DECLARE @OldEntity  varchar(50)  = '';
    DECLARE @OldType    int          = 0;
    DECLARE @OldSource  varchar(50)  = '';
    DECLARE @NewEntity  varchar(50)  = '';
    DECLARE @NewType    int          = 0;
    DECLARE @NewSource  varchar(50)  = '';
    DECLARE @DefJson    nvarchar(max);
    DECLARE @DefID      int;

    SET @Language = UPPER(@Language);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE' AND NULLIF(LTRIM(RTRIM(@NameEN)), N'') IS NULL
            EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';

        SET @NameEN = LTRIM(RTRIM(ISNULL(@NameEN, N'')));
        SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));
        SET @ScreenDefJson = NULLIF(LTRIM(RTRIM(@ScreenDefJson)), N'');
        SET @LookupsJson   = NULLIF(LTRIM(RTRIM(@LookupsJson)), N'');

        IF @ScreenDefJson IS NOT NULL AND (ISJSON(@ScreenDefJson) = 0 OR LEFT(@ScreenDefJson, 1) <> N'{')
            EXECUTE [system].[RaiseError] 400, 0, N'The screen definition is not valid.';

        IF @LookupsJson IS NOT NULL AND (ISJSON(@LookupsJson) = 0 OR LEFT(@LookupsJson, 1) <> N'[')
            EXECUTE [system].[RaiseError] 400, 0, N'The lookup list is not valid.';

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = T.[Type],
                   @NameJson = T.[Name],
                   @HintJson = T.[Hint],
                   @OldDetails = T.[Details]
            FROM   [system].[System] AS T WITH (UPDLOCK, ROWLOCK)
            WHERE  T.[SystemID] = @SystemID
            AND    T.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@Type, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @Type = @RowType;
        END;

        -- Tam yetkili profil kaydı, tam yetkili olmayan için yoktur.
        IF @Request IN ('UPDATE', 'DELETE') AND @Type = 1021 AND @SystemID = [system].[SuperProfileID]()
        AND [system].[IsSuperUser](@UserId) = 0
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('System', @Type);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Dil detayları formundan gelen diğer dillerin metinleri tek seferde işlenir. Ardından
            -- İngilizce ve Türkçe (ve kullanıcının dili) formdaki kendi alanlarından yazılır: onlar önceliklidir.
            IF @NamesJson IS NOT NULL
                SET @NameJson = [system].[MergeCaptionTexts](@NameJson, @NamesJson);
            IF @HintsJson IS NOT NULL
                SET @HintJson = [system].[MergeCaptionTexts](@HintJson, @HintsJson);

            SET @NameJson = [system].[SetCaptionText](@NameJson, 'EN', @NameEN);
            SET @NameJson = [system].[SetCaptionText](@NameJson, 'TR', @NameTR);
            SET @HintJson = [system].[SetCaptionText](@HintJson, 'EN', @HintEN);
            SET @HintJson = [system].[SetCaptionText](@HintJson, 'TR', @HintTR);

            IF @Language NOT IN ('EN', 'TR')
            BEGIN
                SET @NameJson = [system].[SetCaptionText](@NameJson, @Language, @NameUser);
                SET @HintJson = [system].[SetCaptionText](@HintJson, @Language, @HintUser);
            END;
        END;

        -- Form kaydı (Type 1013): Details bir JSON nesnesidir (ya da boş); ekran Details.screen'dedir
        -- ({"source": "cores", "entity": "...", "type": n}). Ekranı, liste tanımını ya da bağlantıları değiştirmek
        -- yalnızca tam yetkili profile açıktır (073 kuralı); değişmeyen ekran yetki istemez.
        IF @Type = 1013 AND @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Güncellemede NULL Details: kayıttaki değer kalır.
            SET @Details = LTRIM(RTRIM(ISNULL(IIF(@Request = 'UPDATE', ISNULL(@Details, @OldDetails), @Details), '')));

            IF @Details <> '' AND (ISJSON(@Details) = 0 OR LEFT(@Details, 1) <> '{')
                EXECUTE [system].[RaiseError] 400, 0, N'The details of a form must be a JSON object.';

            IF ISJSON(@OldDetails) = 1
                SELECT @OldEntity = ISNULL(JSON_VALUE(@OldDetails, '$.screen.entity'), ''),
                       @OldType   = ISNULL(TRY_CAST(JSON_VALUE(@OldDetails, '$.screen.type') AS int), 0),
                       @OldSource = ISNULL(JSON_VALUE(@OldDetails, '$.screen.source'), '');

            IF @ScreenEntity IS NOT NULL
            BEGIN
                SELECT @ScreenEntity     = LOWER(LTRIM(RTRIM(@ScreenEntity))),
                       @ScreenRecordType = IIF(LTRIM(RTRIM(@ScreenEntity)) = '', 0, ISNULL(@ScreenRecordType, 0));

                IF @ScreenRecordType < 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The record type cannot be negative.';

                IF @ScreenEntity = ''
                    SET @Details = JSON_MODIFY(IIF(@Details = '', '{}', @Details), '$.screen', NULL);
                ELSE
                    SET @Details = JSON_MODIFY(IIF(@Details = '', '{}', @Details), '$.screen',
                                       JSON_QUERY((SELECT ISNULL(NULLIF(JSON_VALUE(IIF(@Details = '', '{}', @Details),
                                                                                   '$.screen.source'), ''), 'cores') AS [source],
                                                          @ScreenEntity AS [entity], @ScreenRecordType AS [type]
                                                   FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)));

                IF REPLACE(@Details, ' ', '') = '{}'
                    SET @Details = '';
            END;

            IF @Details <> ''
                SELECT @NewEntity = ISNULL(JSON_VALUE(@Details, '$.screen.entity'), ''),
                       @NewType   = ISNULL(TRY_CAST(JSON_VALUE(@Details, '$.screen.type') AS int), 0),
                       @NewSource = ISNULL(JSON_VALUE(@Details, '$.screen.source'), '');

            -- Ekranın tablosu değiştiyse formdaki tanım ve bağlantılar eski tablonundur: yazılmaz.
            IF @NewEntity = '' OR (@Request = 'UPDATE' AND @NewEntity <> @OldEntity)
                SELECT @ScreenDefJson = NULL, @LookupsJson = NULL;

            IF (@NewEntity <> @OldEntity OR @NewType <> @OldType OR @NewSource <> @OldSource
                OR @ScreenDefJson IS NOT NULL OR @LookupsJson IS NOT NULL)
            AND [system].[IsSuperUser](@UserId) = 0
                EXECUTE [system].[RaiseError] 403, 0, N'Only the full-authority profile can change the screen of a form.';
        END
        ELSE
            SELECT @ScreenDefJson = NULL, @LookupsJson = NULL;

        IF @Request = 'CREATE'
        BEGIN
            SET @SystemID = NEXT VALUE FOR [system].[SystemID];

            INSERT INTO [system].[System]
                ([SystemID], [Name], [Hint], [Type], [Code], [Details], [Group], [Lines], [Order], [Product], [Module],
                 [Category], [Grants], [Delete], [Method], [Upper], [Refer], [TruvaID], [AlterCode], [Level], [Status],
                 [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@SystemID, @NameJson, @HintJson, @Type, @Code, @Details, @Group, @Lines, @Order, @Product, @Module,
                 @Category, @Grants, @Delete, @Method, @Upper, @Refer, @TruvaID, @AlterCode, @Level, @Status,
                 @IsDefault, @IsSpecial, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[System]
            SET    [Name]            = @NameJson,
                   [Hint]            = @HintJson,
                   [Type]            = @Type,
                   [Code]            = @Code,
                   [Details]         = @Details,
                   [Group]           = @Group,
                   [Lines]           = @Lines,
                   [Order]           = @Order,
                   [Product]         = @Product,
                   [Module]          = @Module,
                   [Category]        = @Category,
                   [Grants]          = @Grants,
                   [Delete]          = @Delete,
                   [Method]          = @Method,
                   [Upper]           = @Upper,
                   [Refer]           = @Refer,
                   [TruvaID]         = @TruvaID,
                   [AlterCode]       = @AlterCode,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [SystemID] = @SystemID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[System]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [SystemID] = @SystemID
            AND    [Active] = 1;
        END;

        -- Ekranın liste tanımı ve tablonun arama bağlantıları (Sql\075). Tanım yoksa ve anahtar alan boşsa yazılmaz:
        -- kendi ekranı olan tablolar liste tanımı istemez. Yeni tanımın / bağlantının sahibi bu formdur.
        IF @ScreenDefJson IS NOT NULL
        BEGIN
            SET @DefJson = JSON_MODIFY(JSON_MODIFY(@ScreenDefJson, '$.ScreenDefID', NULL), '$.Entity', @NewEntity);
            SET @DefJson = JSON_MODIFY(@DefJson, '$.FormID', NULL);

            EXECUTE [system].[SaveScreenDef] @DefJson        = @DefJson,
                                             @DefaultFormID  = @SystemID,
                                             @SkipIncomplete = 1,
                                             @UserId         = @UserId,
                                             @UserTerminal   = @UserTerminal,
                                             @ScreenDefID    = @DefID OUTPUT;
        END;

        IF @LookupsJson IS NOT NULL
            EXECUTE [system].[SaveScreenLookups] @Entity       = @NewEntity,
                                                 @LookupsJson  = @LookupsJson,
                                                 @FormID       = @SystemID,
                                                 @UserId       = @UserId,
                                                 @UserTerminal = @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @SystemID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

        -- 2601 / 2627: aynı anda iki oturum aynı liste tanımını ya da bağlantıyı ekledi.
        IF ERROR_NUMBER() IN (2601, 2627)
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* Screen Lookups ekranı: FormID alanı form kayıtlarından seçilir; listede de görünür. */
INSERT INTO [system].[ScreenLookups] ([Entity], [Field], [RecordType], [TargetEntity], [TargetType], [FormID])
SELECT 'screenlookups', 'FormID', 0, 'system', 1013, D.[FormID]
FROM   [system].[ScreenDefs] AS D
WHERE  D.[Entity] = 'screenlookups' AND D.[TypeValue] = 0 AND D.[Active] = 1
AND    NOT EXISTS (SELECT 1 FROM [system].[ScreenLookups] AS L
                   WHERE L.[Entity] = 'screenlookups' AND L.[Field] = 'FormID' AND L.[RecordType] = 0 AND L.[Active] = 1);

INSERT INTO [system].[ScreenColumns] ([ScreenDefID], [ColumnOrder], [FieldName], [Title], [Width], [CaptionID], [FormID])
SELECT D.[ScreenDefID], ISNULL(MAX(C.[ColumnOrder]), 0) + 1, 'FormID', N'Form ID', 80, 12540, D.[FormID]
FROM   [system].[ScreenDefs] AS D
       LEFT JOIN [system].[ScreenColumns] AS C ON C.[ScreenDefID] = D.[ScreenDefID] AND C.[Active] = 1
WHERE  D.[Entity] = 'screenlookups' AND D.[TypeValue] = 0 AND D.[Active] = 1
AND    NOT EXISTS (SELECT 1 FROM [system].[ScreenColumns] AS X
                   WHERE X.[ScreenDefID] = D.[ScreenDefID] AND X.[FieldName] = 'FormID' AND X.[Active] = 1)
GROUP BY D.[ScreenDefID], D.[FormID];
GO

/* Kontrol: satır sayıları ve form kayıtlarındaki ekranlar (taşıma öncesi aktif ScreenPages: 122, Screen Pages ekranının
   kendi satırı hariç 121). FormID'si 0 kalan satırlar: hiçbir formun açmadığı tanımlar / tablolar. */
SELECT (SELECT COUNT(*) FROM [system].[FormScreens]())                                       AS [FormScreens],
       (SELECT COUNT(*) FROM [system].[ScreenDefs] WHERE [Active] = 1)                         AS [Defs],
       (SELECT COUNT(*) FROM [system].[ScreenDefs] WHERE [Active] = 1 AND [FormID] = 0)        AS [DefsNoForm],
       (SELECT COUNT(*) FROM [system].[ScreenColumns] WHERE [Active] = 1)                      AS [Columns],
       (SELECT COUNT(*) FROM [system].[ScreenFilterOptions] WHERE [Active] = 1)                AS [Options],
       (SELECT COUNT(*) FROM [system].[ScreenLookups] WHERE [Active] = 1)                      AS [Lookups],
       (SELECT COUNT(*) FROM [system].[ScreenLookups] WHERE [Active] = 1 AND [FormID] = 0)     AS [LookupsNoForm];
GO
