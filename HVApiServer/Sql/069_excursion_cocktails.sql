/* ============================================================================
   HappyVerse - [excursion].[Cocktails]: Kokteyl Saatleri (rehberin otellerdeki karşılama / bilgilendirme saatleri;
   06.12.2026). Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-068 script'leri çalışmış olmalıdır.

   Ekran   : 10210 Cocktail Times ve 10323 Cocktail Hours (Operations > Tours) aynı ekranı açar. Eski ekranın düzeni:
             üstte Otel Rehberi ve Giriş Tarihi; solda seçili otelin dil başına Buluşma Yeri / Info Tarihi / Zaman
             tablosu (hücrede düzenlenir) ve Ekle / Güncelle / Sil; sağda rehberin otelleri.
             Yetki [system].[EntityFormID]('Cocktails', 0) = 10210, ('Cocktails', 1) = 10323; yordamlar ikisinden
             birindeki yetkiyi kabul eder ([excursion].[RequireCocktailsGrant]).
   Yordamlar: [excursion].[GetCocktailsList] (@View 0 oteller, 1 rehberler, 2 dil satırları), GetCocktailsItem,
             CrudCocktails (eski yordamlar tssystem / tscommon tablolarını ve eski kolonları kullandığı için
             çalışmıyordu; yeni imzayla yeniden tanımlanır; eski CREATEUPDATE isteği CREATE'e taşındı),
             [excursion].[GetEntityTypeCounts] 'Cocktails' dalı.
   Kapsam dışı: eski ekranın "Otel Yolcuları" tablosu ve otel listesinin girişe göre süzülmesi HAPPYBOOKS
             rezervasyonlarını okuyordu; o veritabanı bu sunucuda yok ve rezervasyon fazına (Faz 4) bırakıldı.
   Veri    : 21.967 aktif satır (2026-03-23 - 2026-12-03), 21 rehber, hepsi aktif Hotel Guide. Details biçimi
             {"Cocktails":[{"Code","Point","Date","Time"}]}; 3.056 satırda birden çok dil var. 12 otel + gün tekrarı
             (6'sında rehber farklı), 720 satırın oteli o gün rehberin döneminde değil; ikisi de silinmedi.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 068'deki liste + Cocktails (069) satırları (06.12.2026).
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
                     ('Cocktails', 0, 10210),               -- Cocktail Times: rehberin otel kokteyl saatleri (Sql\069)
                     ('Cocktails', 1, 10323),               -- Cocktail Hours (Operations > Tours): aynı ekran (Sql\069)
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
   (0 açık, 1 durdurulmuş; Type = Status + 1) ve toplam (Type 0; 068), Cocktails tek satır (Type 0; 069).
   Son tanım: Sql\069. */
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
    ELSE IF @Entity = 'Cocktails'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [excursion].[Cocktails] AS T
        WHERE  T.[Active] = 1;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* Kokteyl Saatleri iki menü öğesinden açılır: 10210 Cocktail Times ve 10323 Cocktail Hours (Operations > Tours).
   Kullanıcının 10210'da istenen seviyede yetkisi yoksa 10323 yetkisine bakılır; ikisinde de yoksa 403. */
CREATE OR ALTER PROCEDURE [excursion].[RequireCocktailsGrant]
(
    @UserId int,
    @Level  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID  int = [system].[EntityFormID]('Cocktails', 0);   -- 10210
    DECLARE @OtherID int = [system].[EntityFormID]('Cocktails', 1);   -- 10323

    IF [system].[IsSuperUser](@UserId) = 0
       AND NOT EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                       WHERE G.[Form] = @FormID AND G.[Grants] BETWEEN 10439 AND @Level)
       AND EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                   WHERE G.[Form] = @OtherID AND G.[Grants] BETWEEN 10439 AND @Level)
        SET @FormID = @OtherID;

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;
END
GO

/* Kokteyl Saatleri ekranının listeleri. Yetki: 10210 ya da 10323 Read (10444).
   @Date: otele giriş tarihi (boşsa bugün).
   @View = 0: @GuideID rehberinin o gün kokteyl kaydı olan otelleri. @All = 1 ise o gün geçerli dönemindeki bütün
          oteller de (GuideHotels Category 3, dönemi aktif; rehber başına 1.800'e kadar otel, bu yüzden @Search ile ad
          ya da kodda arama yapılır). Eski ekran otelleri HAPPYBOOKS'taki girişlere göre süzüyordu; o veritabanı yeni
          sisteme henüz bağlanmadı (Faz 4). Kolonlar: HotelID, HotelCode, HotelName, SubRegionName, InPeriod
          (1 dönemde, 0 yalnızca kaydı var), CocktailsID (yoksa 0), Summary (dil kodu + saat, virgülle), CocktailGuideID
          (kaydı giren rehber; başka rehberin kaydıysa farklıdır), UpdatedName, UpdatedAt. Sıra: otel adı.
   @View = 1: rehberler (OwnerID, OwnerName, LanguageName, RecordCount = o gün dönemindeki otel sayısı, CocktailCount
          = o gün kokteyl kaydı sayısı, IconID): aktif Hotel Guide (10346) kişileri ve o gün kaydı olan diğer rehberler.
   @View = 2: @HotelID otelinin o günkü kaydının dil satırları; kokteyl dilleri (Geographics 1118, IsSpecial = 1,
          TransferOrder sırasıyla) ve kayıtta olup listede olmayan kodlar. Kolonlar: LangID, LangCode, LangName, Point
          (buluşma yeri), InfoDate ('yyyy-mm-dd' ya da boş), Time ('HH:MM' ya da boş), CocktailsID (yoksa 0).
          Otelin o gün birden çok kaydı varsa (eski veride 12 çift) @GuideID rehberininki, o da yoksa ilki okunur.
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetCocktailsList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @Date     date       = NULL,
    @GuideID  int        = 0,
    @HotelID  int          = 0,
    @All      bit          = 0,
    @Search   nvarchar(60) = NULL,
    @View     tinyint      = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireCocktailsGrant] @UserId, 10444;

    SET @Date    = ISNULL(@Date, CAST(GETDATE() AS date));
    SET @GuideID = ISNULL(@GuideID, 0);
    SET @HotelID = ISNULL(@HotelID, 0);
    SET @All     = ISNULL(@All, 0);
    SET @Search  = LTRIM(RTRIM(ISNULL(@Search, N'')));

    IF @View = 1
    BEGIN
        WITH [Owners] AS
        (
            SELECT P.[PersonID]
            FROM   [operation].[Persons] AS P
            WHERE  P.[Active] = 1
            AND    P.[TypeID] = 10346   -- Hotel Guide
            UNION
            SELECT C.[GuideID]
            FROM   [excursion].[Cocktails] AS C
            WHERE  C.[Active] = 1
            AND    C.[Date] = @Date
            AND    C.[GuideID] > 0
        )
        SELECT O.[PersonID] AS [OwnerID], ISNULL(P.[Name], N'') AS [OwnerName],
               ISNULL(NULLIF(LT.TextUser, N''), ISNULL(LT.TextEN, N'')) AS [LanguageName],
               ISNULL(H.[RecordCount], 0) AS [RecordCount], ISNULL(K.[CocktailCount], 0) AS [CocktailCount],
               ISNULL(P.[IconID], 0) AS [IconID]
        FROM   [Owners] AS O
               LEFT JOIN [operation].[Persons] AS P
                      ON  P.[PersonID] = O.[PersonID]
                      AND P.[Active] = 1
               LEFT JOIN [system].[Geographics] AS L
                      ON  L.[GeographicID] = P.[LanguageID]
                      AND L.[GeographicType] = 1118
                      AND P.[LanguageID] > 0
               OUTER APPLY [system].[CaptionTexts](L.[GeographicName], @Language) AS LT
               LEFT JOIN (SELECT G.[GuideID], COUNT(DISTINCT G.[HotelID]) AS [RecordCount]
                          FROM   [excursion].[GuideHotels] AS G
                                 INNER JOIN [excursion].[GuideHotels] AS M
                                         ON  M.[GuideHotelID] = G.[MainID]
                                         AND M.[Active] = 1
                                         AND M.[Category] = 1
                          WHERE  G.[Active] = 1
                          AND    G.[Category] = 3
                          AND    G.[HotelID] > 0
                          AND    @Date BETWEEN G.[DateFrom] AND G.[DateTo]
                          GROUP BY G.[GuideID]) AS H
                      ON  H.[GuideID] = O.[PersonID]
               LEFT JOIN (SELECT C.[GuideID], COUNT(*) AS [CocktailCount]
                          FROM   [excursion].[Cocktails] AS C
                          WHERE  C.[Active] = 1
                          AND    C.[Date] = @Date
                          GROUP BY C.[GuideID]) AS K
                      ON  K.[GuideID] = O.[PersonID]
        ORDER BY IIF(P.[PersonID] IS NULL, 1, 0), P.[Name], O.[PersonID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 2
    BEGIN
        DECLARE @CocktailsID int           = 0;
        DECLARE @Details     nvarchar(max) = NULL;

        SELECT TOP (1) @CocktailsID = C.[CocktailsID], @Details = C.[Details]
        FROM   [excursion].[Cocktails] AS C
        WHERE  C.[Active] = 1
        AND    C.[HotelID] = @HotelID
        AND    C.[Date] = @Date
        AND    @HotelID > 0
        ORDER BY IIF(C.[GuideID] = @GuideID, 0, 1), C.[CocktailsID];

        WITH [Langs] AS
        (
            SELECT L.[GeographicID] AS [LangID], L.[GeographicCode] AS [LangCode], L.[TransferOrder] AS [LangOrder],
                   ISNULL(NULLIF(LT.TextUser, N''), ISNULL(LT.TextEN, N'')) AS [LangName]
            FROM   [system].[Geographics] AS L
                   OUTER APPLY [system].[CaptionTexts](L.[GeographicName], @Language) AS LT
            WHERE  L.[GeographicType] = 1118
            AND    L.[Active] = 1
            AND    L.[Status] = 1
            AND    L.[IsSpecial] = 1
        ),
        [Entries] AS
        (
            SELECT UPPER(LTRIM(RTRIM(J.[Code]))) AS [Code], ISNULL(J.[Point], N'') AS [Point],
                   ISNULL(J.[InfoDate], '') AS [InfoDate], ISNULL(J.[Time], '') AS [Time], CAST(A.[key] AS int) AS [Ord]
            FROM   OPENJSON(CASE WHEN ISJSON(@Details) = 1 THEN @Details END, N'$.Cocktails') AS A
                   CROSS APPLY OPENJSON(CASE WHEN ISJSON(A.[value]) = 1 THEN A.[value] ELSE N'{}' END)
                               WITH ([Code] nvarchar(10), [Point] nvarchar(480), [InfoDate] varchar(30) '$.Date',
                                     [Time] varchar(10)) AS J
            WHERE  ISNULL(J.[Code], N'') <> N''
        )
        SELECT ISNULL(L.[LangID], 0) AS [LangID], ISNULL(L.[LangCode], E.[Code]) AS [LangCode],
               ISNULL(NULLIF(L.[LangName], N''), E.[Code]) AS [LangName], ISNULL(E.[Point], N'') AS [Point],
               ISNULL(E.[InfoDate], '') AS [InfoDate], ISNULL(E.[Time], '') AS [Time], @CocktailsID AS [CocktailsID]
        FROM   [Langs] AS L
               FULL JOIN [Entries] AS E
                      ON  E.[Code] = L.[LangCode]
        ORDER BY IIF(L.[LangID] IS NULL, 1, 0), L.[LangOrder], E.[Ord], E.[Code];

        RETURN;
    END;

    WITH [Hotels] AS
    (
        SELECT G.[HotelID], CAST(1 AS bit) AS [InPeriod]
        FROM   [excursion].[GuideHotels] AS G
               INNER JOIN [excursion].[GuideHotels] AS M
                       ON  M.[GuideHotelID] = G.[MainID]
                       AND M.[Active] = 1
                       AND M.[Category] = 1
        WHERE  G.[Active] = 1
        AND    G.[Category] = 3
        AND    G.[GuideID] = @GuideID
        AND    G.[HotelID] > 0
        AND    @Date BETWEEN G.[DateFrom] AND G.[DateTo]
        UNION
        SELECT C.[HotelID], CAST(0 AS bit)
        FROM   [excursion].[Cocktails] AS C
        WHERE  C.[Active] = 1
        AND    C.[Date] = @Date
        AND    C.[GuideID] = @GuideID
        AND    C.[HotelID] > 0
    ),
    [HotelSet] AS
    (
        SELECT X.[HotelID], MAX(CAST(X.[InPeriod] AS tinyint)) AS [InPeriod]
        FROM   [Hotels] AS X
        GROUP BY X.[HotelID]
    )
    SELECT D.[HotelID], ISNULL(H.[HotelCode], '') AS [HotelCode],
           ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N'')) AS [HotelName],
           ISNULL(NULLIF(ST.TextUser, N''), ISNULL(ST.TextEN, N'')) AS [SubRegionName], D.[InPeriod],
           ISNULL(C.[CocktailsID], 0) AS [CocktailsID], ISNULL(C.[Summary], N'') AS [Summary],
           ISNULL(C.[GuideID], 0) AS [CocktailGuideID], ISNULL(U.[FullName], N'') AS [UpdatedName],
           ISNULL(CONVERT(varchar(19), C.[UpdatedAt], 120), '') AS [UpdatedAt]
    FROM   [HotelSet] AS D
           LEFT JOIN [common].[Hotels] AS H
                  ON  H.[HotelID] = D.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HT
           LEFT JOIN [system].[Geographics] AS S
                  ON  S.[GeographicID] = H.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](S.[GeographicName], @Language) AS ST
           OUTER APPLY (SELECT TOP (1) K.[CocktailsID], K.[GuideID],
                               ISNULL(K.[UpdatedAt], K.[CreatedAt]) AS [UpdatedAt],
                               IIF(ISNULL(K.[UpdatedBy], 0) > 0, K.[UpdatedBy], K.[CreatedBy]) AS [UserID],
                               (SELECT STRING_AGG(CONCAT(J.[Code], N' ', J.[Time]), N', ')
                                FROM   OPENJSON(CASE WHEN ISJSON(K.[Details]) = 1 THEN K.[Details] END, N'$.Cocktails')
                                       WITH ([Code] nvarchar(10), [Time] varchar(10)) AS J) AS [Summary]
                        FROM   [excursion].[Cocktails] AS K
                        WHERE  K.[Active] = 1
                        AND    K.[HotelID] = D.[HotelID]
                        AND    K.[Date] = @Date
                        ORDER BY IIF(K.[GuideID] = @GuideID, 0, 1), K.[CocktailsID]) AS C
           LEFT JOIN [system].[Users] AS U
                  ON  U.[UsersID] = C.[UserID]
    WHERE  (@All = 1 OR C.[CocktailsID] IS NOT NULL)
    AND    (@Search = N''
            OR CHARINDEX(@Search, ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N''))) > 0
            OR CHARINDEX(@Search, ISNULL(H.[HotelCode], '')) > 0)
    ORDER BY ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N'')), D.[HotelID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetCocktailsItem]
(
    @CocktailsID int,
    @UserId      int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireCocktailsGrant] @UserId, 10444;

    SELECT C.[CocktailsID], C.[GuideID], C.[HotelID], C.[OperatorID], CONVERT(varchar(10), C.[Date], 23) AS [Date],
           C.[Details], C.[Category], C.[Level], C.[Status]
    FROM   [excursion].[Cocktails] AS C
    WHERE  C.[CocktailsID] = @CocktailsID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: 10210 ya da 10323 (Create 10443, Update 10442, Delete 10441).
   @Details: {"Cocktails":[{"Code":"DE","Point":"Reception","Date":"2026-12-04","Time":"10:30"}, ...]} (eski biçim).
          Code dil kodu (2-3 harf, kayıtta bir kez), Point en çok 240 karakter, Date boş ya da 'yyyy-mm-dd', Time boş ya
          da 'HH:MM'. Buluşma yeri, tarihi ve saati boş satırlar atılır; en az bir satır kalmalıdır. Sunucu metni bu
          biçimde yeniden yazar.
   CREATE (eski CREATEUPDATE): rehber (aktif Hotel Guide, 10346), otel (aktif common.Hotels) ve giriş tarihi zorunlu.
          Otelin o günkü kaydı yoksa eklenir, varsa dil satırları ve rehberi güncellenir (otel + gün tekildir).
   UPDATE: Details / rehber / operatör / Category / Level / Status (gönderilmeyenler korunur); otel ve gün
          değişmez (422). DELETE: Active = 9. */
CREATE OR ALTER PROCEDURE [excursion].[CrudCocktails]
(
    @CocktailsID  int,
    @GuideID      int            = NULL,
    @HotelID      int            = NULL,
    @OperatorID   int            = NULL,
    @Date         date           = NULL,
    @Details      nvarchar(4000) = NULL,
    @Category     tinyint        = NULL,
    @Level        tinyint        = NULL,
    @Status       tinyint        = NULL,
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
    DECLARE @RowHotel   int;
    DECLARE @RowDate    date;
    DECLARE @Normalized nvarchar(max) = NULL;
    DECLARE @Entries TABLE
    (
        [Ord]      int           NOT NULL,
        [Code]     nvarchar(10)  NOT NULL,
        [Point]    nvarchar(480) NOT NULL,
        [InfoDate] varchar(30)   NOT NULL,
        [Time]     varchar(10)   NOT NULL
    );

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request = 'CREATE'
        BEGIN
            IF ISNULL(@GuideID, 0) <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The guide is required.';

            IF ISNULL(@HotelID, 0) <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The hotel is required.';

            IF @Date IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The arrival date is required.';

            IF @Details IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'At least one language must have a meeting point or a time.';
        END;

        -- Dil satırları: biçim denetimi ve sunucunun yazacağı metin (yetkiden önce; yalnızca gelen değere bakar).
        IF @Request IN ('CREATE', 'UPDATE') AND @Details IS NOT NULL
        BEGIN
            IF ISJSON(@Details) <> 1 OR JSON_QUERY(@Details, N'$.Cocktails') IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The details must be a JSON object with a Cocktails list.';

            INSERT INTO @Entries ([Ord], [Code], [Point], [InfoDate], [Time])
            SELECT CAST(A.[key] AS int), UPPER(LTRIM(RTRIM(ISNULL(J.[Code], N'')))), LTRIM(RTRIM(ISNULL(J.[Point], N''))),
                   LTRIM(RTRIM(ISNULL(J.[InfoDate], ''))), LTRIM(RTRIM(ISNULL(J.[Time], '')))
            FROM   OPENJSON(@Details, N'$.Cocktails') AS A
                   CROSS APPLY OPENJSON(CASE WHEN ISJSON(A.[value]) = 1 THEN A.[value] ELSE N'{}' END)
                               WITH ([Code] nvarchar(10), [Point] nvarchar(480), [InfoDate] varchar(30) '$.Date',
                                     [Time] varchar(10)) AS J;

            DELETE FROM @Entries WHERE [Point] = N'' AND [InfoDate] = '' AND [Time] = '';

            IF NOT EXISTS (SELECT 1 FROM @Entries)
                EXECUTE [system].[RaiseError] 400, 0, N'At least one language must have a meeting point or a time.';

            IF EXISTS (SELECT 1 FROM @Entries WHERE LEN([Code]) NOT BETWEEN 2 AND 3 OR [Code] LIKE N'%[^A-Z]%')
                EXECUTE [system].[RaiseError] 400, 0, N'Each line must have a language code of 2 or 3 letters.';

            IF EXISTS (SELECT 1 FROM @Entries GROUP BY [Code] HAVING COUNT(*) > 1)
                EXECUTE [system].[RaiseError] 400, 0, N'A language can be entered only once.';

            IF EXISTS (SELECT 1 FROM @Entries WHERE LEN([Point]) > 240)
                EXECUTE [system].[RaiseError] 400, 0, N'The meeting point can be at most 240 characters.';

            IF EXISTS (SELECT 1 FROM @Entries
                       WHERE [InfoDate] <> ''
                       AND   ([InfoDate] NOT LIKE '[12][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]'
                              OR TRY_CONVERT(date, [InfoDate], 23) IS NULL))
                EXECUTE [system].[RaiseError] 400, 0, N'The info date must be yyyy-mm-dd.';

            IF EXISTS (SELECT 1 FROM @Entries
                       WHERE [Time] <> ''
                       AND   ([Time] NOT LIKE '[0-2][0-9]:[0-5][0-9]' OR TRY_CONVERT(time, [Time]) IS NULL))
                EXECUTE [system].[RaiseError] 400, 0, N'The time must be HH:MM.';

            SET @Normalized = (SELECT E.[Code], E.[Point], E.[InfoDate] AS [Date], E.[Time]
                               FROM   @Entries AS E
                               ORDER BY E.[Ord]
                               FOR JSON PATH, ROOT('Cocktails'));
        END;

        IF @Request <> 'CREATE' AND NOT EXISTS (SELECT 1 FROM [excursion].[Cocktails] AS X
                                                WHERE X.[CocktailsID] = @CocktailsID AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        -- Yetki: Cocktail Times (10210) ya da Cocktail Hours (10323).
        EXECUTE [excursion].[RequireCocktailsGrant] @UserId, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE') AND ISNULL(@GuideID, 0) > 0
           AND NOT EXISTS (SELECT 1 FROM [operation].[Persons] AS P
                           WHERE P.[PersonID] = @GuideID AND P.[Active] = 1 AND P.[TypeID] = 10346)
            EXECUTE [system].[RaiseError] 400, 0, N'The selected guide is not an active hotel guide.';

        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected hotel is not valid.';

            SELECT TOP (1) @Found = 1, @CocktailsID = X.[CocktailsID]
            FROM   [excursion].[Cocktails] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[Active] = 1
            AND    X.[HotelID] = @HotelID
            AND    X.[Date] = @Date
            ORDER BY IIF(X.[GuideID] = @GuideID, 0, 1), X.[CocktailsID];

            IF @Found = 0
            BEGIN
                SET @CocktailsID = NEXT VALUE FOR [excursion].[CocktailsID];

                INSERT INTO [excursion].[Cocktails]
                    ([CocktailsID], [GuideID], [HotelID], [OperatorID], [Date], [Details], [Category], [Level], [Status],
                     [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (@CocktailsID, @GuideID, @HotelID, ISNULL(@OperatorID, 0), @Date, @Normalized, ISNULL(@Category, 0),
                     ISNULL(@Level, 0), ISNULL(@Status, 0), 1, @UserId, @UserTerminal);
            END
            ELSE
                UPDATE [excursion].[Cocktails]
                SET    [Details]         = @Normalized,
                       [GuideID]         = @GuideID,
                       [OperatorID]      = ISNULL(@OperatorID, [OperatorID]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = GETDATE()
                WHERE  [CocktailsID] = @CocktailsID;
        END
        ELSE
        BEGIN
            SELECT @Found    = 1,
                   @RowHotel = X.[HotelID],
                   @RowDate  = X.[Date]
            FROM   [excursion].[Cocktails] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[CocktailsID] = @CocktailsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE'
            BEGIN
                IF ISNULL(@HotelID, @RowHotel) <> @RowHotel OR ISNULL(@Date, @RowDate) <> @RowDate
                    EXECUTE [system].[RaiseError] 422, 0, N'The hotel and the date of a record cannot be changed.';

                UPDATE [excursion].[Cocktails]
                SET    [Details]         = ISNULL(@Normalized, [Details]),
                       [GuideID]         = IIF(ISNULL(@GuideID, 0) > 0, @GuideID, [GuideID]),
                       [OperatorID]      = ISNULL(@OperatorID, [OperatorID]),
                       [Category]        = ISNULL(@Category, [Category]),
                       [Level]           = ISNULL(@Level, [Level]),
                       [Status]          = ISNULL(@Status, [Status]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = GETDATE()
                WHERE  [CocktailsID] = @CocktailsID;
            END
            ELSE
                UPDATE [excursion].[Cocktails]
                SET    [Active]          = 9,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = GETDATE()
                WHERE  [CocktailsID] = @CocktailsID;
        END;

        COMMIT TRANSACTION;

        SELECT @CocktailsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor (Details en çok 2880 karakter); 220 / 8115: sayı aralık dışında.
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

/* Otel + gün araması (ekranın listeleri ve CREATE'in tekillik denetimi) ve rehber + gün araması. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[Cocktails]') AND [name] = N'IX_Cocktails_Date')
    CREATE NONCLUSTERED INDEX [IX_Cocktails_Date]
        ON [excursion].[Cocktails] ([Date], [HotelID], [Active])
        INCLUDE ([GuideID]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[Cocktails]') AND [name] = N'IX_Cocktails_Guide')
    CREATE NONCLUSTERED INDEX [IX_Cocktails_Guide]
        ON [excursion].[Cocktails] ([GuideID], [Date], [Active])
        INCLUDE ([HotelID]);
GO

/* Kontrol: yetki eşlemesi (beklenen 10210 ve 10323), aktif kayıt sayısı ve otel + gün tekrarı (eski veride 12). */
SELECT [system].[EntityFormID]('Cocktails', 0) AS [FormID], [system].[EntityFormID]('Cocktails', 1) AS [HoursFormID],
       COUNT(*) AS [ActiveRows], COUNT(DISTINCT C.[GuideID]) AS [Guides],
       (SELECT COUNT(*) FROM (SELECT D.[HotelID] FROM [excursion].[Cocktails] AS D WHERE D.[Active] = 1
                              GROUP BY D.[HotelID], D.[Date] HAVING COUNT(*) > 1) AS X) AS [DuplicateHotelDays]
FROM   [excursion].[Cocktails] AS C
WHERE  C.[Active] = 1;
GO
