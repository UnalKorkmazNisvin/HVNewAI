/* ============================================================================
   HappyVerse - [operation].[Flights]: uçuş kodları (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-053 script'leri çalışmış olmalıdır.

   Yordamlar: GetFlightsList, GetFlightsItem, CrudFlights (eski yordamlar tssystem / tscommon tablolarını okuduğu
              için çalışmaz).
   Ekran   : 11254 Flight Codes (Flight Operation modülü). Tür alanı Types = form kaydının Lines değeri (1614);
             aktarılan 2 kaydın ikisi de 1614'tür. 11255 Flight Plan bu tabloya bağlanmaz (ayrı iş).
             Yetki [system].[EntityFormID]('Flights', Types); fonksiyon bu dosyada yeniden tanımlanır.
   Bağlantılar: TakeOffID / LandingID / TransferID -> Geographics 1116 (havalimanı), CarrierID -> [common].[Company]
             Category 6 (havayolu), AircraftID -> Operations 1612 (uçak modeli), ConnectionID / ReturnID -> Flights.
   Sayılar : [operation].[GetEntityTypeCounts] 'Flights' dalı (Type = Types).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve
   Flights (054) satırları (06.12.2026).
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
   tablolarını buraya devreder. Son tanım: Sql\054. */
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
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Aktif uçuş kodları. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @Types: 1614 Flight Codes (form 11254; yetki o türün formundan istenir). @CarrierID: havayolu ([common].[Company],
   Category 6). Havalimanı adları (TakeOffName / LandingName) @Language dilinde (yoksa İngilizce) gelir. */
CREATE OR ALTER PROCEDURE [operation].[GetFlightsList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @Types     int        = 0,
    @CarrierID int        = 0,
    @Status    smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Types = IIF(ISNULL(@Types, 0) < 0, 0, ISNULL(@Types, 0));

    DECLARE @FormID int = [system].[EntityFormID]('Flights', @Types);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FlightsID], F.[Types], F.[Code], F.[Name], F.[PortFrom], F.[TakeOff], F.[PortTo], F.[Landing],
           F.[PortTransfer], F.[TakeOffID], F.[LandingID], F.[CarrierID], F.[AircraftID],
           ISNULL(NULLIF(TT.TextUser, N''), TT.TextEN) AS [TakeOffName],
           ISNULL(NULLIF(LT.TextUser, N''), LT.TextEN) AS [LandingName],
           C.[CompanyName] AS [CarrierName],
           F.[Seats], F.[SeatsMax], F.[DateFrom], F.[DateTo], F.[Order], F.[Category], F.[Level], F.[Status],
           F.[IconID]
    FROM   [operation].[Flights] AS F
           LEFT JOIN [system].[Geographics] AS T
                  ON  T.[GeographicID] = F.[TakeOffID]
           OUTER APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS TT
           LEFT JOIN [system].[Geographics] AS L
                  ON  L.[GeographicID] = F.[LandingID]
           OUTER APPLY [system].[CaptionTexts](L.[GeographicName], @Language) AS LT
           LEFT JOIN [common].[Company] AS C
                  ON  C.[CompanyID] = F.[CarrierID]
                  AND C.[Active]    = 1
    WHERE  F.[Active] = 1
    AND    (@Types = 0 OR F.[Types] = @Types)
    AND    (ISNULL(@CarrierID, 0) <= 0 OR F.[CarrierID] = @CarrierID)
    AND    (ISNULL(@Status, -1) < 0 OR F.[Status] = @Status)
    ORDER BY F.[Code], F.[FlightsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. Yetki kaydın türünün formundan. */
CREATE OR ALTER PROCEDURE [operation].[GetFlightsItem]
(
    @UserId    int,
    @FlightsID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowType int = ISNULL((SELECT F.[Types] FROM [operation].[Flights] AS F
                                   WHERE F.[FlightsID] = @FlightsID AND F.[Active] = 1), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Flights', @RowType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FlightsID], F.[Types], F.[Code], F.[Name], F.[Order], F.[Connection], F.[AlterCode], F.[IATACode],
           F.[Notes], F.[Details], F.[PortFrom], F.[TakeOff], F.[PortTo], F.[Landing], F.[PortTransfer],
           F.[TransferLanding], F.[TransferTakeOff], F.[Count], F.[Seats], F.[SeatsMax], F.[TakeOffID], F.[LandingID],
           F.[TransferID], F.[ConnectionID], F.[ReturnID], F.[AircraftID], F.[CarrierID], F.[TruvaID],
           F.[ReferenceID], F.[OptionsID], F.[DateFrom], F.[DateTo], F.[Category], F.[Level], F.[Status], F.[IconID],
           F.[CreatedBy], F.[CreatedTerminal], F.[CreatedAt], F.[UpdatedBy], F.[UpdatedTerminal], F.[UpdatedAt]
    FROM   [operation].[Flights] AS F
    WHERE  F.[FlightsID] = @FlightsID
    AND    F.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu (1614 -> 11254; Create 10443, Update 10442,
   Delete 10441); tür güncelleme ve silmede kayıttan gelir ve değiştirilemez (422).
   - Tür [system].[EntityFormID] listesinde formu olan bir tür olmalıdır (bugün yalnızca 1614; 400).
   - Kod zorunludur ve aynı türdeki aktif uçuşlar arasında tekildir (409).
   - Havalimanları (TakeOffID, LandingID, TransferID) aktif Geographics 1116, havayolu (CarrierID) aktif
     [common].[Company] Category 6, uçak (AircraftID) aktif uçak modeli (Operations 1612), bağlantı ve dönüş uçuşu
     (ConnectionID, ReturnID) başka bir aktif uçuş olmalıdır. Yalnızca değer değiştiğinde denetlenir (aktarılan
     veride AircraftID 207 sözlükte yok); 0 = seçilmedi. Geçersizse 400.
   - PortFrom / PortTo / PortTransfer havalimanının kodundan (GeographicCode) yazılır; havalimanı seçilmemişse
     gönderilen değer kalır.
   - Saatler (TakeOff, Landing, TransferLanding, TransferTakeOff) boş ya da 'SS:DD' olmalıdır (400).
   - Ad boşsa koddan ve rotadan üretilir: 'XQ 0125  ( TXL - 10:30 - AYT - 13:45 )' (aktarılan verideki biçim).
   - DateTo, DateFrom'dan önce olamaz (400). Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır.
   - DELETE kaydı silinmiş işaretler (Active = 9); başka bir uçuş bağlantı ya da dönüş olarak gösteriyorsa 409.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudFlights]
(
    @FlightsID       int,
    @Types           int,
    @Code            varchar(12),
    @Name            varchar(60),
    @Order           smallint,
    @Connection      varchar(12),
    @AlterCode       varchar(20),
    @IATACode        varchar(20),
    @Notes           nvarchar(120),
    @Details         varchar(800),
    @PortFrom        varchar(4),
    @TakeOff         varchar(5),
    @PortTo          varchar(4),
    @Landing         varchar(5),
    @PortTransfer    varchar(4),
    @TransferLanding varchar(5),
    @TransferTakeOff varchar(5),
    @Count           smallint,
    @Seats           smallint,
    @SeatsMax        smallint,
    @TakeOffID       int,
    @LandingID       int,
    @TransferID      int,
    @ConnectionID    int,
    @ReturnID        int,
    @AircraftID      int,
    @CarrierID       int,
    @TruvaID         int,
    @ReferenceID     int,
    @OptionsID       int,
    @DateFrom        date,
    @DateTo          date,
    @Category        tinyint,
    @Level           tinyint,
    @Status          tinyint,
    @IconID          int,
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
    DECLARE @TypeIn     int = @Types;
    DECLARE @Row        TABLE
    (
        [Types]        int NOT NULL,
        [TakeOffID]    int NOT NULL,
        [LandingID]    int NOT NULL,
        [TransferID]   int NOT NULL,
        [ConnectionID] int NOT NULL,
        [ReturnID]     int NOT NULL,
        [AircraftID]   int NOT NULL,
        [CarrierID]    int NOT NULL
    );

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Code            = LTRIM(RTRIM(ISNULL(@Code, ''))),
                   @Name            = LTRIM(RTRIM(ISNULL(@Name, ''))),
                   @Order           = ISNULL(@Order, 0),
                   @Connection      = LTRIM(RTRIM(ISNULL(@Connection, ''))),
                   @AlterCode       = LTRIM(RTRIM(ISNULL(@AlterCode, ''))),
                   @IATACode        = LTRIM(RTRIM(ISNULL(@IATACode, ''))),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @PortFrom        = UPPER(LTRIM(RTRIM(ISNULL(@PortFrom, '')))),
                   @TakeOff         = LTRIM(RTRIM(ISNULL(@TakeOff, ''))),
                   @PortTo          = UPPER(LTRIM(RTRIM(ISNULL(@PortTo, '')))),
                   @Landing         = LTRIM(RTRIM(ISNULL(@Landing, ''))),
                   @PortTransfer    = UPPER(LTRIM(RTRIM(ISNULL(@PortTransfer, '')))),
                   @TransferLanding = LTRIM(RTRIM(ISNULL(@TransferLanding, ''))),
                   @TransferTakeOff = LTRIM(RTRIM(ISNULL(@TransferTakeOff, ''))),
                   @Count           = ISNULL(@Count, 0),
                   @Seats           = ISNULL(@Seats, 0),
                   @SeatsMax        = ISNULL(@SeatsMax, 0),
                   @TakeOffID       = IIF(ISNULL(@TakeOffID, 0) < 0, 0, ISNULL(@TakeOffID, 0)),
                   @LandingID       = IIF(ISNULL(@LandingID, 0) < 0, 0, ISNULL(@LandingID, 0)),
                   @TransferID      = IIF(ISNULL(@TransferID, 0) < 0, 0, ISNULL(@TransferID, 0)),
                   @ConnectionID    = IIF(ISNULL(@ConnectionID, 0) < 0, 0, ISNULL(@ConnectionID, 0)),
                   @ReturnID        = IIF(ISNULL(@ReturnID, 0) < 0, 0, ISNULL(@ReturnID, 0)),
                   @AircraftID      = IIF(ISNULL(@AircraftID, 0) < 0, 0, ISNULL(@AircraftID, 0)),
                   @CarrierID       = IIF(ISNULL(@CarrierID, 0) < 0, 0, ISNULL(@CarrierID, 0)),
                   @TruvaID         = ISNULL(@TruvaID, 0),
                   @ReferenceID     = ISNULL(@ReferenceID, 0),
                   @OptionsID       = ISNULL(@OptionsID, 0),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1),
                   @IconID          = ISNULL(@IconID, 188);

            IF @Code = ''
                EXECUTE [system].[RaiseError] 400, 0, N'The flight code is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            IF EXISTS (SELECT 1
                       FROM   (VALUES (@TakeOff), (@Landing), (@TransferLanding), (@TransferTakeOff)) AS T ([Value])
                       WHERE  T.[Value] <> ''
                       AND    (T.[Value] NOT LIKE '[0-2][0-9]:[0-5][0-9]' OR TRY_CONVERT(time(0), T.[Value]) IS NULL))
                EXECUTE [system].[RaiseError] 400, 0, N'Flight times must be in HH:MM format.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            INSERT INTO @Row ([Types], [TakeOffID], [LandingID], [TransferID], [ConnectionID], [ReturnID],
                              [AircraftID], [CarrierID])
            SELECT F.[Types], F.[TakeOffID], F.[LandingID], F.[TransferID], F.[ConnectionID], F.[ReturnID],
                   F.[AircraftID], F.[CarrierID]
            FROM   [operation].[Flights] AS F WITH (UPDLOCK, ROWLOCK)
            WHERE  F.[FlightsID] = @FlightsID
            AND    F.[Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@TypeIn, (SELECT R.[Types] FROM @Row AS R)) <> (SELECT R.[Types] FROM @Row AS R)
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @Types = (SELECT R.[Types] FROM @Row AS R);
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir.
        SET @FormID = [system].[EntityFormID]('Flights', ISNULL(@Types, 0));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            IF @FormID = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The type is not valid.';

            IF EXISTS (SELECT 1
                       FROM   (VALUES (@TakeOffID, 1), (@LandingID, 2), (@TransferID, 3)) AS A ([GeoID], [Slot])
                       WHERE  A.[GeoID] > 0
                       AND    NOT EXISTS (SELECT 1 FROM @Row AS R
                                          WHERE A.[GeoID] = CHOOSE(A.[Slot], R.[TakeOffID], R.[LandingID], R.[TransferID]))
                       AND    NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                          WHERE G.[GeographicID] = A.[GeoID] AND G.[GeographicType] = 1116
                                          AND   G.[Active] = 1))
                EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

            IF @CarrierID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[CarrierID] = @CarrierID)
                AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS C
                                WHERE C.[CompanyID] = @CarrierID AND C.[Category] = 6 AND C.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected carrier is not valid.';

            IF @AircraftID > 0
                AND NOT EXISTS (SELECT 1 FROM @Row AS R WHERE R.[AircraftID] = @AircraftID)
                AND NOT EXISTS (SELECT 1 FROM [operation].[Operations] AS O
                                WHERE O.[OperationID] = @AircraftID AND O.[Types] = 1612 AND O.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected aircraft is not valid.';

            IF EXISTS (SELECT 1
                       FROM   (VALUES (@ConnectionID, 1), (@ReturnID, 2)) AS L ([FlightID], [Slot])
                       WHERE  L.[FlightID] > 0
                       AND    NOT EXISTS (SELECT 1 FROM @Row AS R
                                          WHERE L.[FlightID] = CHOOSE(L.[Slot], R.[ConnectionID], R.[ReturnID]))
                       AND    (L.[FlightID] = @FlightsID
                               OR NOT EXISTS (SELECT 1 FROM [operation].[Flights] AS F
                                              WHERE F.[FlightsID] = L.[FlightID] AND F.[Active] = 1)))
                EXECUTE [system].[RaiseError] 400, 0, N'The selected connection or return flight is not valid.';

            -- Havalimanı kodları seçilen havalimanından yazılır.
            SELECT @PortFrom     = ISNULL(NULLIF((SELECT LEFT(G.[GeographicCode], 4) FROM [system].[Geographics] AS G
                                                  WHERE G.[GeographicID] = @TakeOffID), ''), @PortFrom),
                   @PortTo       = ISNULL(NULLIF((SELECT LEFT(G.[GeographicCode], 4) FROM [system].[Geographics] AS G
                                                  WHERE G.[GeographicID] = @LandingID), ''), @PortTo),
                   @PortTransfer = IIF(@PortTransfer = '', @PortTransfer,
                                       ISNULL(NULLIF((SELECT LEFT(G.[GeographicCode], 4) FROM [system].[Geographics] AS G
                                                      WHERE G.[GeographicID] = @TransferID), ''), @PortTransfer));

            IF @Name = ''
                SET @Name = LEFT(CONCAT(@Code, '  ( ', @PortFrom, ' - ', @TakeOff, ' - ', @PortTo, ' - ', @Landing, ' )'), 60);

            -- Kod aynı türdeki aktif uçuşlar arasında tekildir.
            IF EXISTS (SELECT 1
                       FROM   [operation].[Flights] AS F WITH (UPDLOCK, HOLDLOCK)
                       WHERE  F.[Active] = 1
                       AND    F.[Types]  = @Types
                       AND    F.[Code]   = @Code
                       AND    (@Request = 'CREATE' OR F.[FlightsID] <> @FlightsID))
                EXECUTE [system].[RaiseError] 409, 0, N'The flight code is already in use.';
        END
        ELSE IF EXISTS (SELECT 1 FROM [operation].[Flights] AS F
                        WHERE F.[Active] = 1 AND F.[FlightsID] <> @FlightsID
                        AND   @FlightsID IN (F.[ConnectionID], F.[ReturnID]))
            EXECUTE [system].[RaiseError] 409, 0, N'The flight is used as a connection or return flight.';

        IF @Request = 'CREATE'
        BEGIN
            SET @FlightsID = NEXT VALUE FOR [operation].[FlightsID];

            INSERT INTO [operation].[Flights]
                ([FlightsID], [Types], [Code], [Name], [Order], [Connection], [AlterCode], [IATACode], [Notes],
                 [Details], [PortFrom], [TakeOff], [PortTo], [Landing], [PortTransfer], [TransferLanding],
                 [TransferTakeOff], [Count], [Seats], [SeatsMax], [TakeOffID], [LandingID], [TransferID],
                 [ConnectionID], [ReturnID], [AircraftID], [CarrierID], [TruvaID], [ReferenceID], [OptionsID],
                 [DateFrom], [DateTo], [Category], [Level], [Status], [IconID], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@FlightsID, @Types, @Code, @Name, @Order, @Connection, @AlterCode, @IATACode, @Notes,
                 @Details, @PortFrom, @TakeOff, @PortTo, @Landing, @PortTransfer, @TransferLanding,
                 @TransferTakeOff, @Count, @Seats, @SeatsMax, @TakeOffID, @LandingID, @TransferID,
                 @ConnectionID, @ReturnID, @AircraftID, @CarrierID, @TruvaID, @ReferenceID, @OptionsID,
                 @DateFrom, @DateTo, @Category, @Level, @Status, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Flights]
            SET    [Code] = @Code, [Name] = @Name, [Order] = @Order, [Connection] = @Connection,
                   [AlterCode] = @AlterCode, [IATACode] = @IATACode, [Notes] = @Notes, [Details] = @Details,
                   [PortFrom] = @PortFrom, [TakeOff] = @TakeOff, [PortTo] = @PortTo, [Landing] = @Landing,
                   [PortTransfer] = @PortTransfer, [TransferLanding] = @TransferLanding,
                   [TransferTakeOff] = @TransferTakeOff, [Count] = @Count, [Seats] = @Seats, [SeatsMax] = @SeatsMax,
                   [TakeOffID] = @TakeOffID, [LandingID] = @LandingID, [TransferID] = @TransferID,
                   [ConnectionID] = @ConnectionID, [ReturnID] = @ReturnID, [AircraftID] = @AircraftID,
                   [CarrierID] = @CarrierID, [TruvaID] = @TruvaID, [ReferenceID] = @ReferenceID,
                   [OptionsID] = @OptionsID, [DateFrom] = @DateFrom, [DateTo] = @DateTo, [Category] = @Category,
                   [Level] = @Level, [Status] = @Status, [IconID] = @IconID,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [FlightsID] = @FlightsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Flights]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [FlightsID] = @FlightsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @FlightsID AS ItemID, 1 AS RequestResult;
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

/* Kontrol: yetki eşlemesi (beklenen 11254) ve aktif uçuş sayısı. */
SELECT [system].[EntityFormID]('Flights', 1614) AS [FormID],
       (SELECT COUNT(*) FROM [operation].[Flights] AS F WHERE F.[Active] = 1 AND F.[Types] = 1614) AS [Records];
GO
