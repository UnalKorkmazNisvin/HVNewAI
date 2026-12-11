# HappyVerse Yeni Nesil – Proje Özeti ve Değerlendirme

Tarih: 06.12.2026 · Hazırlayan: Claude, Ünal için · Kaynak: proje bilgi dokümanları (`knowledge/claude/*.md`), `hv-staging` script ve formları, `D:\Development\HVNewAI` kaynak kodu (salt okundu).

> Kısa sonuç: Altyapı (API, kimlik doğrulama, yetki, çok dil, menü kataloğu) ve iki büyük alan (tanımlar / ana veri, Workspace) çalışır durumda. Sistemin asıl değerini taşıyan kontrat, fiyat ve rezervasyon tarafına henüz başlanmadı; bunun ön şartı `HAPPYCONTRACTS` ve `HAPPYBOOKS` veritabanlarının incelenmesidir. Web ve mobil istemci yok, ama API bunlara hazır yazıldı; tarayıcı için bir engel (WebSocket kimlik başlığı) var. Projede henüz hiç birim testi yok.

---

## 1. Proje özeti

**HappyVerse for Travel**, acente, DMC ve incoming tur operatörlerinin otel, kontrat, operasyon (transfer, tur, rehber), back office ve online satış işlerini yürüten bir ERP'dir. Mevcut sürüm Delphi istemci ile iş mantığının neredeyse tamamını taşıyan `HAPPYCORES` veritabanından oluşur (134 stored procedure, tek procedure içinde 256'ya kadar `@Request` dalı, foreign key yok, `READ UNCOMMITTED` yaygın, güvensiz parola saklama).

Yeni sistem bu yapıyı üç istemcinin (masaüstü, web, mobil) aynı servisleri kullandığı katmanlı bir mimariye taşır:

| Katman | Teknoloji | Durum |
|---|---|---|
| Veritabanı | SQL Server, yeni şemalar: `system`, `common`, `workspace`, `operation`, `auth`, `core` | 52 script (000–049), tekrar çalıştırılabilir |
| API | **HVApiServer**: Delphi 13, TMS XData / Sparkle (http.sys), JWT + refresh token, PBKDF2, WebSocket | çalışıyor |
| Yönetim | **HVApiManager**: servis kontrolü, ayarlar (DPAPI ile şifreli) | çalışıyor |
| Masaüstü | **HVDesktop**: VCL, WinUI NavigationView görünümü, Segoe Fluent simgeler | çalışıyor |
| Web | – | başlanmadı |
| Mobil | – | başlanmadı |
| Geliştirme aracı | **HVMcpServer**: salt okunur veritabanı erişimi (Claude için) | çalışıyor |

Kod hacmi (06.12.2026, `_tms` hariç): yaklaşık 110 Delphi unit / 34 bin satır.

## 2. Hedefler

1. **Tek API, üç istemci.** Her tablo, yordam ve servis masaüstü, web ve mobilde aynen kullanılır; istemcide SQL yoktur.
2. **Güvenlik.** Sunucu tarafı kimlik doğrulama ve yetki; eski sistemdeki parola ve admin açıklarının kapatılması.
3. **Veri bütünlüğü ve performans.** Tutarlı okuma (snapshot), transaction disiplini, tekillik ve tarih aralığı kuralları; ölçülebilir performans (Query Store).
4. **Güncel kullanıcı deneyimi.** HappyVerse tasarım sistemi: masaüstünde sıkı ve klavye odaklı, web'de rahat ve dokunmaya uygun, ortak renk ve durum dili.
5. **Çok dillilik.** 16 izinli dil, kayıt bazında çeviri, Azure Translator ile otomatik çeviri.
6. **Yeni müşteri isteklerine hızlı uyum.** Menü, form kataloğu, seçim listeleri ve metinler veriyle yönetilir; yeni tablo = yordam + bir kayıt satırı.
7. **Yapay zekâ.** Kullanıcının işini kısaltan asistan ve otomasyonlar (bkz. bölüm 8).
8. **Kalite.** Birim testleri, kullanıcı kılavuzları, rakip analizi ile önceliklendirme.

## 3. Aşamalar

| Faz | Kapsam | Durum |
|---|---|---|
| 0. Temel | DB inceleme raporu, geliştirme kuralları, auth (PBKDF2, JWT, kilitleme), entity servisi, hata eşleme, caption / mesaj / dil altyapısı, yetki, menü kataloğu, MCP okuyucu | **Tamam** |
| 1. Tanımlar ve ana veri | System, Commons, Geographics, Financials, Users / Grants, Company, Compania, Operators, Hotels, Excursions, Rooms, RoomPaxes, Mappings (otel / oda / pansiyon), kayda bağlı notlar, otel dosyaları, Operation › Persons | **Büyük ölçüde tamam**; Rooms, Mappings, Excursions kullanıcı denemesinde |
| 2. Workspace | Rehber, mesajlaşma (anlık), ajanda, iş takibi, notlar, bildirimler, bildirim ayarları, dashboard sayıları | **Tamam, onaylandı** (05.12.2026) |
| 3. Kontrat ve fiyat | `HAPPYCONTRACTS` incelemesi; kontrat, sezon, fiyat, kontenjan, release, stop-sale, EB / kampanya, kur | Başlanmadı |
| 4. Rezervasyon ve operasyon | `HAPPYBOOKS` incelemesi; rezervasyon, çakışma kontrolü, folyo, voucher, transfer planlama, tur operasyonu, rehber / şoför atama | Başlanmadı |
| 5. Back office ve online | Hesaplaşma, fatura, ödeme, kur farkı; operatör / otel entegrasyonları (XML / JSON), otel portalı, API kullanıcıları | Başlanmadı |
| 6. Web ve mobil istemci | Web: tam uygulama; mobil: saha (rehber, transferist, şoför) ve yönetici özetleri | Başlanmadı; API hazır |
| 7. Yapay zekâ | Asistan, eşleştirme önerisi, belge okuma, anomali uyarıları | Başlanmadı; çeviri servisi hazır |
| 8. Kalite ve yayına alma | Birim / entegrasyon testleri, kılavuzlar, veri taşıma provası, pilot müşteri | Başlanmadı |

Önerilen sıra: 3 ve 4 için önce veritabanı incelemesi (aynı rapor kalıbıyla), paralelde 6'nın iskeleti ve 8'in test altyapısı. Kontrat / rezervasyon ekranları yazılırken web ve mobil karşılıkları aynı API üzerinden birlikte planlanır.

## 4. Yapılanların gözden geçirilmesi

### Güçlü yönler

- **Kurallar yazılı ve tutarlı uygulanıyor.** `HV-Gelistirme-Kurallari.md` CRUD şablonu, yetki seviyeleri, hata numaraları (50000 + HTTP), silme (`Active = 9`), `XACT_ABORT`, `UPDLOCK` kurallarını sabitliyor. Yeni script'lerde `READ UNCOMMITTED` / `NOLOCK` yok.
- **Kimlik doğrulama eski sistemin tersine çevrildi:** PBKDF2-HMAC-SHA256 (600.000 tur), 15 dk JWT, dönen refresh token, hatalı girişte kilitleme (HTTP 423), parola değişince tüm oturumlar kapanır, parola ve token hiçbir yordamla okunmaz.
- **Genel entity servisi:** `entities/list | item | save | delete`; yeni tablo için istemci ve sunucuda tek satır. Web ve mobil bu servisi olduğu gibi kullanabilir.
- **Veriyle yönetilen arayüz:** menü `[system].[System]` kayıtlarından, metinler caption kayıtlarından, seçim listeleri label set'lerden geliyor; mesajın türü bile kayıttan değişiyor.
- **Eski iş kuralları set-based olarak taşındı:** RoomPaxes üreticisi (77.247 satır, önizlemesi onaylandı), oda sıralama ve varsayılanlar, mapping matrisi.
- **Anlık iletişim doğru kurgulandı:** soketten yalnızca olay gider, veri REST'ten okunur; yetki tek yerde kalır, bağlantı koparsa veri kaybolmaz.
- **Teslim disiplini:** hint / warning vermeden derleme kuralı, form üreteci (`gen_entity_form.py`) ile tekrar eden form kodu tek yerde.

### Teknik borç ve dikkat isteyenler

- **Test yok.** Kod tabanında DUnitX ya da başka test projesi bulunmuyor; doğrulama elle deneme ile yapılıyor.
- **Form ↔ yetki eşlemesi iki yerde elle tutuluyor:** istemcide `uFormPages.C_PAGES`, sunucuda `[system].[EntityFormID]` `VALUES` listesi. Biri unutulursa ekran açılır ama kaydetmez (ya da tersi). Bir tutarlılık testi ile korunmalı.
- **Ölü kod:** `fEntityFormEdit`, `uEntityDefs` içindeki `entityforms`, sunucudaki `entityforms` yordamları, `TfrmContactDetails.Execute`, `TfrmLanguageTexts.Execute`, eski `[operation].[GetPersons]`.
- **Genel entity servisi parametreleri adla dolduruyor.** `UserId`, `Request`, anahtar ve `PasswordHash` sunucudan geliyor, ama yordamın diğer her parametresi istemciden doldurulabilir. Yetkiye bağlı alanların (profil, durum, sahip) yordam içinde denetlendiği her yeni tabloda kontrol edilmeli (mass assignment riski).

## 5. Açık konular

### Veri ve iş kuralları

| Konu | Etki |
|---|---|
| `HAPPYCONTRACTS` ve `HAPPYBOOKS` incelenmedi | Kontrat, fiyat, kontenjan, çakışan rezervasyon ve kur tarafının tasarımı bu incelemeye bağlı |
| Kur tablosu yok | Döviz çevirimi, folyo para birimi ve kur farkı tasarlanmadı |
| Odanın kontrat / rezervasyonda kullanılıyorsa silinmemesi kuralı taşınmadı | Kontrat veritabanı bağlanmadan yazılamaz |
| Mapping verisinde geçersiz kayıtlar | Operatör 1095 tabloda yok (MappsHotel 602, MappsRoom 2.297 satır); 5.198 MappsRoom satırı pasif odada; oda / otel kodlarında tekillik denetimi yok |
| `RoomShares` oda kodu senkronu taşınmadı | Kontrat veritabanına bağlı |
| Vergi oranında çakışan dönem kontrolü yok (eski DB) | Aynı tarihe iki KDV oranı tanımlanabilir; yeni tabloda check / çakışma kuralı gerekli |
| Otel dosyaları veritabanında (`varbinary`, 10 MB, Base64 taşıma) | Yedek boyutu büyür, mobilde %33 fazla trafik; ileride blob depolama düşünülmeli |

### Arayüz

- Caption numarası bekleyen etiketler: Compania, Operators, Hotels, Excursions, Rooms (Min/Max pax, Infant status, Child ages vb.).
- Bağlanmamış arama alanları: Compania (CurrencyRateBank, DateControlMethod…), Operators (GroupID, AccountingID…), Financials `ReferenceID`, System `Upper` / `Refer`, Users `LevelID` / `EmployeeID`; Compania'da üç döviz alanı ve üç set teyit bekliyor.
- Birden çok `Order = 0` formu olan modüller (Excursions, System Definitions, Common Definitions); Compania (10484) form kaydı pasif.
- Dashboard kartları yetkisiz formda soluk çizilmiyor; modül açılırken ana formun yetkisi kontrol edilmiyor.
- Çoğu modül ve form genel simgede; Refresh düğmesi 90 px.
- Workspace: `Files` ve `Settings` için Shared Files ekranı yok; dashboard sayımında Channels dalı yok; bildirimlerde eski kayıtları getirme, kanal silme ve soket ping'i yok; `CrudContacts` ortak kaydı kişisele çevirebiliyor.

### Güvenlik ve işletim

- **Eski sistem canlıdaysa** tuzsuz MD5, `LoginPassword` logu, `AdminLogin` dalı ve sabit token hâlâ açık. Yeni sisteme geçiş beklenmeden kapatılmalı.
- MCP okuyucu parolası `create_reader_login.sql` içinde düz metin; döndürülmeli.
- Query Store kapalı, üretimden iş yükü verisi yok; history / log tablolarında retention yok.

## 6. Değerlendirme

### 6.1 Performans

**İyi olanlar:** set-based yordamlar, cursor yok; `UPDLOCK, ROWLOCK` ile kısa kilitler; katalog, caption, label set ve arama listeleri oturum boyunca önbellekte; istekler arka planda, grid toplu doldurmada `WM_SETREDRAW`; bildirim döngüsü 15 sn ve olayla uyanıyor.

**Riskler ve öneriler:**

1. **Sayfalama yok.** Liste uçları kaydın tamamını döndürüyor (Rooms 18.748, RoomPaxes 77.247, MappsHotel 55.398 satır). Masaüstünde idare eder; web ve mobilde ilk iş `@Page`, `@PageSize`, `@Search` parametreli sunucu sayfalaması ve süzmesi olmalı.
2. **Önbellek tüm tabloyu tutuyor.** Arama alanlarının listeleri ilk kullanımda tümüyle okunuyor; mobilde bellek ve veri maliyeti yüksek. Mobil için "yazdıkça ara" (typeahead) ucu gerekir.
3. **Veritabanı ayarları:** `READ_COMMITTED_SNAPSHOT ON`, compatibility level 160, Query Store açık (en az bir hafta veri), temporal tablolarda `HISTORY_RETENTION_PERIOD`.
4. **JSON kolonları** (`Details`, `Mappings`, çok dilli adlar) aranırken tarama yapıyor; sık aranan alanlar için hesaplanmış kolon + index.
5. **Ölçüm:** API'de istek süresi ve yordam süresi loglanmalı (bugün hata ve DEBUG düzeyinde var); yavaş istek eşiği tanımlanmalı.

### 6.2 Kullanım kolaylığı

**İyi olanlar:** WinUI tarzı yan menü ve başlık çubuğunda arama; menüyü süzen arama; F4 / çift tık ile arama formları; Enter ile sonraki alan; modül dashboard'u ve sayı kartları; tek tip mesaj diyaloğu; 16 dilde arayüz ve kayıt; kaydedilmemiş değişiklik uyarısı; anlık mesaj ve bildirim göstergesi.

**Geliştirilecekler:**

1. Eksik caption'lar ve genel simgeler bitmeden kullanıcı aynı ekranda iki dili karışık görüyor; yayın öncesi kapatılmalı.
2. Giriş formları tasarımın %200'ü genişliğe sabit büyüyor; web'de duyarlı (responsive) yerleşim gerekecek. Tasarım sistemindeki iki yoğunluk (masaüstü 32 px, web 42 px kontrol) baştan uygulanmalı.
3. Web için `Ctrl+K` komut paleti (tasarım sisteminde tanımlı), masaüstünde her komuta kısayol.
4. Mobil uygulama tam ERP değil, rol odaklı olmalı: rehber, transferist ve şoför (Operation › Persons türleri) için günlük iş listesi, pick-up saatleri, yolcu listesi, mesaj; yönetici için doluluk ve uyarı özetleri.
5. Kullanıcı kılavuzu ekran bazında (form numarasıyla) yazılırsa ileride uygulamadan bağlamsal yardım (F1) açılabilir.

### 6.3 Güvenlik

**İyi olanlar:** PBKDF2 + kısa ömürlü JWT + refresh rotasyonu; kilitleme; tüm yetki sunucuda (`RequireGrant`); ayrıntısız 500 yanıtı ve referans numarası; gizli ayarlar DPAPI ile; tam yetkili profilin görünmezliği ve korunması; MCP okuyucu login'i `DENY` ile sınırlı.

**Açıklar ve öneriler (öncelik sırasıyla):**

1. **Eski sistemin auth açıkları** (yukarıda) yeni sistem yayına alınana kadar canlıda kalıyorsa ayrı bir yama gerekli.
2. **Web'de WebSocket kimliği:** istemci kimliği `X-HV-Token` başlığıyla gönderiyor. Tarayıcıların WebSocket API'si özel başlık gönderemez; web istemci bağlanamaz. Bağlantıyı kimliksiz açıp ilk mesajla (`{"type":"auth"}`, zaten var) doğrulamak ya da kısa ömürlü tek kullanımlık bilet (`?ticket=`) kullanmak gerekiyor.
3. **TLS zorunlu olmalı:** http.sys sertifika bağlaması, HTTP'den HTTPS'e yönlendirme, `wss`. CORS açıkken izinli origin listesi (joker değil).
4. **MFA:** eski `extranet.UserExt.TotpSecret` var; yeni sistemde özellikle otel portalı (1032) ve API kullanıcıları (1033) için TOTP ya da API anahtarı + IP kısıtı.
5. **Genel API'de istek sınırı** (rate limit) yalnızca login için var; liste ve çeviri uçlarına da eklenmeli.
6. **Dosya yükleme:** boyut kontrolü var; uzantı / içerik türü beyaz listesi ve indirilen dosyanın `%TEMP%`'te açılmadan önce uyarısı eklenmeli.
7. **KVKK:** çeviri metinleri Azure'a, yapay zekâ özellikleri Anthropic / başka sağlayıcıya veri gönderecek; kişisel veri (yolcu adı, pasaport) gönderilmeden maskelenmeli, aydınlatma metni ve veri işleme sözleşmesi hazırlanmalı.
8. Tam yetkili profil (11133) ve `happyverse.admin` için ayrı denetim logu ve düzenli gözden geçirme.

### 6.4 Yeni müşteri isteklerine uyum

**İyi olanlar:** menü, form, rapor ve yetki kayıtları veriden; seçim listeleri ve metinler kayıttan; tek genel entity servisi ve form üreteci ile yeni tanım ekranı saatler içinde çıkıyor; `Details` JSON alanları esnek veri taşıyor; kullanıcı başına bildirim ayarı.

**Eksikler ve öneriler:**

1. **Çok kiracılık stratejisi** netleşmeli: müşteri başına veritabanı mı, tek veritabanında `TenantID` mi? Eski sistemde veritabanı adları kod içinde sabitti (`HAPPYCORES-LBR` kopyası yanlış DB'yi okuyordu); yenisinde bu yok, ama karar yazılı değil.
2. **Kod içinde sabit numaralar:** kullanıcı grubu profil aralıkları (`UserGroupOf`), tam yetkili profil, varsayılan kategori / görünüm numaraları (Rooms). Müşteriye göre değişebilecekler parametre tablosuna alınmalı.
3. **Müşteriye özel alan ve iş akışı:** `Details` JSON'u için tanımlı şema ve ekran (özel alanlar), onay akışları (Workspace Requests buna temel olabilir).
4. **Entegrasyon:** müşterilerin kendi sistemlerine bağlanması için sürümlü public API (`/v1`), webhook (rezervasyon oluştu / iptal), OpenAPI dokümanı. API kullanıcı grubu (1033) hazır.
5. **Raporlar:** 1014 rapor kayıtları önbellekte ama hiçbir menüde yok; müşterilerin en çok özelleştirme istediği alan raporlardır, rapor altyapısı kararı verilmeli.

## 7. Rakip analizi (ön değerlendirme)

Kaynak: üreticilerin ve yazılım dizinlerinin genel tanıtım sayfaları. Ayrıntılı özellik karşılaştırması yapılmadı; aşağıdaki tablo konumlandırma içindir.

| Ürün | Odak | HappyVerse için çıkarım |
|---|---|---|
| Sejour / TourVisio (SAN TSG) | Türkiye'de yaygın incoming acente ve tur operatörü yazılımı | Doğrudan rakip; kontrat, kontenjan, transfer ve otel entegrasyonunda beklenti seviyesini belirliyor |
| Juniper, Lemax | Uluslararası tur operatörü / DMC, B2B rezervasyon motoru | Web rezervasyon motoru ve dağıtım (B2B, API) standart beklenti |
| Tourplan, TourConnect | DMC teklif ve itinerary, TourConnect'te yapay zekâ ile teklif hazırlama | Yapay zekâ destekli teklif ve itinerary artık pazarlama farkı oluyor |

**Farklılaşma fırsatları:** (1) ERP'nin içinde Workspace (mesaj, ajanda, iş, devir notu) rakiplerde ayrı araçlarla çözülüyor; (2) yapay zekâ ile otel / oda eşleştirme önerisi (55 bin otel, 35 bin oda eşleşmesi elle yönetiliyor); (3) saha ekibi için mobil uygulama; (4) 16 dilde arayüz ve otomatik çeviri.

Sonraki adım: SAN TSG ve en az bir uluslararası rakip için demo / doküman üzerinden modül bazında karşılaştırma tablosu (kontrat, kontenjan, transfer, folyo, entegrasyon, mobil, yapay zekâ).

## 8. Yapay zekâ kullanım önerileri

| Kullanım | Değer | Ön şart |
|---|---|---|
| Eşleştirme önerisi (Mappings) | Operatör otel / oda kodlarını ad, GIATA ve konuma göre önermek; kullanıcı onaylar | Mapping ekranları (hazır) |
| Belgeden veri çıkarma | Otel kontratı (PDF), rezervasyon e-postası, rooming list'ten kayıt taslağı | Kontrat ve rezervasyon modeli (faz 3–4) |
| Doğal dilde arama ve rapor | "Gelecek hafta Antalya'da overbooking riski olan oteller" gibi soruları salt okunur sorguya çevirmek | Salt okunur rapor yordamları, yetki süzgeci |
| Operasyon uyarıları | Overbooking, eksik transfer ataması, açık bakiye, olağan dışı fiyat | Kontenjan ve folyo verisi |
| Misafir / operatör yazışması | Mesaj şablonlarından (Workspace) çok dilli yanıt taslağı | Hazır (çeviri + şablonlar) |
| Teklif / itinerary | Tur ve transferden teklif taslağı | Faz 3–4 |

İlke: yapay zekâ kayıt yazmaz, taslak önerir; kullanıcı onaylar ve kayıt normal yetkili uçtan gider. Kişisel veriler maskelenir.

## 9. Önümüzdeki 4 hafta için öneri

1. Eski sistemde auth açıklarını kapatan yama (canlıdaysa) ve MCP parolasının döndürülmesi.
2. `HAPPYCONTRACTS` ve `HAPPYBOOKS` için şema script'i ve envanter CSV'leri → inceleme raporu.
3. Test altyapısı: DUnitX projesi; önce saf mantık (RoomPaxes kuralları, yetki birleşimi, label set'ler) ve `C_PAGES` ↔ `EntityFormID` tutarlılık testi; SQL tarafında tSQLt ya da script tabanlı kabul testleri.
4. Liste uçlarına sayfalama / arama ve WebSocket bilet yöntemi (web'in ön şartları).
5. Web ve mobil için teknoloji kararı ve tek ekranlık prototip (öneri: web için TMS WEB Core, mobil için FMX; ikisi de mevcut Delphi bilgisini ve TMS XData istemcisini kullanır. Alternatif: web'i React / TypeScript ile yazmak; daha geniş ekosistem, ama ikinci dil ve ekip).
6. Açık caption ve arama alanı listesinin kapatılması, kullanıcı kılavuzunun Workspace modülüyle başlaması.

---

### Kaynaklar (rakip bilgisi)

- [TourVisio – Capterra](https://www.capterra.com/p/28429/TourVisio-Tour-Operator-Software/)
- [Sejour Incoming Agency Software – Capterra](https://www.capterra.ca/software/1106673/Sejour-Incoming-Agency-Software)
- [SAN TSG sunumu (2025)](https://www.santsg.com/wp-content/uploads/2026/05/2025-SAN-TSG-Presentation-February-2025.pdf)
- [Best inbound tour operator software – Travel Daily News](https://www.traveldailynews.com/column/featured-articles/best-inbound-tour-operator-software/)
- [TourConnect – AI Copilot for DMCs](https://tourconnect-ai.squarespace.com/resources/ai-copilot-for-dmcs-new-features-added-to-our-itinerary-quoting-platform)
- [Juniper blog](https://ejuniper.com/en/blog/author/marketingjuniper/)
