/* ============================================================================
   HappyVerse - [excursion].[Stops]: Satış Parametreleri (tur x gün satış durdurma; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-067 script'leri çalışmış olmalıdır.

   Ekran   : 10208 Sales Parameters, eski ekranın düzeninde: Başlama Tarihi, tur x 21 gün tablosu (yeşil: turun
             çalıştığı gün, kırmızı: satış durdurulmuş, boş: çalışmadığı gün; hücreye tıklamak satışı durdurur / açar),
             solda seçili turun "Haftanın günleri" ve Güncelle (kartın WeekDays alanı).
             Yetki [system].[EntityFormID]('Stops', 0) = 10208.
   Yordamlar: [excursion].[GetStopsList] (@View 0 tur x gün tablosu, 1 turun satırları), GetStopsItem, CrudStops
             (eski yordamlar tscommon / tssystem tablolarını ve eski kolonları kullandığı için çalışmıyordu; yeni imzayla
             yeniden tanımlanır; eski StopRanges isteğinin WHILE döngüleri STRING_AGG ile set-based yazıldı, eski
             CREATEUPDATE isteği CREATE'e taşındı), [excursion].[GetEntityTypeCounts] 'Stops' dalı.
   Veri    : 693 aktif satır (Types 101), 583'ü durdurulmuş (Status 1), 110'u yeniden açılmış (Status 0); tur + gün
             tekrarı yok, hepsinin kartı var. Kartların WeekDays alanı 202 turun hepsinde dolu.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 067'deki liste + Stops (068) satırı (06.12.2026).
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
                     ('GuideHotels', 0, 10207),             -- Guides Hotels: rehber dönemleri ve otelleri (Sql\067)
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
                     ('PickUpTimes', 0, 10205),             -- Pick Up Times: tur alış saatleri (Sql\066)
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
                     ('Stops', 0, 10208),                   -- Sales Parameters: tur x gün satış durdurma (Sql\068)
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

/* Modül dashboard'u: excursion tablolarının aktif kayıt sayısı. ExcursionDetails tek satır (Type 0; 065),
   PickUpTimes tür başına (101 / 103) ve toplam (066), GuideHotels Category başına ve toplam (067), Stops durum başına
   (0 açık, 1 durdurulmuş; Type = Status + 1) ve toplam (Type 0; 068). Son tanım: Sql\068. */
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
    ELSE IF @Entity = 'PickUpTimes'
        SELECT ISNULL(CAST(T.[Types] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[PickUpTimes] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Types]), ());
    ELSE IF @Entity = 'GuideHotels'
        SELECT ISNULL(CAST(T.[Category] AS int), 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[GuideHotels] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Category]), ());
    ELSE IF @Entity = 'Stops'
        SELECT ISNULL(CAST(T.[Status] AS int) + 1, 0) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[Stops] AS T
        WHERE  T.[Active] = 1
        GROUP BY GROUPING SETS ((T.[Status]), ());
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Satış Parametreleri ekranının listeleri. Yetki: 10208 Read (10444).
   @View = 0: tur x gün tablosu. @DateFrom (boşsa bugün) ile başlayan @Days gün (1-62, varsayılan 21). Satır başına:
          OwnerID (ExcursionID), OwnerCode, OwnerName, WeekDays (kartın Commons $.WeekDays; Pazartesi ilk), DateFrom
          ('yyyy-mm-dd'), Cells (gün başına bir karakter: 3 satış durdurulmuş, 1 turun çalıştığı gün, 0 çalışmadığı
          gün), IconID. Turlar: aktif ve durumu açık Tours (10402) kartları ve aralıkta durdurulmuş günü olan diğer
          kartlar. @ExcursionID > 0 ise yalnızca o tur.
   @View = 1: @ExcursionID turunun satırları (StopsID, ExcursionID, Date, Status, UpdatedName, UpdatedAt), yeniden
          eskiye; @DateFrom verilmişse o tarihten sonrası.
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetStopsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @DateFrom    date       = NULL,
    @Days        smallint   = 21,
    @ExcursionID int        = 0,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Stops', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT S.[StopsID], S.[ExcursionID], CONVERT(varchar(10), S.[Date], 23) AS [Date], S.[Status],
               ISNULL(U.[FullName], N'') AS [UpdatedName],
               CONVERT(varchar(19), ISNULL(S.[UpdatedAt], S.[CreatedAt]), 120) AS [UpdatedAt]
        FROM   [excursion].[Stops] AS S
               LEFT JOIN [system].[Users] AS U
                      ON  U.[UsersID] = IIF(ISNULL(S.[UpdatedBy], 0) > 0, S.[UpdatedBy], S.[CreatedBy])
        WHERE  S.[Active] = 1
        AND    S.[ExcursionID] = @ExcursionID
        AND    (@DateFrom IS NULL OR S.[Date] >= @DateFrom)
        ORDER BY S.[Date] DESC, S.[StopsID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SET @DateFrom = ISNULL(@DateFrom, CAST(GETDATE() AS date));
    SET @Days     = IIF(ISNULL(@Days, 0) BETWEEN 1 AND 62, @Days, 21);

    DECLARE @DateTo date = DATEADD(DAY, @Days - 1, @DateFrom);

    WITH [Numbers] AS
    (
        SELECT TOP (@Days) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS int) AS [Offset]
        FROM   sys.all_objects
    ),
    [DateRange] AS
    (
        -- 1900-01-01 Pazartesi: gün numarası 1 = Pazartesi ... 7 = Pazar (DATEFIRST ayarından bağımsız).
        SELECT N.[Offset], DATEADD(DAY, N.[Offset], @DateFrom) AS [Date],
               DATEDIFF(DAY, '19000101', DATEADD(DAY, N.[Offset], @DateFrom)) % 7 + 1 AS [WeekDay]
        FROM   [Numbers] AS N
    ),
    [Tours] AS
    (
        SELECT E.[ExcursionID]
        FROM   [common].[Excursions] AS E
        WHERE  E.[Active] = 1
        AND    E.[CategoryID] = 10402
        AND    E.[Status] = 1
        UNION
        SELECT S.[ExcursionID]
        FROM   [excursion].[Stops] AS S
        WHERE  S.[Active] = 1
        AND    S.[Status] = 1
        AND    S.[Date] BETWEEN @DateFrom AND @DateTo
    )
    SELECT T.[ExcursionID] AS [OwnerID], ISNULL(E.[ExcursionCode], '') AS [OwnerCode],
           ISNULL(NULLIF(NT.TextUser, N''), ISNULL(NT.TextEN, N'')) AS [OwnerName],
           ISNULL(JSON_VALUE(CASE WHEN ISJSON(E.[Commons]) = 1 THEN E.[Commons] END, '$.WeekDays'), '') AS [WeekDays],
           CONVERT(varchar(10), @DateFrom, 23) AS [DateFrom],
           STRING_AGG(CASE WHEN S.[StopsID] IS NOT NULL THEN '3'
                           WHEN SUBSTRING(ISNULL(JSON_VALUE(CASE WHEN ISJSON(E.[Commons]) = 1 THEN E.[Commons] END,
                                                            '$.WeekDays'), ''), D.[WeekDay], 1) = '1' THEN '1'
                           ELSE '0' END, '') WITHIN GROUP (ORDER BY D.[Offset]) AS [Cells],
           ISNULL(E.[IconID], 0) AS [IconID]
    FROM   [Tours] AS T
           CROSS JOIN [DateRange] AS D
           LEFT JOIN [common].[Excursions] AS E
                  ON  E.[ExcursionID] = T.[ExcursionID]
                  AND E.[Active] = 1
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS NT
           LEFT JOIN [excursion].[Stops] AS S
                  ON  S.[ExcursionID] = T.[ExcursionID]
                  AND S.[Date] = D.[Date]
                  AND S.[Active] = 1
                  AND S.[Status] = 1
    WHERE  (ISNULL(@ExcursionID, 0) <= 0 OR T.[ExcursionID] = @ExcursionID)
    GROUP BY T.[ExcursionID], E.[ExcursionCode], NT.TextUser, NT.TextEN, E.[Commons], E.[IconID]
    ORDER BY ISNULL(NULLIF(NT.TextUser, N''), ISNULL(NT.TextEN, N'')), T.[ExcursionID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetStopsItem]
(
    @StopsID int,
    @UserId  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Stops', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT S.[StopsID], S.[Types], S.[ExcursionID], CONVERT(varchar(10), S.[Date], 23) AS [Date], S.[Details],
           S.[Category], S.[Level], S.[Status]
    FROM   [excursion].[Stops] AS S
    WHERE  S.[StopsID] = @StopsID
    AND    S.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Sales Parameters formu (10208; Create 10443, Update 10442, Delete 10441).
   CREATE, tur + gün (eski CREATEUPDATE): turun o günkü satırı yoksa eklenir (Status = @Status, boşsa 1 = durdur),
          varsa durumu @Status yapılır (boşsa tersine çevrilir: durdurulmuş açılır, açık durdurulur). Tur + gün tekildir.
          Tur aktif Tours (10402) kartı olmalıdır (400).
   CREATE, @WeekDays (gün verilmeden): turun çalıştığı günler kartın Commons $.WeekDays alanına yazılır (7 karakter,
          0 / 1, Pazartesi ilk; eski ekranın "Haftanın günleri / Güncelle" düğmesi). ItemID = 0.
   UPDATE: Status / Details (gönderilmeyenler korunur); tur ve gün değişmez (422). DELETE: Active = 9. */
CREATE OR ALTER PROCEDURE [excursion].[CrudStops]
(
    @StopsID      int,
    @ExcursionID  int          = NULL,
    @Date         date         = NULL,
    @Status       tinyint      = NULL,
    @WeekDays     varchar(7)   = NULL,
    @Details      varchar(480) = NULL,
    @Category     tinyint      = NULL,
    @Level        tinyint      = NULL,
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
    DECLARE @RowDate    date;
    DECLARE @RowStatus  tinyint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request = 'CREATE'
        BEGIN
            SET @ExcursionID = ISNULL(@ExcursionID, 0);

            IF @ExcursionID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The tour is required.';

            IF @WeekDays IS NULL AND @Date IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The date or the week days are required.';

            IF @WeekDays IS NOT NULL AND @WeekDays NOT LIKE '[01][01][01][01][01][01][01]'
                EXECUTE [system].[RaiseError] 400, 0, N'The week days must be 7 characters of 0 and 1, Monday first.';

            IF @Status IS NOT NULL AND @Status NOT IN (0, 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The status must be 0 (open) or 1 (stopped).';
        END;

        IF @Request <> 'CREATE' AND NOT EXISTS (SELECT 1 FROM [excursion].[Stops] AS X
                                                WHERE X.[StopsID] = @StopsID AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        -- Yetki: tek ekran (Sales Parameters, 10208).
        SET @FormID = [system].[EntityFormID]('Stops', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                           WHERE E.[ExcursionID] = @ExcursionID AND E.[CategoryID] = 10402 AND E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected tour is not valid.';

            IF @WeekDays IS NOT NULL
            BEGIN
                UPDATE [common].[Excursions]
                SET    [Commons]         = JSON_MODIFY(CASE WHEN ISJSON([Commons]) = 1 THEN [Commons] ELSE '{}' END,
                                                       '$.WeekDays', @WeekDays),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = GETDATE()
                WHERE  [ExcursionID] = @ExcursionID
                AND    [Active] = 1;

                SET @StopsID = 0;
            END
            ELSE
            BEGIN
                SELECT @Found     = 1,
                       @StopsID   = X.[StopsID],
                       @RowStatus = X.[Status]
                FROM   [excursion].[Stops] AS X WITH (UPDLOCK, HOLDLOCK)
                WHERE  X.[Active] = 1
                AND    X.[Types] = 101
                AND    X.[ExcursionID] = @ExcursionID
                AND    X.[Date] = @Date;

                IF @Found = 0
                BEGIN
                    SET @StopsID = NEXT VALUE FOR [excursion].[StopsID];

                    INSERT INTO [excursion].[Stops]
                        ([StopsID], [Types], [ExcursionID], [Date], [Details], [Category], [Level], [Status], [Active],
                         [CreatedBy], [CreatedTerminal])
                    VALUES
                        (@StopsID, 101, @ExcursionID, @Date, ISNULL(@Details, '{}'), ISNULL(@Category, 0),
                         ISNULL(@Level, 1), ISNULL(@Status, 1), 1, @UserId, @UserTerminal);
                END
                ELSE
                    UPDATE [excursion].[Stops]
                    SET    [Status]          = ISNULL(@Status, IIF(@RowStatus = 1, 0, 1)),
                           [Details]         = ISNULL(@Details, [Details]),
                           [UpdatedBy]       = @UserId,
                           [UpdatedTerminal] = @UserTerminal,
                           [UpdatedAt]       = GETDATE()
                    WHERE  [StopsID] = @StopsID;
            END;
        END
        ELSE
        BEGIN
            SELECT @Found   = 1,
                   @RowTour = X.[ExcursionID],
                   @RowDate = X.[Date]
            FROM   [excursion].[Stops] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[StopsID] = @StopsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE'
            BEGIN
                IF ISNULL(@ExcursionID, @RowTour) <> @RowTour OR ISNULL(@Date, @RowDate) <> @RowDate
                    EXECUTE [system].[RaiseError] 422, 0, N'The tour and the date of a record cannot be changed.';

                IF @Status IS NOT NULL AND @Status NOT IN (0, 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The status must be 0 (open) or 1 (stopped).';

                UPDATE [excursion].[Stops]
                SET    [Status]          = ISNULL(@Status, [Status]),
                       [Details]         = ISNULL(@Details, [Details]),
                       [Category]        = ISNULL(@Category, [Category]),
                       [Level]           = ISNULL(@Level, [Level]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = GETDATE()
                WHERE  [StopsID] = @StopsID;
            END
            ELSE
                UPDATE [excursion].[Stops]
                SET    [Active]          = 9,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = GETDATE()
                WHERE  [StopsID] = @StopsID;
        END;

        COMMIT TRANSACTION;

        SELECT @StopsID AS ItemID, 1 AS RequestResult;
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

/* Tur + gün araması (ekranın tablosu ve CREATE'in tekillik denetimi). */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[Stops]') AND [name] = N'IX_Stops_Date')
    CREATE NONCLUSTERED INDEX [IX_Stops_Date]
        ON [excursion].[Stops] ([Date], [ExcursionID], [Active])
        INCLUDE ([Status], [Types]);
GO

/* Kontrol: yetki eşlemesi (beklenen 10208) ve durum başına aktif satır / tur sayısı. */
SELECT [system].[EntityFormID]('Stops', 0) AS [FormID], S.[Status], COUNT(*) AS [ActiveRows],
       COUNT(DISTINCT S.[ExcursionID]) AS [Tours]
FROM   [excursion].[Stops] AS S
WHERE  S.[Active] = 1
GROUP BY S.[Status]
ORDER BY S.[Status];
GO
