/* ============================================================================
   HappyVerse - [operation].[Defaults] ve operation formlarının son yetki bağlantıları (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-057 script'leri çalışmış olmalıdır.

   Yordamlar: GetDefaultsList, GetDefaultsItem, CrudDefaults (tablo boş; eski GetDefaults / SaveDefaults
              [tssystem] okuduğu için çalışmaz).
   Ekranlar: modül 10132'ye eklenen formlar: 12293 Operation Defaults, 12294 Sub Region Combinations, 12295 Route
             Sub Region Settings. SubRegions (056) ve RouteSubRegions (057) geçici yetkilerinden (12248, 10224) bu
             formlara taşınır: [system].[EntityFormID] bu dosyada yeniden tanımlanır.
   Sayılar : [operation].[GetEntityTypeCounts] 'Defaults' dalı (Type 0).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve Flights (054),
   Parameters (055), AirportRegions / SubRegions (056), RouteRegions / RouteSubRegions / RouteHotels (057), Defaults
   ve yeni formlar (058) satırları (06.12.2026).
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
                     ('RouteRegions', 0, 10224),            -- Route Settings (Sql\057)
                     ('RouteSubRegions', 0, 12295),         -- Route Sub Region Settings (Sql\058)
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
   tablolarını buraya devreder. Son tanım: Sql\058. */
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
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteRegions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'RouteSubRegions'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteSubRegions] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'RouteHotels'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[RouteHotels] AS T
        WHERE  T.[Active] = 1;
    ELSE IF @Entity = 'Defaults'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[Defaults] AS T
        WHERE  T.[Active] = 1;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Aktif operasyon varsayılanları (havalimanı / transfer şirketi bazında, sıralı geliş ve dönüş satırları).
   Süzgeçler: <= 0 ise tümü; @CompanyID < 0 ise tümü (0 = havalimanının genel satırları); @Status < 0 ise tümü.
   Havalimanı adı @Language dilinde. */
CREATE OR ALTER PROCEDURE [operation].[GetDefaultsList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @AirportID int        = 0,
    @CompanyID int        = -1,
    @Status    smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Defaults', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT D.[DefaultID], D.[AirportID], A.[GeographicCode] AS [AirportCode],
           ISNULL(NULLIF(AT.TextUser, N''), AT.TextEN) AS [AirportName], D.[CompanyID], C.[CompanyName],
           D.[ParamID], D.[Order], D.[MinuteArrival], D.[MinuteDeparture],
           CONVERT(varchar(5), D.[TimeArrival], 108) AS [TimeArrival],
           CONVERT(varchar(5), D.[TimeDeparture], 108) AS [TimeDeparture], D.[CodeArrival], D.[CodeDeparture],
           D.[StatusArrival], D.[StatusDeparture], D.[Category], D.[Level], D.[Status]
    FROM   [operation].[Defaults] AS D
           LEFT JOIN [system].[Geographics] AS A
                  ON  A.[GeographicID] = D.[AirportID]
           OUTER APPLY [system].[CaptionTexts](A.[GeographicName], @Language) AS AT
           LEFT JOIN [common].[Company] AS C
                  ON  C.[CompanyID] = D.[CompanyID]
                  AND C.[Active]    = 1
    WHERE  D.[Active] = 1
    AND    (ISNULL(@AirportID, 0) <= 0 OR D.[AirportID] = @AirportID)
    AND    (ISNULL(@CompanyID, -1) < 0 OR D.[CompanyID] = @CompanyID)
    AND    (ISNULL(@Status, -1) < 0 OR D.[Status] = @Status)
    ORDER BY A.[GeographicCode], C.[CompanyName], D.[Order], D.[DefaultID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Saatler 'SS:DD' döner. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetDefaultsItem]
(
    @UserId    int,
    @DefaultID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Defaults', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT D.[DefaultID], D.[AirportID], D.[CompanyID], D.[ParamID], D.[Order],
           CONVERT(varchar(5), D.[TimeArrival], 108) AS [TimeArrival],
           CONVERT(varchar(5), D.[TimeDeparture], 108) AS [TimeDeparture], D.[MinuteArrival], D.[MinuteDeparture],
           D.[CodeArrival], D.[CodeDeparture], D.[StatusArrival], D.[StatusDeparture], D.[Notes], D.[Details],
           D.[Category], D.[Level], D.[Status],
           D.[CreatedBy], D.[CreatedTerminal], D.[CreatedAt], D.[UpdatedBy], D.[UpdatedTerminal], D.[UpdatedAt]
    FROM   [operation].[Defaults] AS D
    WHERE  D.[DefaultID] = @DefaultID
    AND    D.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Operation Defaults formu (12293).
   - Havalimanı zorunludur (aktif Geographics 1116); transfer şirketi 0 (havalimanının genel satırı) ya da aktif
     [common].[Company] Category 5 olmalıdır. Yalnızca değer değiştiğinde denetlenir (400).
   - Süre: TimeArrival / TimeDeparture 'SS:DD' verilirse dakika ondan, boşsa saat dakikadan yazılır (0 - 1439; 400).
     Saat kolonları datetime'dır; tarih kısmı tablonun varsayılanı gibi 2030-01-01'dir.
   - Order ve ParamID eksi olamaz (400). ParamID düz numaradır (eski ekranda bağlantısı tanımlı değil). Eski yordam
     gibi tekillik denetimi yoktur: aynı havalimanı ve şirket için birden çok sıralı satır olabilir.
   - Tablo boştur (aktarılacak eski veri yok). DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudDefaults]
(
    @DefaultID       int,
    @AirportID       int,
    @CompanyID       int,
    @ParamID         int           = NULL,
    @Order           smallint,
    @TimeArrival     varchar(5),
    @TimeDeparture   varchar(5),
    @MinuteArrival   smallint,
    @MinuteDeparture smallint,
    @CodeArrival     nvarchar(5),
    @CodeDeparture   nvarchar(5),
    @StatusArrival   tinyint,
    @StatusDeparture tinyint,
    @Notes           nvarchar(320),
    @Details         varchar(800)  = NULL,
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

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @Found      bit = 0;
    DECLARE @RowAirport int;
    DECLARE @RowCompany int;
    DECLARE @RowDetails varchar(800);
    DECLARE @TimeValue  time(0);
    DECLARE @Base       datetime = '20300101';

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @AirportID       = IIF(ISNULL(@AirportID, 0) < 0, 0, ISNULL(@AirportID, 0)),
                   @CompanyID       = IIF(ISNULL(@CompanyID, 0) < 0, 0, ISNULL(@CompanyID, 0)),
                   @ParamID         = ISNULL(@ParamID, 0),
                   @Order           = ISNULL(@Order, 0),
                   @TimeArrival     = LTRIM(RTRIM(ISNULL(@TimeArrival, ''))),
                   @TimeDeparture   = LTRIM(RTRIM(ISNULL(@TimeDeparture, ''))),
                   @MinuteArrival   = ISNULL(@MinuteArrival, 0),
                   @MinuteDeparture = ISNULL(@MinuteDeparture, 0),
                   @CodeArrival     = ISNULL(NULLIF(LTRIM(RTRIM(@CodeArrival)), N''), N'A'),
                   @CodeDeparture   = ISNULL(NULLIF(LTRIM(RTRIM(@CodeDeparture)), N''), N'D'),
                   @StatusArrival   = ISNULL(@StatusArrival, 0),
                   @StatusDeparture = ISNULL(@StatusDeparture, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = NULLIF(LTRIM(RTRIM(@Details)), ''),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @AirportID = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The airport is required.';

            IF @Order < 0 OR @ParamID < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Order and parameter cannot be negative.';

            IF @TimeArrival <> ''
            BEGIN
                SET @TimeValue = IIF(@TimeArrival LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @TimeArrival), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The arrival time must be in HH:MM format.';
                SET @MinuteArrival = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @MinuteArrival < 0 OR @MinuteArrival > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The arrival time minutes must be between 0 and 1439.';
                SET @TimeArrival = CONVERT(varchar(5), DATEADD(MINUTE, @MinuteArrival, CAST('00:00' AS time(0))), 108);
            END;
            IF @TimeDeparture <> ''
            BEGIN
                SET @TimeValue = IIF(@TimeDeparture LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @TimeDeparture), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The departure time must be in HH:MM format.';
                SET @MinuteDeparture = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @MinuteDeparture < 0 OR @MinuteDeparture > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The departure time minutes must be between 0 and 1439.';
                SET @TimeDeparture = CONVERT(varchar(5), DATEADD(MINUTE, @MinuteDeparture, CAST('00:00' AS time(0))), 108);
            END;
        END;

        SET @FormID = [system].[EntityFormID]('Defaults', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowAirport = D.[AirportID],
                   @RowCompany = D.[CompanyID],
                   @RowDetails = D.[Details]
            FROM   [operation].[Defaults] AS D WITH (UPDLOCK, ROWLOCK)
            WHERE  D.[DefaultID] = @DefaultID
            AND    D.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            IF @AirportID <> ISNULL(@RowAirport, -1)
                AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                WHERE G.[GeographicID] = @AirportID AND G.[GeographicType] = 1116 AND G.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

            IF @CompanyID > 0 AND @CompanyID <> ISNULL(@RowCompany, -1)
                AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS C
                                WHERE C.[CompanyID] = @CompanyID AND C.[Category] = 5 AND C.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected transfer company is not valid.';

            SET @Details = COALESCE(@Details, @RowDetails, '{}');
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @DefaultID = NEXT VALUE FOR [operation].[DefaultID];

            INSERT INTO [operation].[Defaults]
                ([DefaultID], [AirportID], [CompanyID], [ParamID], [Order], [TimeArrival], [TimeDeparture],
                 [MinuteArrival], [MinuteDeparture], [CodeArrival], [CodeDeparture], [StatusArrival],
                 [StatusDeparture], [Notes], [Details], [Category], [Level], [Status], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@DefaultID, @AirportID, @CompanyID, @ParamID, @Order, DATEADD(MINUTE, @MinuteArrival, @Base),
                 DATEADD(MINUTE, @MinuteDeparture, @Base), @MinuteArrival, @MinuteDeparture, @CodeArrival,
                 @CodeDeparture, @StatusArrival, @StatusDeparture, @Notes, @Details, @Category, @Level, @Status, 1,
                 @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Defaults]
            SET    [AirportID] = @AirportID, [CompanyID] = @CompanyID, [ParamID] = @ParamID, [Order] = @Order,
                   [TimeArrival] = DATEADD(MINUTE, @MinuteArrival, @Base),
                   [TimeDeparture] = DATEADD(MINUTE, @MinuteDeparture, @Base),
                   [MinuteArrival] = @MinuteArrival, [MinuteDeparture] = @MinuteDeparture,
                   [CodeArrival] = @CodeArrival, [CodeDeparture] = @CodeDeparture,
                   [StatusArrival] = @StatusArrival, [StatusDeparture] = @StatusDeparture, [Notes] = @Notes,
                   [Details] = @Details, [Category] = @Category, [Level] = @Level, [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [DefaultID] = @DefaultID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Defaults]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [DefaultID] = @DefaultID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @DefaultID AS ItemID, 1 AS RequestResult;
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

/* Kontrol: yetki eşlemeleri (beklenen 12293, 12294, 12295) ve Defaults aktif kayıt sayısı. */
SELECT [system].[EntityFormID]('Defaults', 0) AS [DefaultsFormID],
       [system].[EntityFormID]('SubRegions', 0) AS [SubRegionsFormID],
       [system].[EntityFormID]('RouteSubRegions', 0) AS [RouteSubRegionsFormID],
       (SELECT COUNT(*) FROM [operation].[Defaults] AS D WHERE D.[Active] = 1) AS [Defaults];
GO
