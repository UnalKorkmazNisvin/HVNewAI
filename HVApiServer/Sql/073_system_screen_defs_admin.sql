/* ============================================================================
   HappyVerse - Ekran tanımlarının düzenleme ekranları (Ö3 devamı, 14.12.2026)
   Bir kez çalışır (numaralı script). Önce 072 çalışmış olmalıdır.

   Neden: genel entity uçları (v1/entities) kaydı tek bir tamsayı numarayla okur ve yazar; 072'deki tabloların
   anahtarları bileşikti (Entity + TypeValue gibi). Bu script beş tabloyu tamsayı anahtarlı olarak yeniden kurar,
   içeriği aynen taşır (değişiklik geçmişi, yani *History tablolarındaki 072 sonrası satırlar taşınmaz; tablolar
   072'den beri yalnızca ilk içeriği taşıyordu), [system].[GetScreenDefs] yordamının çıktısını değiştirmez ve
   düzenleme ekranlarının yordamlarını ekler:
     ScreenDefs          : ScreenDefID (sequence). (Entity, TypeValue) aktif kayıtlar arasında tekil.
     ScreenColumns       : ScreenColumnID; ScreenDefID'ye bağlı, (ScreenDefID, ColumnOrder) aktifler arasında tekil.
     ScreenFilterOptions : ScreenFilterOptionID; ScreenDefID'ye bağlı, (ScreenDefID, OptionOrder) tekil.
     ScreenPages         : ScreenPageID; FormID aktif kayıtlar arasında tekil.
     ScreenLookups       : ScreenLookupID; (Entity, Field, RecordType) aktif kayıtlar arasında tekil.
   Yordamlar ([system]): GetScreenDefList / GetScreenDefItem / CrudScreenDefs (sütunlar ve seçim kutusu
   seçenekleri @ColumnsJson / @OptionsJson ile birlikte yazılır), GetScreenPageList / GetScreenPageItem /
   CrudScreenPages, GetScreenLookupList / GetScreenLookupItem / CrudScreenLookups.
   Yetki: okuma yetki istemez (tanımlar her oturum için aynıdır, GetScreenDefs gibi). Yazma yalnızca tam yetkili
   profile açıktır: [system].[RequireGrant] @UserId, 0, ... (form numarası 0 = tam yetkili profil dışında kapalı;
   kullanıcı kararı 14.12.2026).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

/* 1. 072 tablolarını (bileşik anahtarlı) *_072 adıyla kenara al. Tekrar çalıştırılırsa bir şey yapmaz. */
IF OBJECT_ID(N'[system].[ScreenDefs]', N'U') IS NOT NULL
AND COL_LENGTH(N'[system].[ScreenDefs]', N'ScreenDefID') IS NULL
BEGIN
    ALTER TABLE [system].[ScreenColumns]       SET (SYSTEM_VERSIONING = OFF);
    ALTER TABLE [system].[ScreenFilterOptions] SET (SYSTEM_VERSIONING = OFF);
    ALTER TABLE [system].[ScreenDefs]          SET (SYSTEM_VERSIONING = OFF);
    ALTER TABLE [system].[ScreenPages]         SET (SYSTEM_VERSIONING = OFF);
    ALTER TABLE [system].[ScreenLookups]       SET (SYSTEM_VERSIONING = OFF);

    EXECUTE sp_rename N'[system].[FK_system_ScreenColumns_ScreenDefs]', N'FK_system_ScreenColumns_072', N'OBJECT';
    EXECUTE sp_rename N'[system].[FK_system_ScreenFilterOptions_ScreenDefs]', N'FK_system_ScreenFilterOptions_072', N'OBJECT';
    EXECUTE sp_rename N'[system].[PK_system_ScreenColumns]', N'PK_system_ScreenColumns_072', N'OBJECT';
    EXECUTE sp_rename N'[system].[PK_system_ScreenFilterOptions]', N'PK_system_ScreenFilterOptions_072', N'OBJECT';
    EXECUTE sp_rename N'[system].[PK_system_ScreenDefs]', N'PK_system_ScreenDefs_072', N'OBJECT';
    EXECUTE sp_rename N'[system].[PK_system_ScreenPages]', N'PK_system_ScreenPages_072', N'OBJECT';
    EXECUTE sp_rename N'[system].[PK_system_ScreenLookups]', N'PK_system_ScreenLookups_072', N'OBJECT';

    EXECUTE sp_rename N'[system].[ScreenColumns]', N'ScreenColumns_072';
    EXECUTE sp_rename N'[system].[ScreenColumnsHistory]', N'ScreenColumnsHistory_072';
    EXECUTE sp_rename N'[system].[ScreenFilterOptions]', N'ScreenFilterOptions_072';
    EXECUTE sp_rename N'[system].[ScreenFilterOptionsHistory]', N'ScreenFilterOptionsHistory_072';
    EXECUTE sp_rename N'[system].[ScreenDefs]', N'ScreenDefs_072';
    EXECUTE sp_rename N'[system].[ScreenDefsHistory]', N'ScreenDefsHistory_072';
    EXECUTE sp_rename N'[system].[ScreenPages]', N'ScreenPages_072';
    EXECUTE sp_rename N'[system].[ScreenPagesHistory]', N'ScreenPagesHistory_072';
    EXECUTE sp_rename N'[system].[ScreenLookups]', N'ScreenLookups_072';
    EXECUTE sp_rename N'[system].[ScreenLookupsHistory]', N'ScreenLookupsHistory_072';
END;
GO

/* 2. Numaralar */
IF OBJECT_ID(N'[system].[ScreenDefID]', N'SO') IS NULL
    CREATE SEQUENCE [system].[ScreenDefID] AS int START WITH 1 INCREMENT BY 1;
IF OBJECT_ID(N'[system].[ScreenColumnID]', N'SO') IS NULL
    CREATE SEQUENCE [system].[ScreenColumnID] AS int START WITH 1 INCREMENT BY 1;
IF OBJECT_ID(N'[system].[ScreenFilterOptionID]', N'SO') IS NULL
    CREATE SEQUENCE [system].[ScreenFilterOptionID] AS int START WITH 1 INCREMENT BY 1;
IF OBJECT_ID(N'[system].[ScreenPageID]', N'SO') IS NULL
    CREATE SEQUENCE [system].[ScreenPageID] AS int START WITH 1 INCREMENT BY 1;
IF OBJECT_ID(N'[system].[ScreenLookupID]', N'SO') IS NULL
    CREATE SEQUENCE [system].[ScreenLookupID] AS int START WITH 1 INCREMENT BY 1;
GO

/* 3. Yeni tablolar (kolonlar 072'dekiyle aynı; anahtar tamsayı, eski anahtar aktifler arasında tekil indeks). */
IF OBJECT_ID(N'[system].[ScreenDefs]', N'U') IS NULL
    CREATE TABLE [system].[ScreenDefs]
    (
        [ScreenDefID]      int            NOT NULL CONSTRAINT [DF_system_ScreenDefs_ID]
                                                   DEFAULT (NEXT VALUE FOR [system].[ScreenDefID]),
        [Entity]           varchar(50)    NOT NULL,
        [TypeValue]        int            NOT NULL DEFAULT ((0)),
        [Title]            nvarchar(100)  NOT NULL DEFAULT (''),
        [FormID]           int            NOT NULL DEFAULT ((0)),
        [KeyField]         varchar(50)    NOT NULL DEFAULT (''),
        [TypeFilter]       varchar(50)    NOT NULL DEFAULT (''),
        [HasLanguage]      tinyint        NOT NULL DEFAULT ((0)),
        [HasSubTypes]      tinyint        NOT NULL DEFAULT ((0)),
        [ServerOrder]      tinyint        NOT NULL DEFAULT ((0)),
        [SideEntity]       varchar(50)    NOT NULL DEFAULT (''),
        [SideCaptionID]    int            NOT NULL DEFAULT ((0)),
        [SideTitle]        nvarchar(100)  NOT NULL DEFAULT (''),
        [SideTypeField]    varchar(50)    NOT NULL DEFAULT (''),
        [SideTypeValue]    int            NOT NULL DEFAULT ((0)),
        [SideKeyField]     varchar(50)    NOT NULL DEFAULT (''),
        [SideFilterField]  varchar(50)    NOT NULL DEFAULT (''),
        [SideFlat]         tinyint        NOT NULL DEFAULT ((0)),
        [FilterField]      varchar(50)    NOT NULL DEFAULT (''),
        [FilterCaptionID]  int            NOT NULL DEFAULT ((0)),
        [FilterTitle]      nvarchar(100)  NOT NULL DEFAULT (''),
        [FilterLabelSet]   varchar(50)    NOT NULL DEFAULT (''),
        [FilterEntity]     varchar(50)    NOT NULL DEFAULT (''),
        [FilterEntityType] int            NOT NULL DEFAULT ((0)),
        [FilterDefault]    int            NOT NULL DEFAULT ((0)),
        [FilterApplyToSide]tinyint        NOT NULL DEFAULT ((0)),
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_system_ScreenDefs] PRIMARY KEY CLUSTERED ([ScreenDefID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[ScreenDefsHistory]));
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[system].[ScreenDefs]') AND [name] = N'UX_ScreenDefs_Entity')
    CREATE UNIQUE NONCLUSTERED INDEX [UX_ScreenDefs_Entity]
        ON [system].[ScreenDefs] ([Entity], [TypeValue]) WHERE [Active] = 1;
GO

IF OBJECT_ID(N'[system].[ScreenColumns]', N'U') IS NULL
    CREATE TABLE [system].[ScreenColumns]
    (
        [ScreenColumnID]   int            NOT NULL CONSTRAINT [DF_system_ScreenColumns_ID]
                                                   DEFAULT (NEXT VALUE FOR [system].[ScreenColumnID]),
        [ScreenDefID]      int            NOT NULL,
        [ColumnOrder]      smallint       NOT NULL,
        [FieldName]        varchar(50)    NOT NULL,
        [Title]            nvarchar(100)  NOT NULL DEFAULT (''),
        [Width]            smallint       NOT NULL DEFAULT ((0)),
        [CaptionID]        int            NOT NULL DEFAULT ((0)),
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_system_ScreenColumns] PRIMARY KEY CLUSTERED ([ScreenColumnID]),
        CONSTRAINT [FK_system_ScreenColumns_ScreenDefs] FOREIGN KEY ([ScreenDefID])
            REFERENCES [system].[ScreenDefs] ([ScreenDefID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[ScreenColumnsHistory]));
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[system].[ScreenColumns]') AND [name] = N'UX_ScreenColumns_Order')
    CREATE UNIQUE NONCLUSTERED INDEX [UX_ScreenColumns_Order]
        ON [system].[ScreenColumns] ([ScreenDefID], [ColumnOrder]) WHERE [Active] = 1;
GO

IF OBJECT_ID(N'[system].[ScreenFilterOptions]', N'U') IS NULL
    CREATE TABLE [system].[ScreenFilterOptions]
    (
        [ScreenFilterOptionID] int        NOT NULL CONSTRAINT [DF_system_ScreenFilterOptions_ID]
                                                   DEFAULT (NEXT VALUE FOR [system].[ScreenFilterOptionID]),
        [ScreenDefID]      int            NOT NULL,
        [OptionOrder]      smallint       NOT NULL,
        [Value]            int            NOT NULL,
        [CaptionID]        int            NOT NULL DEFAULT ((0)),
        [Text]             nvarchar(100)  NOT NULL DEFAULT (''),
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_system_ScreenFilterOptions] PRIMARY KEY CLUSTERED ([ScreenFilterOptionID]),
        CONSTRAINT [FK_system_ScreenFilterOptions_ScreenDefs] FOREIGN KEY ([ScreenDefID])
            REFERENCES [system].[ScreenDefs] ([ScreenDefID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[ScreenFilterOptionsHistory]));
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[system].[ScreenFilterOptions]') AND [name] = N'UX_ScreenFilterOptions_Order')
    CREATE UNIQUE NONCLUSTERED INDEX [UX_ScreenFilterOptions_Order]
        ON [system].[ScreenFilterOptions] ([ScreenDefID], [OptionOrder]) WHERE [Active] = 1;
GO

IF OBJECT_ID(N'[system].[ScreenPages]', N'U') IS NULL
    CREATE TABLE [system].[ScreenPages]
    (
        [ScreenPageID]     int            NOT NULL CONSTRAINT [DF_system_ScreenPages_ID]
                                                   DEFAULT (NEXT VALUE FOR [system].[ScreenPageID]),
        [FormID]           int            NOT NULL,
        [Entity]           varchar(50)    NOT NULL,
        [RecordType]       int            NOT NULL DEFAULT ((0)),
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_system_ScreenPages] PRIMARY KEY CLUSTERED ([ScreenPageID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[ScreenPagesHistory]));
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[system].[ScreenPages]') AND [name] = N'UX_ScreenPages_FormID')
    CREATE UNIQUE NONCLUSTERED INDEX [UX_ScreenPages_FormID]
        ON [system].[ScreenPages] ([FormID]) WHERE [Active] = 1;
GO

IF OBJECT_ID(N'[system].[ScreenLookups]', N'U') IS NULL
    CREATE TABLE [system].[ScreenLookups]
    (
        [ScreenLookupID]   int            NOT NULL CONSTRAINT [DF_system_ScreenLookups_ID]
                                                   DEFAULT (NEXT VALUE FOR [system].[ScreenLookupID]),
        [Entity]           varchar(50)    NOT NULL,
        [Field]            varchar(50)    NOT NULL,
        [RecordType]       int            NOT NULL DEFAULT ((0)),
        [TargetEntity]     varchar(50)    NOT NULL DEFAULT (''),
        [TargetType]       int            NOT NULL DEFAULT ((0)),
        [FilterField]      varchar(50)    NOT NULL DEFAULT (''),
        [FilterValue]      int            NOT NULL DEFAULT ((0)),
        [LabelSets]        varchar(200)   NOT NULL DEFAULT (''),
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [Version]          rowversion     NOT NULL,
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_system_ScreenLookups] PRIMARY KEY CLUSTERED ([ScreenLookupID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [system].[ScreenLookupsHistory]));
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[system].[ScreenLookups]') AND [name] = N'UX_ScreenLookups_Field')
    CREATE UNIQUE NONCLUSTERED INDEX [UX_ScreenLookups_Field]
        ON [system].[ScreenLookups] ([Entity], [Field], [RecordType]) WHERE [Active] = 1;
GO

/* 4. İçeriği taşı (yeni tablolar boşsa). Tek transaction: yarım kalırsa hiçbir satır yazılmaz. */
IF OBJECT_ID(N'[system].[ScreenDefs_072]', N'U') IS NOT NULL
AND NOT EXISTS (SELECT 1 FROM [system].[ScreenDefs])
BEGIN
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;

    INSERT INTO [system].[ScreenDefs]
        ([ScreenDefID], [Entity], [TypeValue], [Title], [FormID], [KeyField], [TypeFilter], [HasLanguage],
         [HasSubTypes], [ServerOrder], [SideEntity], [SideCaptionID], [SideTitle], [SideTypeField], [SideTypeValue],
         [SideKeyField], [SideFilterField], [SideFlat], [FilterField], [FilterCaptionID], [FilterTitle],
         [FilterLabelSet], [FilterEntity], [FilterEntityType], [FilterDefault], [FilterApplyToSide], [Active],
         [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal], [UpdatedAt])
    SELECT NEXT VALUE FOR [system].[ScreenDefID] OVER (ORDER BY O.[Entity], O.[TypeValue]),
           O.[Entity], O.[TypeValue], O.[Title], O.[FormID], O.[KeyField], O.[TypeFilter], O.[HasLanguage],
           O.[HasSubTypes], O.[ServerOrder], O.[SideEntity], O.[SideCaptionID], O.[SideTitle], O.[SideTypeField],
           O.[SideTypeValue], O.[SideKeyField], O.[SideFilterField], O.[SideFlat], O.[FilterField],
           O.[FilterCaptionID], O.[FilterTitle], O.[FilterLabelSet], O.[FilterEntity], O.[FilterEntityType],
           O.[FilterDefault], O.[FilterApplyToSide], O.[Active], O.[CreatedBy], O.[CreatedTerminal], O.[CreatedAt],
           O.[UpdatedBy], O.[UpdatedTerminal], O.[UpdatedAt]
    FROM   [system].[ScreenDefs_072] AS O;

    INSERT INTO [system].[ScreenColumns]
        ([ScreenDefID], [ColumnOrder], [FieldName], [Title], [Width], [CaptionID], [Active], [CreatedBy],
         [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal], [UpdatedAt])
    SELECT D.[ScreenDefID], O.[ColumnOrder], O.[FieldName], O.[Title], O.[Width], O.[CaptionID], O.[Active],
           O.[CreatedBy], O.[CreatedTerminal], O.[CreatedAt], O.[UpdatedBy], O.[UpdatedTerminal], O.[UpdatedAt]
    FROM   [system].[ScreenColumns_072] AS O
           INNER JOIN [system].[ScreenDefs] AS D
                   ON D.[Entity] = O.[Entity] AND D.[TypeValue] = O.[TypeValue]
    ORDER BY D.[ScreenDefID], O.[ColumnOrder];

    INSERT INTO [system].[ScreenFilterOptions]
        ([ScreenDefID], [OptionOrder], [Value], [CaptionID], [Text], [Active], [CreatedBy], [CreatedTerminal],
         [CreatedAt], [UpdatedBy], [UpdatedTerminal], [UpdatedAt])
    SELECT D.[ScreenDefID], O.[OptionOrder], O.[Value], O.[CaptionID], O.[Text], O.[Active], O.[CreatedBy],
           O.[CreatedTerminal], O.[CreatedAt], O.[UpdatedBy], O.[UpdatedTerminal], O.[UpdatedAt]
    FROM   [system].[ScreenFilterOptions_072] AS O
           INNER JOIN [system].[ScreenDefs] AS D
                   ON D.[Entity] = O.[Entity] AND D.[TypeValue] = O.[TypeValue]
    ORDER BY D.[ScreenDefID], O.[OptionOrder];

    INSERT INTO [system].[ScreenPages]
        ([FormID], [Entity], [RecordType], [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy],
         [UpdatedTerminal], [UpdatedAt])
    SELECT O.[FormID], O.[Entity], O.[RecordType], O.[Active], O.[CreatedBy], O.[CreatedTerminal], O.[CreatedAt],
           O.[UpdatedBy], O.[UpdatedTerminal], O.[UpdatedAt]
    FROM   [system].[ScreenPages_072] AS O
    ORDER BY O.[FormID];

    INSERT INTO [system].[ScreenLookups]
        ([Entity], [Field], [RecordType], [TargetEntity], [TargetType], [FilterField], [FilterValue], [LabelSets],
         [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal], [UpdatedAt])
    SELECT O.[Entity], O.[Field], O.[RecordType], O.[TargetEntity], O.[TargetType], O.[FilterField],
           O.[FilterValue], O.[LabelSets], O.[Active], O.[CreatedBy], O.[CreatedTerminal], O.[CreatedAt],
           O.[UpdatedBy], O.[UpdatedTerminal], O.[UpdatedAt]
    FROM   [system].[ScreenLookups_072] AS O
    ORDER BY O.[Entity], O.[Field], O.[RecordType];

    COMMIT TRANSACTION;
END;
GO

/* 5. Satır sayıları tutuyorsa eski tabloları kaldır; tutmuyorsa script durur (eski tablolar yerinde kalır). */
IF OBJECT_ID(N'[system].[ScreenDefs_072]', N'U') IS NOT NULL
BEGIN
    IF (SELECT COUNT(*) FROM [system].[ScreenDefs]) <> (SELECT COUNT(*) FROM [system].[ScreenDefs_072])
    OR (SELECT COUNT(*) FROM [system].[ScreenColumns]) <> (SELECT COUNT(*) FROM [system].[ScreenColumns_072])
    OR (SELECT COUNT(*) FROM [system].[ScreenFilterOptions]) <> (SELECT COUNT(*) FROM [system].[ScreenFilterOptions_072])
    OR (SELECT COUNT(*) FROM [system].[ScreenPages]) <> (SELECT COUNT(*) FROM [system].[ScreenPages_072])
    OR (SELECT COUNT(*) FROM [system].[ScreenLookups]) <> (SELECT COUNT(*) FROM [system].[ScreenLookups_072])
        THROW 50000, N'073: row counts differ after the copy; the *_072 tables were kept. Check before re-running.', 1;

    DROP TABLE [system].[ScreenColumns_072];
    DROP TABLE [system].[ScreenColumnsHistory_072];
    DROP TABLE [system].[ScreenFilterOptions_072];
    DROP TABLE [system].[ScreenFilterOptionsHistory_072];
    DROP TABLE [system].[ScreenDefs_072];
    DROP TABLE [system].[ScreenDefsHistory_072];
    DROP TABLE [system].[ScreenPages_072];
    DROP TABLE [system].[ScreenPagesHistory_072];
    DROP TABLE [system].[ScreenLookups_072];
    DROP TABLE [system].[ScreenLookupsHistory_072];
END;
GO

/* 6. İstemcinin okuduğu yordam: çıktı 072'dekiyle aynı (sütun ve seçenekler artık ScreenDefID ile bağlı). */
CREATE OR ALTER PROCEDURE [system].[GetScreenDefs]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT P.[FormID], P.[Entity], P.[RecordType]
    FROM   [system].[ScreenPages] AS P
    WHERE  P.[Active] = 1
    ORDER BY P.[FormID];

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

/* ============================================================================
   Screens (liste ekranı tanımları)
   ============================================================================ */

/* Liste: aktif tanımlar. @Entity verilirse yalnızca o tablo. ColumnCount / OptionCount: aktif sütun / seçenek
   sayısı; PageCount: tabloyu açan ekran listesi satırı (ScreenPages) sayısı. */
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
           LEFT JOIN (SELECT X.[Entity], X.[RecordType], COUNT(*) AS [PageCount]
                      FROM   [system].[ScreenPages] AS X
                      WHERE  X.[Active] = 1
                      GROUP BY X.[Entity], X.[RecordType]) AS P
                  ON P.[Entity] = D.[Entity] AND P.[RecordType] = D.[TypeValue]
    WHERE  D.[Active] = 1
    AND    (ISNULL(@Entity, '') = '' OR D.[Entity] = @Entity)
    ORDER BY D.[Entity], D.[TypeValue]
    OPTION (RECOMPILE);
END
GO

/* Tek tanım. ColumnsJson: [{"FieldName","Title","Width","CaptionID"}, ...] (ColumnOrder sırasıyla),
   OptionsJson: [{"Value","CaptionID","Text"}, ...] (OptionOrder sırasıyla). Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [system].[GetScreenDefItem]
(
    @UserId      int,
    @ScreenDefID int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT D.[ScreenDefID], D.[Entity], D.[TypeValue], D.[Title], D.[FormID], D.[KeyField], D.[TypeFilter],
           CAST(IIF(D.[HasLanguage] = 1, 1, 0) AS bit) AS [HasLanguage],
           CAST(IIF(D.[HasSubTypes] = 1, 1, 0) AS bit) AS [HasSubTypes],
           CAST(IIF(D.[ServerOrder] = 1, 1, 0) AS bit) AS [ServerOrder],
           D.[SideEntity], D.[SideCaptionID], D.[SideTitle], D.[SideTypeField], D.[SideTypeValue], D.[SideKeyField],
           D.[SideFilterField], CAST(IIF(D.[SideFlat] = 1, 1, 0) AS bit) AS [SideFlat],
           D.[FilterField], D.[FilterCaptionID], D.[FilterTitle], D.[FilterLabelSet], D.[FilterEntity],
           D.[FilterEntityType], D.[FilterDefault], CAST(IIF(D.[FilterApplyToSide] = 1, 1, 0) AS bit) AS [FilterApplyToSide],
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
           CONVERT(bigint, D.[Version]) AS [RowVersion],
           D.[CreatedBy], D.[CreatedTerminal], D.[CreatedAt], D.[UpdatedBy], D.[UpdatedTerminal], D.[UpdatedAt]
    FROM   [system].[ScreenDefs] AS D
    WHERE  D.[ScreenDefID] = @ScreenDefID
    AND    D.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yalnızca tam yetkili profil ([system].[RequireGrant] @UserId, 0, ...).
   - Entity küçük harfe çevrilir; Entity ve KeyField zorunludur (400). (Entity, TypeValue) aktif tanımlar arasında
     tekildir (409).
   - @ColumnsJson / @OptionsJson verilirse tanımın sütunları / seçenekleri bu listeyle değiştirilir (sıra = dizideki
     sıra; değişen satır güncellenir, fazlası silinmiş işaretlenir, yenisi eklenir). Güncellemede NULL ise
     dokunulmaz. Yeni tanımda ve sütun listesi gönderildiğinde en az bir sütun gerekir (400); her sütunun alan adı
     olmalı ve alan adları tekrarlanmamalıdır (400). Seçeneklerin değeri zorunludur.
   - Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle kalır.
   - Eşzamanlı düzenleme: @RowVersion kaydın okunduğu sürümdür; arada değiştiyse yazılmaz (409). NULL: denetlenmez.
   - DELETE: tanım, sütunları ve seçenekleri silinmiş işaretlenir (Active = 9). Tablonun temel tanımı (TypeValue 0)
     ekran listesinde (ScreenPages) kullanılıyorsa silinmez (422). */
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

    DECLARE @GrantLevel  int;
    DECLARE @Found       bit = 0;
    DECLARE @CurrentVer  bigint;
    DECLARE @RowEntity   varchar(50);
    DECLARE @RowType     int;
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

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443
                                    WHEN 'UPDATE' THEN 10442
                                    WHEN 'DELETE' THEN 10441
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    -- Form numarası 0: yalnızca tam yetkili profil.
    EXECUTE [system].[RequireGrant] @UserId, 0, @GrantLevel;

    BEGIN TRY
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found             = 1,
                   @Entity            = ISNULL(@Entity, D.[Entity]),
                   @TypeValue         = ISNULL(@TypeValue, D.[TypeValue]),
                   @Title             = ISNULL(@Title, D.[Title]),
                   @FormID            = ISNULL(@FormID, D.[FormID]),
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
            WHERE  D.[ScreenDefID] = @ScreenDefID
            AND    D.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Entity            = LOWER(LTRIM(RTRIM(ISNULL(@Entity, '')))),
                   @TypeValue         = ISNULL(@TypeValue, 0),
                   @Title             = LTRIM(RTRIM(ISNULL(@Title, N''))),
                   @FormID            = ISNULL(@FormID, 0),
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

            IF @ColumnsJson IS NOT NULL
            BEGIN
                IF ISJSON(@ColumnsJson) = 0 OR LEFT(LTRIM(@ColumnsJson), 1) <> N'['
                    EXECUTE [system].[RaiseError] 400, 0, N'The column list is not valid.';

                INSERT INTO @Columns ([ColumnOrder], [FieldName], [Title], [Width], [CaptionID])
                SELECT CAST(J.[key] AS int) + 1, LTRIM(RTRIM(ISNULL(C.[FieldName], N''))),
                       LTRIM(RTRIM(ISNULL(C.[Title], N''))), ISNULL(C.[Width], 0), ISNULL(C.[CaptionID], 0)
                FROM   OPENJSON(@ColumnsJson) AS J
                       CROSS APPLY OPENJSON(J.[value])
                           WITH ([FieldName] nvarchar(4000) N'$.FieldName',
                                 [Title]     nvarchar(4000) N'$.Title',
                                 [Width]     int            N'$.Width',
                                 [CaptionID] int            N'$.CaptionID') AS C
                WHERE  J.[type] = 5;   -- nesne

                IF NOT EXISTS (SELECT 1 FROM @Columns)
                    EXECUTE [system].[RaiseError] 400, 0, N'At least one column is required.';

                IF EXISTS (SELECT 1 FROM @Columns WHERE [FieldName] = N'' OR LEN([FieldName]) > 50
                           OR LEN([Title]) > 100 OR [Width] NOT BETWEEN 0 AND 2000 OR [CaptionID] < 0)
                    EXECUTE [system].[RaiseError] 400, 0, N'Every column needs a field name (at most 50 characters), a title of at most 100 characters and a width between 0 and 2000.';

                IF EXISTS (SELECT 1 FROM @Columns GROUP BY [FieldName] HAVING COUNT(*) > 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'A field can be listed only once.';
            END
            ELSE IF @Request = 'CREATE'
                EXECUTE [system].[RaiseError] 400, 0, N'At least one column is required.';

            IF @OptionsJson IS NOT NULL
            BEGIN
                IF ISJSON(@OptionsJson) = 0 OR LEFT(LTRIM(@OptionsJson), 1) <> N'['
                    EXECUTE [system].[RaiseError] 400, 0, N'The option list is not valid.';

                INSERT INTO @Options ([OptionOrder], [Value], [CaptionID], [Text])
                SELECT CAST(J.[key] AS int) + 1, O.[Value], ISNULL(O.[CaptionID], 0),
                       LTRIM(RTRIM(ISNULL(O.[Text], N'')))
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

        IF @Request IN ('CREATE', 'UPDATE')
        AND EXISTS (SELECT 1
                    FROM   [system].[ScreenDefs] AS D WITH (UPDLOCK, HOLDLOCK)
                    WHERE  D.[Active] = 1
                    AND    D.[Entity] = @Entity
                    AND    D.[TypeValue] = @TypeValue
                    AND    D.[ScreenDefID] <> ISNULL(@ScreenDefID, 0))
            EXECUTE [system].[RaiseError] 409, 0, N'This entity already has a screen definition for this type.';

        IF @Request = 'CREATE'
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
        ELSE IF @Request = 'UPDATE'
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
                   [UpdatedAt]         = GETDATE()
            WHERE  [ScreenDefID] = @ScreenDefID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            IF @RowType = 0
            AND EXISTS (SELECT 1 FROM [system].[ScreenPages] AS P WHERE P.[Active] = 1 AND P.[Entity] = @RowEntity)
                EXECUTE [system].[RaiseError] 422, 0, N'This screen definition is used in the screen list. Remove its screen list rows first.';

            UPDATE [system].[ScreenColumns]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [ScreenDefID] = @ScreenDefID
            AND    [Active] = 1;

            UPDATE [system].[ScreenFilterOptions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [ScreenDefID] = @ScreenDefID
            AND    [Active] = 1;

            UPDATE [system].[ScreenDefs]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [ScreenDefID] = @ScreenDefID
            AND    [Active] = 1;
        END;

        -- Sütunlar: listede olmayan sıra silinir, değişen satır güncellenir, yeni sıra eklenir.
        IF @Request <> 'DELETE' AND @ColumnsJson IS NOT NULL
        BEGIN
            UPDATE C
            SET    C.[Active] = 9, C.[UpdatedBy] = @UserId, C.[UpdatedTerminal] = @UserTerminal, C.[UpdatedAt] = GETDATE()
            FROM   [system].[ScreenColumns] AS C
            WHERE  C.[ScreenDefID] = @ScreenDefID
            AND    C.[Active] = 1
            AND    NOT EXISTS (SELECT 1 FROM @Columns AS S WHERE S.[ColumnOrder] = C.[ColumnOrder]);

            UPDATE C
            SET    C.[FieldName]       = S.[FieldName],
                   C.[Title]           = S.[Title],
                   C.[Width]           = S.[Width],
                   C.[CaptionID]       = S.[CaptionID],
                   C.[UpdatedBy]       = @UserId,
                   C.[UpdatedTerminal] = @UserTerminal,
                   C.[UpdatedAt]       = GETDATE()
            FROM   [system].[ScreenColumns] AS C
                   INNER JOIN @Columns AS S
                           ON S.[ColumnOrder] = C.[ColumnOrder]
            WHERE  C.[ScreenDefID] = @ScreenDefID
            AND    C.[Active] = 1
            AND   (CAST(C.[FieldName] AS varbinary(200)) <> CAST(CAST(S.[FieldName] AS varchar(50)) AS varbinary(200))
                   OR CAST(C.[Title] AS varbinary(400)) <> CAST(CAST(S.[Title] AS nvarchar(100)) AS varbinary(400))
                   OR C.[Width] <> S.[Width]
                   OR C.[CaptionID] <> S.[CaptionID]);

            INSERT INTO [system].[ScreenColumns]
                ([ScreenDefID], [ColumnOrder], [FieldName], [Title], [Width], [CaptionID], [Active], [CreatedBy],
                 [CreatedTerminal])
            SELECT @ScreenDefID, S.[ColumnOrder], S.[FieldName], S.[Title], S.[Width], S.[CaptionID], 1, @UserId,
                   @UserTerminal
            FROM   @Columns AS S
            WHERE  NOT EXISTS (SELECT 1
                               FROM   [system].[ScreenColumns] AS C
                               WHERE  C.[ScreenDefID] = @ScreenDefID
                               AND    C.[ColumnOrder] = S.[ColumnOrder]
                               AND    C.[Active] = 1)
            ORDER BY S.[ColumnOrder];
        END;

        -- Seçenekler: aynı kural.
        IF @Request <> 'DELETE' AND @OptionsJson IS NOT NULL
        BEGIN
            UPDATE O
            SET    O.[Active] = 9, O.[UpdatedBy] = @UserId, O.[UpdatedTerminal] = @UserTerminal, O.[UpdatedAt] = GETDATE()
            FROM   [system].[ScreenFilterOptions] AS O
            WHERE  O.[ScreenDefID] = @ScreenDefID
            AND    O.[Active] = 1
            AND    NOT EXISTS (SELECT 1 FROM @Options AS S WHERE S.[OptionOrder] = O.[OptionOrder]);

            UPDATE O
            SET    O.[Value]           = S.[Value],
                   O.[CaptionID]       = S.[CaptionID],
                   O.[Text]            = S.[Text],
                   O.[UpdatedBy]       = @UserId,
                   O.[UpdatedTerminal] = @UserTerminal,
                   O.[UpdatedAt]       = GETDATE()
            FROM   [system].[ScreenFilterOptions] AS O
                   INNER JOIN @Options AS S
                           ON S.[OptionOrder] = O.[OptionOrder]
            WHERE  O.[ScreenDefID] = @ScreenDefID
            AND    O.[Active] = 1
            AND   (O.[Value] <> S.[Value]
                   OR O.[CaptionID] <> S.[CaptionID]
                   OR CAST(O.[Text] AS varbinary(400)) <> CAST(CAST(S.[Text] AS nvarchar(100)) AS varbinary(400)));

            INSERT INTO [system].[ScreenFilterOptions]
                ([ScreenDefID], [OptionOrder], [Value], [CaptionID], [Text], [Active], [CreatedBy], [CreatedTerminal])
            SELECT @ScreenDefID, S.[OptionOrder], S.[Value], S.[CaptionID], S.[Text], 1, @UserId, @UserTerminal
            FROM   @Options AS S
            WHERE  NOT EXISTS (SELECT 1
                               FROM   [system].[ScreenFilterOptions] AS O
                               WHERE  O.[ScreenDefID] = @ScreenDefID
                               AND    O.[OptionOrder] = S.[OptionOrder]
                               AND    O.[Active] = 1)
            ORDER BY S.[OptionOrder];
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
   Screen Pages (form numarası -> ekran)
   ============================================================================ */

/* Liste: aktif satırlar. FormName: form kaydının adı (@Language, yoksa İngilizce); ModuleName: formun modülü;
   ScreenTitle: açılacak tanımın başlığı (türün kendi tanımı, yoksa tablonun temel tanımı; ikisi de yoksa boş:
   ekran "henüz hazır değil" açılır ya da kendi ekranı olan tablodur). */
CREATE OR ALTER PROCEDURE [system].[GetScreenPageList]
(
    @UserId   int,
    @Language varchar(3)  = 'EN',
    @Entity   varchar(50) = ''
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT P.[ScreenPageID], P.[FormID], ISNULL(NULLIF(FT.TextUser, N''), ISNULL(FT.TextEN, N'')) AS [FormName],
           ISNULL(NULLIF(MT.TextUser, N''), ISNULL(MT.TextEN, N'')) AS [ModuleName], P.[Entity], P.[RecordType],
           ISNULL(D.[Title], N'') AS [ScreenTitle]
    FROM   [system].[ScreenPages] AS P
           LEFT JOIN [system].[System] AS F
                  ON  F.[SystemID] = P.[FormID]
                  AND F.[Active] = 1
           OUTER APPLY [system].[CaptionTexts](F.[Name], @Language) AS FT
           LEFT JOIN [system].[System] AS M
                  ON  M.[SystemID] = F.[Module]
                  AND M.[Active] = 1
                  AND F.[Module] > 0
           OUTER APPLY [system].[CaptionTexts](M.[Name], @Language) AS MT
           OUTER APPLY (SELECT TOP (1) X.[Title]
                        FROM   [system].[ScreenDefs] AS X
                        WHERE  X.[Active] = 1
                        AND    X.[Entity] = P.[Entity]
                        AND    X.[TypeValue] IN (P.[RecordType], 0)
                        ORDER BY X.[TypeValue] DESC) AS D
    WHERE  P.[Active] = 1
    AND    (ISNULL(@Entity, '') = '' OR P.[Entity] = @Entity)
    ORDER BY P.[FormID]
    OPTION (RECOMPILE);
END
GO

CREATE OR ALTER PROCEDURE [system].[GetScreenPageItem]
(
    @UserId       int,
    @ScreenPageID int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISNULL(@UserId, 0) <= 0
        EXECUTE [system].[RaiseError] 401, 0, N'The session is invalid; please sign in again.';

    SELECT P.[ScreenPageID], P.[FormID], P.[Entity], P.[RecordType], CONVERT(bigint, P.[Version]) AS [RowVersion],
           P.[CreatedBy], P.[CreatedTerminal], P.[CreatedAt], P.[UpdatedBy], P.[UpdatedTerminal], P.[UpdatedAt]
    FROM   [system].[ScreenPages] AS P
    WHERE  P.[ScreenPageID] = @ScreenPageID
    AND    P.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yalnızca tam yetkili profil.
   - FormID aktif bir form kaydı olmalıdır ([system].[System] Type 1013; 400) ve aktif satırlar arasında tekildir
     (409). Entity zorunludur, küçük harfe çevrilir. RecordType 0: tablonun temel tanımı.
   - Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle kalır. @RowVersion: bkz. CrudScreenDefs.
   - DELETE: Active = 9 (form menüde kalır, "henüz hazır değil" açılır). */
CREATE OR ALTER PROCEDURE [system].[CrudScreenPages]
(
    @ScreenPageID int,
    @FormID       int         = NULL,
    @Entity       varchar(50) = NULL,
    @RecordType   int         = NULL,
    @RowVersion   bigint      = NULL,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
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
            SELECT @Found      = 1,
                   @FormID     = ISNULL(@FormID, P.[FormID]),
                   @Entity     = ISNULL(@Entity, P.[Entity]),
                   @RecordType = ISNULL(@RecordType, P.[RecordType])
            FROM   [system].[ScreenPages] AS P
            WHERE  P.[ScreenPageID] = @ScreenPageID
            AND    P.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @FormID     = ISNULL(@FormID, 0),
                   @Entity     = LOWER(LTRIM(RTRIM(ISNULL(@Entity, '')))),
                   @RecordType = ISNULL(@RecordType, 0);

            IF @Entity = ''
                EXECUTE [system].[RaiseError] 400, 0, N'The entity name is required.';

            IF @RecordType < 0
                EXECUTE [system].[RaiseError] 400, 0, N'The record type cannot be negative.';

            IF NOT EXISTS (SELECT 1
                           FROM   [system].[System] AS F
                           WHERE  F.[SystemID] = @FormID
                           AND    F.[Type] = 1013
                           AND    F.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The form number must be an active form record.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @CurrentVer = CONVERT(bigint, P.[Version])
            FROM   [system].[ScreenPages] AS P WITH (UPDLOCK, ROWLOCK)
            WHERE  P.[ScreenPageID] = @ScreenPageID
            AND    P.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @CurrentVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        AND EXISTS (SELECT 1
                    FROM   [system].[ScreenPages] AS P WITH (UPDLOCK, HOLDLOCK)
                    WHERE  P.[Active] = 1
                    AND    P.[FormID] = @FormID
                    AND    P.[ScreenPageID] <> ISNULL(@ScreenPageID, 0))
            EXECUTE [system].[RaiseError] 409, 0, N'This form already opens a screen.';

        IF @Request = 'CREATE'
        BEGIN
            SET @ScreenPageID = NEXT VALUE FOR [system].[ScreenPageID];

            INSERT INTO [system].[ScreenPages]
                ([ScreenPageID], [FormID], [Entity], [RecordType], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@ScreenPageID, @FormID, @Entity, @RecordType, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[ScreenPages]
            SET    [FormID]          = @FormID,
                   [Entity]          = @Entity,
                   [RecordType]      = @RecordType,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [ScreenPageID] = @ScreenPageID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[ScreenPages]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [ScreenPageID] = @ScreenPageID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @ScreenPageID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2601, 2627)
            EXECUTE [system].[RaiseError] 409, 0, N'This form already opens a screen.';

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
   Screen Lookups (giriş formundaki arama bağlantıları)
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
           L.[FilterField], L.[FilterValue], L.[LabelSets]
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
           L.[FilterField], L.[FilterValue], L.[LabelSets], CONVERT(bigint, L.[Version]) AS [RowVersion],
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
                   @LabelSets    = ISNULL(@LabelSets, L.[LabelSets])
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
                   @LabelSets    = REPLACE(LTRIM(RTRIM(ISNULL(@LabelSets, ''))), ' ', '');

            IF @Entity = '' OR @Field = ''
                EXECUTE [system].[RaiseError] 400, 0, N'The entity and the field are required.';

            IF @TargetEntity = '' AND @LabelSets = ''
                EXECUTE [system].[RaiseError] 400, 0, N'Either the target entity or the label sets are required.';

            IF @RecordType < 0 OR @TargetType < 0
                EXECUTE [system].[RaiseError] 400, 0, N'The record type and the target type cannot be negative.';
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
                 [FilterValue], [LabelSets], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@ScreenLookupID, @Entity, @Field, @RecordType, @TargetEntity, @TargetType, @FilterField,
                 @FilterValue, @LabelSets, 1, @UserId, @UserTerminal);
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
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [ScreenLookupID] = @ScreenLookupID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[ScreenLookups]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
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
   Düzenleme ekranlarının kendi tanımları (liste sütunları ve arama bağlantıları). Ekran listesi satırları
   (ScreenPages: form numarası -> screendefs / screenpages / screenlookups) aşağıdadır.
   ============================================================================ */
INSERT INTO [system].[ScreenDefs] ([Entity], [TypeValue], [Title], [KeyField], [ServerOrder])
SELECT V.[Entity], 0, V.[Title], V.[KeyField], 1
FROM  (VALUES ('screendefs',    N'Screens',        'ScreenDefID'),
              ('screenpages',   N'Screen pages',   'ScreenPageID'),
              ('screenlookups', N'Screen lookups', 'ScreenLookupID')) AS V ([Entity], [Title], [KeyField])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[ScreenDefs] AS D
                   WHERE D.[Entity] = V.[Entity] AND D.[TypeValue] = 0 AND D.[Active] = 1);

INSERT INTO [system].[ScreenColumns] ([ScreenDefID], [ColumnOrder], [FieldName], [Title], [Width], [CaptionID])
SELECT D.[ScreenDefID], V.[ColumnOrder], V.[FieldName], V.[Title], V.[Width], V.[CaptionID]
FROM  (VALUES ('screendefs', 1, 'ScreenDefID', N'ID', 60, 12854),
              ('screendefs', 2, 'Entity', N'Entity', 130, 17364),
              ('screendefs', 3, 'TypeValue', N'Type', 70, 16988),
              ('screendefs', 4, 'Title', N'Title', 200, 18045),
              ('screendefs', 5, 'KeyField', N'Key field', 120, 0),
              ('screendefs', 6, 'SideEntity', N'Side list', 110, 0),
              ('screendefs', 7, 'FilterField', N'Filter', 110, 0),
              ('screendefs', 8, 'ColumnCount', N'Columns', 70, 0),
              ('screendefs', 9, 'OptionCount', N'Options', 70, 0),
              ('screendefs', 10, 'PageCount', N'Pages', 60, 0),
              ('screenpages', 1, 'ScreenPageID', N'ID', 60, 12854),
              ('screenpages', 2, 'FormID', N'Form ID', 80, 12540),
              ('screenpages', 3, 'FormName', N'Form', 220, 0),
              ('screenpages', 4, 'ModuleName', N'Module', 150, 0),
              ('screenpages', 5, 'Entity', N'Entity', 130, 17364),
              ('screenpages', 6, 'RecordType', N'Type', 80, 16988),
              ('screenpages', 7, 'ScreenTitle', N'Screen definition', 200, 0),
              ('screenlookups', 1, 'ScreenLookupID', N'ID', 60, 12854),
              ('screenlookups', 2, 'Entity', N'Entity', 130, 17364),
              ('screenlookups', 3, 'Field', N'Field', 130, 0),
              ('screenlookups', 4, 'RecordType', N'Type', 70, 16988),
              ('screenlookups', 5, 'TargetEntity', N'Target entity', 130, 0),
              ('screenlookups', 6, 'TargetType', N'Target type', 90, 0),
              ('screenlookups', 7, 'FilterField', N'Filter field', 110, 0),
              ('screenlookups', 8, 'FilterValue', N'Filter value', 90, 0),
              ('screenlookups', 9, 'LabelSets', N'Label sets', 180, 0)
      ) AS V ([Entity], [ColumnOrder], [FieldName], [Title], [Width], [CaptionID])
       INNER JOIN [system].[ScreenDefs] AS D
               ON D.[Entity] = V.[Entity] AND D.[TypeValue] = 0 AND D.[Active] = 1
WHERE  NOT EXISTS (SELECT 1 FROM [system].[ScreenColumns] AS C
                   WHERE C.[ScreenDefID] = D.[ScreenDefID] AND C.[Active] = 1);

-- Form numarası alanları form kayıtlarından seçilir ([system].[System] Type 1013).
INSERT INTO [system].[ScreenLookups] ([Entity], [Field], [RecordType], [TargetEntity], [TargetType])
SELECT V.[Entity], 'FormID', 0, 'system', 1013
FROM  (VALUES ('screendefs'), ('screenpages')) AS V ([Entity])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[ScreenLookups] AS L
                   WHERE L.[Entity] = V.[Entity] AND L.[Field] = 'FormID' AND L.[RecordType] = 0 AND L.[Active] = 1);
GO

/* Ekran listesi: System modülündeki form kayıtları (Ünal, 14.12.2026) -> düzenleme ekranları. Tanımın başlığı yerine
   menüde form kaydının adı görünür; FormID tanım satırına da yazılır. */
INSERT INTO [system].[ScreenPages] ([FormID], [Entity], [RecordType])
SELECT V.[FormID], V.[Entity], 0
FROM  (VALUES (11933, 'screendefs'),     -- Screens
              (11934, 'screenpages'),    -- Screen Pages
              (11937, 'screenlookups')   -- Screen Lookups
      ) AS V ([FormID], [Entity])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[ScreenPages] AS P WHERE P.[FormID] = V.[FormID] AND P.[Active] = 1);

UPDATE D
SET    D.[FormID] = V.[FormID]
FROM   [system].[ScreenDefs] AS D
       INNER JOIN (VALUES (11933, 'screendefs'), (11934, 'screenpages'), (11937, 'screenlookups')) AS V ([FormID], [Entity])
               ON V.[Entity] = D.[Entity]
WHERE  D.[TypeValue] = 0
AND    D.[Active] = 1
AND    D.[FormID] = 0;
GO

/* Kontrol: satır sayıları (072 sonrası beklenen: tanım 39 + 3, sütun 376 + 26, seçenek 4, ekran 118 + 3, bağlantı 162 + 2). */
SELECT (SELECT COUNT(*) FROM [system].[ScreenDefs] WHERE [Active] = 1)          AS [Defs],
       (SELECT COUNT(*) FROM [system].[ScreenColumns] WHERE [Active] = 1)       AS [Columns],
       (SELECT COUNT(*) FROM [system].[ScreenFilterOptions] WHERE [Active] = 1) AS [Options],
       (SELECT COUNT(*) FROM [system].[ScreenPages] WHERE [Active] = 1)         AS [Pages],
       (SELECT COUNT(*) FROM [system].[ScreenLookups] WHERE [Active] = 1)       AS [Lookups];
GO
