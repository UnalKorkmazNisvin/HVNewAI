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

/* [system].[GetScreenDefs]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[GetScreenDefs]: see 075';
GO

/* [system].[GetScreenDefList]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[GetScreenDefList]: see 075';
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

/* [system].[CrudScreenDefs]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[CrudScreenDefs]: see 075';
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
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ScreenPageID] = @ScreenPageID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[ScreenPages]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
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

/* [system].[GetScreenLookupList]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[GetScreenLookupList]: see 075';
GO

/* [system].[GetScreenLookupItem]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[GetScreenLookupItem]: see 075';
GO

/* [system].[CrudScreenLookups]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[CrudScreenLookups]: see 075';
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
