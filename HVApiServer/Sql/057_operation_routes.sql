/* ============================================================================
   HappyVerse - [operation].[RouteRegions], [RouteSubRegions], [RouteHotels]: güzergah ayarları (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-056 script'leri çalışmış olmalıdır.

   Yordamlar: Get<X>List / Get<X>Item / Crud<X> üç tablo için.
   Ekranlar: 10224 Route Settings (RouteRegions; RouteSubRegions aynı formun yetkisiyle), 10225 Hotel Settings
             (RouteHotels).
   Veri    : RouteRegions 79 (75 aktif), RouteSubRegions 390, RouteHotels 9.678 (8.708 aktif). Type 101 =
             güzergah (RouteID -> Geographics 1117, havalimanı güzergahın üst kaydı), 103 = havalimanından doğrudan
             (RouteID 0). Bölge 1114, alt bölge 1115, otel [common].[Hotels].
   Yeni güzergah bölgesi (Type 101) eklenince eski CrudRouteRegions'daki gibi bölgenin aktif alt bölgeleri
   RouteSubRegions'a, o alt bölgelerdeki aktif oteller RouteHotels'e (eksik olanlar) Geographics'teki varsayılan
   süre / mesafe / sırayla eklenir (set-based).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve
   Flights (054), Parameters (055), AirportRegions / SubRegions (056), RouteRegions / RouteSubRegions / RouteHotels (057) satırları (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons ekran (View) başına (019), Operations ve
   Flights tür (Types) başına, diğer operation tabloları tek satır (Type 0). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. Son tanım: Sql\057. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

PRINT N'[operation].[GetRouteRegionsList]: see 060';
GO

PRINT N'[operation].[GetRouteRegionsItem]: see 059';
GO

PRINT N'[operation].[CrudRouteRegions]: see 059';
GO


PRINT N'[operation].[GetRouteSubRegionsList]: see 059';
GO

PRINT N'[operation].[GetRouteSubRegionsItem]: see 059';
GO

PRINT N'[operation].[CrudRouteSubRegions]: see 059';
GO


PRINT N'[operation].[GetRouteHotelsList]: see 059';
GO

PRINT N'[operation].[GetRouteHotelsItem]: see 059';
GO

PRINT N'[operation].[CrudRouteHotels]: see 059';
GO


/* Kontrol: yetki eşlemeleri (beklenen 10224, 10224, 10225) ve aktif kayıt sayıları. */
SELECT [system].[EntityFormID]('RouteRegions', 0) AS [RouteRegionsFormID],
       (SELECT COUNT(*) FROM [operation].[RouteRegions] AS X WHERE X.[Active] = 1) AS [RouteRegions],
       [system].[EntityFormID]('RouteSubRegions', 0) AS [RouteSubRegionsFormID],
       (SELECT COUNT(*) FROM [operation].[RouteSubRegions] AS X WHERE X.[Active] = 1) AS [RouteSubRegions],
       [system].[EntityFormID]('RouteHotels', 0) AS [RouteHotelsFormID],
       (SELECT COUNT(*) FROM [operation].[RouteHotels] AS X WHERE X.[Active] = 1) AS [RouteHotels];
GO
