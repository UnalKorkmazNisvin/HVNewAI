/* ============================================================================
   HappyVerse - Havaalanı Bölge Ayarları ekranı: güzergah tablolarında türe göre yetki (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-058 script'leri çalışmış olmalıdır.

   Ekran   : 12260 Havaalanı Bölge Ayarları artık RouteRegions / RouteSubRegions / RouteHotels Type 103 kayıtlarını
             tek ekranda (havalimanı > bölge > alt bölge > otel) düzenler; AirportRegions tablosu kullanılmaz (boş).
             [system].[EntityFormID] bu dosyada yeniden tanımlanır: üç tablonun Type 103 satırları 12260'a bağlanır;
             Type 101 (güzergah) türsüz satırlarda kalır (10224, 12295, 10225).
   Yordamlar: Get<X>List / Get<X>Item / Crud<X> (057) yeniden tanımlanır:
             - yetki kaydın türünden ([system].[EntityFormID](X, Type));
             - listelerde CityName; GetRouteRegionsList @View = 1 ekranın havalimanı (101'de güzergah) listesini döner;
             - UPDATE yalnızca gönderilen alanları değiştirir (NULL gelen alan korunur: Notes, Details, Codes ...);
             - CrudRouteSubRegions: yeni alt bölgede alt bölgenin otelleri eklenir, silinince otelleri de silinir.
   Sayılar : [operation].[GetEntityTypeCounts] güzergah tablolarında tür başına ve toplam (Type 0) satır döner.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve Flights (054),
   Parameters (055), AirportRegions / SubRegions (056), RouteRegions / RouteSubRegions / RouteHotels (057), Defaults
   ve yeni formlar (058), Havaalanı Bölge Ayarları türleri (059) satırları (06.12.2026).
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
                     ('RouteHotels', 103, 12260),           -- Havaalanı Bölge Ayarları: oteller (Sql\059)
                     ('RouteRegions', 0, 10224),            -- Route Settings (Sql\057)
                     ('RouteRegions', 103, 12260),          -- Havaalanı Bölge Ayarları: bölgeler (Sql\059)
                     ('RouteSubRegions', 0, 12295),         -- Route Sub Region Settings (Sql\058)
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
   tablolarını buraya devreder. Son tanım: Sql\059. */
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
   OwnerCode, OwnerName, UpperID / UpperName (havalimanında şehir, güzergahta havalimanı), RecordCount. Adlar @Language dilinde (yoksa İngilizce). */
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

    -- Yetki türe göredir: 103 Havaalanı Bölge Ayarları (12260), diğerleri türsüz satır (Sql\059).
    DECLARE @FormID int = [system].[EntityFormID]('RouteRegions', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT G.[GeographicID] AS [OwnerID], G.[GeographicCode] AS [OwnerCode],
               ISNULL(NULLIF(GT.TextUser, N''), GT.TextEN) AS [OwnerName], G.[UpperID],
               ISNULL(NULLIF(UT.TextUser, N''), UT.TextEN) AS [UpperName], ISNULL(N.[RecordCount], 0) AS [RecordCount]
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

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetRouteRegionsItem]
(
    @UserId   int,
    @RouteRegionsID int,
    @Language varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Yetki kaydın türüne göredir (kayıt yoksa türsüz satır).
    DECLARE @Type smallint = (SELECT X.[Type] FROM [operation].[RouteRegions] AS X WHERE X.[RouteRegionsID] = @RouteRegionsID);
    DECLARE @FormID int = [system].[EntityFormID]('RouteRegions', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT X.[RouteRegionsID], X.[Type], X.[AirportID], X.[RouteID], X.[CityID], X.[RegionID], X.[ReferenceID],
           X.[Order], X.[ReturnOrder], X.[Kilometer], X.[ReturnKilometer], X.[Time], X.[ReturnTime], X.[Minutes],
           X.[ReturnMinutes], X.[Multiply], X.[Amount], X.[Airport], X.[Option], X.[Notes], X.[Details],
           X.[Category], X.[Level], X.[Status], X.[CreatedBy], X.[CreatedTerminal], X.[CreatedAt], X.[UpdatedBy],
           X.[UpdatedTerminal], X.[UpdatedAt]
    FROM   [operation].[RouteRegions] AS X
    WHERE  X.[RouteRegionsID] = @RouteRegionsID
    AND    X.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: [system].[EntityFormID]('RouteRegions', Type): 103 -> 12260 Havaalanı Bölge
   Ayarları, 101 -> türsüz satır (Route Settings (10224)).
   - UPDATE yalnızca gönderilen alanları değiştirir: NULL gelen alan kayıttaki değerini korur (Sql\059).
   - Type 101: güzergah (RouteID aktif Geographics 1117; AirportID güzergahın üst kaydından yazılır, gönderilen
     farklıysa 400). Type 103: havalimanından doğrudan (RouteID 0; AirportID aktif Geographics 1116). Başka tür 400.
   - Kayıt tür + havalimanı + güzergah + bölge (1114) dörtlüsüdür: aktif kayıtlar arasında tekildir (409) ve
     güncellemede değiştirilemez (422). CityID bölgenin üst kaydından yazılır (gönderilen farklıysa 400); Airport
     havalimanının kodudur.
   - Yeni kayıtta boş ya da sıfır gelen sıra, mesafe ve süre (Time '00:00' ve dakika 0) Geographics'teki
     varsayılanlardan (TransferOrder, ReturnTransferOrder, DistanceToAirport, MinutesToAirport) gelir; eski yordam
     her zaman bunları yazıyordu.
   - Süre: Time 'SS:DD' -> Minutes, Time boşsa Minutes -> Time; dönüş için aynısı.
   - Kilometer, sıra, Multiply ve Amount eksi olamaz (400).
   - Yeni kayıtta bölgenin aktif alt bölgeleri RouteSubRegions'a, o alt bölgelerdeki aktif oteller RouteHotels'e
     eklenir (eksik olanlar; GeneratedSubRegions / GeneratedHotels). DELETE güzergahın bu bölgedeki alt bölge ve
     otel satırlarını da siler (DeletedSubRegions / DeletedHotels). Eski yordamdaki UPDATEOPERATION (alt bölgelere
     yayma) taşınmadı.
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1, GeneratedSubRegions, GeneratedHotels, DeletedSubRegions, DeletedHotels. */
CREATE OR ALTER PROCEDURE [operation].[CrudRouteRegions]
(
    @RouteRegionsID  int,
    @Type            smallint = NULL,
    @AirportID       int = NULL,
    @RouteID         int = NULL,
    @CityID          int = NULL,
    @RegionID        int = NULL,
    @ReferenceID     int = NULL,
    @Order           smallint = NULL,
    @ReturnOrder     smallint = NULL,
    @Kilometer       smallint = NULL,
    @ReturnKilometer smallint = NULL,
    @Time            varchar(5) = NULL,
    @ReturnTime      varchar(5) = NULL,
    @Minutes         smallint = NULL,
    @ReturnMinutes   smallint = NULL,
    @Multiply        numeric(6, 2) = NULL,
    @Amount          numeric(6, 2) = NULL,
    @Airport         varchar(4) = NULL,
    @Option          smallint = NULL,
    @Notes           nvarchar(180) = NULL,
    @Details         varchar(400) = NULL,
    @Category        tinyint = NULL,
    @Level           tinyint = NULL,
    @Status          tinyint = NULL,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowType    smallint;
    DECLARE @RowAirport int;
    DECLARE @RowRoute   int;
    DECLARE @RowKey     int;
    DECLARE @GeoCity    int;
    DECLARE @GeoRegion  int;
    DECLARE @GeoOrder       smallint;
    DECLARE @GeoReturnOrder smallint;
    DECLARE @GeoKilometer   smallint;
    DECLARE @GeoMinutes     smallint;
    DECLARE @TimeValue  time(0);
    DECLARE @GenSub     int = 0;
    DECLARE @GenHotel   int = 0;
    DECLARE @DelSub     int = 0;
    DECLARE @DelHotel   int = 0;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur: tablo ekranı yalnızca
        -- düzenlediği alanları gönderir; Notes, Details vb. korunur (Sql\059).
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found = 1,
                   @Type = ISNULL(@Type, X.[Type]), @AirportID = ISNULL(@AirportID, X.[AirportID]),
                   @RouteID = ISNULL(@RouteID, X.[RouteID]), @CityID = ISNULL(@CityID, X.[CityID]),
                   @RegionID = ISNULL(@RegionID, X.[RegionID]),
                   @ReferenceID = ISNULL(@ReferenceID, X.[ReferenceID]), @Order = ISNULL(@Order, X.[Order]),
                   @ReturnOrder = ISNULL(@ReturnOrder, X.[ReturnOrder]),
                   @Kilometer = ISNULL(@Kilometer, X.[Kilometer]),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, X.[ReturnKilometer]),
                   @Time = ISNULL(@Time, X.[Time]), @ReturnTime = ISNULL(@ReturnTime, X.[ReturnTime]),
                   @Minutes = ISNULL(@Minutes, X.[Minutes]),
                   @ReturnMinutes = ISNULL(@ReturnMinutes, X.[ReturnMinutes]),
                   @Multiply = ISNULL(@Multiply, X.[Multiply]), @Amount = ISNULL(@Amount, X.[Amount]),
                   @Airport = ISNULL(@Airport, X.[Airport]), @Option = ISNULL(@Option, X.[Option]),
                   @Notes = ISNULL(@Notes, X.[Notes]), @Details = ISNULL(@Details, X.[Details]),
                   @Category = ISNULL(@Category, X.[Category]), @Level = ISNULL(@Level, X.[Level]),
                   @Status = ISNULL(@Status, X.[Status])
            FROM   [operation].[RouteRegions] AS X
            WHERE  X.[RouteRegionsID] = @RouteRegionsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Type            = ISNULL(@Type, 0),
                   @AirportID       = ISNULL(@AirportID, 0),
                   @RouteID         = ISNULL(@RouteID, 0),
                   @RegionID        = ISNULL(@RegionID, 0),
                   @ReferenceID     = ISNULL(@ReferenceID, 0),
                   @Time            = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @ReturnTime      = LTRIM(RTRIM(ISNULL(@ReturnTime, ''))),
                   @Multiply        = ISNULL(@Multiply, 0),
                   @Amount          = ISNULL(@Amount, 0),
                   @Option          = ISNULL(@Option, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @RegionID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The region is required.';

            -- Tür, havalimanı, güzergah ve bağlı kayıt yalnızca yeni kayıtta denetlenir ve türetilir; güncellemede
            -- bu alanlar değişemez (422) ve tablodaki değerler korunur (aktarılan eski satırlar da güncellenebilir).
            IF @Request = 'CREATE'
            BEGIN
                IF @Type NOT IN (101, 103)
                    EXECUTE [system].[RaiseError] 400, 0, N'Type must be 101 (route) or 103 (airport).';

                -- Havalimanı / güzergah: 101'de havalimanı güzergahın üst kaydıdır, 103'te güzergah yoktur.
                IF @Type = 101
                BEGIN
                    SELECT @GeoCity = O.[UpperID]
                    FROM   [system].[Geographics] AS O
                    WHERE  O.[GeographicID] = @RouteID AND O.[GeographicType] = 1117 AND O.[Active] = 1;

                    IF @GeoCity IS NULL
                        EXECUTE [system].[RaiseError] 400, 0, N'The selected route is not valid.';
                    IF @AirportID > 0 AND @AirportID <> @GeoCity
                        EXECUTE [system].[RaiseError] 400, 0, N'The airport must match the selected route.';

                    SELECT @AirportID = @GeoCity, @GeoCity = NULL;
                END
                ELSE IF @RouteID <> 0
                    EXECUTE [system].[RaiseError] 400, 0, N'Airport records (type 103) have no route.';

                SELECT @Airport = LEFT(P.[GeographicCode], 4)
                FROM   [system].[Geographics] AS P
                WHERE  P.[GeographicID] = @AirportID AND P.[GeographicType] = 1116 AND P.[Active] = 1;

                IF @@ROWCOUNT = 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

                -- Bölge (1114) ve şehri; süre / mesafe / sıra varsayılanları bölgenin Geographics değerleridir.
                SELECT @GeoCity = G.[UpperID], @GeoRegion = G.[GeographicID], @GeoOrder = G.[TransferOrder],
                       @GeoReturnOrder = G.[ReturnTransferOrder], @GeoKilometer = G.[DistanceToAirport],
                       @GeoMinutes = G.[MinutesToAirport]
                FROM   [system].[Geographics] AS G
                WHERE  G.[GeographicID] = @RegionID AND G.[GeographicType] = 1114 AND G.[Active] = 1;

                IF @GeoRegion IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected region is not valid.';

                IF (ISNULL(@CityID, 0) > 0 AND @CityID <> ISNULL(@GeoCity, 0))
                    EXECUTE [system].[RaiseError] 400, 0, N'The city and region must match the selected region.';

                SELECT @CityID = ISNULL(@GeoCity, 0), @RegionID = ISNULL(@GeoRegion, 0);
            END;

            -- Yeni kayıtta boş / sıfır gelen sıra, mesafe ve süre Geographics varsayılanlarıdır; güncellemede
            -- gönderilmeyen sıfırdır.
            IF @Request = 'CREATE'
                SELECT @Order           = COALESCE(NULLIF(@Order, 0), @GeoOrder, 0),
                       @ReturnOrder     = COALESCE(NULLIF(@ReturnOrder, 0), @GeoReturnOrder, 0),
                       @Kilometer       = COALESCE(NULLIF(@Kilometer, 0), @GeoKilometer, 0),
                       @ReturnKilometer = COALESCE(NULLIF(@ReturnKilometer, 0), @GeoKilometer, 0),
                       @Time            = IIF(@Time = '00:00' AND ISNULL(@Minutes, 0) = 0, '', @Time),
                       @ReturnTime      = IIF(@ReturnTime = '00:00' AND ISNULL(@ReturnMinutes, 0) = 0, '', @ReturnTime),
                       @Minutes         = COALESCE(NULLIF(@Minutes, 0), ABS(@GeoMinutes) % 1440, 0),
                       @ReturnMinutes   = COALESCE(NULLIF(@ReturnMinutes, 0), ABS(@GeoMinutes) % 1440, 0);
            ELSE
                SELECT @Order           = ISNULL(@Order, 0),
                       @ReturnOrder     = ISNULL(@ReturnOrder, 0),
                       @Kilometer       = ISNULL(@Kilometer, 0),
                       @ReturnKilometer = ISNULL(@ReturnKilometer, 0),
                       @Minutes         = ISNULL(@Minutes, 0),
                       @ReturnMinutes   = ISNULL(@ReturnMinutes, 0);

            IF @Kilometer < 0 OR @ReturnKilometer < 0 OR @Order < 0 OR @ReturnOrder < 0 OR @Multiply < 0
               OR @Amount < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Distances, orders and amounts cannot be negative.';

            IF @Time <> ''
            BEGIN
                SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
                SET @Minutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @Minutes < 0 OR @Minutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The time minutes must be between 0 and 1439.';
                SET @Time = CONVERT(varchar(5), DATEADD(MINUTE, @Minutes, CAST('00:00' AS time(0))), 108);
            END;
            IF @ReturnTime <> ''
            BEGIN
                SET @TimeValue = IIF(@ReturnTime LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @ReturnTime), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time must be in HH:MM format.';
                SET @ReturnMinutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @ReturnMinutes < 0 OR @ReturnMinutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time minutes must be between 0 and 1439.';
                SET @ReturnTime = CONVERT(varchar(5), DATEADD(MINUTE, @ReturnMinutes, CAST('00:00' AS time(0))), 108);
            END;
        END;

        -- Yetki kaydın türüne göredir: 103 Havaalanı Bölge Ayarları (12260), diğerleri türsüz satır (Sql\059).
        -- Silmede tür kayıttan okunur (kayıt yoksa türsüz satır; ardından 404).
        IF @Request = 'DELETE'
            SELECT @RowType = X.[Type]
            FROM   [operation].[RouteRegions] AS X
            WHERE  X.[RouteRegionsID] = @RouteRegionsID
            AND    X.[Active] = 1;

        SET @FormID = [system].[EntityFormID]('RouteRegions', IIF(@Request = 'DELETE', @RowType, @Type));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowType    = X.[Type],
                   @RowAirport = X.[AirportID],
                   @RowRoute   = X.[RouteID],
                   @RowKey     = X.[RegionID]
            FROM   [operation].[RouteRegions] AS X WITH (UPDLOCK, ROWLOCK)
            WHERE  X.[RouteRegionsID] = @RouteRegionsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@Type <> @RowType OR @AirportID <> @RowAirport OR @RouteID <> @RowRoute
                                        OR @RegionID <> @RowKey)
                EXECUTE [system].[RaiseError] 422, 0, N'The type, airport, route and region of a record cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF EXISTS (SELECT 1
                       FROM   [operation].[RouteRegions] AS X WITH (UPDLOCK, HOLDLOCK)
                       WHERE  X.[Active]    = 1
                       AND    X.[Type]      = @Type
                       AND    X.[AirportID] = @AirportID
                       AND    X.[RouteID]   = @RouteID
                       AND    X.[RegionID] = @RegionID)
                EXECUTE [system].[RaiseError] 409, 0, N'This region is already set for the route.';

            SET @RouteRegionsID = NEXT VALUE FOR [operation].[RouteRegionsID];

            INSERT INTO [operation].[RouteRegions]
                ([RouteRegionsID], [Type], [AirportID], [RouteID], [CityID], [RegionID], [ReferenceID], [Order],
                 [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes], [ReturnMinutes],
                 [Multiply], [Amount], [Airport], [Option], [Notes], [Details], [Category], [Level], [Status],
                 [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@RouteRegionsID, @Type, @AirportID, @RouteID, @CityID, @RegionID, @ReferenceID, @Order,
                 @ReturnOrder, @Kilometer, @ReturnKilometer, @Time, @ReturnTime, @Minutes, @ReturnMinutes,
                 @Multiply, @Amount, @Airport, @Option, @Notes, @Details, @Category, @Level, @Status, 1, @UserId,
                 @UserTerminal);

            -- Eski CrudRouteRegions gibi: bölgenin aktif alt bölgeleri (1115, Status 1) güzergaha, o alt bölgelerdeki
            -- aktif oteller ([common].[Hotels]) güzergah otellerine eklenir. Varsayılanlar alt bölgenin Geographics
            -- değerleridir; zaten kayıtlı olanlar atlanır (set-based; ID kolon varsayılanından gelir).
            INSERT INTO [operation].[RouteSubRegions]
                ([Type], [AirportID], [RouteID], [CityID], [RegionID], [SubRegionID], [ReferenceID], [Order],
                 [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes], [ReturnMinutes],
                 [Multiply], [Amount], [Airport], [Option], [Active], [CreatedBy], [CreatedTerminal])
            SELECT @Type, @AirportID, @RouteID, @CityID, @RegionID, S.[GeographicID], 0, S.[TransferOrder],
                   S.[ReturnTransferOrder], S.[DistanceToAirport], S.[DistanceToAirport],
                   CONVERT(varchar(5), DATEADD(MINUTE, S.[MinutesToAirport] % 1440, CAST('00:00' AS time(0))), 108),
                   CONVERT(varchar(5), DATEADD(MINUTE, S.[MinutesToAirport] % 1440, CAST('00:00' AS time(0))), 108),
                   S.[MinutesToAirport], S.[MinutesToAirport], 0, 0, @Airport, @Option, 1, @UserId, @UserTerminal
            FROM   [system].[Geographics] AS S
            WHERE  S.[GeographicType] = 1115
            AND    S.[UpperID]        = @RegionID
            AND    S.[Status]         = 1
            AND    S.[Active]         = 1
            AND    S.[TruvaID]       >= 0
            AND    NOT EXISTS (SELECT 1
                               FROM   [operation].[RouteSubRegions] AS X WITH (UPDLOCK, HOLDLOCK)
                               WHERE  X.[Active]      = 1
                               AND    X.[Type]        = @Type
                               AND    X.[AirportID]   = @AirportID
                               AND    X.[RouteID]     = @RouteID
                               AND    X.[SubRegionID] = S.[GeographicID]);

            SET @GenSub = @@ROWCOUNT;

            INSERT INTO [operation].[RouteHotels]
                ([Type], [AirportID], [RouteID], [CityID], [RegionID], [SubRegionID], [HotelID], [ReferenceID],
                 [Order], [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes],
                 [ReturnMinutes], [Multiply], [Amount], [Airport], [Option], [Active], [CreatedBy], [CreatedTerminal])
            SELECT @Type, @AirportID, @RouteID, @CityID, @RegionID, S.[GeographicID], H.[HotelID], 0,
                   S.[TransferOrder], S.[ReturnTransferOrder], S.[DistanceToAirport], S.[DistanceToAirport],
                   CONVERT(varchar(5), DATEADD(MINUTE, S.[MinutesToAirport] % 1440, CAST('00:00' AS time(0))), 108),
                   CONVERT(varchar(5), DATEADD(MINUTE, S.[MinutesToAirport] % 1440, CAST('00:00' AS time(0))), 108),
                   S.[MinutesToAirport], S.[MinutesToAirport], 0, 0, @Airport, @Option, 1, @UserId, @UserTerminal
            FROM   [system].[Geographics] AS S
                   INNER JOIN [common].[Hotels] AS H
                           ON  H.[SubRegionID] = S.[GeographicID]
                           AND H.[Status]      = 1
                           AND H.[Active]      = 1
            WHERE  S.[GeographicType] = 1115
            AND    S.[UpperID]        = @RegionID
            AND    S.[Status]         = 1
            AND    S.[Active]         = 1
            AND    S.[TruvaID]       >= 0
            AND    NOT EXISTS (SELECT 1
                               FROM   [operation].[RouteHotels] AS X WITH (UPDLOCK, HOLDLOCK)
                               WHERE  X.[Active]    = 1
                               AND    X.[Type]      = @Type
                               AND    X.[AirportID] = @AirportID
                               AND    X.[RouteID]   = @RouteID
                               AND    X.[HotelID]   = H.[HotelID]);

            SET @GenHotel = @@ROWCOUNT;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[RouteRegions]
            SET    [ReferenceID] = @ReferenceID, [Order] = @Order, [ReturnOrder] = @ReturnOrder,
                   [Kilometer] = @Kilometer, [ReturnKilometer] = @ReturnKilometer, [Time] = @Time,
                   [ReturnTime] = @ReturnTime, [Minutes] = @Minutes, [ReturnMinutes] = @ReturnMinutes,
                   [Multiply] = @Multiply, [Amount] = @Amount, [Option] = @Option, [Notes] = @Notes,
                   [Details] = @Details, [Category] = @Category, [Level] = @Level, [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [RouteRegionsID] = @RouteRegionsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[RouteRegions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [RouteRegionsID] = @RouteRegionsID
            AND    [Active] = 1;

            -- Eski yordam gibi: güzergahın bu bölgedeki alt bölge ve otel satırları da silinir.
            UPDATE [operation].[RouteSubRegions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [Active]    = 1
            AND    [Type]      = @RowType
            AND    [AirportID] = @RowAirport
            AND    [RouteID]   = @RowRoute
            AND    [RegionID]  = @RowKey;

            SET @DelSub = @@ROWCOUNT;

            UPDATE [operation].[RouteHotels]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [Active]    = 1
            AND    [Type]      = @RowType
            AND    [AirportID] = @RowAirport
            AND    [RouteID]   = @RowRoute
            AND    [RegionID]  = @RowKey;

            SET @DelHotel = @@ROWCOUNT;
        END;

        COMMIT TRANSACTION;

        SELECT @RouteRegionsID AS ItemID, 1 AS RequestResult, @GenSub AS GeneratedSubRegions,
               @GenHotel AS GeneratedHotels, @DelSub AS DeletedSubRegions, @DelHotel AS DeletedHotels;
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


/* Aktif güzergah alt bölgeleri (havalimanından süre, mesafe, sıra). Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @Type: 101 güzergah, 103 havalimanından doğrudan; @AirportID: havalimanı (1116); @RouteID: güzergah (1117);
   @RegionID: bölge (1114). Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [operation].[GetRouteSubRegionsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @Type        smallint   = 0,
    @AirportID   int        = 0,
    @RouteID     int        = 0,
    @RegionID    int        = 0,
    @Status      smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Yetki türe göredir: 103 Havaalanı Bölge Ayarları (12260), diğerleri türsüz satır (Sql\059).
    DECLARE @FormID int = [system].[EntityFormID]('RouteSubRegions', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT X.[RouteSubRegionsID], X.[Type], X.[AirportID], X.[Airport], X.[RouteID],
           ISNULL(NULLIF(OT.TextUser, N''), OT.TextEN) AS [RouteName], X.[CityID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CityName], X.[RegionID],
           ISNULL(NULLIF(RT.TextUser, N''), RT.TextEN) AS [RegionName], X.[SubRegionID],
           ISNULL(NULLIF(ST.TextUser, N''), ST.TextEN) AS [SubRegionName], X.[ReferenceID], X.[Order],
           X.[ReturnOrder], X.[Kilometer], X.[ReturnKilometer], X.[Time], X.[ReturnTime], X.[Minutes],
           X.[ReturnMinutes], X.[Multiply], X.[Amount], X.[Option], X.[Category], X.[Level], X.[Status]
    FROM   [operation].[RouteSubRegions] AS X
           LEFT JOIN [system].[Geographics] AS O
                  ON  O.[GeographicID] = X.[RouteID]
           OUTER APPLY [system].[CaptionTexts](O.[GeographicName], @Language) AS OT
           LEFT JOIN [system].[Geographics] AS R
                  ON  R.[GeographicID] = X.[RegionID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
           LEFT JOIN [system].[Geographics] AS C
                  ON  C.[GeographicID] = X.[CityID]
           OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
           LEFT JOIN [system].[Geographics] AS S
                  ON  S.[GeographicID] = X.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](S.[GeographicName], @Language) AS ST
    WHERE  X.[Active] = 1
    AND    (ISNULL(@Type, 0) <= 0 OR X.[Type] = @Type)
    AND    (ISNULL(@AirportID, 0) <= 0 OR X.[AirportID] = @AirportID)
    AND    (ISNULL(@RouteID, 0) <= 0 OR X.[RouteID] = @RouteID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR X.[RegionID] = @RegionID)
    AND    (ISNULL(@Status, -1) < 0 OR X.[Status] = @Status)
    ORDER BY X.[Airport], OT.TextEN, X.[Order], RT.TextEN, ST.TextEN, X.[RouteSubRegionsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetRouteSubRegionsItem]
(
    @UserId   int,
    @RouteSubRegionsID int,
    @Language varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Yetki kaydın türüne göredir (kayıt yoksa türsüz satır).
    DECLARE @Type smallint = (SELECT X.[Type] FROM [operation].[RouteSubRegions] AS X WHERE X.[RouteSubRegionsID] = @RouteSubRegionsID);
    DECLARE @FormID int = [system].[EntityFormID]('RouteSubRegions', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT X.[RouteSubRegionsID], X.[Type], X.[AirportID], X.[RouteID], X.[CityID], X.[RegionID], X.[SubRegionID],
           X.[ReferenceID], X.[Order], X.[ReturnOrder], X.[Kilometer], X.[ReturnKilometer], X.[Time],
           X.[ReturnTime], X.[Minutes], X.[ReturnMinutes], X.[Multiply], X.[Amount], X.[Airport], X.[Option],
           X.[Notes], X.[Details], X.[Category], X.[Level], X.[Status], X.[CreatedBy], X.[CreatedTerminal],
           X.[CreatedAt], X.[UpdatedBy], X.[UpdatedTerminal], X.[UpdatedAt]
    FROM   [operation].[RouteSubRegions] AS X
    WHERE  X.[RouteSubRegionsID] = @RouteSubRegionsID
    AND    X.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: [system].[EntityFormID]('RouteSubRegions', Type): 103 -> 12260 Havaalanı Bölge
   Ayarları, 101 -> türsüz satır (Route Sub Region Settings (12295)).
   - UPDATE yalnızca gönderilen alanları değiştirir: NULL gelen alan kayıttaki değerini korur (Sql\059).
   - Type 101: güzergah (RouteID aktif Geographics 1117; AirportID güzergahın üst kaydından yazılır, gönderilen
     farklıysa 400). Type 103: havalimanından doğrudan (RouteID 0; AirportID aktif Geographics 1116). Başka tür 400.
   - Kayıt tür + havalimanı + güzergah + alt bölge (1115) dörtlüsüdür: aktif kayıtlar arasında tekildir (409) ve
     güncellemede değiştirilemez (422). RegionID alt bölgenin, CityID bölgenin üst kaydından yazılır (gönderilen farklıysa 400); Airport
     havalimanının kodudur.
   - Yeni kayıtta boş ya da sıfır gelen sıra, mesafe ve süre (Time '00:00' ve dakika 0) Geographics'teki
     varsayılanlardan (TransferOrder, ReturnTransferOrder, DistanceToAirport, MinutesToAirport) gelir; eski yordam
     her zaman bunları yazıyordu.
   - Süre: Time 'SS:DD' -> Minutes, Time boşsa Minutes -> Time; dönüş için aynısı.
   - Kilometer, sıra, Multiply ve Amount eksi olamaz (400).
   - Yeni alt bölgede alt bölgenin aktif otelleri RouteHotels'e eklenir (eksik olanlar; GeneratedHotels). DELETE
     güzergahın bu alt bölgedeki otel satırlarını da siler (DeletedHotels).
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1, GeneratedHotels, DeletedHotels. */
CREATE OR ALTER PROCEDURE [operation].[CrudRouteSubRegions]
(
    @RouteSubRegionsID int,
    @Type              smallint = NULL,
    @AirportID         int = NULL,
    @RouteID           int = NULL,
    @CityID            int = NULL,
    @RegionID          int = NULL,
    @SubRegionID       int = NULL,
    @ReferenceID       int = NULL,
    @Order             smallint = NULL,
    @ReturnOrder       smallint = NULL,
    @Kilometer         smallint = NULL,
    @ReturnKilometer   smallint = NULL,
    @Time              varchar(5) = NULL,
    @ReturnTime        varchar(5) = NULL,
    @Minutes           smallint = NULL,
    @ReturnMinutes     smallint = NULL,
    @Multiply          numeric(6, 2) = NULL,
    @Amount            numeric(6, 2) = NULL,
    @Airport           varchar(4) = NULL,
    @Option            smallint = NULL,
    @Notes             nvarchar(180) = NULL,
    @Details           varchar(400) = NULL,
    @Category          tinyint = NULL,
    @Level             tinyint = NULL,
    @Status            tinyint = NULL,
    @UserId            int,
    @UserTerminal      nvarchar(60),
    @Request           varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowType    smallint;
    DECLARE @RowAirport int;
    DECLARE @RowRoute   int;
    DECLARE @RowKey     int;
    DECLARE @GeoCity    int;
    DECLARE @GeoRegion  int;
    DECLARE @GeoSub     int;
    DECLARE @GeoOrder       smallint;
    DECLARE @GeoReturnOrder smallint;
    DECLARE @GeoKilometer   smallint;
    DECLARE @GeoMinutes     smallint;
    DECLARE @TimeValue  time(0);
    DECLARE @GenHotel   int = 0;
    DECLARE @DelHotel   int = 0;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur: tablo ekranı yalnızca
        -- düzenlediği alanları gönderir; Notes, Details vb. korunur (Sql\059).
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found = 1,
                   @Type = ISNULL(@Type, X.[Type]), @AirportID = ISNULL(@AirportID, X.[AirportID]),
                   @RouteID = ISNULL(@RouteID, X.[RouteID]), @CityID = ISNULL(@CityID, X.[CityID]),
                   @RegionID = ISNULL(@RegionID, X.[RegionID]),
                   @SubRegionID = ISNULL(@SubRegionID, X.[SubRegionID]),
                   @ReferenceID = ISNULL(@ReferenceID, X.[ReferenceID]), @Order = ISNULL(@Order, X.[Order]),
                   @ReturnOrder = ISNULL(@ReturnOrder, X.[ReturnOrder]),
                   @Kilometer = ISNULL(@Kilometer, X.[Kilometer]),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, X.[ReturnKilometer]),
                   @Time = ISNULL(@Time, X.[Time]), @ReturnTime = ISNULL(@ReturnTime, X.[ReturnTime]),
                   @Minutes = ISNULL(@Minutes, X.[Minutes]),
                   @ReturnMinutes = ISNULL(@ReturnMinutes, X.[ReturnMinutes]),
                   @Multiply = ISNULL(@Multiply, X.[Multiply]), @Amount = ISNULL(@Amount, X.[Amount]),
                   @Airport = ISNULL(@Airport, X.[Airport]), @Option = ISNULL(@Option, X.[Option]),
                   @Notes = ISNULL(@Notes, X.[Notes]), @Details = ISNULL(@Details, X.[Details]),
                   @Category = ISNULL(@Category, X.[Category]), @Level = ISNULL(@Level, X.[Level]),
                   @Status = ISNULL(@Status, X.[Status])
            FROM   [operation].[RouteSubRegions] AS X
            WHERE  X.[RouteSubRegionsID] = @RouteSubRegionsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Type            = ISNULL(@Type, 0),
                   @AirportID       = ISNULL(@AirportID, 0),
                   @RouteID         = ISNULL(@RouteID, 0),
                   @SubRegionID     = ISNULL(@SubRegionID, 0),
                   @ReferenceID     = ISNULL(@ReferenceID, 0),
                   @Time            = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @ReturnTime      = LTRIM(RTRIM(ISNULL(@ReturnTime, ''))),
                   @Multiply        = ISNULL(@Multiply, 0),
                   @Amount          = ISNULL(@Amount, 0),
                   @Option          = ISNULL(@Option, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @SubRegionID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The sub-region is required.';

            -- Tür, havalimanı, güzergah ve bağlı kayıt yalnızca yeni kayıtta denetlenir ve türetilir; güncellemede
            -- bu alanlar değişemez (422) ve tablodaki değerler korunur (aktarılan eski satırlar da güncellenebilir).
            IF @Request = 'CREATE'
            BEGIN
                IF @Type NOT IN (101, 103)
                    EXECUTE [system].[RaiseError] 400, 0, N'Type must be 101 (route) or 103 (airport).';

                -- Havalimanı / güzergah: 101'de havalimanı güzergahın üst kaydıdır, 103'te güzergah yoktur.
                IF @Type = 101
                BEGIN
                    SELECT @GeoCity = O.[UpperID]
                    FROM   [system].[Geographics] AS O
                    WHERE  O.[GeographicID] = @RouteID AND O.[GeographicType] = 1117 AND O.[Active] = 1;

                    IF @GeoCity IS NULL
                        EXECUTE [system].[RaiseError] 400, 0, N'The selected route is not valid.';
                    IF @AirportID > 0 AND @AirportID <> @GeoCity
                        EXECUTE [system].[RaiseError] 400, 0, N'The airport must match the selected route.';

                    SELECT @AirportID = @GeoCity, @GeoCity = NULL;
                END
                ELSE IF @RouteID <> 0
                    EXECUTE [system].[RaiseError] 400, 0, N'Airport records (type 103) have no route.';

                SELECT @Airport = LEFT(P.[GeographicCode], 4)
                FROM   [system].[Geographics] AS P
                WHERE  P.[GeographicID] = @AirportID AND P.[GeographicType] = 1116 AND P.[Active] = 1;

                IF @@ROWCOUNT = 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

                -- Alt bölge (1115), bölgesi ve şehri; varsayılanlar alt bölgenin Geographics değerleridir.
                SELECT @GeoSub = S.[GeographicID], @GeoRegion = S.[UpperID], @GeoCity = R.[UpperID],
                       @GeoOrder = S.[TransferOrder], @GeoReturnOrder = S.[ReturnTransferOrder],
                       @GeoKilometer = S.[DistanceToAirport], @GeoMinutes = S.[MinutesToAirport]
                FROM   [system].[Geographics] AS S
                       INNER JOIN [system].[Geographics] AS R
                               ON  R.[GeographicID] = S.[UpperID]
                WHERE  S.[GeographicID] = @SubRegionID AND S.[GeographicType] = 1115 AND S.[Active] = 1;

                IF @GeoSub IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected sub-region is not valid.';

                IF (ISNULL(@RegionID, 0) > 0 AND @RegionID <> ISNULL(@GeoRegion, 0))
                   OR (ISNULL(@CityID, 0) > 0 AND @CityID <> ISNULL(@GeoCity, 0))
                    EXECUTE [system].[RaiseError] 400, 0, N'The city and region must match the selected sub-region.';

                SELECT @CityID = ISNULL(@GeoCity, 0), @RegionID = ISNULL(@GeoRegion, 0);
            END;

            -- Yeni kayıtta boş / sıfır gelen sıra, mesafe ve süre Geographics varsayılanlarıdır; güncellemede
            -- gönderilmeyen sıfırdır.
            IF @Request = 'CREATE'
                SELECT @Order           = COALESCE(NULLIF(@Order, 0), @GeoOrder, 0),
                       @ReturnOrder     = COALESCE(NULLIF(@ReturnOrder, 0), @GeoReturnOrder, 0),
                       @Kilometer       = COALESCE(NULLIF(@Kilometer, 0), @GeoKilometer, 0),
                       @ReturnKilometer = COALESCE(NULLIF(@ReturnKilometer, 0), @GeoKilometer, 0),
                       @Time            = IIF(@Time = '00:00' AND ISNULL(@Minutes, 0) = 0, '', @Time),
                       @ReturnTime      = IIF(@ReturnTime = '00:00' AND ISNULL(@ReturnMinutes, 0) = 0, '', @ReturnTime),
                       @Minutes         = COALESCE(NULLIF(@Minutes, 0), ABS(@GeoMinutes) % 1440, 0),
                       @ReturnMinutes   = COALESCE(NULLIF(@ReturnMinutes, 0), ABS(@GeoMinutes) % 1440, 0);
            ELSE
                SELECT @Order           = ISNULL(@Order, 0),
                       @ReturnOrder     = ISNULL(@ReturnOrder, 0),
                       @Kilometer       = ISNULL(@Kilometer, 0),
                       @ReturnKilometer = ISNULL(@ReturnKilometer, 0),
                       @Minutes         = ISNULL(@Minutes, 0),
                       @ReturnMinutes   = ISNULL(@ReturnMinutes, 0);

            IF @Kilometer < 0 OR @ReturnKilometer < 0 OR @Order < 0 OR @ReturnOrder < 0 OR @Multiply < 0
               OR @Amount < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Distances, orders and amounts cannot be negative.';

            IF @Time <> ''
            BEGIN
                SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
                SET @Minutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @Minutes < 0 OR @Minutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The time minutes must be between 0 and 1439.';
                SET @Time = CONVERT(varchar(5), DATEADD(MINUTE, @Minutes, CAST('00:00' AS time(0))), 108);
            END;
            IF @ReturnTime <> ''
            BEGIN
                SET @TimeValue = IIF(@ReturnTime LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @ReturnTime), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time must be in HH:MM format.';
                SET @ReturnMinutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @ReturnMinutes < 0 OR @ReturnMinutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time minutes must be between 0 and 1439.';
                SET @ReturnTime = CONVERT(varchar(5), DATEADD(MINUTE, @ReturnMinutes, CAST('00:00' AS time(0))), 108);
            END;
        END;

        -- Yetki kaydın türüne göredir: 103 Havaalanı Bölge Ayarları (12260), diğerleri türsüz satır (Sql\059).
        -- Silmede tür kayıttan okunur (kayıt yoksa türsüz satır; ardından 404).
        IF @Request = 'DELETE'
            SELECT @RowType = X.[Type]
            FROM   [operation].[RouteSubRegions] AS X
            WHERE  X.[RouteSubRegionsID] = @RouteSubRegionsID
            AND    X.[Active] = 1;

        SET @FormID = [system].[EntityFormID]('RouteSubRegions', IIF(@Request = 'DELETE', @RowType, @Type));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowType    = X.[Type],
                   @RowAirport = X.[AirportID],
                   @RowRoute   = X.[RouteID],
                   @RowKey     = X.[SubRegionID]
            FROM   [operation].[RouteSubRegions] AS X WITH (UPDLOCK, ROWLOCK)
            WHERE  X.[RouteSubRegionsID] = @RouteSubRegionsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@Type <> @RowType OR @AirportID <> @RowAirport OR @RouteID <> @RowRoute
                                        OR @SubRegionID <> @RowKey)
                EXECUTE [system].[RaiseError] 422, 0, N'The type, airport, route and sub-region of a record cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF EXISTS (SELECT 1
                       FROM   [operation].[RouteSubRegions] AS X WITH (UPDLOCK, HOLDLOCK)
                       WHERE  X.[Active]    = 1
                       AND    X.[Type]      = @Type
                       AND    X.[AirportID] = @AirportID
                       AND    X.[RouteID]   = @RouteID
                       AND    X.[SubRegionID] = @SubRegionID)
                EXECUTE [system].[RaiseError] 409, 0, N'This sub-region is already set for the route.';

            SET @RouteSubRegionsID = NEXT VALUE FOR [operation].[RouteSubRegionsID];

            INSERT INTO [operation].[RouteSubRegions]
                ([RouteSubRegionsID], [Type], [AirportID], [RouteID], [CityID], [RegionID], [SubRegionID],
                 [ReferenceID], [Order], [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime],
                 [Minutes], [ReturnMinutes], [Multiply], [Amount], [Airport], [Option], [Notes], [Details],
                 [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@RouteSubRegionsID, @Type, @AirportID, @RouteID, @CityID, @RegionID, @SubRegionID, @ReferenceID,
                 @Order, @ReturnOrder, @Kilometer, @ReturnKilometer, @Time, @ReturnTime, @Minutes, @ReturnMinutes,
                 @Multiply, @Amount, @Airport, @Option, @Notes, @Details, @Category, @Level, @Status, 1, @UserId,
                 @UserTerminal);

            -- Yeni alt bölgenin aktif otelleri ([common].[Hotels], Status 1) güzergah otellerine eklenir (eksik olanlar;
            -- sıra, mesafe ve süre bu kaydınki). Bölge eklemedeki (CrudRouteRegions) zincirin alt bölge karşılığı.
            INSERT INTO [operation].[RouteHotels]
                ([Type], [AirportID], [RouteID], [CityID], [RegionID], [SubRegionID], [HotelID], [ReferenceID],
                 [Order], [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes],
                 [ReturnMinutes], [Multiply], [Amount], [Airport], [Option], [Active], [CreatedBy], [CreatedTerminal])
            SELECT @Type, @AirportID, @RouteID, @CityID, @RegionID, @SubRegionID, H.[HotelID], 0, @Order,
                   @ReturnOrder, @Kilometer, @ReturnKilometer, @Time, @ReturnTime, @Minutes, @ReturnMinutes, @Multiply,
                   0, @Airport, @Option, 1, @UserId, @UserTerminal
            FROM   [common].[Hotels] AS H
            WHERE  H.[SubRegionID] = @SubRegionID
            AND    H.[Status]      = 1
            AND    H.[Active]      = 1
            AND    NOT EXISTS (SELECT 1
                               FROM   [operation].[RouteHotels] AS X WITH (UPDLOCK, HOLDLOCK)
                               WHERE  X.[Active]    = 1
                               AND    X.[Type]      = @Type
                               AND    X.[AirportID] = @AirportID
                               AND    X.[RouteID]   = @RouteID
                               AND    X.[HotelID]   = H.[HotelID]);

            SET @GenHotel = @@ROWCOUNT;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[RouteSubRegions]
            SET    [ReferenceID] = @ReferenceID, [Order] = @Order, [ReturnOrder] = @ReturnOrder,
                   [Kilometer] = @Kilometer, [ReturnKilometer] = @ReturnKilometer, [Time] = @Time,
                   [ReturnTime] = @ReturnTime, [Minutes] = @Minutes, [ReturnMinutes] = @ReturnMinutes,
                   [Multiply] = @Multiply, [Amount] = @Amount, [Option] = @Option, [Notes] = @Notes,
                   [Details] = @Details, [Category] = @Category, [Level] = @Level, [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [RouteSubRegionsID] = @RouteSubRegionsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[RouteSubRegions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [RouteSubRegionsID] = @RouteSubRegionsID
            AND    [Active] = 1;

            -- Alt bölge listeden silinince güzergahın o alt bölgedeki otelleri de silinir (ekranda sahipsiz kalmasınlar).
            UPDATE [operation].[RouteHotels]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [Active]      = 1
            AND    [Type]        = @RowType
            AND    [AirportID]   = @RowAirport
            AND    [RouteID]     = @RowRoute
            AND    [SubRegionID] = @RowKey;

            SET @DelHotel = @@ROWCOUNT;
        END;

        COMMIT TRANSACTION;

        SELECT @RouteSubRegionsID AS ItemID, 1 AS RequestResult, @GenHotel AS GeneratedHotels, @DelHotel AS DeletedHotels;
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


/* Aktif güzergah otelleri (havalimanından süre, mesafe, sıra). Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @Type: 101 güzergah, 103 havalimanından doğrudan; @AirportID: havalimanı (1116); @RouteID: güzergah (1117);
   @RegionID: bölge (1114); @SubRegionID: alt bölge (1115). Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [operation].[GetRouteHotelsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @Type        smallint   = 0,
    @AirportID   int        = 0,
    @RouteID     int        = 0,
    @RegionID    int        = 0,
    @SubRegionID int        = 0,
    @Status      smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Yetki türe göredir: 103 Havaalanı Bölge Ayarları (12260), diğerleri türsüz satır (Sql\059).
    DECLARE @FormID int = [system].[EntityFormID]('RouteHotels', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT X.[RouteHotelsID], X.[Type], X.[AirportID], X.[Airport], X.[RouteID],
           ISNULL(NULLIF(OT.TextUser, N''), OT.TextEN) AS [RouteName], X.[CityID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CityName], X.[RegionID],
           ISNULL(NULLIF(RT.TextUser, N''), RT.TextEN) AS [RegionName], X.[SubRegionID],
           ISNULL(NULLIF(ST.TextUser, N''), ST.TextEN) AS [SubRegionName], X.[HotelID],
           ISNULL(NULLIF(HT.TextUser, N''), HT.TextEN) AS [HotelName], X.[ReferenceID], X.[Order], X.[ReturnOrder],
           X.[Kilometer], X.[ReturnKilometer], X.[Time], X.[ReturnTime], X.[Minutes], X.[ReturnMinutes],
           X.[Multiply], X.[Amount], X.[Codes], X.[Option], X.[Category], X.[Level], X.[Status]
    FROM   [operation].[RouteHotels] AS X
           LEFT JOIN [system].[Geographics] AS O
                  ON  O.[GeographicID] = X.[RouteID]
           OUTER APPLY [system].[CaptionTexts](O.[GeographicName], @Language) AS OT
           LEFT JOIN [system].[Geographics] AS R
                  ON  R.[GeographicID] = X.[RegionID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
           LEFT JOIN [system].[Geographics] AS C
                  ON  C.[GeographicID] = X.[CityID]
           OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
           LEFT JOIN [system].[Geographics] AS S
                  ON  S.[GeographicID] = X.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](S.[GeographicName], @Language) AS ST
           LEFT JOIN [common].[Hotels] AS H
                  ON  H.[HotelID] = X.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HT
    WHERE  X.[Active] = 1
    AND    (ISNULL(@Type, 0) <= 0 OR X.[Type] = @Type)
    AND    (ISNULL(@AirportID, 0) <= 0 OR X.[AirportID] = @AirportID)
    AND    (ISNULL(@RouteID, 0) <= 0 OR X.[RouteID] = @RouteID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR X.[RegionID] = @RegionID)
    AND    (ISNULL(@SubRegionID, 0) <= 0 OR X.[SubRegionID] = @SubRegionID)
    AND    (ISNULL(@Status, -1) < 0 OR X.[Status] = @Status)
    ORDER BY X.[Airport], OT.TextEN, X.[Order], RT.TextEN, ST.TextEN, HT.TextEN, X.[RouteHotelsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetRouteHotelsItem]
(
    @UserId   int,
    @RouteHotelsID int,
    @Language varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Yetki kaydın türüne göredir (kayıt yoksa türsüz satır).
    DECLARE @Type smallint = (SELECT X.[Type] FROM [operation].[RouteHotels] AS X WHERE X.[RouteHotelsID] = @RouteHotelsID);
    DECLARE @FormID int = [system].[EntityFormID]('RouteHotels', @Type);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT X.[RouteHotelsID], X.[Type], X.[AirportID], X.[RouteID], X.[CityID], X.[RegionID], X.[SubRegionID],
           X.[HotelID], X.[ReferenceID], X.[Order], X.[ReturnOrder], X.[Kilometer], X.[ReturnKilometer], X.[Time],
           X.[ReturnTime], X.[Minutes], X.[ReturnMinutes], X.[Multiply], X.[Amount], X.[Airport], X.[Codes],
           X.[Option], X.[Notes], X.[Details], X.[Category], X.[Level], X.[Status], X.[CreatedBy],
           X.[CreatedTerminal], X.[CreatedAt], X.[UpdatedBy], X.[UpdatedTerminal], X.[UpdatedAt]
    FROM   [operation].[RouteHotels] AS X
    WHERE  X.[RouteHotelsID] = @RouteHotelsID
    AND    X.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: [system].[EntityFormID]('RouteHotels', Type): 103 -> 12260 Havaalanı Bölge
   Ayarları, 101 -> türsüz satır (Hotel Settings (10225)).
   - UPDATE yalnızca gönderilen alanları değiştirir: NULL gelen alan kayıttaki değerini korur (Sql\059).
   - Type 101: güzergah (RouteID aktif Geographics 1117; AirportID güzergahın üst kaydından yazılır, gönderilen
     farklıysa 400). Type 103: havalimanından doğrudan (RouteID 0; AirportID aktif Geographics 1116). Başka tür 400.
   - Kayıt tür + havalimanı + güzergah + otel ([common].[Hotels]) dörtlüsüdür: aktif kayıtlar arasında tekildir (409) ve
     güncellemede değiştirilemez (422). SubRegionID otelin alt bölgesinden, RegionID ve CityID onun üst kayıtlarından yazılır (gönderilen farklıysa 400); Airport
     havalimanının kodudur.
   - Yeni kayıtta boş ya da sıfır gelen sıra, mesafe ve süre (Time '00:00' ve dakika 0) Geographics'teki
     varsayılanlardan (TransferOrder, ReturnTransferOrder, DistanceToAirport, MinutesToAirport) gelir; eski yordam
     her zaman bunları yazıyordu.
   - Süre: Time 'SS:DD' -> Minutes, Time boşsa Minutes -> Time; dönüş için aynısı.
   - Kilometer, sıra, Multiply ve Amount eksi olamaz (400).
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudRouteHotels]
(
    @RouteHotelsID   int,
    @Type            smallint = NULL,
    @AirportID       int = NULL,
    @RouteID         int = NULL,
    @CityID          int = NULL,
    @RegionID        int = NULL,
    @SubRegionID     int = NULL,
    @HotelID         int = NULL,
    @ReferenceID     int = NULL,
    @Order           smallint = NULL,
    @ReturnOrder     smallint = NULL,
    @Kilometer       smallint = NULL,
    @ReturnKilometer smallint = NULL,
    @Time            varchar(5) = NULL,
    @ReturnTime      varchar(5) = NULL,
    @Minutes         smallint = NULL,
    @ReturnMinutes   smallint = NULL,
    @Multiply        numeric(6, 2) = NULL,
    @Amount          numeric(6, 2) = NULL,
    @Airport         varchar(4) = NULL,
    @Codes           varchar(14) = NULL,
    @Option          smallint = NULL,
    @Notes           nvarchar(180) = NULL,
    @Details         varchar(400) = NULL,
    @Category        tinyint = NULL,
    @Level           tinyint = NULL,
    @Status          tinyint = NULL,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowType    smallint;
    DECLARE @RowAirport int;
    DECLARE @RowRoute   int;
    DECLARE @RowKey     int;
    DECLARE @GeoCity    int;
    DECLARE @GeoRegion  int;
    DECLARE @GeoSub     int;
    DECLARE @GeoHotel   int;
    DECLARE @GeoOrder       smallint;
    DECLARE @GeoReturnOrder smallint;
    DECLARE @GeoKilometer   smallint;
    DECLARE @GeoMinutes     smallint;
    DECLARE @TimeValue  time(0);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur: tablo ekranı yalnızca
        -- düzenlediği alanları gönderir; Notes, Details, Codes vb. korunur (Sql\059).
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found = 1,
                   @Type = ISNULL(@Type, X.[Type]), @AirportID = ISNULL(@AirportID, X.[AirportID]),
                   @RouteID = ISNULL(@RouteID, X.[RouteID]), @CityID = ISNULL(@CityID, X.[CityID]),
                   @RegionID = ISNULL(@RegionID, X.[RegionID]),
                   @SubRegionID = ISNULL(@SubRegionID, X.[SubRegionID]), @HotelID = ISNULL(@HotelID, X.[HotelID]),
                   @ReferenceID = ISNULL(@ReferenceID, X.[ReferenceID]), @Order = ISNULL(@Order, X.[Order]),
                   @ReturnOrder = ISNULL(@ReturnOrder, X.[ReturnOrder]),
                   @Kilometer = ISNULL(@Kilometer, X.[Kilometer]),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, X.[ReturnKilometer]),
                   @Time = ISNULL(@Time, X.[Time]), @ReturnTime = ISNULL(@ReturnTime, X.[ReturnTime]),
                   @Minutes = ISNULL(@Minutes, X.[Minutes]),
                   @ReturnMinutes = ISNULL(@ReturnMinutes, X.[ReturnMinutes]),
                   @Multiply = ISNULL(@Multiply, X.[Multiply]), @Amount = ISNULL(@Amount, X.[Amount]),
                   @Airport = ISNULL(@Airport, X.[Airport]), @Codes = ISNULL(@Codes, X.[Codes]),
                   @Option = ISNULL(@Option, X.[Option]), @Notes = ISNULL(@Notes, X.[Notes]),
                   @Details = ISNULL(@Details, X.[Details]), @Category = ISNULL(@Category, X.[Category]),
                   @Level = ISNULL(@Level, X.[Level]), @Status = ISNULL(@Status, X.[Status])
            FROM   [operation].[RouteHotels] AS X
            WHERE  X.[RouteHotelsID] = @RouteHotelsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Type            = ISNULL(@Type, 0),
                   @AirportID       = ISNULL(@AirportID, 0),
                   @RouteID         = ISNULL(@RouteID, 0),
                   @HotelID         = ISNULL(@HotelID, 0),
                   @ReferenceID     = ISNULL(@ReferenceID, 0),
                   @Time            = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @ReturnTime      = LTRIM(RTRIM(ISNULL(@ReturnTime, ''))),
                   @Multiply        = ISNULL(@Multiply, 0),
                   @Amount          = ISNULL(@Amount, 0),
                   @Codes           = LTRIM(RTRIM(ISNULL(@Codes, ''))),
                   @Option          = ISNULL(@Option, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @HotelID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The hotel is required.';

            -- Tür, havalimanı, güzergah ve bağlı kayıt yalnızca yeni kayıtta denetlenir ve türetilir; güncellemede
            -- bu alanlar değişemez (422) ve tablodaki değerler korunur (aktarılan eski satırlar da güncellenebilir).
            IF @Request = 'CREATE'
            BEGIN
                IF @Type NOT IN (101, 103)
                    EXECUTE [system].[RaiseError] 400, 0, N'Type must be 101 (route) or 103 (airport).';

                -- Havalimanı / güzergah: 101'de havalimanı güzergahın üst kaydıdır, 103'te güzergah yoktur.
                IF @Type = 101
                BEGIN
                    SELECT @GeoCity = O.[UpperID]
                    FROM   [system].[Geographics] AS O
                    WHERE  O.[GeographicID] = @RouteID AND O.[GeographicType] = 1117 AND O.[Active] = 1;

                    IF @GeoCity IS NULL
                        EXECUTE [system].[RaiseError] 400, 0, N'The selected route is not valid.';
                    IF @AirportID > 0 AND @AirportID <> @GeoCity
                        EXECUTE [system].[RaiseError] 400, 0, N'The airport must match the selected route.';

                    SELECT @AirportID = @GeoCity, @GeoCity = NULL;
                END
                ELSE IF @RouteID <> 0
                    EXECUTE [system].[RaiseError] 400, 0, N'Airport records (type 103) have no route.';

                SELECT @Airport = LEFT(P.[GeographicCode], 4)
                FROM   [system].[Geographics] AS P
                WHERE  P.[GeographicID] = @AirportID AND P.[GeographicType] = 1116 AND P.[Active] = 1;

                IF @@ROWCOUNT = 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

                -- Otel ([common].[Hotels]), alt bölgesi, bölgesi ve şehri; varsayılanlar alt bölgenin değerleridir.
                SELECT @GeoHotel = H.[HotelID], @GeoSub = S.[GeographicID], @GeoRegion = S.[UpperID],
                       @GeoCity = R.[UpperID], @GeoOrder = S.[TransferOrder], @GeoReturnOrder = S.[ReturnTransferOrder],
                       @GeoKilometer = S.[DistanceToAirport], @GeoMinutes = S.[MinutesToAirport]
                FROM   [common].[Hotels] AS H
                       LEFT JOIN [system].[Geographics] AS S
                              ON  S.[GeographicID]   = H.[SubRegionID]
                              AND S.[GeographicType] = 1115
                       LEFT JOIN [system].[Geographics] AS R
                              ON  R.[GeographicID] = S.[UpperID]
                WHERE  H.[HotelID] = @HotelID AND H.[Active] = 1;

                IF @GeoHotel IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected hotel is not valid.';

                IF (ISNULL(@RegionID, 0) > 0 AND @RegionID <> ISNULL(@GeoRegion, 0))
                   OR (ISNULL(@SubRegionID, 0) > 0 AND @SubRegionID <> ISNULL(@GeoSub, 0))
                   OR (ISNULL(@CityID, 0) > 0 AND @CityID <> ISNULL(@GeoCity, 0))
                    EXECUTE [system].[RaiseError] 400, 0, N'The city and region must match the selected hotel.';

                SELECT @CityID = ISNULL(@GeoCity, 0), @RegionID = ISNULL(@GeoRegion, 0), @SubRegionID = ISNULL(@GeoSub, 0);
            END;

            -- Yeni kayıtta boş / sıfır gelen sıra, mesafe ve süre Geographics varsayılanlarıdır; güncellemede
            -- gönderilmeyen sıfırdır.
            IF @Request = 'CREATE'
                SELECT @Order           = COALESCE(NULLIF(@Order, 0), @GeoOrder, 0),
                       @ReturnOrder     = COALESCE(NULLIF(@ReturnOrder, 0), @GeoReturnOrder, 0),
                       @Kilometer       = COALESCE(NULLIF(@Kilometer, 0), @GeoKilometer, 0),
                       @ReturnKilometer = COALESCE(NULLIF(@ReturnKilometer, 0), @GeoKilometer, 0),
                       @Time            = IIF(@Time = '00:00' AND ISNULL(@Minutes, 0) = 0, '', @Time),
                       @ReturnTime      = IIF(@ReturnTime = '00:00' AND ISNULL(@ReturnMinutes, 0) = 0, '', @ReturnTime),
                       @Minutes         = COALESCE(NULLIF(@Minutes, 0), ABS(@GeoMinutes) % 1440, 0),
                       @ReturnMinutes   = COALESCE(NULLIF(@ReturnMinutes, 0), ABS(@GeoMinutes) % 1440, 0);
            ELSE
                SELECT @Order           = ISNULL(@Order, 0),
                       @ReturnOrder     = ISNULL(@ReturnOrder, 0),
                       @Kilometer       = ISNULL(@Kilometer, 0),
                       @ReturnKilometer = ISNULL(@ReturnKilometer, 0),
                       @Minutes         = ISNULL(@Minutes, 0),
                       @ReturnMinutes   = ISNULL(@ReturnMinutes, 0);

            IF @Kilometer < 0 OR @ReturnKilometer < 0 OR @Order < 0 OR @ReturnOrder < 0 OR @Multiply < 0
               OR @Amount < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Distances, orders and amounts cannot be negative.';

            IF @Time <> ''
            BEGIN
                SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
                SET @Minutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @Minutes < 0 OR @Minutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The time minutes must be between 0 and 1439.';
                SET @Time = CONVERT(varchar(5), DATEADD(MINUTE, @Minutes, CAST('00:00' AS time(0))), 108);
            END;
            IF @ReturnTime <> ''
            BEGIN
                SET @TimeValue = IIF(@ReturnTime LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @ReturnTime), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time must be in HH:MM format.';
                SET @ReturnMinutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @ReturnMinutes < 0 OR @ReturnMinutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time minutes must be between 0 and 1439.';
                SET @ReturnTime = CONVERT(varchar(5), DATEADD(MINUTE, @ReturnMinutes, CAST('00:00' AS time(0))), 108);
            END;
        END;

        -- Yetki kaydın türüne göredir: 103 Havaalanı Bölge Ayarları (12260), diğerleri türsüz satır (Sql\059).
        -- Silmede tür kayıttan okunur (kayıt yoksa türsüz satır; ardından 404).
        IF @Request = 'DELETE'
            SELECT @RowType = X.[Type]
            FROM   [operation].[RouteHotels] AS X
            WHERE  X.[RouteHotelsID] = @RouteHotelsID
            AND    X.[Active] = 1;

        SET @FormID = [system].[EntityFormID]('RouteHotels', IIF(@Request = 'DELETE', @RowType, @Type));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowType    = X.[Type],
                   @RowAirport = X.[AirportID],
                   @RowRoute   = X.[RouteID],
                   @RowKey     = X.[HotelID]
            FROM   [operation].[RouteHotels] AS X WITH (UPDLOCK, ROWLOCK)
            WHERE  X.[RouteHotelsID] = @RouteHotelsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@Type <> @RowType OR @AirportID <> @RowAirport OR @RouteID <> @RowRoute
                                        OR @HotelID <> @RowKey)
                EXECUTE [system].[RaiseError] 422, 0, N'The type, airport, route and hotel of a record cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF EXISTS (SELECT 1
                       FROM   [operation].[RouteHotels] AS X WITH (UPDLOCK, HOLDLOCK)
                       WHERE  X.[Active]    = 1
                       AND    X.[Type]      = @Type
                       AND    X.[AirportID] = @AirportID
                       AND    X.[RouteID]   = @RouteID
                       AND    X.[HotelID] = @HotelID)
                EXECUTE [system].[RaiseError] 409, 0, N'This hotel is already set for the route.';

            SET @RouteHotelsID = NEXT VALUE FOR [operation].[RouteHotelsID];

            INSERT INTO [operation].[RouteHotels]
                ([RouteHotelsID], [Type], [AirportID], [RouteID], [CityID], [RegionID], [SubRegionID], [HotelID],
                 [ReferenceID], [Order], [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime],
                 [Minutes], [ReturnMinutes], [Multiply], [Amount], [Airport], [Codes], [Option], [Notes], [Details],
                 [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@RouteHotelsID, @Type, @AirportID, @RouteID, @CityID, @RegionID, @SubRegionID, @HotelID,
                 @ReferenceID, @Order, @ReturnOrder, @Kilometer, @ReturnKilometer, @Time, @ReturnTime, @Minutes,
                 @ReturnMinutes, @Multiply, @Amount, @Airport, @Codes, @Option, @Notes, @Details, @Category, @Level,
                 @Status, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[RouteHotels]
            SET    [ReferenceID] = @ReferenceID, [Order] = @Order, [ReturnOrder] = @ReturnOrder,
                   [Kilometer] = @Kilometer, [ReturnKilometer] = @ReturnKilometer, [Time] = @Time,
                   [ReturnTime] = @ReturnTime, [Minutes] = @Minutes, [ReturnMinutes] = @ReturnMinutes,
                   [Multiply] = @Multiply, [Amount] = @Amount, [Codes] = @Codes, [Option] = @Option,
                   [Notes] = @Notes, [Details] = @Details, [Category] = @Category, [Level] = @Level,
                   [Status] = @Status, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = GETDATE()
            WHERE  [RouteHotelsID] = @RouteHotelsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[RouteHotels]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [RouteHotelsID] = @RouteHotelsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @RouteHotelsID AS ItemID, 1 AS RequestResult;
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


/* Kontrol: yetki eşlemeleri (beklenen: 103 -> 12260; türsüz 10224, 12295, 10225) ve türe göre kayıt sayıları. */
SELECT [system].[EntityFormID]('RouteRegions', 103) AS [RouteRegions103],
       [system].[EntityFormID]('RouteSubRegions', 103) AS [RouteSubRegions103],
       [system].[EntityFormID]('RouteHotels', 103) AS [RouteHotels103],
       [system].[EntityFormID]('RouteRegions', 101) AS [RouteRegions101],
       [system].[EntityFormID]('RouteSubRegions', 101) AS [RouteSubRegions101],
       [system].[EntityFormID]('RouteHotels', 101) AS [RouteHotels101];
GO
