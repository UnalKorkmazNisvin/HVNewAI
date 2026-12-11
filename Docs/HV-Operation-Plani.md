# HappyVerse – `operation` şeması geçiş planı

Tarih: 06.12.2026. Kaynak: HAPPYCORES (MCP okuyucu), `Tablolar-satırsayısı-boyut-heap-PKdurumu.csv` (eski veritabanı satır sayıları), `HAPPYVERSECORES.sql`, `HVApiServer\Sql\047`, `HVDesktop\Source\Core\uFormPages.pas`. Yöntem `HV-Common-Semasi.md` ile aynı: tablo başına `Get<X>List` / `Get<X>Item` / `Crud<X>` + `uOperationEntities.C_ENTITIES` satırı + `EntityFormID` satırı + `uFormPages.C_PAGES` satırı + spec'ten üretilen form.

## 1. Şemanın bugünkü durumu

| Tablo | HAPPYCORES satır | Eski DB satır | Sequence (current) | Menüdeki form | Durum |
|---|---|---|---|---|---|
| `Persons` | 313 | 187 | 10315 | 10206 / 12241 / 12242 | **bitti** (019, 038) |
| `Operations` | 0 | 65 | 10422 | 11244 Vehicle Brands, 11245 Vehicle Models, 11246 Vehicle Types, 11247 Vehicle Fuel Types, 11251 Aircraft Brands, 11252 Aircraft Models | yapılacak |
| `Vehicles` | 0 | 26 | 10001 | 11249 Vehicles | yapılacak |
| `Flights` | 0 | 2 | 10001 | 11254 Flight Codes (11255 Flight Plan?) | yapılacak |
| `Parameters` | 0 | 8 | 10009 | 10226 Operational Settings | yapılacak |
| `Defaults` | 0 | 0 | 1001 | 10226 Operational Settings (ikinci sekme) | yapılacak |
| `Regions` | 0 | 211 | 10266 | 12248 Region Combinations | yapılacak |
| `SubRegions` | 0 | 1.511 | 16017 | 12248 Region Combinations (ikinci sekme) | yapılacak |
| `AirportRegions` | 0 | 0 | 1001 | 12260 Airport Region Settings | yapılacak |
| `RouteRegions` | 0 | 76 | 10070 | 10224 Route Settings | yapılacak |
| `RouteSubRegions` | 0 | 420 | 10366 | 10224 Route Settings (ikinci sekme) | yapılacak |
| `RouteHotels` | 0 | 9.409 | 18919 | 10225 Hotel Settings | yapılacak |

- Bütün tablolar temporal. `Persons` dışındakiler eski kolon düzeninde: `UserID / UserTerminal / UserDate`, `Version smallint`. `Persons` 019'da yeni düzene (`CreatedBy… UpdatedAt`, `Version timestamp`) geçirilmişti; diğerleri için aynı dönüşüm her tablonun script'inde yapılır (tablolar boş, risk yok).
- Eski yordamlar (`GetVehicles`, `CrudRouteRegions`, `SetRegions` …) hâlâ `[tssystem]` ve `[tscommon]` tablolarını okuyor; bu veritabanında `tssystem` yok, `tscommon` boş. Yani hiçbiri çalışmıyor. Yenileri yazılır, eskiler silinmez (Persons'taki gibi).
- Menü: modül 10132 "Transfer Operations" (dashboard 11243) ve 10131 "Flights" (dashboard 11250). 10223 "Transfer Region Settings" Order 0 ve altında Order > 0 formlar olduğu için grup başlığıdır, ekran bağlanmaz.

## 2. Tablo tablo iş sırası (bağımlılığa göre)

1. **Operations (sözlük, 65 satır):** araç markası / modeli / tipi / yakıt tipi ve uçak markası / modeli. Çok dilli ad (`{"names":[…]}`), `Types` alanı türü taşır. Tek entity `operations`, `TypeFilter = 'Types'`, altı form. Tekillik: tür içinde kod ve İngilizce ad (409). `ReferenceID` model → marka bağlantısı olabilir (veri gelince kontrol).
2. **Vehicles (26):** Brand / Model / Type / Fuel → `operations`; ProviderID → Company (Category 5, transfer şirketi); DriverID → Persons (Drivers); OperationID → `VehicleOperation` seçim listesi (CaptionID). Tarih alanları (trafik, sigorta, muayene) ve `DateFrom <= DateTo` denetimi. Tekillik: plaka ve kod.
3. **Flights (2):** Carrier → Company (Category 6); TakeOff / Landing / Transfer → Geographics 1116 (havalimanı); saat alanları bugün `varchar(5)`, `time`'a çevrilmesi önerilir. `DateFrom <= DateTo`.
4. **Parameters (8) + Defaults (0):** havalimanı ve transfer şirketi bazında karşılama / gün değişimi / uçuş süreleri. Tek ekran, iki sekme. Aynı şirket + havalimanı için tek kayıt (409).
5. **Regions (211) + SubRegions (1.511) + AirportRegions (0):** bölgeden bölgeye ve alt bölgeden alt bölgeye mesafe / süre / çarpan. Eski `SetRegions` kombinasyonları otomatik üretir (`RegionCombinations`, `ArrangeSubRegionCombinations`, `AirportRegions`); set-based olarak yeniden yazılır.
6. **RouteRegions (76) + RouteSubRegions (420) + RouteHotels (9.409):** havalimanı → bölge / alt bölge / otel transfer süreleri ve sıraları. Eski `CrudRouteRegions` değişikliği alt bölge ve otel satırlarına yayıyor (27 KB); bu kural yeni yordamda korunur.

Her adımda: `05N_operation_<ad>.sql` (yordamlar + EntityFormID satırları + `[operation].[GetEntityTypeCounts]` dalı), `uOperationEntities` satırı, `uFormPages.C_PAGES` satırı, `Tools\specs\<ad>.py` → form, HVTests sözleşme testleri (`TestEntityDbContract`, `TestFormPagesContract`) yeşil.

## 3. Karar bekleyenler

1. **Veri aktarımı:** HAPPYCORES'taki tablolar boş. Eski veriyi (yukarıdaki satır sayıları) common'daki gibi siz aktaracaksınız. İlk adım için `operation.Operations` (65 satır) yeterli; `Types` değerlerinin hangi forma karşılık geldiğini veriden okuyacağım.
2. **Region ekranları:** Regions + SubRegions → 12248 "Region Combinations", RouteRegions + RouteSubRegions → 10224 "Route Settings", RouteHotels → 10225 "Hotel Settings", AirportRegions → 12260, Parameters + Defaults → 10226 öneriliyor.
3. **11255 Flight Plan:** `Flights` tablosunda plan (tarih aralıklı sefer) bilgisi var mı, yoksa ayrı bir iş mi? Şimdilik yalnızca 11254 Flight Codes bağlanır.
