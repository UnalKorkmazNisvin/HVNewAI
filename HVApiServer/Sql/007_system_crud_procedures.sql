/* HappyVerse API Server - [system] şeması tabloları için okuma (Get...List / Get...Item) ve yazma (Crud...) yordamları
   Tablolar: Commons, Financials, Geographics, System, Users, UsersGrants.
   Hedef: HAPPYCORES (SQL Server 2022). Tekrar çalıştırılabilir. Önce çalıştırılmış olmalı:
     000_raise_error.sql, 003_caption_procedures.sql ([system].[CaptionTexts], [system].[SetCaptionText]),
     004_auth_procedures.sql (auth.SaveCredential, auth.RevokeUserTokens), 006_user_grants.sql ([system].[RequireGrant]).
   Yapı _template_crud_procedure.sql şablonundaki kurallara uyar.

   YETKİ: her Crud yordamı kaydın tablosuna ve türüne göre [system].[EntityFormID] ile form numarasını bulur
   ve o formda yetki ister. Numaralar [system].[EntityForms] tablosundadır; bu script onların üzerine yazmaz.
   Güncelleme ve silmede tür istemciden değil kayıttan alınır; bir kaydın türü sonradan değiştirilemez.

   Ortak tanım tablolarının (Commons, Financials, Geographics, System) okuma yordamları yetki istemez:
   bu listeler açılır kutularda her kullanıcıya gerekir. */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Tablo + tür -> form numarası eşlemesi. Her alt tanımın (ör. Commons / 1151 Board Types) kendi formu vardır;
   yetki o formun numarasına göre denetlenir, istemci de menüsünü ve form başlıklarını bu listeden kurar.
     [Type] = 0  : tablonun genel formu. Alt tanımın kendi numarası girilmemişse (FormID = 0) bu kullanılır.
     [FormID]    : [system].[System].[SystemID] (Type = 1013). 0 = henüz girilmedi.
     [Title]     : form listesinde başlık bulunamazsa gösterilecek İngilizce ad.
     [Parent]    : menüde hangi ana tablonun altında görüneceği; NULL ise kendi tablosunun altında.
                   Örnek: Users ve UsersGrants satırları System menüsündedir (1.6 Profile Permissions,
                   1.7 Users, 1.8 User Permissions). Yetki her zaman [Entity] + [Type] satırına göredir.
     [SubGroup]  : modülün yan menüsündeki ikinci basamak (İngilizce ad); NULL ya da boşsa satır doğrudan
                   menüde durur. Commons: 1150'ler Operationals, 1170'ler Categories, 1190'lar Others.
   UsersGrants: Type 1021 profil yetkileri, Type 1031 kullanıcı yetkileri.
   Numaralar bu TABLODA tutulur ve yeni formlar geldikçe burada güncellenir, örneğin:
     UPDATE [system].[EntityForms] SET [FormID] = 11222 WHERE [Entity] = 'Commons' AND [Type] = 1151;
   Script yalnızca eksik satırları ekler; var olan satırlardaki numaralara dokunmaz. */
IF OBJECT_ID(N'[system].[EntityForms]', N'U') IS NULL
    CREATE TABLE [system].[EntityForms]
    (
        [Entity] varchar(40)  NOT NULL,
        [Type]   int          NOT NULL,
        [FormID] int          NOT NULL CONSTRAINT DF_system_EntityForms_FormID DEFAULT (0),
        [Order]  smallint     NOT NULL CONSTRAINT DF_system_EntityForms_Order DEFAULT (0),
        [Title]  nvarchar(80) NOT NULL,
        [Parent] varchar(40)  NULL,
        [SubGroup] nvarchar(40) NULL,
        [EntityFormsID] int IDENTITY(1, 1) NOT NULL,
        CONSTRAINT PK_system_EntityForms PRIMARY KEY CLUSTERED ([Entity], [Type])
    );
GO

-- Tablo [Parent] kolonu olmadan kurulduysa eklenir.
IF COL_LENGTH(N'[system].[EntityForms]', N'Parent') IS NULL
    ALTER TABLE [system].[EntityForms] ADD [Parent] varchar(40) NULL;
GO

-- Tablo [SubGroup] kolonu olmadan kurulduysa eklenir.
IF COL_LENGTH(N'[system].[EntityForms]', N'SubGroup') IS NULL
    ALTER TABLE [system].[EntityForms] ADD [SubGroup] nvarchar(40) NULL;
GO

-- Tek kolonluk kayıt numarası: genel entity uçları (item / save / delete) kaydı bu numarayla bulur.
IF COL_LENGTH(N'[system].[EntityForms]', N'EntityFormsID') IS NULL
    ALTER TABLE [system].[EntityForms] ADD [EntityFormsID] int IDENTITY(1, 1) NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[system].[EntityForms]') AND [name] = N'UX_system_EntityForms_ID')
    CREATE UNIQUE NONCLUSTERED INDEX UX_system_EntityForms_ID ON [system].[EntityForms] ([EntityFormsID]);
GO

-- Tek seferlik düzeltme (başlangıç satırlarından ÖNCE çalışır; girilmiş form numaraları korunur): kullanıcı ekranları ilk sürümde Type 1, 2, 3 ve hepsi Order 7 ile eklenmişti.
-- Doğrusu Type 1031, 1032, 1033 ve Order 7, 8, 9; ardından User Permissions 10, Entities 11.
-- Yalnızca hatalı eklenen satırlar ve hâlâ eski sırasında duran iki satır değişir; tekrar çalıştırmak zararsızdır.
UPDATE F
SET    F.[Type]  = 1030 + F.[Type],
       F.[Order] = 6 + F.[Type]
FROM   [system].[EntityForms] AS F
WHERE  F.[Entity] = 'Users'
AND    F.[Type] IN (1, 2, 3)
AND    NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS X
                   WHERE  X.[Entity] = 'Users' AND X.[Type] = 1030 + F.[Type]);

-- Doğru satır zaten varsa hatalı satır fazlalıktır.
DELETE FROM [system].[EntityForms]
WHERE  [Entity] = 'Users'
AND    [Type] IN (1, 2, 3);

UPDATE [system].[EntityForms] SET [Order] = 10
WHERE  [Entity] = 'UsersGrants' AND [Type] = 1031 AND [Order] = 8;

UPDATE [system].[EntityForms] SET [Order] = 11
WHERE  [Entity] = 'EntityForms' AND [Type] = 0 AND [Order] = 9;

-- Başlangıç satırları: 29.11.2026'da System > Entities ekranından girilen güncel numaralar.
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Captions',         0,  10463,   0, N'Captions', NULL, N'System'),
            ('Captions',      1003,  11300,   0, N'Captions', 'System', N'Library'),
            ('Captions',      1005,  11301,   0, N'Messages', 'System', N'Library'),
            ('Commons',          0,  11220,   0, N'Common definitions', NULL, N''),
            ('Commons',       1151,  11221,   1, N'Board Types', NULL, N'Operationals'),
            ('Commons',       1152,  11222,   2, N'Room Types', NULL, N'Operationals'),
            ('Commons',       1153,  11223,   3, N'Operational Groups', NULL, N'Operationals'),
            ('Commons',       1154,  11224,   4, N'Sales Types', NULL, N'Operationals'),
            ('Commons',       1155,  11225,   5, N'Transfer Types', NULL, N'Operationals'),
            ('Commons',       1156,  11226,   6, N'Service Types', NULL, N'Operationals'),
            ('Commons',       1157,  11227,   7, N'Excursion Service Types', NULL, N'Operationals'),
            ('Commons',       1158,  11228,   8, N'Transfer Extras', NULL, N'Operationals'),
            ('Commons',       1159,  10236,   9, N'Service Details', NULL, N'Operationals'),
            ('Commons',       1171,  11230,  10, N'Hotel Stars', NULL, N'Categories'),
            ('Commons',       1172,  11231,  11, N'Hotel Categories', NULL, N'Categories'),
            ('Commons',       1173,  11232,  12, N'Hotel Features', NULL, N'Categories'),
            ('Commons',       1174,  11233,  13, N'Hotel Activities', NULL, N'Categories'),
            ('Commons',       1175,  11234,  14, N'Hotel Buildings', NULL, N'Categories'),
            ('Commons',       1176,  11235,  15, N'Room Categories', NULL, N'Categories'),
            ('Commons',       1177,  11236,  16, N'Room Views', NULL, N'Categories'),
            ('Commons',       1178,  11237,  17, N'Room Features', NULL, N'Categories'),
            ('Commons',       1179,  11238,  18, N'Hotel Locations', NULL, N'Categories'),
            ('Commons',       1191,  12041,  19, N'Departments', NULL, N'Others'),
            ('Commons',       1192,  12042,  20, N'Department Positions', NULL, N'Others'),
            ('Commons',       1193,  11931,  21, N'Contact Names', NULL, N'Others'),
            ('Commons',       1194,  11932,  22, N'Point Names', NULL, N'Others'),
            ('Commons',       1195,  11239,  23, N'Note Categories', NULL, N'Others'),
            ('Commons',       1196,  11240,  24, N'EB Note Categories', NULL, N'Others'),
            ('Commons',       1197,  11241,  25, N'Seasons', NULL, N'Others'),
            ('Financials',       0,  11213,   0, N'Financial definitions', NULL, N''),
            ('Financials',    1131,  11214,   1, N'Banks', NULL, N''),
            ('Financials',    1132,  11215,   2, N'Currency Units', NULL, N''),
            ('Financials',    1133,  11216,   3, N'VAT and Tax Types', NULL, N''),
            ('Financials',    1134,  11217,   4, N'Units', NULL, N''),
            ('Financials',    1135,  11218,   5, N'Bank Branches', NULL, N''),
            ('Financials',    1136,  11936,   6, N'Credit Cards', NULL, N''),
            ('Financials',    1137,  12046,   7, N'Product/Service Tax Rates', NULL, N''),
            ('Geographics',      0,  11200,   0, N'Geographic definitions', NULL, N''),
            ('Geographics',   1111,  11201,   1, N'Continents', NULL, N''),
            ('Geographics',   1112,  11202,   2, N'Countries', NULL, N''),
            ('Geographics',   1113,  11203,   3, N'Cities', NULL, N''),
            ('Geographics',   1114,  11204,   4, N'Regions', NULL, N''),
            ('Geographics',   1115,  11205,   5, N'Sub Regions', NULL, N''),
            ('Geographics',   1116,  11206,   6, N'Airports', NULL, N''),
            ('Geographics',   1117,  11207,   7, N'Transfer Routes', NULL, N''),
            ('Geographics',   1118,  11208,   8, N'Languages', NULL, N''),
            ('Geographics',   1119,  11209,   9, N'Operation Areas', NULL, N''),
            ('Geographics',   1120,  11210,  10, N'Airport Terminals', NULL, N''),
            ('Geographics',   1121,  11211,  11, N'Meeting Points', NULL, N''),
            ('Geographics',   1122,  11212,  12, N'Branch Offices', NULL, N''),
            ('Geographics',   1123,  12044,  13, N'Markets', NULL, N''),
            ('Geographics',   1124,  12261,  14, N'Transfer Zones', NULL, N''),
            ('System',           0,  10464,   0, N'System definitions', NULL, N''),
            ('UsersGrants',      0,  10475,   0, N'User grants', 'System', N''),
            ('System',        1011,  11302,   1, N'Products', NULL, N''),
            ('System',        1012,  11303,   2, N'Modules', NULL, N''),
            ('System',        1013,  11304,   3, N'Forms', NULL, N''),
            ('System',        1014,  11305,   4, N'Reports', NULL, N''),
            ('System',        1021,  10473,   5, N'User Profiles', NULL, N''),
            ('UsersGrants',   1021,  10474,   6, N'Profile Permissions', 'System', N''),
            ('Users',            0,  10475,   7, N'Users', 'System', N''),
            ('Users',         1031,      0,   7, N'Users', 'System', N''),
            ('Users',         1032,      0,   8, N'Hotel Portal Users', 'System', N''),
            ('Users',         1033,      0,   9, N'API Users', 'System', N''),
            ('UsersGrants',   1031,  10475,  10, N'User Permissions', 'System', N''),
            ('EntityForms',      0,  10464,  11, N'Entities', 'System', N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS F WHERE F.[Entity] = V.[Entity] AND F.[Type] = V.[Type]);

-- Users satırı önceki sürümde menü yeri olmadan eklendiyse System menüsüne alınır (form numarasına dokunulmaz).
UPDATE [system].[EntityForms]
SET    [Parent] = 'System',
       [Order]  = 7
WHERE  [Entity] = 'Users'
AND    [Type]   = 0
AND    [Parent] IS NULL;

-- Caption ve mesaj listeleri System modülünün menüsüne, en üste, "Library" grubunun altına alınır.
-- Yalnızca hâlâ kendi menüsünde duran (Parent boş) satırlar taşınır; tekrar çalıştırmak zararsızdır.
UPDATE [system].[EntityForms]
SET    [Parent]   = 'System',
       [SubGroup] = N'Library',
       [Order]    = 0
WHERE  [Entity] = 'Captions'
AND    [Type] IN (1003, 1005)
AND    [Parent] IS NULL;

-- Bu tablonun kendi ekranı (System modülünde "Entities"). Kendi form numarası girilene kadar System
-- tablosunun genel numarasıyla açılır; numara ekrandan değiştirilebilir.
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent])
SELECT 'EntityForms', 0,
       ISNULL((SELECT S.[FormID] FROM [system].[EntityForms] AS S WHERE S.[Entity] = 'System' AND S.[Type] = 0), 0),
       11, N'Entities', 'System'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS F WHERE F.[Entity] = 'EntityForms' AND F.[Type] = 0);

-- Commons alt tanımlarının menü grupları. Yalnızca grubu hiç girilmemiş (NULL) satırlar doldurulur;
-- elle değiştirilen ya da boşaltılan ('') satırlara dokunulmaz.
UPDATE F
SET    F.[SubGroup] = CASE
                          WHEN F.[Type] BETWEEN 1150 AND 1169 THEN N'Operationals'
                          WHEN F.[Type] BETWEEN 1170 AND 1189 THEN N'Categories'
                          ELSE N'Others'
                      END
FROM   [system].[EntityForms] AS F
WHERE  F.[Entity] = 'Commons'
AND    F.[Type] BETWEEN 1150 AND 1199
AND    F.[SubGroup] IS NULL;
GO

/* Tablonun (ve türün) yönetildiği formun numarası. Asıl tanım Sql\047'dedir (sabit eşleme;
   [system].[EntityForms] kullanılmaz, kullanıcı kararı 05.12.2026). Burada yalnızca fonksiyon yoksa boş
   gövdeyle oluşturulur (0 = işlem herkese kapalı); bu script yeniden çalışırsa 047'nin tanımı ezilmez. */
IF OBJECT_ID(N'[system].[EntityFormID]', N'FN') IS NULL
    EXECUTE (N'CREATE FUNCTION [system].[EntityFormID] (@Entity varchar(40), @Type int) RETURNS int
AS
BEGIN
    RETURN 0;
END');
GO

/* Modül dashboard'u için: tablonun türlere göre aktif kayıt sayıları. Türü olmayan tabloda Type = 0 döner. */
CREATE OR ALTER PROCEDURE [system].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Tam yetkili profil ve kullanıcıları, tam yetkili olmayanların sayılarına girmez.
    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    IF @Entity = 'System'
        SELECT T.[Type] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[System] AS T
        WHERE  T.[Active] = 1
        AND    (@IsSuper = 1 OR NOT (T.[Type] = 1021 AND T.[SystemID] = @SuperProfile))
        GROUP BY T.[Type];
    ELSE IF @Entity = 'Captions'
        SELECT CAST(T.[CaptionType] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Captions] AS T WHERE T.[Active] = 1 GROUP BY T.[CaptionType];
    ELSE IF @Entity = 'Commons'
        SELECT T.[CommonType] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Commons] AS T WHERE T.[Active] = 1 GROUP BY T.[CommonType];
    ELSE IF @Entity = 'Geographics'
        SELECT CAST(T.[GeographicType] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Geographics] AS T WHERE T.[Active] = 1 GROUP BY T.[GeographicType];
    ELSE IF @Entity = 'Financials'
        SELECT T.[FinancialType] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Financials] AS T WHERE T.[Active] = 1 GROUP BY T.[FinancialType];
    ELSE IF @Entity = 'Users'
        -- [Type] = kullanıcı grubu ([system].[UserGroupOf]): her kullanıcı ekranının kendi sayısı.
        SELECT [system].[UserGroupOf](T.[ProfileID]) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[Users] AS T
        WHERE  T.[Active] = 1
        AND    (@IsSuper = 1 OR T.[ProfileID] <> @SuperProfile)
        GROUP BY [system].[UserGroupOf](T.[ProfileID]);
    ELSE IF @Entity = 'UsersGrants'
        SELECT CAST(T.[Type] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[UsersGrants] AS T WHERE T.[Active] = 1 GROUP BY T.[Type];
    ELSE IF @Entity = 'EntityForms'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [system].[EntityForms] AS T;
    ELSE IF @Entity = 'Company'
        -- [common] şeması: şirketler türe (Category) göre alt tanımlara ayrılır.
        SELECT CAST(T.[Category] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Company] AS T WHERE T.[Active] = 1 GROUP BY T.[Category];
    ELSE IF @Entity = 'Compania'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Compania] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Operators'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Operators] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Hotels'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Hotels] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Rooms'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Rooms] AS T WHERE T.[Active] = 1;
    ELSE IF @Entity = 'Excursions'
        -- Ürün kartları ürün tipine (CategoryID: ProductTypes seti) göre alt tanımlara ayrılır.
        SELECT T.[CategoryID] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [common].[Excursions] AS T WHERE T.[Active] = 1 GROUP BY T.[CategoryID];
    ELSE IF @Entity IN ('Tasks', 'Events', 'Notes', 'Lists', 'Contacts', 'Notifications')
        -- Workspace: sayılar kullanıcıya göredir (kişisel kayıtlar, atananlar); 036_workspace_dashboard_counts.sql
        EXECUTE [workspace].[GetEntityTypeCounts] @Entity, @UserId;
    ELSE IF @Entity IN ('Persons', 'Operations', 'Vehicles', 'Flights', 'Parameters', 'Defaults', 'Regions',
                        'SubRegions', 'AirportRegions', 'RouteRegions', 'RouteSubRegions', 'RouteHotels')
        -- [operation] şeması: sayılar [operation].[GetEntityTypeCounts] içindedir (019, 051 ve sonrası); orada
        -- dalı olmayan tablo boş sonuç döner. Yeni operation tablosu için yalnızca o yordama dal eklenir.
        EXECUTE [operation].[GetEntityTypeCounts] @Entity, @UserId;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* İstemcinin tanım menüsü için: her alt tanım, geçerli form numarasıyla (kendi numarası, yoksa tablonunki). */
CREATE OR ALTER PROCEDURE [system].[GetEntityFormList]
AS
BEGIN
    SET NOCOUNT ON;

    -- FormID: yetkide geçerli olan numara (kendi numarası, yoksa tablonunki).
    -- OwnFormID: satırın kendi numarası; 0 ise başlık form listesinden değil [Title] kolonundan alınır.
    -- ModuleID: geçerli form kaydının modülü ([system].[System].[Module]); istemci sayfayı ana menüde bu
    --           modülün altında gösterir. Form numarası yoksa ya da formun modülü girilmemişse 0 (sayfa
    --           hiçbir modülde görünmez).
    SELECT F.[EntityFormsID], F.[Entity], F.[Type], F.[Order], F.[Title],
           ISNULL(F.[Parent], F.[Entity]) AS MenuGroup,
           ISNULL(F.[SubGroup], N'') AS SubGroup,
           E.[FormID],
           F.[FormID] AS OwnFormID,
           ISNULL(S.[Module], 0) AS ModuleID
    FROM   [system].[EntityForms] AS F
    CROSS APPLY (SELECT [system].[EntityFormID](F.[Entity], F.[Type]) AS FormID) AS E
    LEFT JOIN [system].[System] AS S ON S.[SystemID] = E.[FormID] AND S.[Active] = 1
    ORDER BY ISNULL(F.[Parent], F.[Entity]), F.[Order], F.[Type];
END
GO

/* Entities ekranının giriş formu için tek satır. [FormID] satırın KENDİ numarasıdır (0 = girilmedi).
   Liste gibi yetki istemez: aynı bilgiler menü için herkese açıktır. */
CREATE OR ALTER PROCEDURE [system].[GetEntityFormItem]
(
    @UserId        int,
    @EntityFormsID int
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT F.[EntityFormsID], F.[Entity], F.[Type], F.[FormID], F.[Order], F.[Title],
           ISNULL(F.[Parent], '') AS [Parent], ISNULL(F.[SubGroup], N'') AS SubGroup
    FROM   [system].[EntityForms] AS F
    WHERE  F.[EntityFormsID] = @EntityFormsID;
END
GO

/* [system].[EntityForms] satırlarını ekler, günceller, siler. Yetki: tablonun kendi satırındaki
   ('EntityForms', 0) form numarası. Bu bir yapılandırma tablosudur: Active / izleme kolonları yoktur
   ve DELETE satırı gerçekten siler. Tablonun kendi satırı silinemez (ekran herkese kapanırdı).
   [Parent] boşsa NULL yazılır (satır kendi tablosunun menüsünde durur); [SubGroup] boşsa '' yazılır
   (script'in varsayılan grubu yeniden doldurmaması için). */
CREATE OR ALTER PROCEDURE [system].[CrudEntityForms]
(
    @EntityFormsID int,
    @Entity        varchar(40),
    @Type          int,
    @FormID        int,
    @Order         smallint,
    @Title         nvarchar(80),
    @Parent        varchar(40),
    @SubGroup      nvarchar(40),
    @UserId        int,
    @UserTerminal  nvarchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @GrantForm  int;
    DECLARE @RowEntity  varchar(40);
    DECLARE @RowType    int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        SET @Entity   = LTRIM(RTRIM(ISNULL(@Entity, '')));
        SET @Title    = LTRIM(RTRIM(ISNULL(@Title, N'')));
        SET @Parent   = NULLIF(LTRIM(RTRIM(ISNULL(@Parent, ''))), '');
        SET @SubGroup = LTRIM(RTRIM(ISNULL(@SubGroup, N'')));
        SET @Type     = ISNULL(@Type, 0);
        SET @FormID   = ISNULL(@FormID, 0);
        SET @Order    = ISNULL(@Order, 0);

        IF @Request <> 'DELETE'
        BEGIN
            IF @Entity = ''
                EXECUTE [system].[RaiseError] 400, 0, N'Entity is required.';
            IF @Title = N''
                EXECUTE [system].[RaiseError] 400, 0, N'Title is required.';
            IF @Type < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Type cannot be negative.';
            IF @FormID < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Form ID cannot be negative.';
        END;

        BEGIN TRANSACTION;

        SET @GrantForm = [system].[EntityFormID]('EntityForms', 0);
        EXECUTE [system].[RequireGrant] @UserId, @GrantForm, @GrantLevel;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @RowEntity = F.[Entity],
                   @RowType   = F.[Type]
            FROM   [system].[EntityForms] AS F WITH (UPDLOCK, ROWLOCK)
            WHERE  F.[EntityFormsID] = @EntityFormsID;

            IF @RowEntity IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        IF @Request = 'DELETE' AND @RowEntity = 'EntityForms' AND @RowType = 0
            EXECUTE [system].[RaiseError] 422, 0, N'This record cannot be deleted.';

        IF @Request IN ('CREATE', 'UPDATE')
        AND EXISTS (SELECT 1
                    FROM   [system].[EntityForms] AS F WITH (UPDLOCK, HOLDLOCK)
                    WHERE  F.[Entity] = @Entity
                    AND    F.[Type]   = @Type
                    AND    (@Request = 'CREATE' OR F.[EntityFormsID] <> @EntityFormsID))
            EXECUTE [system].[RaiseError] 409, 0, N'A record already exists for this entity and type.';

        IF @Request = 'CREATE'
        BEGIN
            INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
            VALUES (@Entity, @Type, @FormID, @Order, @Title, @Parent, @SubGroup);

            SET @EntityFormsID = CAST(SCOPE_IDENTITY() AS int);
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [system].[EntityForms]
            SET    [Entity]   = @Entity,
                   [Type]     = @Type,
                   [FormID]   = @FormID,
                   [Order]    = @Order,
                   [Title]    = @Title,
                   [Parent]   = @Parent,
                   [SubGroup] = @SubGroup
            WHERE  [EntityFormsID] = @EntityFormsID;
        ELSE
            DELETE FROM [system].[EntityForms]
            WHERE  [EntityFormsID] = @EntityFormsID;

        COMMIT TRANSACTION;

        SELECT @EntityFormsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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
   [system].[Commons] - ortak tanımlar
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @CommonType <= 0: tümü. Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetCommonList]
(
    @CommonType     int = 0,
    @Language       varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[CommonID], T.[CommonType], T.[CommonCode], T.[CommonDetails], T.[Group], T.[Lines], T.[Order],
           T.[TruvaID], T.[ReferenceID], T.[OptionsID], T.[GroupCode], T.[AlterCode], T.[DateFrom], T.[DateTo],
           T.[CommonFloat], T.[CommonInt], T.[Category], T.[Level], T.[Status],
           CAST(IIF(T.[IsGroup] = 1, 1, 0) AS bit) AS [IsGroup],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Commons] AS T
    CROSS APPLY [system].[CaptionTexts](T.[CommonName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[CommonHint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (ISNULL(@CommonType, 0) <= 0 OR T.[CommonType] = @CommonType)
    ORDER BY T.[Group], T.[Lines], T.[Order], T.[CommonID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [system].[GetCommonItem]
(
    @CommonID       int,
    @Language       varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[CommonID], T.[CommonType], T.[CommonCode], T.[CommonDetails], T.[Group], T.[Lines], T.[Order],
           T.[TruvaID], T.[ReferenceID], T.[OptionsID], T.[GroupCode], T.[AlterCode], T.[DateFrom], T.[DateTo],
           T.[CommonFloat], T.[CommonInt], T.[Category], T.[Level], T.[Status],
           CAST(IIF(T.[IsGroup] = 1, 1, 0) AS bit) AS [IsGroup],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser, T.[CommonName] AS NamesJson, T.[CommonHint] AS HintsJson,
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [system].[Commons] AS T
    CROSS APPLY [system].[CaptionTexts](T.[CommonName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[CommonHint], @Language) AS H
    WHERE  T.[CommonID] = @CommonID
    AND    T.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu ([system].[EntityFormID]('Commons', tür)).
   Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
   dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz. DELETE kaydı silinmiş işaretler (Active = 9).
   Kod ve adlar (İngilizce, Türkçe) aynı tür içinde tekildir; değilse 409 döner.
   Sonuç: ItemID, RequestResult = 1. Hatalar [system].[RaiseError] ile bildirilir (400, 403, 404, 409). */
CREATE OR ALTER PROCEDURE [system].[CrudCommons]
(
    @CommonID       int,
    @Language       varchar(3),
    @NameEN         nvarchar(max),
    @NameTR         nvarchar(max),
    @NameUser       nvarchar(max),
    @HintEN         nvarchar(max),
    @HintTR         nvarchar(max),
    @HintUser       nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson      nvarchar(max) = NULL,
    @HintsJson      nvarchar(max) = NULL,
    @CommonType     int,
    @CommonCode     nvarchar(10),
    @CommonDetails  nvarchar(4000),
    @Group          smallint,
    @Lines          smallint,
    @Order          smallint,
    @TruvaID        int,
    @ReferenceID    int,
    @OptionsID      int,
    @GroupCode      nvarchar(20),
    @AlterCode      nvarchar(20),
    @DateFrom       date,
    @DateTo         date,
    @CommonFloat    numeric(18, 3),
    @CommonInt      int,
    @Category       tinyint,
    @Level          tinyint,
    @Status         tinyint,
    @IsGroup        tinyint,
    @IsDefault      tinyint,
    @IsSpecial      tinyint,
    @IconID         int,
    @UserId         int,
    @UserTerminal   nvarchar(60),
    @Request        varchar(12)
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

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = T.[CommonType],
                   @NameJson = T.[CommonName],
                   @HintJson = T.[CommonHint]
            FROM   [system].[Commons] AS T WITH (UPDLOCK, ROWLOCK)
            WHERE  T.[CommonID] = @CommonID
            AND    T.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@CommonType, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @CommonType = @RowType;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Commons', @CommonType);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        -- Kod ve adlar (İngilizce, Türkçe) aynı tür içinde tekildir. Boş kod ve boş Türkçe ad denetlenmez.
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı türe aynı kodu ya da adı ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @CommonCode = LTRIM(RTRIM(ISNULL(@CommonCode, N'')));

            IF @CommonCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [system].[Commons] AS T WITH (UPDLOCK, HOLDLOCK)
                        WHERE  T.[CommonType] = @CommonType
                        AND    T.[Active] = 1
                        AND    T.[CommonCode] = @CommonCode
                        AND    (@Request = 'CREATE' OR T.[CommonID] <> @CommonID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use for this type.';

            IF EXISTS (SELECT 1
                       FROM   [system].[Commons] AS T WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](T.[CommonName], 'TR') AS N
                       WHERE  T.[CommonType] = @CommonType
                       AND    T.[Active] = 1
                       AND    (@Request = 'CREATE' OR T.[CommonID] <> @CommonID)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use for this type.';
        END;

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

        IF @Request = 'CREATE'
        BEGIN
            SET @CommonID = NEXT VALUE FOR [system].[CommonID];

            INSERT INTO [system].[Commons]
                ([CommonID], [CommonName], [CommonHint], [CommonType], [CommonCode], [CommonDetails], [Group], [Lines],
                 [Order], [TruvaID], [ReferenceID], [OptionsID], [GroupCode], [AlterCode], [DateFrom], [DateTo],
                 [CommonFloat], [CommonInt], [Category], [Level], [Status], [IsGroup], [IsDefault], [IsSpecial],
                 [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@CommonID, @NameJson, @HintJson, @CommonType, @CommonCode, @CommonDetails, @Group, @Lines, @Order,
                 @TruvaID, @ReferenceID, @OptionsID, @GroupCode, @AlterCode, @DateFrom, @DateTo, @CommonFloat,
                 @CommonInt, @Category, @Level, @Status, @IsGroup, @IsDefault, @IsSpecial, @IconID, 1, @UserId,
                 @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[Commons]
            SET    [CommonName]      = @NameJson,
                   [CommonHint]      = @HintJson,
                   [CommonType]      = @CommonType,
                   [CommonCode]      = @CommonCode,
                   [CommonDetails]   = @CommonDetails,
                   [Group]           = @Group,
                   [Lines]           = @Lines,
                   [Order]           = @Order,
                   [TruvaID]         = @TruvaID,
                   [ReferenceID]     = @ReferenceID,
                   [OptionsID]       = @OptionsID,
                   [GroupCode]       = @GroupCode,
                   [AlterCode]       = @AlterCode,
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [CommonFloat]     = @CommonFloat,
                   [CommonInt]       = @CommonInt,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsGroup]         = @IsGroup,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [CommonID] = @CommonID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[Commons]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [CommonID] = @CommonID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @CommonID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

/* ============================================================================
   [system].[Financials] - finansal tanımlar
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @FinancialType <= 0: tümü. Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetFinancialList]
(
    @FinancialType   int = 0,
    @Language        varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[FinancialID], T.[FinancialType], T.[FinancialCode], T.[Details], T.[Group], T.[Order],
           T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[OptionsID], T.[GroupCode], T.[AlterCode], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom], T.[IntegerTo],
           T.[Decimals], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Financials] AS T
    CROSS APPLY [system].[CaptionTexts](T.[FinancialName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[FinancialHint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (ISNULL(@FinancialType, 0) <= 0 OR T.[FinancialType] = @FinancialType)
    ORDER BY T.[Group], T.[Order], T.[FinancialID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [system].[GetFinancialItem]
(
    @FinancialID     int,
    @Language        varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[FinancialID], T.[FinancialType], T.[FinancialCode], T.[Details], T.[Group], T.[Order],
           T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[OptionsID], T.[GroupCode], T.[AlterCode], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom], T.[IntegerTo],
           T.[Decimals], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser, T.[FinancialName] AS NamesJson, T.[FinancialHint] AS HintsJson,
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [system].[Financials] AS T
    CROSS APPLY [system].[CaptionTexts](T.[FinancialName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[FinancialHint], @Language) AS H
    WHERE  T.[FinancialID] = @FinancialID
    AND    T.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu ([system].[EntityFormID]('Financials', tür)).
   Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
   dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz. DELETE kaydı silinmiş işaretler (Active = 9).
   Kod ve adlar (İngilizce, Türkçe) aynı tür içinde tekildir; değilse 409 döner.
   Sonuç: ItemID, RequestResult = 1. Hatalar [system].[RaiseError] ile bildirilir (400, 403, 404, 409). */
CREATE OR ALTER PROCEDURE [system].[CrudFinancials]
(
    @FinancialID     int,
    @Language        varchar(3),
    @NameEN          nvarchar(max),
    @NameTR          nvarchar(max),
    @NameUser        nvarchar(max),
    @HintEN          nvarchar(max),
    @HintTR          nvarchar(max),
    @HintUser        nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson       nvarchar(max) = NULL,
    @HintsJson       nvarchar(max) = NULL,
    @FinancialType   int,
    @FinancialCode   nvarchar(10),
    @Details         nvarchar(4000),
    @Group           smallint,
    @Order           smallint,
    @IsoAlpha2Code   nvarchar(3),
    @IsoAlpha3Code   nvarchar(3),
    @IsoNumericCode  int,
    @TruvaID         int,
    @ReferenceID     int,
    @OptionsID       int,
    @GroupCode       nvarchar(20),
    @AlterCode       nvarchar(20),
    @FloatFrom       numeric(18, 4),
    @FloatTo         numeric(18, 4),
    @IntegerFrom     int,
    @IntegerTo       int,
    @Decimals        tinyint,
    @Category        tinyint,
    @Level           tinyint,
    @Status          tinyint,
    @IsCommon        tinyint,
    @IsDefault       tinyint,
    @IsSpecial       tinyint,
    @IconID          int,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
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

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = T.[FinancialType],
                   @NameJson = T.[FinancialName],
                   @HintJson = T.[FinancialHint]
            FROM   [system].[Financials] AS T WITH (UPDLOCK, ROWLOCK)
            WHERE  T.[FinancialID] = @FinancialID
            AND    T.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@FinancialType, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @FinancialType = @RowType;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Financials', @FinancialType);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        -- Kod ve adlar (İngilizce, Türkçe) aynı tür içinde tekildir. Boş kod ve boş Türkçe ad denetlenmez.
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı türe aynı kodu ya da adı ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @FinancialCode = LTRIM(RTRIM(ISNULL(@FinancialCode, N'')));

            IF @FinancialCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [system].[Financials] AS T WITH (UPDLOCK, HOLDLOCK)
                        WHERE  T.[FinancialType] = @FinancialType
                        AND    T.[Active] = 1
                        AND    T.[FinancialCode] = @FinancialCode
                        AND    (@Request = 'CREATE' OR T.[FinancialID] <> @FinancialID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use for this type.';

            IF EXISTS (SELECT 1
                       FROM   [system].[Financials] AS T WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](T.[FinancialName], 'TR') AS N
                       WHERE  T.[FinancialType] = @FinancialType
                       AND    T.[Active] = 1
                       AND    (@Request = 'CREATE' OR T.[FinancialID] <> @FinancialID)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use for this type.';
        END;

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

        IF @Request = 'CREATE'
        BEGIN
            SET @FinancialID = NEXT VALUE FOR [system].[FinancialID];

            INSERT INTO [system].[Financials]
                ([FinancialID], [FinancialName], [FinancialHint], [FinancialType], [FinancialCode], [Details], [Group],
                 [Order], [IsoAlpha2Code], [IsoAlpha3Code], [IsoNumericCode], [TruvaID], [ReferenceID], [OptionsID],
                 [GroupCode], [AlterCode], [FloatFrom], [FloatTo], [IntegerFrom], [IntegerTo], [Decimals], [Category],
                 [Level], [Status], [IsCommon], [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@FinancialID, @NameJson, @HintJson, @FinancialType, @FinancialCode, @Details, @Group, @Order,
                 @IsoAlpha2Code, @IsoAlpha3Code, @IsoNumericCode, @TruvaID, @ReferenceID, @OptionsID, @GroupCode,
                 @AlterCode, @FloatFrom, @FloatTo, @IntegerFrom, @IntegerTo, @Decimals, @Category, @Level, @Status,
                 @IsCommon, @IsDefault, @IsSpecial, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[Financials]
            SET    [FinancialName]   = @NameJson,
                   [FinancialHint]   = @HintJson,
                   [FinancialType]   = @FinancialType,
                   [FinancialCode]   = @FinancialCode,
                   [Details]         = @Details,
                   [Group]           = @Group,
                   [Order]           = @Order,
                   [IsoAlpha2Code]   = @IsoAlpha2Code,
                   [IsoAlpha3Code]   = @IsoAlpha3Code,
                   [IsoNumericCode]  = @IsoNumericCode,
                   [TruvaID]         = @TruvaID,
                   [ReferenceID]     = @ReferenceID,
                   [OptionsID]       = @OptionsID,
                   [GroupCode]       = @GroupCode,
                   [AlterCode]       = @AlterCode,
                   [FloatFrom]       = @FloatFrom,
                   [FloatTo]         = @FloatTo,
                   [IntegerFrom]     = @IntegerFrom,
                   [IntegerTo]       = @IntegerTo,
                   [Decimals]        = @Decimals,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsCommon]        = @IsCommon,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [FinancialID] = @FinancialID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[Financials]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [FinancialID] = @FinancialID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @FinancialID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

/* ============================================================================
   [system].[Geographics] - coğrafi tanımlar
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @GeographicType <= 0: tümü, @UpperID < 0: tümü. Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetGeographicList]
(
    @GeographicType            smallint = 0,
    @UpperID                   int = -1,
    @Language                  varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[GeographicID], T.[GeographicType], T.[GeographicCode], T.[Details], T.[UpperID], T.[ReferID],
           T.[AlterID], T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[ReferenceCode], T.[GroupCode], T.[AlterCode], T.[Latitude], T.[Longitude], T.[DistanceToCityCenter],
           T.[DistanceToAirport], T.[MinutesToCityCenter], T.[MinutesToAirport], T.[TransferOrder],
           T.[ReturnTransferOrder], T.[LatestRecordedPopulation], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom],
           T.[IntegerTo], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Geographics] AS T
    CROSS APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[GeographicHint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (ISNULL(@GeographicType, 0) <= 0 OR T.[GeographicType] = @GeographicType)
    AND    (ISNULL(@UpperID, -1) < 0 OR T.[UpperID] = @UpperID)
    ORDER BY T.[GeographicType], T.[UpperID], T.[GeographicID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [system].[GetGeographicItem]
(
    @GeographicID              int,
    @Language                  varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[GeographicID], T.[GeographicType], T.[GeographicCode], T.[Details], T.[UpperID], T.[ReferID],
           T.[AlterID], T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[ReferenceCode], T.[GroupCode], T.[AlterCode], T.[Latitude], T.[Longitude], T.[DistanceToCityCenter],
           T.[DistanceToAirport], T.[MinutesToCityCenter], T.[MinutesToAirport], T.[TransferOrder],
           T.[ReturnTransferOrder], T.[LatestRecordedPopulation], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom],
           T.[IntegerTo], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser, T.[GeographicName] AS NamesJson, T.[GeographicHint] AS HintsJson,
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [system].[Geographics] AS T
    CROSS APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[GeographicHint], @Language) AS H
    WHERE  T.[GeographicID] = @GeographicID
    AND    T.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu ([system].[EntityFormID]('Geographics', tür)).
   Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
   dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz. DELETE kaydı silinmiş işaretler (Active = 9).
   Kod aynı tür içinde, adlar (İngilizce, Türkçe) aynı tür ve aynı üst kayıt (UpperID) içinde tekildir; değilse 409 döner.
   Sonuç: ItemID, RequestResult = 1. Hatalar [system].[RaiseError] ile bildirilir (400, 403, 404, 409). */
CREATE OR ALTER PROCEDURE [system].[CrudGeographics]
(
    @GeographicID              int,
    @Language                  varchar(3),
    @NameEN                    nvarchar(max),
    @NameTR                    nvarchar(max),
    @NameUser                  nvarchar(max),
    @HintEN                    nvarchar(max),
    @HintTR                    nvarchar(max),
    @HintUser                  nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson                 nvarchar(max) = NULL,
    @HintsJson                 nvarchar(max) = NULL,
    @GeographicType            smallint,
    @GeographicCode            nvarchar(10),
    @Details                   nvarchar(4000),
    @UpperID                   int,
    @ReferID                   int,
    @AlterID                   int,
    @IsoAlpha2Code             nvarchar(3),
    @IsoAlpha3Code             nvarchar(3),
    @IsoNumericCode            int,
    @TruvaID                   int,
    @ReferenceID               int,
    @ReferenceCode             nvarchar(5),
    @GroupCode                 nvarchar(20),
    @AlterCode                 nvarchar(20),
    @Latitude                  numeric(18, 9),
    @Longitude                 numeric(18, 9),
    @DistanceToCityCenter      smallint,
    @DistanceToAirport         smallint,
    @MinutesToCityCenter       smallint,
    @MinutesToAirport          smallint,
    @TransferOrder             smallint,
    @ReturnTransferOrder       smallint,
    @LatestRecordedPopulation  bigint,
    @FloatFrom                 numeric(18, 4),
    @FloatTo                   numeric(18, 4),
    @IntegerFrom               int,
    @IntegerTo                 int,
    @Category                  tinyint,
    @Level                     tinyint,
    @Status                    tinyint,
    @IsCommon                  tinyint,
    @IsDefault                 tinyint,
    @IsSpecial                 tinyint,
    @IconID                    int,
    @UserId                    int,
    @UserTerminal              nvarchar(60),
    @Request                   varchar(12)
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

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = T.[GeographicType],
                   @NameJson = T.[GeographicName],
                   @HintJson = T.[GeographicHint]
            FROM   [system].[Geographics] AS T WITH (UPDLOCK, ROWLOCK)
            WHERE  T.[GeographicID] = @GeographicID
            AND    T.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@GeographicType, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @GeographicType = @RowType;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Geographics', @GeographicType);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        -- Kod aynı tür içinde, adlar (İngilizce, Türkçe) aynı tür ve aynı üst kayıt (UpperID) içinde tekildir. Boş kod ve boş Türkçe ad denetlenmez.
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı türe aynı kodu ya da adı ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @GeographicCode = LTRIM(RTRIM(ISNULL(@GeographicCode, N'')));

            IF @GeographicCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [system].[Geographics] AS T WITH (UPDLOCK, HOLDLOCK)
                        WHERE  T.[GeographicType] = @GeographicType
                        AND    T.[Active] = 1
                        AND    T.[GeographicCode] = @GeographicCode
                        AND    (@Request = 'CREATE' OR T.[GeographicID] <> @GeographicID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use for this type.';

            IF EXISTS (SELECT 1
                       FROM   [system].[Geographics] AS T WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](T.[GeographicName], 'TR') AS N
                       WHERE  T.[GeographicType] = @GeographicType
                       AND    T.[UpperID] = @UpperID
                       AND    T.[Active] = 1
                       AND    (@Request = 'CREATE' OR T.[GeographicID] <> @GeographicID)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use under the same parent.';
        END;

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

        IF @Request = 'CREATE'
        BEGIN
            SET @GeographicID = NEXT VALUE FOR [system].[GeographicID];

            INSERT INTO [system].[Geographics]
                ([GeographicID], [GeographicName], [GeographicHint], [GeographicType], [GeographicCode], [Details],
                 [UpperID], [ReferID], [AlterID], [IsoAlpha2Code], [IsoAlpha3Code], [IsoNumericCode], [TruvaID],
                 [ReferenceID], [ReferenceCode], [GroupCode], [AlterCode], [Latitude], [Longitude],
                 [DistanceToCityCenter], [DistanceToAirport], [MinutesToCityCenter], [MinutesToAirport],
                 [TransferOrder], [ReturnTransferOrder], [LatestRecordedPopulation], [FloatFrom], [FloatTo],
                 [IntegerFrom], [IntegerTo], [Category], [Level], [Status], [IsCommon], [IsDefault], [IsSpecial],
                 [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@GeographicID, @NameJson, @HintJson, @GeographicType, @GeographicCode, @Details, @UpperID, @ReferID,
                 @AlterID, @IsoAlpha2Code, @IsoAlpha3Code, @IsoNumericCode, @TruvaID, @ReferenceID, @ReferenceCode,
                 @GroupCode, @AlterCode, @Latitude, @Longitude, @DistanceToCityCenter, @DistanceToAirport,
                 @MinutesToCityCenter, @MinutesToAirport, @TransferOrder, @ReturnTransferOrder,
                 @LatestRecordedPopulation, @FloatFrom, @FloatTo, @IntegerFrom, @IntegerTo, @Category, @Level, @Status,
                 @IsCommon, @IsDefault, @IsSpecial, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[Geographics]
            SET    [GeographicName]           = @NameJson,
                   [GeographicHint]           = @HintJson,
                   [GeographicType]           = @GeographicType,
                   [GeographicCode]           = @GeographicCode,
                   [Details]                  = @Details,
                   [UpperID]                  = @UpperID,
                   [ReferID]                  = @ReferID,
                   [AlterID]                  = @AlterID,
                   [IsoAlpha2Code]            = @IsoAlpha2Code,
                   [IsoAlpha3Code]            = @IsoAlpha3Code,
                   [IsoNumericCode]           = @IsoNumericCode,
                   [TruvaID]                  = @TruvaID,
                   [ReferenceID]              = @ReferenceID,
                   [ReferenceCode]            = @ReferenceCode,
                   [GroupCode]                = @GroupCode,
                   [AlterCode]                = @AlterCode,
                   [Latitude]                 = @Latitude,
                   [Longitude]                = @Longitude,
                   [DistanceToCityCenter]     = @DistanceToCityCenter,
                   [DistanceToAirport]        = @DistanceToAirport,
                   [MinutesToCityCenter]      = @MinutesToCityCenter,
                   [MinutesToAirport]         = @MinutesToAirport,
                   [TransferOrder]            = @TransferOrder,
                   [ReturnTransferOrder]      = @ReturnTransferOrder,
                   [LatestRecordedPopulation] = @LatestRecordedPopulation,
                   [FloatFrom]                = @FloatFrom,
                   [FloatTo]                  = @FloatTo,
                   [IntegerFrom]              = @IntegerFrom,
                   [IntegerTo]                = @IntegerTo,
                   [Category]                 = @Category,
                   [Level]                    = @Level,
                   [Status]                   = @Status,
                   [IsCommon]                 = @IsCommon,
                   [IsDefault]                = @IsDefault,
                   [IsSpecial]                = @IsSpecial,
                   [IconID]                   = @IconID,
                   [UpdatedBy]                = @UserId,
                   [UpdatedTerminal]          = @UserTerminal,
                   [UpdatedAt]                = GETDATE()
            WHERE  [GeographicID] = @GeographicID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[Geographics]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [GeographicID] = @GeographicID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @GeographicID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

/* ============================================================================
   [system].[System] - sistem tanımları (ürün, modül, form, rapor)
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @Type <= 0: tümü, @Product <= 0: tümü, @Module <= 0: tümü. Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetSystemList]
(
    @Type          int = 0,
    @Product       int = 0,
    @Module        int = 0,
    @Language      varchar(3),
    @UserId        int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Tam yetkili profil (Type 1021) yalnızca tam yetkili kullanıcıya görünür; böylece kullanıcı
    -- tanıtırken ve yetki ekranında seçenekler arasında çıkmaz.
    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    SELECT T.[SystemID], T.[Type], T.[Code], T.[Details], T.[Group], T.[Lines], T.[Order], T.[Product], T.[Module],
           T.[Category], T.[Grants], T.[Delete], T.[Method], T.[Upper], T.[Refer], T.[TruvaID], T.[AlterCode],
           T.[Level], T.[Status], CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[System] AS T
    CROSS APPLY [system].[CaptionTexts](T.[Name], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[Hint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (@IsSuper = 1 OR NOT (T.[Type] = 1021 AND T.[SystemID] = @SuperProfile))
    AND    (ISNULL(@Type, 0) <= 0 OR T.[Type] = @Type)
    AND    (ISNULL(@Product, 0) <= 0 OR T.[Product] = @Product)
    AND    (ISNULL(@Module, 0) <= 0 OR T.[Module] = @Module)
    -- System tanımlarının sırası (kullanıcı kararı 02.12.2026): Type, Group, Lines, Order. İstemci bu tabloyu
    -- ada göre yeniden sıralamaz (TEntityDef.ServerOrder).
    ORDER BY T.[Type], T.[Group], T.[Lines], T.[Order], T.[SystemID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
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
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [system].[System] AS T
    CROSS APPLY [system].[CaptionTexts](T.[Name], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[Hint], @Language) AS H
    WHERE  T.[SystemID] = @SystemID
    AND    T.[Active] = 1
    AND    (@IsSuper = 1 OR NOT (T.[Type] = 1021 AND T.[SystemID] = @SuperProfile));
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu ([system].[EntityFormID]('System', tür)).
   Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
   dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz. DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. Hatalar [system].[RaiseError] ile bildirilir (400, 403, 404, 409). */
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

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = T.[Type],
                   @NameJson = T.[Name],
                   @HintJson = T.[Hint]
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
                   [UpdatedAt]       = GETDATE()
            WHERE  [SystemID] = @SystemID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[System]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [SystemID] = @SystemID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @SystemID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

/* ============================================================================
   [system].[Users] - kullanıcılar
   Parola ve token bu yordamlarla okunmaz ve yazılmaz: kimlik bilgisi auth şemasındadır.
   @UserId işlemi yapan kullanıcı, @UsersID üzerinde işlem yapılan kayıttır.
   ============================================================================ */

/* Aktif kullanıcılar. Süzgeçler: <= 0 tümü. Yetki: Users formunda Read. */
CREATE OR ALTER PROCEDURE [system].[GetUserList]
(
    @UserId       int,
    @UserType     smallint = 0,
    @ProfileID    int      = 0,
    @DepartmentID int      = 0,
    @UserGroup    int      = 0      -- 0 tümü; 1031 normal, 1032 otel portal, 1033 API ([system].[UserGroupOf])
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Her kullanıcı ekranının kendi form numarası olabilir; yoksa Users'ın genel numarası geçerlidir.
    DECLARE @FormID int = [system].[EntityFormID]('Users', ISNULL(@UserGroup, 0));
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    -- Tam yetkili profildeki kullanıcılar yalnızca tam yetkili kullanıcıya görünür.
    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    SELECT U.[UsersID], U.[FirstName], U.[LastName], U.[FullName], U.[LoginName], U.[UserType], U.[LevelID],
           U.[ProfileID], U.[ManagerID], U.[DepartmentID], U.[LanguageCode], U.[PhoneNumber], U.[EmailAddress],
           U.[Title], U.[Category], U.[Level], U.[Status],
           CAST(IIF(U.[IsBlackList] = 1, 1, 0) AS bit) AS [IsBlackList],
           CAST(IIF(U.[IsExternal] = 1, 1, 0) AS bit) AS [IsExternal],
           CAST(IIF(U.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial],
           CAST(IIF(U.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault], U.[IconID]
    FROM   [system].[Users] AS U
    WHERE  U.[Active] = 1
    AND    (@IsSuper = 1 OR U.[ProfileID] <> @SuperProfile)
    AND    (ISNULL(@UserType, 0) <= 0 OR U.[UserType] = @UserType)
    AND    (ISNULL(@ProfileID, 0) <= 0 OR U.[ProfileID] = @ProfileID)
    AND    (ISNULL(@DepartmentID, 0) <= 0 OR U.[DepartmentID] = @DepartmentID)
    AND    (ISNULL(@UserGroup, 0) <= 0 OR [system].[UserGroupOf](U.[ProfileID]) = @UserGroup)
    ORDER BY U.[FullName], U.[UsersID]
    OPTION (RECOMPILE);
END
GO

/* Tek kullanıcının tüm alanları (parola ve token hariç). Yetki: Users formunda Read. */
CREATE OR ALTER PROCEDURE [system].[GetUserItem]
(
    @UserId  int,
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Yetki, kullanıcının grubunun ekranına göre denetlenir (kayıt yoksa genel numara).
    DECLARE @FormID int = [system].[EntityFormID]('Users', [system].[UserGroupOf](
        (SELECT U.[ProfileID] FROM [system].[Users] AS U WHERE U.[UsersID] = @UsersID AND U.[Active] = 1)));
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    -- Tam yetkili profildeki kullanıcı, tam yetkili olmayana yokmuş gibi davranır.
    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    SELECT U.[UsersID], U.[FirstName], U.[LastName], U.[FullName], U.[LoginName], U.[UserType], U.[LevelID],
           U.[ProfileID], U.[ManagerID], U.[DepartmentID], U.[LanguageID], U.[TruvaID], U.[EmployeeID], U.[HireDate],
           U.[BirthDate], U.[Gender], U.[MaritalStatus], U.[Details], U.[Grants], U.[LanguageCode], U.[TerminalName],
           U.[UserIDCode], U.[PhoneNumber], U.[EmailAddress], U.[ContactName], U.[ContactPhone], U.[Title],
           U.[Languages], U.[Theme], U.[Notes], U.[PersonIdCode], U.[Category], U.[Level], U.[Status],
           CAST(IIF(U.[IsBlackList] = 1, 1, 0) AS bit) AS [IsBlackList],
           CAST(IIF(U.[IsExternal] = 1, 1, 0) AS bit) AS [IsExternal],
           CAST(IIF(U.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial],
           CAST(IIF(U.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault], U.[IconID], U.[CreatedBy], U.[CreatedTerminal],
           U.[CreatedAt], U.[UpdatedBy], U.[UpdatedTerminal], U.[UpdatedAt]
    FROM   [system].[Users] AS U
    WHERE  U.[UsersID] = @UsersID
    AND    U.[Active] = 1
    AND    (@IsSuper = 1 OR U.[ProfileID] <> @SuperProfile);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Users formu.
   - LoginName aktif kullanıcılar arasında tekildir (409).
   - FullName boş gelirse FirstName + LastName yazılır.
   - LoginName denetimi hem CREATE hem UPDATE'te yapılır.
   - Dil: @LanguageID > 0 ise LanguageCode dil kaydından (Geographics 1118) alınır; istemcinin gönderdiği
     @LanguageCode yazılmaz. Dil izinli (Level = 1) olmalıdır; kullanıcının mevcut dili izinli değilse
     kayıt yine güncellenebilir ama izinli olmayan başka bir dile geçilemez (422).
     @LanguageID = 0 ise @LanguageCode olduğu gibi yazılır.
   - Parola: @PasswordHash doluysa (API'nin ürettiği PBKDF2 değeri; düz parola buraya gelmez) kimlik kaydı
     auth.SaveCredential ile yazılır, kullanıcı ilk girişte parolasını değiştirmek zorunda kalır ve
     güncellemede açık oturumları kapatılır. @PasswordHash NULL ise parolaya dokunulmaz.
   - DELETE kullanıcıyı silinmiş işaretler (Active = 9) ve açık oturumlarını kapatır; kullanıcı kendini silemez.
   - Yeni numara [system].[UserID] sequence'inden alınır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [system].[CrudUsers]
(
    @UsersID        int,
    @FirstName      nvarchar(80),
    @LastName       nvarchar(80),
    @FullName       nvarchar(180),
    @LoginName      nvarchar(120),
    @UserType       smallint,
    @LevelID        int,
    @ProfileID      int,
    @ManagerID      int,
    @DepartmentID   int,
    @LanguageID     int,
    @TruvaID        int,
    @EmployeeID     int,
    @HireDate       date,
    @BirthDate      date,
    @Gender         nchar(1),
    @MaritalStatus  nchar(1),
    @Details        nvarchar(4000),
    @Grants         varchar(4000),
    @LanguageCode   varchar(3),
    @TerminalName   nvarchar(160),
    @UserIDCode     nvarchar(120),
    @PhoneNumber    nvarchar(40),
    @EmailAddress   nvarchar(120),
    @ContactName    nvarchar(120),
    @ContactPhone   nvarchar(120),
    @Title          nvarchar(50),
    @Languages      nvarchar(120),
    @Theme          nvarchar(120),
    @Notes          nvarchar(512),
    @PersonIdCode   nvarchar(20),
    @Category       tinyint,
    @Level          tinyint,
    @Status         tinyint,
    @IsBlackList    tinyint,
    @IsExternal     tinyint,
    @IsSpecial      tinyint,
    @IsDefault      tinyint,
    @IconID         int,
    @PasswordHash   varchar(255) = NULL,
    @HashScheme     tinyint      = 2,
    @UserId         int,
    @UserTerminal   nvarchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    -- Yetki, kullanıcının grubunun ekranına göre denetlenir: yeni kayıtta gönderilen profil,
    -- güncelleme ve silmede kayıttaki profil belirler.
    DECLARE @RowProfile int = CASE WHEN @Request = 'CREATE' THEN @ProfileID
                                   ELSE (SELECT U.[ProfileID] FROM [system].[Users] AS U
                                         WHERE  U.[UsersID] = @UsersID AND U.[Active] = 1)
                              END;
    DECLARE @FormID     int = [system].[EntityFormID]('Users', [system].[UserGroupOf](@RowProfile));

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    -- Tam yetkili profil: yalnızca tam yetkili kullanıcı atayabilir; bu profildeki kullanıcılar
    -- başkaları için yoktur (güncelleme ve silmede 404).
    IF [system].[IsSuperUser](@UserId) = 0
    BEGIN
        IF @Request <> 'DELETE' AND @ProfileID = [system].[SuperProfileID]()
            EXECUTE [system].[RaiseError] 403, 0, N'This profile cannot be assigned.';
        IF @Request IN ('UPDATE', 'DELETE')
        AND EXISTS (SELECT 1 FROM [system].[Users] AS U
                    WHERE  U.[UsersID] = @UsersID AND U.[ProfileID] = [system].[SuperProfileID]())
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
    END;

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @FirstName = LTRIM(RTRIM(ISNULL(@FirstName, N'')));
            SET @LastName  = LTRIM(RTRIM(ISNULL(@LastName, N'')));
            SET @LoginName = LTRIM(RTRIM(ISNULL(@LoginName, N'')));

            IF @FirstName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The first name is required.';
            IF @LoginName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The login name is required.';
            IF NULLIF(@Grants, '') IS NOT NULL AND ISJSON(@Grants) <> 1
                EXECUTE [system].[RaiseError] 400, 0, N'Grants must be valid JSON.';
            IF @PasswordHash IS NOT NULL AND @PasswordHash NOT LIKE '$pbkdf2-sha256$%'
                EXECUTE [system].[RaiseError] 400, 0, N'PasswordHash must be a PBKDF2 hash produced by the API.';

            IF NULLIF(LTRIM(RTRIM(@FullName)), N'') IS NULL
                SET @FullName = LTRIM(RTRIM(CONCAT(@FirstName, N' ', @LastName)));

            -- Dil kodu dil kaydından alınır: LanguageID ile LanguageCode birbirinden ayrı düşmez.
            IF ISNULL(@LanguageID, 0) > 0
            BEGIN
                DECLARE @LanguageLevel tinyint = NULL;
                DECLARE @LanguageFound varchar(3) = NULL;

                SELECT @LanguageFound = UPPER(LEFT(G.[GeographicCode], 3) COLLATE Latin1_General_CI_AS),
                       @LanguageLevel = G.[Level]
                FROM   [system].[Geographics] AS G
                WHERE  G.[GeographicID]   = @LanguageID
                AND    G.[GeographicType] = 1118
                AND    G.[Active]         = 1;

                IF @LanguageFound IS NULL
                    EXECUTE [system].[RaiseError] 422, 0, N'The language was not found.';

                -- İzinli olmayan dil yalnızca kullanıcının zaten kayıtlı dili ise kabul edilir.
                IF ISNULL(@LanguageLevel, 0) <> 1
                AND NOT (@Request = 'UPDATE'
                         AND EXISTS (SELECT 1 FROM [system].[Users] AS U
                                     WHERE  U.[UsersID] = @UsersID AND U.[LanguageID] = @LanguageID))
                    EXECUTE [system].[RaiseError] 422, 0, N'The language is not allowed.';

                SET @LanguageCode = @LanguageFound;
            END;
        END;

        IF @Request = 'DELETE' AND @UsersID = @UserId
            EXECUTE [system].[RaiseError] 422, 0, N'You cannot delete your own user.';

        BEGIN TRANSACTION;

        IF @Request IN ('CREATE', 'UPDATE')
        AND EXISTS (SELECT 1
                    FROM   [system].[Users] AS U WITH (UPDLOCK, HOLDLOCK)
                    WHERE  U.[LoginName] = @LoginName
                    AND    U.[Active]    = 1
                    AND    (@Request = 'CREATE' OR U.[UsersID] <> @UsersID))
            EXECUTE [system].[RaiseError] 409, 0, N'The login name is already in use.';

        IF @Request = 'CREATE'
        BEGIN
            SET @UsersID = NEXT VALUE FOR [system].[UserID];

            INSERT INTO [system].[Users]
                ([UsersID], [FirstName], [LastName], [FullName], [LoginName], [UserType], [LevelID], [ProfileID],
                 [ManagerID], [DepartmentID], [LanguageID], [TruvaID], [EmployeeID], [HireDate], [BirthDate], [Gender],
                 [MaritalStatus], [Details], [Grants], [LanguageCode], [TerminalName], [UserIDCode], [PhoneNumber],
                 [EmailAddress], [ContactName], [ContactPhone], [Title], [Languages], [Theme], [Notes], [PersonIdCode],
                 [Category], [Level], [Status], [IsBlackList], [IsExternal], [IsSpecial], [IsDefault], [IconID],
                 [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@UsersID, @FirstName, @LastName, @FullName, @LoginName, @UserType, @LevelID, @ProfileID, @ManagerID,
                 @DepartmentID, @LanguageID, @TruvaID, @EmployeeID, @HireDate, @BirthDate, @Gender, @MaritalStatus,
                 @Details, @Grants, @LanguageCode, @TerminalName, @UserIDCode, @PhoneNumber, @EmailAddress,
                 @ContactName, @ContactPhone, @Title, @Languages, @Theme, @Notes, @PersonIdCode, @Category, @Level,
                 @Status, @IsBlackList, @IsExternal, @IsSpecial, @IsDefault, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[Users]
            SET    [FirstName]       = @FirstName,
                   [LastName]        = @LastName,
                   [FullName]        = @FullName,
                   [LoginName]       = @LoginName,
                   [UserType]        = @UserType,
                   [LevelID]         = @LevelID,
                   [ProfileID]       = @ProfileID,
                   [ManagerID]       = @ManagerID,
                   [DepartmentID]    = @DepartmentID,
                   [LanguageID]      = @LanguageID,
                   [TruvaID]         = @TruvaID,
                   [EmployeeID]      = @EmployeeID,
                   [HireDate]        = @HireDate,
                   [BirthDate]       = @BirthDate,
                   [Gender]          = @Gender,
                   [MaritalStatus]   = @MaritalStatus,
                   [Details]         = @Details,
                   [Grants]          = @Grants,
                   [LanguageCode]    = @LanguageCode,
                   [TerminalName]    = @TerminalName,
                   [UserIDCode]      = @UserIDCode,
                   [PhoneNumber]     = @PhoneNumber,
                   [EmailAddress]    = @EmailAddress,
                   [ContactName]     = @ContactName,
                   [ContactPhone]    = @ContactPhone,
                   [Title]           = @Title,
                   [Languages]       = @Languages,
                   [Theme]           = @Theme,
                   [Notes]           = @Notes,
                   [PersonIdCode]    = @PersonIdCode,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsBlackList]     = @IsBlackList,
                   [IsExternal]      = @IsExternal,
                   [IsSpecial]       = @IsSpecial,
                   [IsDefault]       = @IsDefault,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [UsersID] = @UsersID
            AND    [Active]  = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [system].[Users]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [UsersID] = @UsersID
            AND    [Active]  = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            -- Silinen kullanıcının açık oturumları kapatılır.
            EXECUTE auth.RevokeUserTokens @UsersID = @UsersID;
        END;

        -- Parola: yönetici verdiği için kullanıcı ilk girişte değiştirmek zorundadır.
        IF @Request IN ('CREATE', 'UPDATE') AND @PasswordHash IS NOT NULL
        BEGIN
            EXECUTE auth.SaveCredential @UsersID = @UsersID, @PasswordHash = @PasswordHash,
                                        @HashScheme = @HashScheme, @MustChange = 1;

            IF @Request = 'UPDATE'
                EXECUTE auth.RevokeUserTokens @UsersID = @UsersID;
        END;

        -- İletişim detayları rehbere eşitlenir (silmede kartın rehber satırları da silinmiş işaretlenir).
        EXECUTE [workspace].[SyncContacts] 4, @UsersID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @UsersID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

/* ============================================================================
   [system].[UsersGrants] - profil ve kullanıcı yetki satırları
   Kullanıcının geçerli (birleştirilmiş) yetkileri için [system].[GetUserGrants] kullanılır (006);
   buradaki yordamlar yetki tanımlama ekranı içindir ve ham satırları verir.
   @UserId işlemi yapan kullanıcı, @User satırın ait olduğu profil (Type 1021) ya da kullanıcıdır (Type 1031).
   Yetki satırın türünün formuna göre denetlenir: 1021 Profile Permissions, 1031 User Permissions
   ([system].[EntityFormID]('UsersGrants', tür)).
   ============================================================================ */

/* Bir profilin ya da kullanıcının aktif yetki satırları. @Form <= 0: tüm formlar. Yetki: UsersGrants formunda Read. */
CREATE OR ALTER PROCEDURE [system].[GetUsersGrantList]
(
    @UserId int,
    @Type   smallint,
    @User   int,
    @Form   int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('UsersGrants', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    -- Tam yetkili profilin ve kullanıcılarının satırları yalnızca tam yetkili kullanıcıya görünür.
    DECLARE @Hidden bit = 0;
    IF [system].[IsSuperUser](@UserId) = 0
    AND ((@Type = 1021 AND @User = [system].[SuperProfileID]())
         OR (@Type = 1031 AND [system].[IsSuperUser](@User) = 1))
        SET @Hidden = 1;

    SELECT G.[GrantsID], G.[Type], G.[User], G.[Product], G.[Module], G.[Form], G.[Group], G.[SysType],
           G.[Details], G.[Grants], G.[Delete], G.[Reports], G.[Status]
    FROM   [system].[UsersGrants] AS G
    WHERE  G.[Type]   = @Type
    AND    G.[User]   = @User
    AND    G.[Active] = 1
    AND    @Hidden    = 0
    AND    (ISNULL(@Form, 0) <= 0 OR G.[Form] = @Form)
    ORDER BY G.[Product], G.[Module], G.[Form], G.[Group], G.[GrantsID]
    OPTION (RECOMPILE);
END
GO

/* Tek yetki satırı. Yetki: UsersGrants formunda Read. */
CREATE OR ALTER PROCEDURE [system].[GetUsersGrantItem]
(
    @UserId   int,
    @GrantsID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowType int = (SELECT G.[Type] FROM [system].[UsersGrants] AS G
                            WHERE G.[GrantsID] = @GrantsID AND G.[Active] = 1);
    DECLARE @FormID  int = [system].[EntityFormID]('UsersGrants', @RowType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT G.[GrantsID], G.[Type], G.[User], G.[Product], G.[Module], G.[Form], G.[Group], G.[SysType],
           G.[Details], G.[Grants], G.[Delete], G.[Reports], G.[Status],
           G.[CreatedBy], G.[CreatedTerminal], G.[CreatedAt], G.[UpdatedBy], G.[UpdatedTerminal], G.[UpdatedAt]
    FROM   [system].[UsersGrants] AS G
    WHERE  G.[GrantsID] = @GrantsID
    AND    G.[Active]   = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: UsersGrants formu.
   - Type 1021 (profil) ya da 1031 (kullanıcı) olmalıdır.
   - Grants 0 (yetki yok) ya da 10439-10447; Delete ve Reports 0 ya da aynı aralıkta olmalıdır.
   - Aynı Type + User + Form + Group için ikinci bir aktif satır açılamaz (409).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [system].[CrudUsersGrants]
(
    @GrantsID     int,
    @Type         smallint,
    @User         int,
    @Product      int,
    @Module       int,
    @Form         int,
    @Group        int,
    @SysType      smallint,
    @Details      varchar(120),
    @Grants       int,
    @Delete       int,
    @Reports      int,
    @Status       tinyint,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowType    int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            IF @Type NOT IN (1021, 1031)
                EXECUTE [system].[RaiseError] 400, 0, N'Type must be 1021 (profile) or 1031 (user).';
            IF ISNULL(@User, 0) <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'User is required.';
            IF ISNULL(@Form, 0) <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'Form is required.';
            IF @Grants <> 0 AND @Grants NOT BETWEEN 10439 AND 10447
                EXECUTE [system].[RaiseError] 400, 0, N'Grants must be 0 or between 10439 and 10447.';
            IF @Delete <> 0 AND @Delete NOT BETWEEN 10439 AND 10447
                EXECUTE [system].[RaiseError] 400, 0, N'Delete must be 0 or between 10439 and 10447.';
            IF @Reports <> 0 AND @Reports NOT BETWEEN 10439 AND 10447
                EXECUTE [system].[RaiseError] 400, 0, N'Reports must be 0 or between 10439 and 10447.';
        END;

        BEGIN TRANSACTION;

        -- Güncelleme ve silmede tür kayıttan alınır; satırın türü (profil / kullanıcı) değiştirilemez.
        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @RowType = G.[Type]
            FROM   [system].[UsersGrants] AS G WITH (UPDLOCK, ROWLOCK)
            WHERE  G.[GrantsID] = @GrantsID
            AND    G.[Active]   = 1;

            IF @RowType IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @Request = 'UPDATE' AND ISNULL(@Type, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @Type = @RowType;
        END;

        SET @FormID = [system].[EntityFormID]('UsersGrants', @Type);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        -- Tam yetkili profilin ve kullanıcılarının satırlarına yalnızca tam yetkili kullanıcı dokunur.
        -- Güncelleme ve silmede satırın sahibi kayıttan okunur.
        IF [system].[IsSuperUser](@UserId) = 0
        BEGIN
            DECLARE @Owner int = @User;
            IF @Request IN ('UPDATE', 'DELETE')
                SELECT @Owner = G.[User] FROM [system].[UsersGrants] AS G WHERE G.[GrantsID] = @GrantsID;

            IF (@Type = 1021 AND [system].[SuperProfileID]() IN (@Owner, @User))
            OR (@Type = 1031 AND ([system].[IsSuperUser](@Owner) = 1 OR [system].[IsSuperUser](@User) = 1))
                EXECUTE [system].[RaiseError] 403, 0, N'You are not authorized for this operation.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        AND EXISTS (SELECT 1
                    FROM   [system].[UsersGrants] AS G WITH (UPDLOCK, HOLDLOCK)
                    WHERE  G.[Type]   = @Type
                    AND    G.[User]   = @User
                    AND    G.[Form]   = @Form
                    AND    G.[Group]  = @Group
                    AND    G.[Active] = 1
                    AND    (@Request = 'CREATE' OR G.[GrantsID] <> @GrantsID))
            EXECUTE [system].[RaiseError] 409, 0, N'A grant already exists for this form.';

        IF @Request = 'CREATE'
        BEGIN
            SET @GrantsID = NEXT VALUE FOR [system].[UsersGrantsID];

            INSERT INTO [system].[UsersGrants]
                ([GrantsID], [Type], [User], [Product], [Module], [Form], [Group], [SysType], [Details],
                 [Grants], [Delete], [Reports], [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@GrantsID, @Type, @User, @Product, @Module, @Form, @Group, @SysType, @Details,
                 @Grants, @Delete, @Reports, @Status, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[UsersGrants]
            SET    [Type]            = @Type,
                   [User]            = @User,
                   [Product]         = @Product,
                   [Module]          = @Module,
                   [Form]            = @Form,
                   [Group]           = @Group,
                   [SysType]         = @SysType,
                   [Details]         = @Details,
                   [Grants]          = @Grants,
                   [Delete]          = @Delete,
                   [Reports]         = @Reports,
                   [Status]          = @Status,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [GrantsID] = @GrantsID
            AND    [Active]   = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [system].[UsersGrants]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [GrantsID] = @GrantsID
            AND    [Active]   = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        COMMIT TRANSACTION;

        SELECT @GrantsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin):
GRANT EXECUTE ON OBJECT::[system].[GetEntityFormList]  TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetEntityTypeCounts] TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetCommonList]      TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetCommonItem]      TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[CrudCommons]        TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetFinancialList]   TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetFinancialItem]   TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[CrudFinancials]     TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetGeographicList]  TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetGeographicItem]  TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[CrudGeographics]    TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetSystemList]      TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetSystemItem]      TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[CrudSystem]         TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetUserList]        TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetUserItem]        TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[CrudUsers]          TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetUsersGrantList]  TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetUsersGrantItem]  TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[CrudUsersGrants]    TO [hv_api];
*/
