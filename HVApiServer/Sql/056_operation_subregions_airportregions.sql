/* ============================================================================
   HappyVerse - [operation].[SubRegions] ve [operation].[AirportRegions] (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-055 script'leri çalışmış olmalıdır.

   Yordamlar: GetSubRegionsList / Item / CrudSubRegions, GetAirportRegionsList / Item / CrudAirportRegions.
   SubRegions: alt bölgeden alt bölgeye süre / mesafe / sıra (aktarılan 1.511 kayıt, tek şehir, 54 alt bölge;
             Geographics 1115, üst bölgesi RegionID / RegionToID). Yetki Region Combinations formundan (12248).
   AirportRegions: havalimanından bölgeye ayar (tablo boş). Ekran 12260 Airport Region Settings.
   Kurallar Regions (053) ile aynıdır: kombinasyon tekil ve değişmez, Time 'SS:DD' <-> Minutes.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve
   Flights (054), Parameters (055), AirportRegions / SubRegions (056) satırları (06.12.2026).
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
                     ('SubRegions', 0, 12248),              -- Region Combinations: alt bölgeler (Sql\056)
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
   tablolarını buraya devreder. Son tanım: Sql\056. */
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
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Aktif alt bölge kombinasyonları (alt bölgeden alt bölgeye süre, mesafe, sıra ve çarpan).
   Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. @CityID: şehir (Geographics 1113); @RegionID: çıkış alt
   bölgesinin bölgesi (1114); @SubRegionFrom: çıkış alt bölgesi (1115). Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [operation].[GetSubRegionsList]
(
    @UserId        int,
    @Language      varchar(3) = 'EN',
    @CityID        int        = 0,
    @RegionID      int        = 0,
    @SubRegionFrom int        = 0,
    @Status        smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('SubRegions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT S.[SubRegionsID], S.[CityID], S.[RegionID], S.[SubRegionFrom], S.[SubRegionTo], S.[RegionToID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CityName],
           ISNULL(NULLIF(RT.TextUser, N''), RT.TextEN) AS [RegionName],
           ISNULL(NULLIF(FT.TextUser, N''), FT.TextEN) AS [SubRegionFromName],
           ISNULL(NULLIF(TT.TextUser, N''), TT.TextEN) AS [SubRegionToName],
           ISNULL(NULLIF(QT.TextUser, N''), QT.TextEN) AS [RegionToName],
           S.[Order], S.[ReturnOrder], S.[Kilometer], S.[ReturnKilometer], S.[Time], S.[ReturnTime], S.[Minutes],
           S.[ReturnMinutes], S.[Multiply], S.[Amount], S.[Codes], S.[Option], S.[Category], S.[Level], S.[Status]
    FROM   [operation].[SubRegions] AS S
           LEFT JOIN [system].[Geographics] AS C
                  ON  C.[GeographicID] = S.[CityID]
           OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
           LEFT JOIN [system].[Geographics] AS R
                  ON  R.[GeographicID] = S.[RegionID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
           LEFT JOIN [system].[Geographics] AS F
                  ON  F.[GeographicID] = S.[SubRegionFrom]
           OUTER APPLY [system].[CaptionTexts](F.[GeographicName], @Language) AS FT
           LEFT JOIN [system].[Geographics] AS T
                  ON  T.[GeographicID] = S.[SubRegionTo]
           OUTER APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS TT
           LEFT JOIN [system].[Geographics] AS Q
                  ON  Q.[GeographicID] = S.[RegionToID]
           OUTER APPLY [system].[CaptionTexts](Q.[GeographicName], @Language) AS QT
    WHERE  S.[Active] = 1
    AND    (ISNULL(@CityID, 0) <= 0 OR S.[CityID] = @CityID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR S.[RegionID] = @RegionID)
    AND    (ISNULL(@SubRegionFrom, 0) <= 0 OR S.[SubRegionFrom] = @SubRegionFrom)
    AND    (ISNULL(@Status, -1) < 0 OR S.[Status] = @Status)
    ORDER BY CT.TextEN, RT.TextEN, FT.TextEN, QT.TextEN, TT.TextEN, S.[SubRegionsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetSubRegionsItem]
(
    @UserId       int,
    @SubRegionsID int,
    @Language     varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('SubRegions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT S.[SubRegionsID], S.[Type], S.[CityID], S.[RegionID], S.[SubRegionFrom], S.[SubRegionTo],
           S.[RegionToID], S.[Order], S.[ReturnOrder], S.[Kilometer], S.[ReturnKilometer], S.[Time],
           S.[ReturnTime], S.[Minutes], S.[ReturnMinutes], S.[Multiply], S.[Amount], S.[Codes], S.[Option],
           S.[Notes], S.[Details], S.[Category], S.[Level], S.[Status],
           S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], S.[UpdatedBy], S.[UpdatedTerminal], S.[UpdatedAt]
    FROM   [operation].[SubRegions] AS S
    WHERE  S.[SubRegionsID] = @SubRegionsID
    AND    S.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: [system].[EntityFormID]('SubRegions', 0) (geçici olarak Region
   Combinations, 12248; yeni form kaydı gelince değişir).
   - Kombinasyon çıkış alt bölgesi + varış alt bölgesidir (Geographics 1115): aktif kayıtlar arasında tekildir (409)
     ve güncellemede değiştirilemez (422).
   - RegionID / RegionToID alt bölgelerin üst kaydından (1114), CityID çıkış bölgesinin üst kaydından (1113) yazılır;
     gönderilen değer farklıysa 400 (aktarılan 1.511 kaydın hepsi bu düzende).
   - Süre: Time 'SS:DD' -> Minutes, Time boşsa Minutes -> Time; dönüş için aynısı (eski yordam dönüş dakikasını
     gidiş süresinden yazıyordu).
   - Kilometer, sıra, Multiply ve Amount eksi olamaz (400).
   - Yeni kombinasyonda (eski CrudSubRegions'daki gibi) şehrin kayıtlı alt bölgeleri ile yeni iki alt bölge arasında
     eksik kalan kombinasyonlar (iki yönde) sıfır süre / mesafe ile ve yeni kaydın Option değeriyle eklenir; sayısı
     sonuçta döner (Generated). Eski yordam bu satırları 999 / '23:59' ile yazıyordu; Regions (053) ile aynı olsun
     diye sıfır yazılır.
   - [Type] yeni kayıtta 101'dir. DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1, Generated. */
CREATE OR ALTER PROCEDURE [operation].[CrudSubRegions]
(
    @SubRegionsID    int,
    @Type            smallint      = NULL,
    @CityID          int           = NULL,
    @RegionID        int           = NULL,
    @SubRegionFrom   int,
    @SubRegionTo     int,
    @RegionToID      int           = NULL,
    @Order           smallint,
    @ReturnOrder     smallint,
    @Kilometer       smallint,
    @ReturnKilometer smallint,
    @Time            varchar(5),
    @ReturnTime      varchar(5),
    @Minutes         smallint,
    @ReturnMinutes   smallint,
    @Multiply        numeric(6, 2),
    @Amount          numeric(6, 2),
    @Codes           varchar(14),
    @Option          smallint,
    @Notes           nvarchar(180),
    @Details         varchar(400),
    @Category        tinyint,
    @Level           tinyint,
    @Status          tinyint,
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
    DECLARE @RowFrom    int;
    DECLARE @RowTo      int;
    DECLARE @GeoRegion  int;
    DECLARE @GeoRegTo   int;
    DECLARE @GeoCity    int;
    DECLARE @Generated  int = 0;
    DECLARE @TimeValue  time(0);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @CityID          = ISNULL(@CityID, 0),
                   @RegionID        = ISNULL(@RegionID, 0),
                   @RegionToID      = ISNULL(@RegionToID, 0),
                   @SubRegionFrom   = ISNULL(@SubRegionFrom, 0),
                   @SubRegionTo     = ISNULL(@SubRegionTo, 0),
                   @Order           = ISNULL(@Order, 0),
                   @ReturnOrder     = ISNULL(@ReturnOrder, 0),
                   @Kilometer       = ISNULL(@Kilometer, 0),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, 0),
                   @Time            = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @ReturnTime      = LTRIM(RTRIM(ISNULL(@ReturnTime, ''))),
                   @Minutes         = ISNULL(@Minutes, 0),
                   @ReturnMinutes   = ISNULL(@ReturnMinutes, 0),
                   @Multiply        = ISNULL(@Multiply, 0),
                   @Amount          = ISNULL(@Amount, 0),
                   @Codes           = LTRIM(RTRIM(ISNULL(@Codes, ''))),
                   @Option          = ISNULL(@Option, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @SubRegionFrom <= 0 OR @SubRegionTo <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'Both sub-regions are required.';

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

        SET @FormID = [system].[EntityFormID]('SubRegions', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found   = 1,
                   @RowFrom = S.[SubRegionFrom],
                   @RowTo   = S.[SubRegionTo]
            FROM   [operation].[SubRegions] AS S WITH (UPDLOCK, ROWLOCK)
            WHERE  S.[SubRegionsID] = @SubRegionsID
            AND    S.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@SubRegionFrom <> @RowFrom OR @SubRegionTo <> @RowTo)
                EXECUTE [system].[RaiseError] 422, 0, N'The sub-regions of a combination cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            -- Alt bölgeler aktif 1115 kaydı olmalı; bölge ve şehir üst kayıtlardan gelir.
            SELECT @GeoRegion = F.[UpperID], @GeoCity = R.[UpperID]
            FROM   [system].[Geographics] AS F
                   INNER JOIN [system].[Geographics] AS R
                           ON  R.[GeographicID]   = F.[UpperID]
                           AND R.[GeographicType] = 1114
            WHERE  F.[GeographicID] = @SubRegionFrom AND F.[GeographicType] = 1115 AND F.[Active] = 1;

            SELECT @GeoRegTo = T.[UpperID]
            FROM   [system].[Geographics] AS T
            WHERE  T.[GeographicID] = @SubRegionTo AND T.[GeographicType] = 1115 AND T.[Active] = 1;

            IF @GeoRegion IS NULL OR @GeoRegTo IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The selected sub-region is not valid.';

            IF (@CityID > 0 AND @CityID <> @GeoCity) OR (@RegionID > 0 AND @RegionID <> @GeoRegion)
               OR (@RegionToID > 0 AND @RegionToID <> @GeoRegTo)
                EXECUTE [system].[RaiseError] 400, 0, N'The city and regions must match the selected sub-regions.';

            SELECT @CityID = @GeoCity, @RegionID = @GeoRegion, @RegionToID = @GeoRegTo;

            IF EXISTS (SELECT 1
                       FROM   [operation].[SubRegions] AS S WITH (UPDLOCK, HOLDLOCK)
                       WHERE  S.[Active]        = 1
                       AND    S.[SubRegionFrom] = @SubRegionFrom
                       AND    S.[SubRegionTo]   = @SubRegionTo)
                EXECUTE [system].[RaiseError] 409, 0, N'This combination already exists.';

            SET @SubRegionsID = NEXT VALUE FOR [operation].[SubRegionsID];

            INSERT INTO [operation].[SubRegions]
                ([SubRegionsID], [Type], [CityID], [RegionID], [SubRegionFrom], [SubRegionTo], [RegionToID],
                 [Order], [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes],
                 [ReturnMinutes], [Multiply], [Amount], [Codes], [Option], [Notes], [Details], [Category], [Level],
                 [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@SubRegionsID, 101, @CityID, @RegionID, @SubRegionFrom, @SubRegionTo, @RegionToID,
                 @Order, @ReturnOrder, @Kilometer, @ReturnKilometer, @Time, @ReturnTime, @Minutes,
                 @ReturnMinutes, @Multiply, @Amount, @Codes, @Option, @Notes, @Details, @Category, @Level,
                 @Status, 1, @UserId, @UserTerminal);

            -- Şehrin kayıtlı alt bölgeleri (bölgeleriyle) arasında yeni iki alt bölgeyi içeren eksik kombinasyonlar.
            WITH [CitySubs] AS
            (
                SELECT S.[SubRegionFrom] AS [SubID], S.[RegionID] AS [RegID]
                FROM   [operation].[SubRegions] AS S
                WHERE  S.[CityID] = @CityID AND S.[Active] = 1
                UNION
                SELECT S.[SubRegionTo], S.[RegionToID]
                FROM   [operation].[SubRegions] AS S
                WHERE  S.[CityID] = @CityID AND S.[Active] = 1
            )
            INSERT INTO [operation].[SubRegions]
                ([Type], [CityID], [RegionID], [SubRegionFrom], [SubRegionTo], [RegionToID], [Order], [ReturnOrder],
                 [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes], [ReturnMinutes], [Multiply],
                 [Amount], [Codes], [Option], [Notes], [Details], [Category], [Level], [Status], [Active],
                 [CreatedBy], [CreatedTerminal])
            SELECT 101, @CityID, A.[RegID], A.[SubID], B.[SubID], B.[RegID], 0, 0, 0, 0, '00:00', '00:00', 0, 0, 0,
                   0, '', @Option, N'', '{}', 1, 1, 1, 1, @UserId, @UserTerminal
            FROM   [CitySubs] AS A
                   CROSS JOIN [CitySubs] AS B
            WHERE  (A.[SubID] IN (@SubRegionFrom, @SubRegionTo) OR B.[SubID] IN (@SubRegionFrom, @SubRegionTo))
            AND    NOT EXISTS (SELECT 1
                               FROM   [operation].[SubRegions] AS S WITH (UPDLOCK, HOLDLOCK)
                               WHERE  S.[Active]        = 1
                               AND    S.[SubRegionFrom] = A.[SubID]
                               AND    S.[SubRegionTo]   = B.[SubID]);

            SET @Generated = @@ROWCOUNT;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[SubRegions]
            SET    [Order] = @Order, [ReturnOrder] = @ReturnOrder, [Kilometer] = @Kilometer,
                   [ReturnKilometer] = @ReturnKilometer, [Time] = @Time, [ReturnTime] = @ReturnTime,
                   [Minutes] = @Minutes, [ReturnMinutes] = @ReturnMinutes, [Multiply] = @Multiply,
                   [Amount] = @Amount, [Codes] = @Codes, [Option] = @Option, [Notes] = @Notes,
                   [Details] = @Details, [Category] = @Category, [Level] = @Level, [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [SubRegionsID] = @SubRegionsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[SubRegions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [SubRegionsID] = @SubRegionsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @SubRegionsID AS ItemID, 1 AS RequestResult, @Generated AS Generated;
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

/* Havalimanından bölgeye ayarlar (süre, mesafe, sıra, bölge / zon). Süzgeçler: <= 0 ise tümü; @Status < 0 ise
   tümü. @AirportID: havalimanı (Geographics 1116); @CityID: şehir (1113). */
CREATE OR ALTER PROCEDURE [operation].[GetAirportRegionsList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @AirportID int        = 0,
    @CityID    int        = 0,
    @Status    smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('AirportRegions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT A.[AirportRegionsID], A.[AirportID], A.[Airport],
           ISNULL(NULLIF(PT.TextUser, N''), PT.TextEN) AS [AirportName], A.[RegionID],
           ISNULL(NULLIF(RT.TextUser, N''), RT.TextEN) AS [RegionName], A.[CityID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CityName], A.[ZoneID], A.[Zone], A.[Order],
           A.[ReturnOrder], A.[Kilometer], A.[ReturnKilometer], A.[Time], A.[ReturnTime], A.[Minutes],
           A.[ReturnMinutes], A.[Multiply], A.[Amount], A.[Option], A.[Category], A.[Level], A.[Status]
    FROM   [operation].[AirportRegions] AS A
           LEFT JOIN [system].[Geographics] AS P
                  ON  P.[GeographicID] = A.[AirportID]
           OUTER APPLY [system].[CaptionTexts](P.[GeographicName], @Language) AS PT
           LEFT JOIN [system].[Geographics] AS R
                  ON  R.[GeographicID] = A.[RegionID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
           LEFT JOIN [system].[Geographics] AS C
                  ON  C.[GeographicID] = A.[CityID]
           OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
    WHERE  A.[Active] = 1
    AND    (ISNULL(@AirportID, 0) <= 0 OR A.[AirportID] = @AirportID)
    AND    (ISNULL(@CityID, 0) <= 0 OR A.[CityID] = @CityID)
    AND    (ISNULL(@Status, -1) < 0 OR A.[Status] = @Status)
    ORDER BY A.[Airport], A.[Order], RT.TextEN, A.[AirportRegionsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetAirportRegionsItem]
(
    @UserId           int,
    @AirportRegionsID int,
    @Language         varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('AirportRegions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT A.[AirportRegionsID], A.[Type], A.[AirportID], A.[RegionID], A.[CityID], A.[ZoneID], A.[Zone],
           A.[Order], A.[ReturnOrder], A.[Kilometer], A.[ReturnKilometer], A.[Time], A.[ReturnTime], A.[Minutes],
           A.[ReturnMinutes], A.[Multiply], A.[Amount], A.[Airport], A.[Option], A.[Notes], A.[Details],
           A.[Category], A.[Level], A.[Status],
           A.[CreatedBy], A.[CreatedTerminal], A.[CreatedAt], A.[UpdatedBy], A.[UpdatedTerminal], A.[UpdatedAt]
    FROM   [operation].[AirportRegions] AS A
    WHERE  A.[AirportRegionsID] = @AirportRegionsID
    AND    A.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Airport Region Settings formu (12260).
   - Kayıt havalimanı (Geographics 1116) + bölge (1114) çiftidir: aktif kayıtlar arasında tekildir (409), güncellemede
     değiştirilemez (422).
   - CityID bölgenin üst kaydından (1113), Airport havalimanının kodundan (GeographicCode) yazılır; gönderilen şehir
     farklıysa 400.
   - Süre: Time 'SS:DD' -> Minutes, Time boşsa Minutes -> Time; dönüş için aynısı.
   - Kilometer, sıra, Zone, Multiply ve Amount eksi olamaz (400). ZoneID serbest sayıdır (tablo boş; bağlantısı
     eski sistemde de tanımlı değil).
   - [Type] gönderilmezse 0'dır. DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudAirportRegions]
(
    @AirportRegionsID int,
    @Type             smallint      = NULL,
    @AirportID        int,
    @RegionID         int,
    @CityID           int           = NULL,
    @ZoneID           int,
    @Zone             smallint,
    @Order            smallint,
    @ReturnOrder      smallint,
    @Kilometer        smallint,
    @ReturnKilometer  smallint,
    @Time             varchar(5),
    @ReturnTime       varchar(5),
    @Minutes          smallint,
    @ReturnMinutes    smallint,
    @Multiply         numeric(6, 2),
    @Amount           numeric(6, 2),
    @Airport          varchar(4)    = NULL,
    @Option           smallint,
    @Notes            nvarchar(180),
    @Details          varchar(400),
    @Category         tinyint,
    @Level            tinyint,
    @Status           tinyint,
    @UserId           int,
    @UserTerminal     nvarchar(60),
    @Request          varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowAirport int;
    DECLARE @RowRegion  int;
    DECLARE @GeoCity    int;
    DECLARE @TimeValue  time(0);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @AirportID       = ISNULL(@AirportID, 0),
                   @RegionID        = ISNULL(@RegionID, 0),
                   @CityID          = ISNULL(@CityID, 0),
                   @ZoneID          = ISNULL(@ZoneID, 0),
                   @Zone            = ISNULL(@Zone, 0),
                   @Order           = ISNULL(@Order, 0),
                   @ReturnOrder     = ISNULL(@ReturnOrder, 0),
                   @Kilometer       = ISNULL(@Kilometer, 0),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, 0),
                   @Time            = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @ReturnTime      = LTRIM(RTRIM(ISNULL(@ReturnTime, ''))),
                   @Minutes         = ISNULL(@Minutes, 0),
                   @ReturnMinutes   = ISNULL(@ReturnMinutes, 0),
                   @Multiply        = ISNULL(@Multiply, 0),
                   @Amount          = ISNULL(@Amount, 0),
                   @Option          = ISNULL(@Option, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @AirportID <= 0 OR @RegionID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The airport and the region are required.';

            IF @Kilometer < 0 OR @ReturnKilometer < 0 OR @Order < 0 OR @ReturnOrder < 0 OR @Zone < 0
               OR @ZoneID < 0 OR @Multiply < 0 OR @Amount < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Distances, orders, zones and amounts cannot be negative.';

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

        SET @FormID = [system].[EntityFormID]('AirportRegions', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowAirport = A.[AirportID],
                   @RowRegion  = A.[RegionID]
            FROM   [operation].[AirportRegions] AS A WITH (UPDLOCK, ROWLOCK)
            WHERE  A.[AirportRegionsID] = @AirportRegionsID
            AND    A.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@AirportID <> @RowAirport OR @RegionID <> @RowRegion)
                EXECUTE [system].[RaiseError] 422, 0, N'The airport and region of a record cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SELECT @Airport = LEFT(P.[GeographicCode], 4)
            FROM   [system].[Geographics] AS P
            WHERE  P.[GeographicID] = @AirportID AND P.[GeographicType] = 1116 AND P.[Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

            SELECT @GeoCity = R.[UpperID]
            FROM   [system].[Geographics] AS R
            WHERE  R.[GeographicID] = @RegionID AND R.[GeographicType] = 1114 AND R.[Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The selected region is not valid.';

            IF @CityID > 0 AND @CityID <> @GeoCity
                EXECUTE [system].[RaiseError] 400, 0, N'The city must match the selected region.';

            SET @CityID = @GeoCity;

            IF EXISTS (SELECT 1
                       FROM   [operation].[AirportRegions] AS A WITH (UPDLOCK, HOLDLOCK)
                       WHERE  A.[Active]    = 1
                       AND    A.[AirportID] = @AirportID
                       AND    A.[RegionID]  = @RegionID)
                EXECUTE [system].[RaiseError] 409, 0, N'Settings for this airport and region already exist.';

            SET @AirportRegionsID = NEXT VALUE FOR [operation].[AirportRegionsID];

            INSERT INTO [operation].[AirportRegions]
                ([AirportRegionsID], [Type], [AirportID], [RegionID], [CityID], [ZoneID], [Zone], [Order],
                 [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes], [ReturnMinutes],
                 [Multiply], [Amount], [Airport], [Option], [Notes], [Details], [Category], [Level], [Status],
                 [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@AirportRegionsID, ISNULL(@Type, 0), @AirportID, @RegionID, @CityID, @ZoneID, @Zone, @Order,
                 @ReturnOrder, @Kilometer, @ReturnKilometer, @Time, @ReturnTime, @Minutes, @ReturnMinutes,
                 @Multiply, @Amount, @Airport, @Option, @Notes, @Details, @Category, @Level, @Status,
                 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[AirportRegions]
            SET    [ZoneID] = @ZoneID, [Zone] = @Zone, [Order] = @Order, [ReturnOrder] = @ReturnOrder,
                   [Kilometer] = @Kilometer, [ReturnKilometer] = @ReturnKilometer, [Time] = @Time,
                   [ReturnTime] = @ReturnTime, [Minutes] = @Minutes, [ReturnMinutes] = @ReturnMinutes,
                   [Multiply] = @Multiply, [Amount] = @Amount, [Option] = @Option, [Notes] = @Notes,
                   [Details] = @Details, [Category] = @Category, [Level] = @Level, [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [AirportRegionsID] = @AirportRegionsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[AirportRegions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [AirportRegionsID] = @AirportRegionsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @AirportRegionsID AS ItemID, 1 AS RequestResult;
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

/* Kontrol: yetki eşlemeleri (beklenen 12248 ve 12260) ve aktif kayıt sayıları. */
SELECT [system].[EntityFormID]('SubRegions', 0) AS [SubRegionsFormID],
       (SELECT COUNT(*) FROM [operation].[SubRegions] AS S WHERE S.[Active] = 1) AS [SubRegions],
       [system].[EntityFormID]('AirportRegions', 0) AS [AirportRegionsFormID],
       (SELECT COUNT(*) FROM [operation].[AirportRegions] AS A WHERE A.[Active] = 1) AS [AirportRegions];
GO
