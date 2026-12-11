/* ============================================================================
   HappyVerse - Rota Ayarları ekranı: güzergah (Type 101) kayıtlarının yetkisi 10224 (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-059 script'leri çalışmış olmalıdır.

   Ekran   : 10224 Rota Ayarları, 12260 ile aynı dört tablolu ekrandır (kullanıcı onayı 06.12.2026): güzergah >
             bölge > alt bölge > otel. RouteRegions / RouteSubRegions / RouteHotels Type 101 kayıtlarının yetkisi
             10224'e bağlanır ([system].[EntityFormID] bu dosyada yeniden tanımlanır). Türsüz satırlar (10224, 12295,
             10225) genel liste sayfaları için kalır.
   Yordam  : GetRouteRegionsList (@View = 1 listesine CityID: havalimanının şehri; 101'de güzergahın havalimanının
             şehri). Diğer yordamlar 059'daki gibidir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve Flights (054),
   Parameters (055), AirportRegions / SubRegions (056), RouteRegions / RouteSubRegions / RouteHotels (057), Defaults
   ve yeni formlar (058), Havaalanı Bölge Ayarları türleri (059), Rota Ayarları türleri (060) satırları
   (06.12.2026).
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
                     ('SubRegions', 0, 12294),              -- Sub Region Combinations (Sql\058)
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

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons ekran (View) başına (019), Operations ve
   Flights tür (Types) başına, diğer operation tabloları tek satır (Type 0). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. Son tanım: Sql\060. */
CREATE OR ALTER PROCEDURE [operation].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Entity = 'Persons'
        SELECT V.[View] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[PersonViews]() AS V
               INNER JOIN [operation].[Persons] AS P
                       ON  P.[TypeID] = V.[TypeID]
                       AND P.[Active] = 1
        GROUP BY V.[View];
    ELSE IF @Entity = 'Operations'
        SELECT CAST(T.[Types] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Operations] AS T
        WHERE  T.[Active] = 1
        GROUP BY T.[Types];
    ELSE IF @Entity = 'Vehicles'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Vehicles] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'Regions'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Regions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'Flights'
        SELECT CAST(T.[Types] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Flights] AS T
        WHERE  T.[Active] = 1
        GROUP BY T.[Types];
    ELSE IF @Entity = 'Parameters'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Parameters] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'AirportRegions'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[AirportRegions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'SubRegions'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[SubRegions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'RouteRegions'
        -- Tür başına (101 güzergah, 103 havalimanı; Sql\059) ve toplam (Type 0: türsüz ekranlar).
        SELECT ISNULL(CAST(T.[Type] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteRegions] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Type]), ());
    ELSE IF @Entity = 'RouteSubRegions'
        -- Tür başına (101 güzergah, 103 havalimanı; Sql\059) ve toplam (Type 0: türsüz ekranlar).
        SELECT ISNULL(CAST(T.[Type] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteSubRegions] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Type]), ());
    ELSE IF @Entity = 'RouteHotels'
        -- Tür başına (101 güzergah, 103 havalimanı; Sql\059) ve toplam (Type 0: türsüz ekranlar).
        SELECT ISNULL(CAST(T.[Type] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteHotels] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Type]), ());
    ELSE IF @Entity = 'Defaults'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Defaults] AS T
        WHERE  T.[Active] = 1;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Aktif güzergah bölgeleri (havalimanından süre, mesafe, sıra). Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @Type: 101 güzergah, 103 havalimanından doğrudan; @AirportID: havalimanı (1116); @RouteID: güzergah (1117);
   @RegionID: bölge (1114).
   @View = 1: kayıtlar yerine ekranın sol üst listesi (sahipler) döner: @Type 103 (varsayılan) havalimanları (1116),
   101 güzergahlar (1117); operasyonel olanlar (Level 1) ve bu türde aktif bölge kaydı olanlar. Kolonlar: OwnerID,
   OwnerCode, OwnerName, UpperID / UpperName (havalimanında şehir, güzergahta havalimanı), CityID (havalimanının
   şehri; bölge seçimi bu şehirden yapılır, Sql\060), RecordCount. Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [operation].[GetRouteRegionsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @Type        smallint   = 0,
    @AirportID   int        = 0,
    @RouteID     int        = 0,
    @RegionID    int        = 0,
    @Status      smallint   = -1,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @View = 1 AND ISNULL(@Type, 0) NOT IN (101, 103)
        SET @Type = 103;

    -- Yetki türe göredir: 103 Havaalanı Bölge Ayarları (12260), 101 Rota Ayarları (10224; Sql\059, 060).
    DECLARE @FormID int = [system].[EntityFormID]('RouteRegions', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT G.[GeographicID] AS [OwnerID], G.[GeographicCode] AS [OwnerCode],
               ISNULL(NULLIF(GT.TextUser, N''), GT.TextEN) AS [OwnerName], G.[UpperID],
               ISNULL(NULLIF(UT.TextUser, N''), UT.TextEN) AS [UpperName],
               IIF(@Type = 101, U.[UpperID], G.[UpperID]) AS [CityID], ISNULL(N.[RecordCount], 0) AS [RecordCount]
        FROM   [system].[Geographics] AS G
               LEFT JOIN (SELECT IIF(@Type = 101, X.[RouteID], X.[AirportID]) AS [OwnerID], COUNT(*) AS [RecordCount]
                          FROM   [operation].[RouteRegions] AS X
                          WHERE  X.[Active] = 1
                          AND    X.[Type]   = @Type
                          GROUP BY IIF(@Type = 101, X.[RouteID], X.[AirportID])) AS N
                      ON  N.[OwnerID] = G.[GeographicID]
               LEFT JOIN [system].[Geographics] AS U
                      ON  U.[GeographicID] = G.[UpperID]
               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GT
               OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS UT
        WHERE  G.[Active] = 1
        AND    G.[GeographicType] = IIF(@Type = 101, 1117, 1116)
        AND    (G.[Level] = 1 OR N.[OwnerID] IS NOT NULL)
        ORDER BY [OwnerName], G.[GeographicID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT X.[RouteRegionsID], X.[Type], X.[AirportID], X.[Airport], X.[RouteID],
           ISNULL(NULLIF(OT.TextUser, N''), OT.TextEN) AS [RouteName], X.[CityID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CityName], X.[RegionID],
           ISNULL(NULLIF(RT.TextUser, N''), RT.TextEN) AS [RegionName], X.[ReferenceID], X.[Order], X.[ReturnOrder],
           X.[Kilometer], X.[ReturnKilometer], X.[Time], X.[ReturnTime], X.[Minutes], X.[ReturnMinutes],
           X.[Multiply], X.[Amount], X.[Option], X.[Category], X.[Level], X.[Status]
    FROM   [operation].[RouteRegions] AS X
           LEFT JOIN [system].[Geographics] AS O
                  ON  O.[GeographicID] = X.[RouteID]
           OUTER APPLY [system].[CaptionTexts](O.[GeographicName], @Language) AS OT
           LEFT JOIN [system].[Geographics] AS R
                  ON  R.[GeographicID] = X.[RegionID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
           LEFT JOIN [system].[Geographics] AS C
                  ON  C.[GeographicID] = X.[CityID]
           OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
    WHERE  X.[Active] = 1
    AND    (ISNULL(@Type, 0) <= 0 OR X.[Type] = @Type)
    AND    (ISNULL(@AirportID, 0) <= 0 OR X.[AirportID] = @AirportID)
    AND    (ISNULL(@RouteID, 0) <= 0 OR X.[RouteID] = @RouteID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR X.[RegionID] = @RegionID)
    AND    (ISNULL(@Status, -1) < 0 OR X.[Status] = @Status)
    ORDER BY X.[Airport], OT.TextEN, X.[Order], RT.TextEN, X.[RouteRegionsID]
    OPTION (RECOMPILE);
END
GO

/* Kontrol: yetki eşlemeleri (beklenen: Type 101 ve 103 -> 10224 ve 12260, türsüz 10224, 12295, 10225). */
SELECT [system].[EntityFormID]('RouteRegions', 101) AS [RouteRegions101],
       [system].[EntityFormID]('RouteSubRegions', 101) AS [RouteSubRegions101],
       [system].[EntityFormID]('RouteHotels', 101) AS [RouteHotels101],
       [system].[EntityFormID]('RouteRegions', 103) AS [RouteRegions103],
       [system].[EntityFormID]('RouteSubRegions', 0) AS [RouteSubRegions0],
       [system].[EntityFormID]('RouteHotels', 0) AS [RouteHotels0];
GO
