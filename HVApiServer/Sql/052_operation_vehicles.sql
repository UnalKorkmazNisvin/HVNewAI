/* ============================================================================
   HappyVerse - [operation].[Vehicles]: araç kartları (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-051 script'leri çalışmış olmalıdır.

   Yordamlar: GetVehiclesList, GetVehiclesItem, CrudVehicles (eski [operation].[GetVehicles] tssystem / tscommon
              tablolarını okuduğu için çalışmaz; CrudVehicles bu dosyada yeni imzayla yeniden tanımlanır).
   Ekran   : 11249 Vehicles (tek ekran, tür yok). Yetki [system].[EntityFormID]('Vehicles', 0) = 11249; fonksiyon
             bu dosyada 051'in listesi + Vehicles satırıyla yeniden tanımlanır. Liste ve tek kayıt Read (10444).
   Bağlantılar (aktarılan veriden doğrulandı, 21 kayıt):
             TypeID / ModelID / BrandID / FuelID -> [operation].[Operations] 1633 / 1632 / 1631 / 1634,
             OperationID -> VehicleOperation seti (14346 Monthly ... 14352 Pas Transfer; çalışma şekli),
             ProviderID  -> [common].[Company] Category 5 (transfer şirketi),
             DriverID    -> [operation].[Persons] TypeID 10348 (sürücü).
             [Details] eski sistemin sürücü listesini taşır ({"Drivers":[...]}); olduğu gibi korunur.
   Sayılar : [operation].[GetEntityTypeCounts] 'Vehicles' dalı (Type 0); [system].[GetEntityTypeCounts] 051'den
             beri operation tablolarını oraya devreder.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051) + Vehicles (052) satırları (06.12.2026).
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
                     ('Notifications', 0, 10211),
                     ('NotificationSettings', 0, 10170),
                     ('Operations', 1611, 11251),           -- Aircraft Brands (Sql\051; operasyon sözlüğü)
                     ('Operations', 1612, 11252),           -- Aircraft Models
                     ('Operations', 1631, 11244),           -- Vehicle Brands
                     ('Operations', 1632, 11245),           -- Vehicle Models
                     ('Operations', 1633, 11246),           -- Vehicle Types
                     ('Operations', 1634, 11247),           -- Vehicle Fuel Types
                     ('Operators', 0, 10174),               -- Tour Operators (liste; 10172 dashboard)
                     ('Persons', 0, 12241),
                     ('Persons', 10345, 10206),
                     ('Persons', 10346, 10206),
                     ('Persons', 10347, 12241),
                     ('Persons', 10348, 12242),
                     ('RecordNotes', 101, 10183),           -- kayda bağlı notlar (Sql\048): otel
                     ('RecordNotes', 103, 10183),
                     ('RecordNotes', 201, 10174),           -- operatör
                     ('RecordNotes', 203, 10174),
                     ('Rooms', 0, 10184),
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

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons için ekran (View) başına (019), Operations
   için sözlük türü (Types; 051), Vehicles için tek satır (Type 0; 052). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. */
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
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Aktif araçlar. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @ProviderID: transfer şirketi ([common].[Company], Category 5); @TypeID: araç tipi (Operations 1633).
   Tip, marka, model, yakıt ve çalışma şekli adları @Language dilinde (yoksa İngilizce) gelir. */
CREATE OR ALTER PROCEDURE [operation].[GetVehiclesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ProviderID int        = 0,
    @TypeID     int        = 0,
    @Status     smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Vehicles', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT V.[VehiclesID], V.[Code], V.[Plate], V.[Names], V.[NumberTag], V.[TypeID], V.[BrandID], V.[ModelID],
           V.[FuelID], V.[OperationID], V.[ProviderID], V.[DriverID],
           ISNULL(NULLIF(TT.TextUser, N''), TT.TextEN) AS [TypeName],
           ISNULL(NULLIF(BT.TextUser, N''), BT.TextEN) AS [BrandName],
           ISNULL(NULLIF(MT.TextUser, N''), MT.TextEN) AS [ModelName],
           ISNULL(NULLIF(FT.TextUser, N''), FT.TextEN) AS [FuelName],
           ISNULL(NULLIF(OT.TextUser, N''), OT.TextEN) AS [OperationName],
           P.[CompanyName] AS [ProviderName], D.[Name] AS [DriverName],
           V.[Seats], V.[SeatsMin], V.[SeatsMax], V.[DateTraffic], V.[DateInsurance], V.[DateInspection],
           V.[DateFrom], V.[DateTo], V.[Order], V.[Category], V.[Level], V.[Status], V.[IconID]
    FROM   [operation].[Vehicles] AS V
           LEFT JOIN [operation].[Operations] AS T
                  ON  T.[OperationID] = V.[TypeID]
                  AND T.[Active]      = 1
           OUTER APPLY [system].[CaptionTexts](T.[Name], @Language) AS TT
           LEFT JOIN [operation].[Operations] AS B
                  ON  B.[OperationID] = V.[BrandID]
                  AND B.[Active]      = 1
           OUTER APPLY [system].[CaptionTexts](B.[Name], @Language) AS BT
           LEFT JOIN [operation].[Operations] AS M
                  ON  M.[OperationID] = V.[ModelID]
                  AND M.[Active]      = 1
           OUTER APPLY [system].[CaptionTexts](M.[Name], @Language) AS MT
           LEFT JOIN [operation].[Operations] AS F
                  ON  F.[OperationID] = V.[FuelID]
                  AND F.[Active]      = 1
           OUTER APPLY [system].[CaptionTexts](F.[Name], @Language) AS FT
           LEFT JOIN [system].[Captions] AS O
                  ON  O.[CaptionID] = V.[OperationID]
           OUTER APPLY [system].[CaptionTexts](O.[CaptionName], @Language) AS OT
           LEFT JOIN [common].[Company] AS P
                  ON  P.[CompanyID] = V.[ProviderID]
                  AND P.[Active]    = 1
           LEFT JOIN [operation].[Persons] AS D
                  ON  D.[PersonID] = V.[DriverID]
                  AND D.[Active]   = 1
    WHERE  V.[Active] = 1
    AND    (ISNULL(@ProviderID, 0) <= 0 OR V.[ProviderID] = @ProviderID)
    AND    (ISNULL(@TypeID, 0) <= 0 OR V.[TypeID] = @TypeID)
    AND    (ISNULL(@Status, -1) < 0 OR V.[Status] = @Status)
    ORDER BY V.[Code], V.[VehiclesID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetVehiclesItem]
(
    @UserId     int,
    @VehiclesID int,
    @Language   varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Vehicles', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT V.[VehiclesID], V.[Code], V.[Plate], V.[Names], V.[NumberTag], V.[Order], V.[BrandID], V.[ModelID],
           V.[TypeID], V.[FuelID], V.[OperationID], V.[ProviderID], V.[ReferenceID], V.[TruvaID], V.[OptionsID],
           V.[DriverID], V.[GroupCode], V.[AlterCode], V.[Phone], V.[RFID], V.[NetID], V.[TagID], V.[Barcode],
           V.[Notes], V.[Details], V.[Group], V.[Lines], V.[Seats], V.[SeatsMin], V.[SeatsMax], V.[Kilometer],
           V.[KilometerFrom], V.[KilometerTo], V.[Consumption], V.[TankTotal], V.[Total], V.[DateFrom], V.[DateTo],
           V.[DateTraffic], V.[DateInsurance], V.[DateInspection], V.[Date], V.[Inspection], V.[Inspected],
           V.[Category], V.[Level], V.[Status], V.[IconID],
           V.[CreatedBy], V.[CreatedTerminal], V.[CreatedAt], V.[UpdatedBy], V.[UpdatedTerminal], V.[UpdatedAt]
    FROM   [operation].[Vehicles] AS V
    WHERE  V.[VehiclesID] = @VehiclesID
    AND    V.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Vehicles formu (11249; Create 10443, Update 10442, Delete 10441).
   - Araç no (Code) ve ad (Names) zorunludur (400). Code aktif araçlar arasında, Plate (boş değilse) aktif araçlar
     arasında tekildir (409; eski CrudVehicles yalnızca Code'a bakıyordu).
   - Bağlantılar (yalnızca değer değiştiğinde denetlenir; aktarılan veride eski numaralar kalabilir):
       TypeID  -> aktif araç tipi (Operations 1633), ModelID -> araç modeli (1632), BrandID -> araç markası (1631),
       FuelID  -> yakıt tipi (1634), OperationID -> VehicleOperation setinin öğesi (çalışma şekli),
       ProviderID -> aktif transfer şirketi ([common].[Company], Category 5),
       DriverID -> aktif sürücü ([operation].[Persons], TypeID 10348). 0 = seçilmedi. Geçersizse 400.
   - Sözlük zinciri: model boşsa araç tipinin modeli, marka boşsa modelin markası yazılır. İkisi de doluysa ve
     sözlükte bağlantı varsa birbirini tutmalıdır (tipin modeli = ModelID, modelin markası = BrandID; 400).
   - Koltuk: SeatsMin ve SeatsMax ikisi de 0 ise araç tipinin kişi aralığı (Lines / Order) yazılır; ikisi de > 0
     ise SeatsMax, SeatsMin'den küçük olamaz (400).
   - KilometerTo, KilometerFrom'dan; DateTo, DateFrom'dan küçük olamaz (ikisi de verilmişse; 400).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır (tarihler NULL kalır).
   - DELETE kaydı silinmiş işaretler (Active = 9).
   - Yeni numara [operation].[VehiclesID] sequence'inden alınır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudVehicles]
(
    @VehiclesID     int,
    @Code           varchar(10),
    @Plate          varchar(16),
    @Names          nvarchar(60),
    @NumberTag      varchar(16),
    @Order          smallint,
    @BrandID        int,
    @ModelID        int,
    @TypeID         int,
    @FuelID         int,
    @OperationID    int,
    @ProviderID     int,
    @ReferenceID    int,
    @TruvaID        int,
    @OptionsID      int,
    @DriverID       int,
    @GroupCode      nvarchar(40),
    @AlterCode      nvarchar(20),
    @Phone          varchar(20),
    @RFID           varchar(40),
    @NetID          varchar(40),
    @TagID          varchar(80),
    @Barcode        varchar(480),
    @Notes          nvarchar(240),
    @Details        nvarchar(4000),
    @Group          smallint,
    @Lines          smallint,
    @Seats          smallint,
    @SeatsMin       smallint,
    @SeatsMax       smallint,
    @Kilometer      int,
    @KilometerFrom  int,
    @KilometerTo    int,
    @Consumption    numeric(12, 2),
    @TankTotal      numeric(12, 2),
    @Total          numeric(12, 2),
    @DateFrom       date,
    @DateTo         date,
    @DateTraffic    date,
    @DateInsurance  date,
    @DateInspection date,
    @Date           date,
    @Inspection     smallint,
    @Inspected      smallint,
    @Category       tinyint,
    @Level          tinyint,
    @Status         tinyint,
    @IconID         int,
    @UserId         int,
    @UserTerminal   nvarchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @Row        TABLE
    (
        [BrandID]     int NOT NULL,
        [ModelID]     int NOT NULL,
        [TypeID]      int NOT NULL,
        [FuelID]      int NOT NULL,
        [OperationID] int NOT NULL,
        [ProviderID]  int NOT NULL,
        [DriverID]    int NOT NULL
    );
    DECLARE @TypeModel  int;
    DECLARE @TypeMin    smallint;
    DECLARE @TypeMax    smallint;
    DECLARE @ModelBrand int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @Code  = LTRIM(RTRIM(ISNULL(@Code, '')));
            SET @Plate = UPPER(REPLACE(LTRIM(RTRIM(ISNULL(@Plate, ''))), ' ', ''));
            SET @Names = LTRIM(RTRIM(ISNULL(@Names, N'')));

            IF @Code = ''
                EXECUTE [system].[RaiseError] 400, 0, N'The vehicle number (code) is required.';
            IF @Names = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The vehicle name is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır; eksi numaralar 0 sayılır.
            SELECT @NumberTag     = LTRIM(RTRIM(ISNULL(@NumberTag, ''))),
                   @Order         = ISNULL(@Order, 0),
                   @BrandID       = IIF(ISNULL(@BrandID, 0) < 0, 0, ISNULL(@BrandID, 0)),
                   @ModelID       = IIF(ISNULL(@ModelID, 0) < 0, 0, ISNULL(@ModelID, 0)),
                   @TypeID        = IIF(ISNULL(@TypeID, 0) < 0, 0, ISNULL(@TypeID, 0)),
                   @FuelID        = IIF(ISNULL(@FuelID, 0) < 0, 0, ISNULL(@FuelID, 0)),
                   @OperationID   = IIF(ISNULL(@OperationID, 0) < 0, 0, ISNULL(@OperationID, 0)),
                   @ProviderID    = IIF(ISNULL(@ProviderID, 0) < 0, 0, ISNULL(@ProviderID, 0)),
                   @ReferenceID   = ISNULL(@ReferenceID, 0),
                   @TruvaID       = ISNULL(@TruvaID, 0),
                   @OptionsID     = ISNULL(@OptionsID, 0),
                   @DriverID      = IIF(ISNULL(@DriverID, 0) < 0, 0, ISNULL(@DriverID, 0)),
                   @GroupCode     = LTRIM(RTRIM(ISNULL(@GroupCode, N''))),
                   @AlterCode     = LTRIM(RTRIM(ISNULL(@AlterCode, N''))),
                   @Phone         = LTRIM(RTRIM(ISNULL(@Phone, ''))),
                   @RFID          = LTRIM(RTRIM(ISNULL(@RFID, ''))),
                   @NetID         = LTRIM(RTRIM(ISNULL(@NetID, ''))),
                   @TagID         = LTRIM(RTRIM(ISNULL(@TagID, ''))),
                   @Barcode       = LTRIM(RTRIM(ISNULL(@Barcode, ''))),
                   @Notes         = ISNULL(@Notes, N''),
                   @Details       = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), N''), N'{}'),
                   @Group         = ISNULL(@Group, 0),
                   @Lines         = ISNULL(@Lines, 0),
                   @Seats         = ISNULL(@Seats, 0),
                   @SeatsMin      = ISNULL(@SeatsMin, 0),
                   @SeatsMax      = ISNULL(@SeatsMax, 0),
                   @Kilometer     = ISNULL(@Kilometer, 0),
                   @KilometerFrom = ISNULL(@KilometerFrom, 0),
                   @KilometerTo   = ISNULL(@KilometerTo, 0),
                   @Consumption   = ISNULL(@Consumption, 0),
                   @TankTotal     = ISNULL(@TankTotal, 0),
                   @Total         = ISNULL(@Total, 0),
                   @Inspection    = ISNULL(@Inspection, 0),
                   @Inspected     = ISNULL(@Inspected, 0),
                   @Category      = ISNULL(@Category, 1),
                   @Level         = ISNULL(@Level, 1),
                   @Status        = ISNULL(@Status, 1),
                   @IconID        = ISNULL(@IconID, 188);

            IF @KilometerFrom > 0 AND @KilometerTo > 0 AND @KilometerTo < @KilometerFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end kilometer cannot be less than the begin kilometer.';
        END;

        -- Yetki: tek ekran (Vehicles, 11249).
        SET @FormID = [system].[EntityFormID]('Vehicles', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            INSERT INTO @Row ([BrandID], [ModelID], [TypeID], [FuelID], [OperationID], [ProviderID], [DriverID])
            SELECT V.[BrandID], V.[ModelID], V.[TypeID], V.[FuelID], V.[OperationID], V.[ProviderID], V.[DriverID]
            FROM   [operation].[Vehicles] AS V WITH (UPDLOCK, ROWLOCK)
            WHERE  V.[VehiclesID] = @VehiclesID
            AND    V.[Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Araç tipi: değiştiyse aktif bir araç tipi olmalı. Modeli ve kişi aralığı zincir için okunur.
            IF @TypeID > 0
            BEGIN
                SELECT @TypeModel = T.[ReferenceID], @TypeMin = T.[Lines], @TypeMax = T.[Order]
                FROM   [operation].[Operations] AS T
                WHERE  T.[OperationID] = @TypeID
                AND    T.[Types]       = 1633
                AND    T.[Active]      = 1;

                IF @TypeModel IS NULL AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[TypeID] = @TypeID)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected vehicle type is not valid.';
            END;

            -- Model boşsa araç tipinin modeli (o model aktifse) yazılır.
            IF @ModelID = 0 AND @TypeModel > 0
                AND EXISTS (SELECT 1 FROM [operation].[Operations] AS M
                            WHERE M.[OperationID] = @TypeModel AND M.[Types] = 1632 AND M.[Active] = 1)
                SET @ModelID = @TypeModel;

            IF @ModelID > 0
            BEGIN
                SELECT @ModelBrand = M.[ReferenceID]
                FROM   [operation].[Operations] AS M
                WHERE  M.[OperationID] = @ModelID
                AND    M.[Types]       = 1632
                AND    M.[Active]      = 1;

                IF @ModelBrand IS NULL AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[ModelID] = @ModelID)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected vehicle model is not valid.';
            END;

            -- Marka boşsa modelin markası (o marka aktifse) yazılır.
            IF @BrandID = 0 AND @ModelBrand > 0
                AND EXISTS (SELECT 1 FROM [operation].[Operations] AS B
                            WHERE B.[OperationID] = @ModelBrand AND B.[Types] = 1631 AND B.[Active] = 1)
                SET @BrandID = @ModelBrand;

            IF @BrandID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[BrandID] = @BrandID)
                AND NOT EXISTS (SELECT 1 FROM [operation].[Operations] AS B
                                WHERE B.[OperationID] = @BrandID AND B.[Types] = 1631 AND B.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected vehicle brand is not valid.';

            -- Zincir tutarlılığı: tip, model ve marka seçimi değiştiyse sözlükteki bağlantıyla çelişemez.
            IF NOT EXISTS (SELECT 1 FROM @Row AS R
                           WHERE R.[TypeID] = @TypeID AND R.[ModelID] = @ModelID AND R.[BrandID] = @BrandID)
            BEGIN
                IF @TypeModel > 0 AND @ModelID > 0 AND @TypeModel <> @ModelID
                    EXECUTE [system].[RaiseError] 400, 0, N'The vehicle type does not belong to the selected model.';
                IF @ModelBrand > 0 AND @BrandID > 0 AND @ModelBrand <> @BrandID
                    EXECUTE [system].[RaiseError] 400, 0, N'The vehicle model does not belong to the selected brand.';
            END;

            IF @FuelID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[FuelID] = @FuelID)
                AND NOT EXISTS (SELECT 1 FROM [operation].[Operations] AS F
                                WHERE F.[OperationID] = @FuelID AND F.[Types] = 1634 AND F.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected fuel type is not valid.';

            IF @OperationID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[OperationID] = @OperationID)
                AND NOT EXISTS (SELECT 1 FROM [system].[Captions] AS L
                                WHERE L.[CaptionID] = @OperationID
                                AND   L.[Active]    = 1
                                AND   N',' + REPLACE(L.[LabelSets], N' ', N'') + N',' LIKE N'%,VehicleOperation,%')
                EXECUTE [system].[RaiseError] 400, 0, N'The selected operating type is not valid.';

            IF @ProviderID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[ProviderID] = @ProviderID)
                AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS P
                                WHERE P.[CompanyID] = @ProviderID AND P.[Category] = 5 AND P.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected transfer company is not valid.';

            IF @DriverID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[DriverID] = @DriverID)
                AND NOT EXISTS (SELECT 1 FROM [operation].[Persons] AS D
                                WHERE D.[PersonID] = @DriverID AND D.[TypeID] = 10348 AND D.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected driver is not valid.';

            -- Koltuk aralığı: boşsa araç tipinden.
            IF @SeatsMin = 0 AND @SeatsMax = 0 AND @TypeID > 0
                SELECT @SeatsMin = ISNULL(@TypeMin, 0), @SeatsMax = ISNULL(@TypeMax, 0);

            IF @SeatsMin > 0 AND @SeatsMax > 0 AND @SeatsMax < @SeatsMin
                EXECUTE [system].[RaiseError] 400, 0, N'The maximum seats cannot be less than the minimum seats.';

            -- Araç no ve plaka aktif araçlar arasında tekildir. HOLDLOCK: denetim ile yazma arasında başka bir
            -- oturum aynı değeri ekleyemez.
            IF EXISTS (SELECT 1
                       FROM   [operation].[Vehicles] AS V WITH (UPDLOCK, HOLDLOCK)
                       WHERE  V.[Active] = 1
                       AND    V.[Code]   = @Code
                       AND    (@Request = 'CREATE' OR V.[VehiclesID] <> @VehiclesID))
                EXECUTE [system].[RaiseError] 409, 0, N'The vehicle number is already in use.';

            IF @Plate <> ''
            AND EXISTS (SELECT 1
                        FROM   [operation].[Vehicles] AS V WITH (UPDLOCK, HOLDLOCK)
                        WHERE  V.[Active] = 1
                        AND    V.[Plate]  = @Plate
                        AND    (@Request = 'CREATE' OR V.[VehiclesID] <> @VehiclesID))
                EXECUTE [system].[RaiseError] 409, 0, N'The plate is already in use.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @VehiclesID = NEXT VALUE FOR [operation].[VehiclesID];

            INSERT INTO [operation].[Vehicles]
                ([VehiclesID], [Code], [Plate], [Names], [NumberTag], [Order], [BrandID], [ModelID], [TypeID],
                 [FuelID], [OperationID], [ProviderID], [ReferenceID], [TruvaID], [OptionsID], [DriverID],
                 [GroupCode], [AlterCode], [Phone], [RFID], [NetID], [TagID], [Barcode], [Notes], [Details], [Group],
                 [Lines], [Seats], [SeatsMin], [SeatsMax], [Kilometer], [KilometerFrom], [KilometerTo],
                 [Consumption], [TankTotal], [Total], [DateFrom], [DateTo], [DateTraffic], [DateInsurance],
                 [DateInspection], [Date], [Inspection], [Inspected], [Category], [Level], [Status], [IconID],
                 [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@VehiclesID, @Code, @Plate, @Names, @NumberTag, @Order, @BrandID, @ModelID, @TypeID,
                 @FuelID, @OperationID, @ProviderID, @ReferenceID, @TruvaID, @OptionsID, @DriverID,
                 @GroupCode, @AlterCode, @Phone, @RFID, @NetID, @TagID, @Barcode, @Notes, @Details, @Group,
                 @Lines, @Seats, @SeatsMin, @SeatsMax, @Kilometer, @KilometerFrom, @KilometerTo,
                 @Consumption, @TankTotal, @Total, @DateFrom, @DateTo, @DateTraffic, @DateInsurance,
                 @DateInspection, @Date, @Inspection, @Inspected, @Category, @Level, @Status, @IconID,
                 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Vehicles]
            SET    [Code]            = @Code,
                   [Plate]           = @Plate,
                   [Names]           = @Names,
                   [NumberTag]       = @NumberTag,
                   [Order]           = @Order,
                   [BrandID]         = @BrandID,
                   [ModelID]         = @ModelID,
                   [TypeID]          = @TypeID,
                   [FuelID]          = @FuelID,
                   [OperationID]     = @OperationID,
                   [ProviderID]      = @ProviderID,
                   [ReferenceID]     = @ReferenceID,
                   [TruvaID]         = @TruvaID,
                   [OptionsID]       = @OptionsID,
                   [DriverID]        = @DriverID,
                   [GroupCode]       = @GroupCode,
                   [AlterCode]       = @AlterCode,
                   [Phone]           = @Phone,
                   [RFID]            = @RFID,
                   [NetID]           = @NetID,
                   [TagID]           = @TagID,
                   [Barcode]         = @Barcode,
                   [Notes]           = @Notes,
                   [Details]         = @Details,
                   [Group]           = @Group,
                   [Lines]           = @Lines,
                   [Seats]           = @Seats,
                   [SeatsMin]        = @SeatsMin,
                   [SeatsMax]        = @SeatsMax,
                   [Kilometer]       = @Kilometer,
                   [KilometerFrom]   = @KilometerFrom,
                   [KilometerTo]     = @KilometerTo,
                   [Consumption]     = @Consumption,
                   [TankTotal]       = @TankTotal,
                   [Total]           = @Total,
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [DateTraffic]     = @DateTraffic,
                   [DateInsurance]   = @DateInsurance,
                   [DateInspection]  = @DateInspection,
                   [Date]            = @Date,
                   [Inspection]      = @Inspection,
                   [Inspected]       = @Inspected,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [VehiclesID] = @VehiclesID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Vehicles]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [VehiclesID] = @VehiclesID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @VehiclesID AS ItemID, 1 AS RequestResult;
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

/* Kontrol: yetki eşlemesi (beklenen 11249) ve aktif araç sayısı. */
SELECT [system].[EntityFormID]('Vehicles', 0) AS [FormID],
       (SELECT COUNT(*) FROM [operation].[Vehicles] AS V WHERE V.[Active] = 1) AS [Records];
GO
