/* ============================================================================
   HappyVerse - [excursion].[ExcursionDetails]: Tur Detayları (turun hizmetleri; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-064 script'leri çalışmış olmalıdır.

   Ekran   : 10204 Tour Details, eski ekranın düzeninde dört tablo: turlar (common.Excursions 10402), seçili turun
             hizmetleri (ExcursionDetails; Sıra, Sayı, Gün, Varış Saati hücrede düzenlenir), hizmet kategorileri
             (10403 Restaurant, 10404 Gezilecek Yerler, 10409 Genel - Diğer) ve seçili kategorideki hizmetler
             ("Seçileni Ekle" tura ekler). Yetki [system].[EntityFormID]('ExcursionDetails', 0) = 10204.
   Yordamlar: [excursion].[GetExcursionDetailsList] (@View 0 hizmetler, 1 turlar, 2 kategorideki hizmetler,
             3 kategoriler), GetExcursionDetailsItem, CrudExcursionDetails (eski yordam tssystem / eski kolonları
             kullandığı için çalışmıyordu; yeni imzayla yeniden tanımlanır), [excursion].[GetEntityTypeCounts].
             [system].[GetEntityTypeCounts] excursion tablolarını [excursion].[GetEntityTypeCounts]'a devreder.
   Veri    : 458 satır (410 aktif, 217 tur). Types hep 101; Count ve Days hep 1; Time 1900-01-01 + saat (16:25 ya da
             12:00, aktarımın varsayılanı). Aktif satırlardan 111'inin turu, 78'inin hizmeti common.Excursions'ta yok
             (aktarılmayan ürün kartları); bu satırlar listede kodsuz görünür, silinmez.
   Caption : 'Enter the time as HH:MM.' ([Order] 1364, beklenen CaptionID 23728; dosyanın sonunda).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 062'deki liste + ExcursionDetails (065) satırı (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
CREATE OR ALTER FUNCTION [system].[EntityFormID]
(
    @Entity varchar(40),
    @Type   int
)
RETURNS int
AS
BEGIN
    RETURN ISNULL((SELECT TOP (1) V.[FormID]
                   FROM  (VALUES
                     ('AirportRegions', 0, 12260),          -- Airport Region Settings (Sql\056)
                     ('Captions', 0, 10463),
                     ('Captions', 1003, 11300),
                     ('Captions', 1005, 11301),
                     ('Channels', 0, 10228),
                     ('Channels', 1, 10221),
                     ('Channels', 2, 10222),
                     ('Channels', 3, 11242),
                     ('Commons', 0, 11220),
                     ('Commons', 1141, 10491),
                     ('Commons', 1143, 10487),
                     ('Commons', 1144, 10492),
                     ('Commons', 1151, 11221),
                     ('Commons', 1152, 11222),
                     ('Commons', 1153, 11223),
                     ('Commons', 1154, 11224),
                     ('Commons', 1155, 11225),
                     ('Commons', 1156, 11226),
                     ('Commons', 1157, 11227),
                     ('Commons', 1158, 11228),
                     ('Commons', 1159, 10236),
                     ('Commons', 1171, 11230),
                     ('Commons', 1172, 11231),
                     ('Commons', 1173, 11232),
                     ('Commons', 1174, 11233),
                     ('Commons', 1175, 11234),
                     ('Commons', 1176, 11235),
                     ('Commons', 1177, 11236),
                     ('Commons', 1178, 11237),
                     ('Commons', 1179, 11238),
                     ('Commons', 1191, 12041),
                     ('Commons', 1192, 12042),
                     ('Commons', 1193, 11931),
                     ('Commons', 1194, 11932),
                     ('Commons', 1195, 11239),
                     ('Commons', 1196, 11240),
                     ('Commons', 1197, 11241),
                     ('Compania', 0, 10484),
                     ('Company', 0, 10484),
                     ('Company', 5, 11248),
                     ('Company', 6, 11253),
                     ('Company', 7, 10209),
                     ('Contacts', 0, 10218),
                     ('Contacts', 1, 10219),
                     ('Defaults', 0, 12293),                -- Operation Defaults (Sql\058)
                     ('Events', 0, 10230),
                     ('Events', 1, 10212),
                     ('Events', 2, 10213),
                     ('Events', 3, 10214),
                     ('Events', 4, 10215),
                     ('ExcursionDetails', 0, 10204),        -- Tour Details: turun hizmetleri (Sql\065)
                     ('Excursions', 0, 10198),
                     ('Excursions', 10402, 10199),
                     ('Excursions', 10403, 10201),
                     ('Excursions', 10404, 10202),
                     ('Excursions', 10409, 10203),
                     ('Financials', 0, 11213),
                     ('Financials', 1131, 11214),
                     ('Financials', 1132, 11215),
                     ('Financials', 1133, 11216),
                     ('Financials', 1134, 11217),
                     ('Financials', 1135, 11218),
                     ('Financials', 1136, 11936),
                     ('Financials', 1137, 12046),
                     ('Flights', 1614, 11254),              -- Flight Codes (Sql\054)
                     ('Geographics', 0, 11200),
                     ('Geographics', 1111, 11201),
                     ('Geographics', 1112, 11202),
                     ('Geographics', 1113, 11203),
                     ('Geographics', 1114, 11204),
                     ('Geographics', 1115, 11205),
                     ('Geographics', 1116, 11206),
                     ('Geographics', 1117, 11207),
                     ('Geographics', 1118, 11208),
                     ('Geographics', 1119, 11209),
                     ('Geographics', 1120, 11210),
                     ('Geographics', 1121, 11211),
                     ('Geographics', 1122, 11212),
                     ('Geographics', 1123, 12044),
                     ('Geographics', 1124, 12261),
                     ('HotelFiles', 0, 10183),              -- otel dosyaları (Sql\049)
                     ('Hotels', 0, 10183),                  -- Hotels (liste; 10181 dashboard)
                     ('Library', 0, 10463),
                     ('Lists', 0, 10220),
                     ('MappsBoard', 0, 10185),
                     ('MappsHotel', 0, 10186),
                     ('MappsRoom', 0, 10187),
                     ('Notes', 0, 10232),
                     ('Notes', 1, 10490),
                     ('Notes', 2, 10460),
                     ('Notes', 3, 10456),
                     ('NotificationSettings', 0, 10170),
                     ('Notifications', 0, 10211),
                     ('Operations', 1611, 11251),           -- Aircraft Brands (Sql\051; operasyon sözlüğü)
                     ('Operations', 1612, 11252),           -- Aircraft Models
                     ('Operations', 1631, 11244),           -- Vehicle Brands
                     ('Operations', 1632, 11245),           -- Vehicle Models
                     ('Operations', 1633, 11246),           -- Vehicle Types
                     ('Operations', 1634, 11247),           -- Vehicle Fuel Types
                     ('Operators', 0, 10174),               -- Tour Operators (liste; 10172 dashboard)
                     ('Parameters', 0, 10226),              -- Operational Settings (Sql\055)
                     ('Persons', 0, 12241),
                     ('Persons', 10345, 10206),
                     ('Persons', 10346, 10206),
                     ('Persons', 10347, 12241),
                     ('Persons', 10348, 12242),
                     ('RecordNotes', 101, 10183),           -- kayda bağlı notlar (Sql\048): otel
                     ('RecordNotes', 103, 10183),
                     ('RecordNotes', 201, 10174),           -- operatör
                     ('RecordNotes', 203, 10174),
                     ('Regions', 0, 12248),                 -- Region Combinations (Sql\053)
                     ('Rooms', 0, 10184),
                     ('RouteHotels', 0, 10225),             -- Hotel Settings (Sql\057)
                     ('RouteHotels', 101, 10224),           -- Rota Ayarları: oteller (Sql\060)
                     ('RouteHotels', 103, 12260),           -- Havaalanı Bölge Ayarları: oteller (Sql\059)
                     ('RouteRegions', 0, 10224),            -- Route Settings (Sql\057)
                     ('RouteRegions', 101, 10224),          -- Rota Ayarları: bölgeler (Sql\060)
                     ('RouteRegions', 103, 12260),          -- Havaalanı Bölge Ayarları: bölgeler (Sql\059)
                     ('RouteSubRegions', 0, 12295),         -- Route Sub Region Settings (Sql\058)
                     ('RouteSubRegions', 101, 10224),       -- Rota Ayarları: alt bölgeler (Sql\060)
                     ('RouteSubRegions', 103, 12260),       -- Havaalanı Bölge Ayarları: alt bölgeler (Sql\059)
                     ('SubRegions', 0, 12248),              -- Bölge Kombinasyonları: alt bölge tablosu (Sql\062)
                     ('System', 0, 10464),
                     ('System', 1011, 11302),
                     ('System', 1012, 11303),
                     ('System', 1013, 11304),
                     ('System', 1014, 11305),
                     ('System', 1021, 10473),
                     ('Tasks', 0, 10231),
                     ('Tasks', 1, 10216),
                     ('Tasks', 2, 10488),
                     ('Tasks', 3, 10485),
                     ('Tasks', 4, 10486),
                     ('Users', 0, 10475),
                     ('Users', 1031, 10475),
                     ('Users', 1032, 10477),
                     ('Users', 1033, 10478),
                     ('UsersGrants', 0, 10475),
                     ('UsersGrants', 1021, 10474),
                     ('UsersGrants', 1031, 10476),
                     ('Vehicles', 0, 11249)                 -- Vehicles (Sql\052; tek ekran)
                         ) AS V ([Entity], [Type], [FormID])
                   WHERE  V.[Entity] = @Entity
                   AND    V.[Type] IN (ISNULL(@Type, 0), 0)
                   ORDER BY V.[Type] DESC), 0);
END
GO


/* Modül dashboard'u: excursion tablolarının aktif kayıt sayısı. ExcursionDetails tek satır (Type 0). Yetki
   istenmez (kart yetkisiz kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner. Son tanım: Sql\065. */
CREATE OR ALTER PROCEDURE [excursion].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Entity = 'ExcursionDetails'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[ExcursionDetails] AS T
        WHERE  T.[Active] = 1;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Modül dashboard'u için: tablonun türlere göre aktif kayıt sayıları (051'deki tanım + excursion dalı; Sql\065). */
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
    ELSE IF @Entity IN ('ExcursionDetails', 'PickUpTimes', 'GuideHotels', 'Cocktails', 'Stops')
        -- [excursion] şeması: sayılar [excursion].[GetEntityTypeCounts] içindedir (065 ve sonrası); orada dalı
        -- olmayan tablo boş sonuç döner. Yeni excursion tablosu için o yordama dal ve bu listeye ad eklenir.
        EXECUTE [excursion].[GetEntityTypeCounts] @Entity, @UserId;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO


/* Hizmet kategorileri: ürün tipi (common.Excursions.CategoryID, ProductTypes seti) olarak tura eklenebilen
   hizmetler. 10402 Tours turun kendisidir. */
CREATE OR ALTER FUNCTION [excursion].[ServiceCategories]()
RETURNS TABLE
AS
RETURN
(
    SELECT V.[CategoryID], V.[Order]
    FROM   (VALUES (10403, 1),     -- Restaurant
                   (10404, 2),     -- Visiting Place
                   (10409, 3)      -- General - Other
           ) AS V ([CategoryID], [Order])
);
GO

/* Tur Detayları ekranının listeleri. Yetki: 10204 Read (10444).
   @View = 0: aktif hizmet satırları; @ExcursionID > 0 ise o turun (sıra, hizmet adı sırasıyla).
          Kolonlar: DetailsID, Types, ExcursionID, ServiceID, ServiceCode, ServiceName, ServiceCategoryID,
          CategoryName, Order, Count, Days, Time ('SS:DD'), Category, Level, Status.
   @View = 1: turlar (OwnerID, OwnerCode, OwnerName, RecordCount, ExcursionID): aktif Tours (10402) kartları ve
          hizmet satırı olan diğer numaralar (kartı aktarılmamış turlar adsız gelir).
   @View = 2: @CategoryID kategorisindeki aktif hizmet kartları (ServiceID, ServiceCode, ServiceName,
          ServiceCategoryID, IconID); @CategoryID <= 0 ise üç kategorinin tümü.
   @View = 3: hizmet kategorileri (CategoryID, CategoryCode, CategoryName, RecordCount = kategorideki kart sayısı).
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetExcursionDetailsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @ExcursionID int        = 0,
    @ServiceID   int        = 0,
    @CategoryID  int        = 0,
    @Status      smallint   = -1,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('ExcursionDetails', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        WITH [Owners] AS
        (
            SELECT E.[ExcursionID]
            FROM   [common].[Excursions] AS E
            WHERE  E.[Active] = 1
            AND    E.[CategoryID] = 10402
            UNION
            SELECT D.[ExcursionID]
            FROM   [excursion].[ExcursionDetails] AS D
            WHERE  D.[Active] = 1
            AND    D.[ExcursionID] > 0
        )
        SELECT O.[ExcursionID] AS [OwnerID], ISNULL(E.[ExcursionCode], '') AS [OwnerCode],
               ISNULL(NULLIF(NT.TextUser, N''), ISNULL(NT.TextEN, N'')) AS [OwnerName],
               ISNULL(N.[RecordCount], 0) AS [RecordCount], O.[ExcursionID], ISNULL(E.[IconID], 0) AS [IconID]
        FROM   [Owners] AS O
               LEFT JOIN [common].[Excursions] AS E
                      ON  E.[ExcursionID] = O.[ExcursionID]
                      AND E.[Active] = 1
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS NT
               LEFT JOIN (SELECT D.[ExcursionID], COUNT(*) AS [RecordCount]
                          FROM   [excursion].[ExcursionDetails] AS D
                          WHERE  D.[Active] = 1
                          GROUP BY D.[ExcursionID]) AS N
                      ON  N.[ExcursionID] = O.[ExcursionID]
        ORDER BY IIF(E.[ExcursionID] IS NULL, 1, 0), NT.TextEN, O.[ExcursionID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 2
    BEGIN
        SELECT E.[ExcursionID] AS [ServiceID], E.[ExcursionCode] AS [ServiceCode],
               ISNULL(NULLIF(NT.TextUser, N''), NT.TextEN) AS [ServiceName], E.[CategoryID] AS [ServiceCategoryID],
               E.[IconID]
        FROM   [common].[Excursions] AS E
               INNER JOIN [excursion].[ServiceCategories]() AS SC
                       ON SC.[CategoryID] = E.[CategoryID]
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS NT
        WHERE  E.[Active] = 1
        AND    E.[Status] = 1
        AND    (ISNULL(@CategoryID, 0) <= 0 OR E.[CategoryID] = @CategoryID)
        ORDER BY NT.TextEN, E.[ExcursionID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 3
    BEGIN
        SELECT SC.[CategoryID], CAST(SC.[CategoryID] AS varchar(12)) AS [CategoryCode],
               ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CategoryName], ISNULL(N.[RecordCount], 0) AS [RecordCount],
               ISNULL(C.[IconID], 0) AS [IconID]
        FROM   [excursion].[ServiceCategories]() AS SC
               LEFT JOIN [system].[Captions] AS C
                      ON  C.[CaptionID] = SC.[CategoryID]
               OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS CT
               LEFT JOIN (SELECT E.[CategoryID], COUNT(*) AS [RecordCount]
                          FROM   [common].[Excursions] AS E
                          WHERE  E.[Active] = 1
                          AND    E.[Status] = 1
                          GROUP BY E.[CategoryID]) AS N
                      ON  N.[CategoryID] = SC.[CategoryID]
        ORDER BY SC.[Order];

        RETURN;
    END;

    SELECT D.[DetailsID], D.[Types], D.[ExcursionID], D.[ServiceID], ISNULL(S.[ExcursionCode], '') AS [ServiceCode],
           ISNULL(NULLIF(ST.TextUser, N''), ISNULL(ST.TextEN, N'')) AS [ServiceName],
           ISNULL(S.[CategoryID], 0) AS [ServiceCategoryID],
           ISNULL(NULLIF(CT.TextUser, N''), ISNULL(CT.TextEN, N'')) AS [CategoryName],
           D.[Order], D.[Count], D.[Days], CONVERT(varchar(5), D.[Time], 108) AS [Time], D.[Category], D.[Level],
           D.[Status]
    FROM   [excursion].[ExcursionDetails] AS D
           LEFT JOIN [common].[Excursions] AS S
                  ON  S.[ExcursionID] = D.[ServiceID]
                  AND S.[Active] = 1
           OUTER APPLY [system].[CaptionTexts](S.[ExcursionName], @Language) AS ST
           LEFT JOIN [system].[Captions] AS C
                  ON  C.[CaptionID] = S.[CategoryID]
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS CT
    WHERE  D.[Active] = 1
    AND    (ISNULL(@ExcursionID, 0) <= 0 OR D.[ExcursionID] = @ExcursionID)
    AND    (ISNULL(@ServiceID, 0) <= 0 OR D.[ServiceID] = @ServiceID)
    AND    (ISNULL(@Status, -1) < 0 OR D.[Status] = @Status)
    ORDER BY D.[ExcursionID], D.[Order], ST.TextEN, D.[DetailsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetExcursionDetailsItem]
(
    @UserId    int,
    @DetailsID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('ExcursionDetails', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT D.[DetailsID], D.[Types], D.[ExcursionID], D.[ServiceID], D.[Order], D.[Count], D.[Days],
           CONVERT(varchar(5), D.[Time], 108) AS [Time], D.[Details], D.[Category], D.[Level], D.[Status],
           D.[CreatedBy], D.[CreatedTerminal], D.[CreatedAt], D.[UpdatedBy], D.[UpdatedTerminal], D.[UpdatedAt]
    FROM   [excursion].[ExcursionDetails] AS D
    WHERE  D.[DetailsID] = @DetailsID
    AND    D.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Tour Details formu (10204; Create 10443, Update 10442, Delete 10441).
   - Kayıt tur (ExcursionID) + hizmettir (ServiceID): aktif kayıtlar arasında tekildir (409) ve güncellemede
     değiştirilemez (422).
   - Yeni kayıtta tur aktif bir Tours (10402) kartı, hizmet aktif bir Restaurant / Visiting Place / General - Other
     (10403 / 10404 / 10409) kartı olmalıdır (400).
   - Sıra, sayı ve gün eksi olamaz (400). Varış saati 'SS:DD' (00:00 - 23:59; 400); tabloda 1900-01-01 + saat
     olarak tutulur.
   - Yeni kayıtta: sıra boş / 0 ise turdaki en büyük sıra + 1; sayı ve gün boşsa 1; saat boşsa 00:00; Types 101.
   - UPDATE yalnızca gönderilen alanları değiştirir (NULL gelen alan kayıttaki değerini korur).
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [excursion].[CrudExcursionDetails]
(
    @DetailsID    int,
    @Types        smallint     = NULL,
    @ExcursionID  int          = NULL,
    @ServiceID    int          = NULL,
    @Order        smallint     = NULL,
    @Count        smallint     = NULL,
    @Days         smallint     = NULL,
    @Time         varchar(5)   = NULL,
    @Details      varchar(480) = NULL,
    @Category     tinyint      = NULL,
    @Level        tinyint      = NULL,
    @Status       tinyint      = NULL,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowTour    int;
    DECLARE @RowService int;
    DECLARE @TimeValue  time(0);
    DECLARE @TimeStored datetime;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur: tablo ekranı yalnızca
        -- düzenlediği alanı gönderir.
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found       = 1,
                   @Types       = ISNULL(@Types, X.[Types]),
                   @ExcursionID = ISNULL(@ExcursionID, X.[ExcursionID]),
                   @ServiceID   = ISNULL(@ServiceID, X.[ServiceID]),
                   @Order       = ISNULL(@Order, X.[Order]),
                   @Count       = ISNULL(@Count, X.[Count]),
                   @Days        = ISNULL(@Days, X.[Days]),
                   @Time        = ISNULL(@Time, CONVERT(varchar(5), X.[Time], 108)),
                   @Details     = ISNULL(@Details, X.[Details]),
                   @Category    = ISNULL(@Category, X.[Category]),
                   @Level       = ISNULL(@Level, X.[Level]),
                   @Status      = ISNULL(@Status, X.[Status])
            FROM   [excursion].[ExcursionDetails] AS X
            WHERE  X.[DetailsID] = @DetailsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Types       = ISNULL(NULLIF(@Types, 0), 101),
                   @ExcursionID = ISNULL(@ExcursionID, 0),
                   @ServiceID   = ISNULL(@ServiceID, 0),
                   @Order       = ISNULL(@Order, 0),
                   @Count       = ISNULL(@Count, 1),
                   @Days        = ISNULL(@Days, 1),
                   @Time        = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @Details     = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category    = ISNULL(@Category, 1),
                   @Level       = ISNULL(@Level, 1),
                   @Status      = ISNULL(@Status, 1);

            IF @ExcursionID <= 0 OR @ServiceID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The tour and the service are required.';

            IF @Order < 0 OR @Count < 0 OR @Days < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Order, count and days cannot be negative.';

            IF @Time = ''
                SET @Time = '00:00';
            SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
            IF @TimeValue IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
            SET @TimeStored = CAST(@TimeValue AS datetime);   -- 1900-01-01 + saat
        END;

        -- Yetki: tek ekran (Tour Details, 10204).
        SET @FormID = [system].[EntityFormID]('ExcursionDetails', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowTour    = D.[ExcursionID],
                   @RowService = D.[ServiceID]
            FROM   [excursion].[ExcursionDetails] AS D WITH (UPDLOCK, ROWLOCK)
            WHERE  D.[DetailsID] = @DetailsID
            AND    D.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@ExcursionID <> @RowTour OR @ServiceID <> @RowService)
                EXECUTE [system].[RaiseError] 422, 0, N'The tour and the service of a record cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                           WHERE E.[ExcursionID] = @ExcursionID AND E.[CategoryID] = 10402 AND E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected tour is not valid.';

            IF NOT EXISTS (SELECT 1
                           FROM   [common].[Excursions] AS E
                                  INNER JOIN [excursion].[ServiceCategories]() AS SC
                                          ON SC.[CategoryID] = E.[CategoryID]
                           WHERE  E.[ExcursionID] = @ServiceID
                           AND    E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected service is not valid.';

            -- Tur + hizmet tekildir. HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı satırı ekleyemez.
            IF EXISTS (SELECT 1
                       FROM   [excursion].[ExcursionDetails] AS D WITH (UPDLOCK, HOLDLOCK)
                       WHERE  D.[Active]      = 1
                       AND    D.[ExcursionID] = @ExcursionID
                       AND    D.[ServiceID]   = @ServiceID)
                EXECUTE [system].[RaiseError] 409, 0, N'This service is already in the tour.';

            IF @Order = 0
                SET @Order = ISNULL((SELECT MAX(D.[Order])
                                     FROM   [excursion].[ExcursionDetails] AS D
                                     WHERE  D.[Active] = 1
                                     AND    D.[ExcursionID] = @ExcursionID), 0) + 1;

            SET @DetailsID = NEXT VALUE FOR [excursion].[DetailsID];

            INSERT INTO [excursion].[ExcursionDetails]
                ([DetailsID], [Types], [ExcursionID], [ServiceID], [Order], [Count], [Days], [Time], [Details],
                 [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@DetailsID, @Types, @ExcursionID, @ServiceID, @Order, @Count, @Days, @TimeStored, @Details,
                 @Category, @Level, @Status, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [excursion].[ExcursionDetails]
            SET    [Types]           = @Types,
                   [Order]           = @Order,
                   [Count]           = @Count,
                   [Days]            = @Days,
                   [Time]            = @TimeStored,
                   [Details]         = @Details,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [DetailsID] = @DetailsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [excursion].[ExcursionDetails]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [DetailsID] = @DetailsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @DetailsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor; 220 / 8115: sayı kolonun aralığını aşıyor.
        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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

/* Tur listesinde ve hizmet listesinde tur / hizmet numarasıyla süzme. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[ExcursionDetails]') AND [name] = N'IX_ExcursionDetails_Excursion')
    CREATE NONCLUSTERED INDEX [IX_ExcursionDetails_Excursion]
        ON [excursion].[ExcursionDetails] ([ExcursionID], [Active])
        INCLUDE ([ServiceID], [Order]);
GO

/* Kontrol: yetki eşlemesi (beklenen 10204), aktif satır, tur sayısı ve kartı bulunmayan tur / hizmet sayısı. */
SELECT [system].[EntityFormID]('ExcursionDetails', 0) AS [FormID],
       COUNT(*) AS [ActiveRows],
       COUNT(DISTINCT D.[ExcursionID]) AS [Tours],
       SUM(IIF(T.[ExcursionID] IS NULL, 1, 0)) AS [RowsWithoutTourCard],
       SUM(IIF(S.[ExcursionID] IS NULL, 1, 0)) AS [RowsWithoutServiceCard]
FROM   [excursion].[ExcursionDetails] AS D
       LEFT JOIN [common].[Excursions] AS T
              ON  T.[ExcursionID] = D.[ExcursionID]
              AND T.[Active] = 1
       LEFT JOIN [common].[Excursions] AS S
              ON  S.[ExcursionID] = D.[ServiceID]
              AND S.[Active] = 1
WHERE  D.[Active] = 1;
GO

/* Caption: Tur Detayları ekranının saat uyarısı. [Group] 1003, [Lines] 1003, [Order] 1364; bu script'ten önce
   başka caption eklenmediyse CaptionID 23728 olur (fTourDetails C_CAP_INVALID_CLOCK). Tekrar çalıştırılabilir. */
IF EXISTS (SELECT 1
           FROM   [system].[Captions] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CaptionID]')
           WHERE  C.[CaptionID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CaptionID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Captions were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    INSERT INTO [system].[Captions]
        ([CaptionID], [CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level], [IconID])
    SELECT NEXT VALUE FOR [system].[CaptionID] OVER (ORDER BY V.[Order]),
           1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1364, N'Enter the time as HH:MM.', N'Saati SS:DD biçiminde girin.')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                       WHERE  C.[Group] = 1003
                       AND    C.[Lines] = 1003
                       AND    C.[Order] = V.[Order]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] = 1364
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

-- Denetim: beklenen CaptionID 23728. Farklıysa fTourDetails içindeki C_CAP_INVALID_CLOCK güncellenmelidir.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1003
AND    C.[Lines] = 1003
AND    C.[Order] = 1364;
GO
