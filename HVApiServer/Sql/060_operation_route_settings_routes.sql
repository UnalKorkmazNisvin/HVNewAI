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
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons ekran (View) başına (019), Operations ve
   Flights tür (Types) başına, diğer operation tabloları tek satır (Type 0). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. Son tanım: Sql\060. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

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
