# HVWeb

HappyVerse web istemcisi: React 19 + TypeScript + Vite. Arka uç HVApiServer'ın `v1` uçlarıdır (masaüstü ve
mobil ile aynı). Kod Node 20+ ister.

## Çalıştırma

```
cd HVWeb
copy .env.example .env        (gerekirse HV_API_TARGET'ı düzenle)
npm install
npm run dev                   http://localhost:5173
```

PowerShell'de `npm` betik çalıştırma ilkesi yüzünden açılmazsa `npm.cmd install` / `npm.cmd run dev` kullanın
(ya da komutları cmd.exe'de çalıştırın).

Geliştirmede tarayıcı yalnızca Vite'a konuşur, `/hv/api` istekleri `HV_API_TARGET`'a (varsayılan
`http://127.0.0.1:2301`) aktarılır. Bu yüzden `corsOrigins` ayarına dokunmak gerekmez.

| Komut | İş |
|---|---|
| `npm run dev` | Geliştirme sunucusu |
| `npm test` | Birim testleri (Vitest) |
| `npm run build` | Tip denetimi + `dist/` üretimi |
| `npm run dev:portal` | Otel portalı, gerçek API ile (http://localhost:5174) |
| `npm run demo:portal` | Otel portalı, uydurma veriyle (http://localhost:5175); API'ye bağlanmaz |
| `npm run build:portal` | Tip denetimi + otel portalının `dist-portal/` üretimi |
| `npm run icons` | Kayıt ikonlarını `HVDesktop/Assets/HVIcons.hvpack`'ten `public/hv-icons`'a açar (dev ve build öncesi kendiliğinden çalışır; klasör git'e girmez) |
| `npm run captions` | Masaüstü formlarındaki metin → CaptionID eşlemesini web (`src/lib/captionIds.ts`) ve mobil (`uMobileCaptionIds.pas`) için yeniden üretir; masaüstünde Tag değişince çalıştırılır |

## Yapı

```
src/api/config.ts          .env ayarları (taban adres, zaman aşımı, ClientType = 2)
src/api/http.ts            fetch: zaman aşımı, {"error":{code,message}} -> ApiError, loglama
src/api/auth.ts            auth/login, refresh, logout, change-password
src/api/entities.ts        v1/meta/entities/{Name}, v1/entities/{Name}/list
src/auth/tokenStore.ts     access token bellekte, refresh token session/localStorage
src/auth/AuthContext.tsx   oturum, açılışta sessiz yenileme, 401'de tek seferlik yenileme
src/components/EntityTable herhangi bir entity için liste (arama, sıralama, sayfalama)
src/components/AppLayout   masaüstü TfrmMain düzeni: yan menü + üst şerit (menü, yol, arama, kullanıcı)
src/components/NavPane     yan menü (TNavPane): grup, daraltılmış hâl, yetkisiz öğe, arama süzgeci
src/components/ScreenList  ekran tanımından genel liste (TfrmEntityList)
src/catalog/CatalogContext girişte bir kez: system listesi (1012/1013/1014), grants, v1/meta/screens
src/lib/catalog.ts         menü ağacı, modül formları, yetki ve form -> ekran eşlemesi (saf fonksiyonlar)
src/pages/                 Giriş, parola, Home, Session, Module (Dashboard + form ekranı), Operasyonlar
src/styles/app.css         yalnızca --hv-* belirteçleri (Design/build/tokens.css)
```

## Kurallar

- Renk, yazı, aralık: yalnızca `Design/build/tokens.css` değişkenleri. Sabit renk yazılmaz; gerekirse
  `Design/tokens.json`'a belirteç eklenip `python Design/gen_design_tokens.py` çalıştırılır.
- Liste: `EntityTable` metadata'da `Page` + `PageSize` (rol `paging`) görürse arama/sıralama/sayfalamayı sunucuya
  bırakır; görmezse satırları bir kez çeker, istemcide işler (`GetOperationsList` böyle).
- Refresh token tek kullanımlıktır; eşzamanlı 401'ler tek yenileme isteğini paylaşır. Yalnızca sunucunun
  4xx reddi oturumu kapatır, ağ hatası kapatmaz.
- Log'a parola, token ve kişisel veri yazılmaz.

## Menü ve ekranlar

Menü masaüstüyle aynı veriden kurulur; web'de elle menü öğesi eklenmez:
- Modüller ve formlar `[system].[System]` (Product 10118), sıra sunucunun sırasıdır. Ana modül grup, alt modül
  sayfadır (`/module/<SystemID>`). Order = 0 olan ve ardından Order > 0 gelen form başlıktır; yalnızca kendi ekranı varsa kartı olur.
- Alt modüle tıklanınca (`/module/<m>`) menü sırasındaki ilk izleme formu doğrudan açılır: İngilizce adında "Monitor" ya
  da "Dashboard" geçen, kullanıcının açabildiği ve ekranı web'de hazır form (`startFormOf`; masaüstü
  `TSystemCatalog.StartForm`). Adı tam olarak "Dashboard" olan kaydın kendi ekranı yoksa atlanmaz: kartlı Dashboard'un
  kendisidir ve ayrıca kart olmaz (`visibleItemsOf`). İzleme formu yoksa tek formlu modülde o form, diğerlerinde
  Dashboard kartları (`/module/<m>/dashboard`) açılır.
- Modül sayfasında yan menü yoktur: formlara kartlardan gidilir, formun üstündeki Back düğmesi kartlara döner.
  Ekranda kaydedilmemiş değişiklik varsa (ekran `useReportUnsaved` ile bildirir) dönmeden önce sorulur. Üst şeritteki
  yol "ana modül > modül > form" biçimindedir (`mainModuleName`). Arama kutusu ana menüyü ve kartları süzer; sayfa
  değişince temizlenir.
- Kartların listesi, simgeleri ve grupları `src/lib/formCards.ts` içindedir ve masaüstündeki `uSystemCatalog.pas` listeleriyle
  aynıdır; biri değişince diğeri de değişir (`formCards.test.ts` denetler). Simge form numarasından, yoksa İngilizce
  addan bulunur. Kartları orada tanımlı modülde (`C_CARDS`; Contracts > Hotel) sıra oradan gelir, grup yoktur: kontrat
  ekranının sekmesi olan formlar (`tab`) yalnızca aramada ya da kullanıcı ana ekranları açamıyorsa, kendi ekranı
  olmayanlar (`hidden`) hiç kart olmaz; adresleri çalışmaya devam eder. Listede olmayan form sonda görünür. Diğer
  modüllerde birden çok başlık kaydı (Order = 0) varsa kartlar o başlıklarla gruplanır, yoksa menü sırasındadır. Sayı
  yalnızca sıfırdan büyükse yazılır.
- Yetkisi olmayan modül/form görünür ama tıklanamaz (`GET grants`, Read ve üstü açar).
- Form, ekranını `v1/meta/screens` içindeki `pages` eşlemesinden bulur (`/module/<m>/form/<FormID>`); tanımın
  sütunları, tür süzgeci, seçim kutusu ve yan liste (Side: seçilen kayıt `FilterField` ile asıl listeyi süzer)
  kullanılır. Seçim kutusu arama kutusunun yanındadır; seçenekleri sabit listeden, seçim listesinden (`labelSet`)
  ya da bir tablonun aktif kayıtlarından (`entity` + `entityType`, ör. Modules / Forms / Reports'ta ürünler) gelir,
  `default` seçili açılır (ör. 10118 HappyVerse for Travel). `applyToSide` ise seçim yan listeyi de süzer (ürüne göre
  modüller). Masaüstünde özel ekranı olan tablolar aşağıdaki "Özel ekranlar" bölümündedir.
- Simgeler Fluent UI System Icons'tur (`@fluentui/svg-icons`, MIT), SVG olarak pakete gömülür; her platformda
  aynı görünür. Masaüstündeki Segoe kodlarının karşılığı `src/lib/catalog.ts`'tedir.

## Kayıt formu

Satıra tıklamak sağda genel kayıt formunu açar; New yeni kayıt açar (listedeki tür, yan liste ve seçim kutusu
değerleriyle). Alanlar tablonun Crud yordamının parametrelerinden gelir (`v1/meta/entities/{Name}` → `save`):
- Önce ad/açıklama alanları, sonra yordamın sırası, en sonda Status. Tipine göre metin, sayı, tarih, onay kutusu.
  `Is*` tinyint onay kutusudur. Ekran tanımının `lookups` satırı olan alan, hedef tablonun aktif kayıtlarından
  seçilir; satırda `labelSets` varsa seçenekler etiket gruplarından gelir (`labelsets` listesi, değer CaptionID).
- JSON gövdeler (`*Details`, `*Json`; NamesJson / HintsJson hariç, aşağıya bakın), `TruvaID`, `Language`, `RowVersion` formda gösterilmez ama korunur.
- `IconID` (int) kaydın ikonudur (masaüstü lkpIconID): ikon ve adı gösterilir, Choose ikon arama penceresini açar
  (ada ya da numaraya göre süzülür), Remove 0 yazar. IconID ikonun masaüstü paketindeki sırasıdır
  (`src/lib/iconLibrary.ts`, `src/components/IconField.tsx`). Caption formundaki ikon da aynı alanı kullanır.
  Crud yordamları gönderilmeyen alanı varsayılanla yazdığı için değişiklikte kaydın okunan bütün alanları geri
  gönderilir. NameUser / HintUser yalnızca kullanıcının dili EN ya da TR değilse görünür.
- Düğmeler yetkiye göre: New (Create), Save (Create / Update), Delete (Delete, iki adımlı onay). Son denetim
  sunucudadır; 409 gibi hatalarda sunucunun metni gösterilir.
- Other languages (dil detayları): Crud yordamında `NamesJson` varsa formun altında açılır. Diller
  `geographics` listesinden (GeographicType 1118, Level 1, TransferOrder sırası) gelir; formda zaten görünen
  diller (EN, TR, kullanıcının dili) tekrar gösterilmez. NamesJson / HintsJson yalnızca bu bölümde değişiklik
  yapıldıysa gönderilir ve bütün etkin dilleri içerir (`[{"code","name"}]`); gönderilmezse sunucu diğer dillere
  dokunmaz.
- History sekmesi (yalnız var olan kayıtta): `GET v1/entities/{Name}/{Id}/history`, en yeni sürüm başta; satıra
  tıklanınca eski / yeni değerin tamamı görünür. Bu uç nokta HVApiServer'a bu sürümde eklendi.

## Özel ekranlar

Masaüstünde kendi ekranı olan tablolar (`C_CUSTOM_SCREEN_ENTITIES`, masaüstü `TfrmMain.FormItem`) genel listeyle
açılmaz. Web'e taşınanlar `src/screens/registry.ts` içinde tablo adıyla kayıtlıdır; kayıtlı olmayan form "not
available on the web yet" gösterir. Her ekran `src/screens/<ad>/` altında: saf mantık (`*.ts` + test) ve bileşenler.
- **Captions / Messages** (`captions`, RecordType 1003 / 1005; masaüstü TfrmCaptionList + TfrmCaptionEdit): solda ana
  gruplar (`captiongroups`), sağda grubun kayıtları (`captiondetails`). Kayıt `captions/item|create|update|delete`
  uçlarıyla okunur ve yazılır (v1 değil, CaptionService); yetkiyi `[system].[SaveCaption]` oturumdaki kullanıcıyla
  denetler. Yeni kayıt grubun en büyük sıralı kaydından sıra +1, ikon ve reference alır.
- **Permissions** (`usersgrants`, RecordType 1021 profil / 1031 kullanıcı; masaüstü TfrmPermissions): solda sahipler,
  sağda sahibin yetki satırı olan formlar ve raporlar ("All forms" hepsi). Satırdaki seviye değişince hemen kaydedilir:
  yeni satır POST, değişiklik PUT, "No access" DELETE; var olan satırın Group / Delete / Reports / Details alanları korunur.
- **Notifications** (`notifications`; masaüstü TfrmNotifications): okunmamışlar noktalı; tıklamak okundu işaretler
  (PUT `{}`) ve kaynak görevi / takvim kaydını kendi sayfasının kayıt formunda açar. Mark all as read POST `{}` (Id 0).
- **Notification settings** (`notificationsettings`): üç onay kutusu ve varsayılan hatırlatma dakikası (-1..43200).
  Save, Update yetkisi ister; gövde dört alanın tamamıdır.
- **Chat / Channels / Announcements** (`channels`, RecordType = View 1 / 2 / 3; masaüstü TfrmChat): solda konuşmalar
  (okunmamış sayısıyla), sağda mesajlar (`messages`, 50'şer, "Load earlier"; son sayfa okununca okundu sayılır).
  Gönderme Ctrl+Enter. Kapalı kanalda ve admin olmayan kullanıcı için duyuruda yazma alanı yoktur. New: sohbette
  kullanıcı seçimi (`chatusers`), kanalda ad, konu ve üyeler; üyeleri yalnızca kanal adminleri değiştirir, silme
  admin + Delete yetkisi ister.
- **Mapping matrix** (`mappshotel` Hotel Mappings, `mappsroom` Hotel Room Mappings, `mappsboard` Code Mappings;
  masaüstü TfrmMappingMatrix): satırlar otel / oda / pansiyon, sütunlar operatörler, hücre o operatördeki kod(lar).
  Otel ve oda matrisinde birden çok kod ";" ile yazılır. Hücreye tıklamak ya da yazmaya başlamak düzenler; Enter ya da
  başka hücreye geçmek kaydeder, Esc vazgeçer, Delete boşaltır. Yeni kod POST, değişen PUT, boşaltılan DELETE;
  düzenleme Create ya da Update yetkisi ister. Oda matrisinde önce otel, sonra sezon seçilir ("General" sezonsuz
  kodlardır, varsayılan en yeni sezon). Tablo 500 satırla sınırlıdır; fazlası aramayla bulunur.
- **Route settings / Airport region settings** (`routeregions`, RecordType 101 / 103; masaüstü TfrmRouteSettings) ve
  **Region combinations** (`regions`; TfrmRegionCombinations): basamaklı tablolar (`src/screens/routes/`). Bir
  tabloda satır seçilince alttakiler okunur. Sıra, süre (SS:DD), km, çarpan, ters sıra ve zone hücrede değiştirilir;
  yalnızca değişen alan PUT edilir. Ekleme seçim listesinden (bölge şehrin bölgelerinden, "Different city" ile tüm
  operasyonel bölgelerden; alt bölge seçili bölgeden; otel seçili alt bölgeden; süzme masaüstü gibi istemcide),
  Route settings'te "Remove" iki adımlı onayla siler (sunucu bağlı alt kayıtları da siler).
- **Gezi ekranları** (5. tur): Tour details (`excursiondetails`), Pick-up times (`pickuptimes`) ve Guide hotels
  (`guidehotels`) aynı basamaklı tablo motorunu (`CascadeScreen`) kullanır; birden çok kök tablo (`parent: -1`),
  birden çok ekleme düğmesi, seçim listesi açmadan ekleme (`directAdd`) ve tabloya ek alan (`extras`; Guide hotels
  dönem düzenleyicisi: Add / Copy / Update, başlangıç bitişten sonra olamaz) destekler. Sales parameters (`stops`)
  21 günlük tur x gün tablosudur: güne tıklamak satışı durdurur / açar, haftanın günleri seçili tur için kaydedilir.
  Cocktail hours (`cocktails`, Type 0 ve 1) rehber + giriş tarihi, rehberin otelleri ve otelin dil başına buluşma
  yeri / info tarihi / saat tablosudur. Masaüstündeki "Hotel passengers" tablosu taşınmadı (masaüstünde de Faz 4).
- **Otel kontratları** (`contracts`; 10239 Contract Monitor, 10240 Contract Entry; masaüstü TfrmContracts): sunucuda
  sayfalanan liste (arama, sezon, operatör, kullanım, durum) ve seçili kontratın bilgileri, revizyonları, dönemleri,
  odaları (kişi kombinasyonları ve operatör paylarıyla), fiyatları (oda x dönem, kombinasyon x dönem),
  aksiyonları (oda, operatör, ödeme ve birleşmeyenlerle), paylaşımları, iptal koşulları. 10242 Contract Periods,
  10241 Contract Rooms, 10243 Contract Rates, 10244 Actions 10245 Special Offers ve 10247 Yield aynı ekranı kendi sekmesiyle açar. Yield sekmesi seçilen ayın oda x gün kontenjanını (kalan, satılan, release, minimum konaklama, stop sale), günün geçmişini ve kontenjan işlemlerini gösterir. Kontrat girişi eski sistemde olduğu sürece ekran yalnızca görüntüler.
- **EDF & Giata Control** (`edfcontracts`; 10249; Sql 146; masaüstü TfrmEdfControl): iki sayfa. EDF Hotels, aktarılan
  kontratı olan otelleri EDF listesiyle karşılaştırır (listede olmayan kırmızı) ve işaretlenenleri ekler. XML Control,
  seçilen kontratın kontrat, minimum konaklama ve kontenjan XML'ini gösterir; belge sunucuda hazırlanır, kaydedilmez.
- **Kontrat Raporları** (`contractreportcenter`; 10248; Sql 147; masaüstü TfrmContractReportCenter): 16 rapor. Raporları,
  süzgeçlerini, kolonlarını ve seçim listelerini sunucu verir (`ReportID` 0); ekran rapora özel bir şey bilmez, yeni
  kolon ya da süzgeç yalnızca Sql 147'de eklenir. Satırlar 500'lük sayfalardır; Excel düğmesi en çok 20.000 satırı
  CSV olarak indirir (masaüstünde xlsx).
- **Kontrat özeti** (`contractsummary`; Sql 149; masaüstü TContractSummaryView): Kontratlar > Otel dashboard'unda
  kartların altında girilen ve değiştirilen kontrat ve aksiyon sayıları (bugün, bu hafta, geçen hafta), günlük (14 gün) /
  haftalık (12 hafta) sütun grafikleri ve bugün ve sonrasında geçerli olanların durumlara göre dağılımı. Sayıları ve başlıkları sunucu verir. Kontratlar
  eski sistemde girildiği sürece günlük hareketler her aktarımdan sonra `[contract].[ImportOldActivity]` ile okunur.
- **Anlık bildirim** (`src/realtime/`): oturum açılınca `realtime/ticket` ile bilet alınır ve
  `realtime/ws?ticket=` WebSocket'ine bağlanılır (30 sn ping, kopunca 2-5-10-30-60 sn ile yeniden). Bağlantı yoksa
  ekranlar 30-60 sn'de bir kendiliğinden yeniler. Sunucu Origin başlığını `corsOrigins` ile denetler: üretimde web
  adresi oraya eklenmelidir. Geliştirmede Vite vekili ws isteğinden Origin'i siler (`vite.config.ts`).

## Yeni özel liste ekranı eklemek

```tsx
const C_COLUMNS: ColumnDef[] = [{ key: 'Code', title: 'Kod' }, ...];
<EntityTable entity="<v1 entity adı>" columns={C_COLUMNS} filters={{ Status: 1 }} rowKey={(R) => R.<Anahtar> as number} />
```

Route'u `App.tsx`'e ekleyin. Genel liste yetmiyorsa kullanılır; menüye form kaydıyla bağlanması tercih edilir.

## Otel portalı (`portal/`)

Otellerin teyit verdiği ayrı uygulama (Türkçe ve İngilizce). HVWeb'in giriş, oturum, istek ve görünüm parçalarını kullanır,
iç ekranları içermez: kullanabileceği ortak dosyalar `portal/src/imports.test.ts`'teki listeyle sınırlıdır, liste büyüyecekse
önce dosyanın otele gitmesinde sakınca olmadığına bakılır. Metinler `portal/src/texts.ts`'tedir (CaptionID kullanılmaz).

**Kendi bilgisayarında açma.** HVWeb (`npm run dev`) açıkken ikinci bir komut penceresinde `npm run demo:portal` ya da
`npm run dev:portal`; üçü aynı anda çalışabilir ve portal yalnızca o bilgisayardan açılır (`--host` verilmez).

- `demo:portal`: otel, misafir ve istekler uydurmadır; veritabanına yazılmaz, mail gitmez. Giriş bilgisi komut penceresinde
  yazar. "Parolamı unuttum" bağlantısı da mail yerine orada görünür. Kapatıp açınca veri ilk hâline döner.
- `dev:portal`: `HV_API_TARGET`'taki API'ye bağlanır, yani veri gerçektir ve verilen cevap kaydedilir. Portal parolası
  mail bağlantısıyla konduğu için mail kapalıyken giriş yapılamaz; `BookingEntryOpen` = 0 iken listeler de boştur.

`npm run build:portal`, `dist-portal/` klasörünü HVWeb'den ayrı bir IIS sitesine kopyala. `web.config` (HTTPS, güvenlik
başlıkları, yalnızca `auth/` ve `hotel/` yollarının API'ye iletilmesi) pakettedir ve değiştirilmez.

Her müşterinin sitesi ayrıdır, paket aynıdır. Müşteriye özgü her şey sitenin `customer/` klasöründedir; pakette yalnızca
örneği (`customer.example/`) vardır. İlk kurulumda örnek `customer` adıyla kopyalanır ve doldurulur; sonraki
güncellemelerde paket üzerine kopyalanır, `customer/` silinmez.

- `rewritemaps.config`: API sunucusunun adresi. Bu dosya yoksa IIS siteyi açmaz.
- `brand.json`: `name` (sayfa başlığı ve giriş sayfası), `logo` (aynı klasördeki svg, png, jpg ya da webp), `color`
  (`#RRGGBB`; okunurluk için gerekirse koyulaştırılır, koyu temada açılır), `footer` (boşsa "© yıl ad"). Dosya yoksa ya da
  `name` boşsa HappyVerse görünür. Değişiklik derleme istemez, sayfa yenilenince görünür.

API'nin `portalProxies` ile `portalUrl` ayarları doldurulur (HVApiServer/README.md, "Otel portalı"). Adresler `#/` ile başladığı için
yönlendirme kuralı gerekmez. API başka kökteyse `VITE_HV_API_BASE` ve `corsOrigins` aşağıdaki 3. maddedeki gibidir.

## Yayına alma

1. `npm run build`, `dist/` klasörünü IIS'te bir siteye kopyala.
2. SPA olduğu için bilinmeyen yollar `index.html`'e yönlenmeli (IIS URL Rewrite kuralı).
3. Web, API ile aynı kökten sunulmuyorsa `.env`'de `VITE_HV_API_BASE` tam adres olur ve sitenin kaynağı
   (ör. `https://web.ornek.com`) HVApiServer `settings.json` -> `corsOrigins` listesine eklenir.
4. Site API'ye giden istekleri kendisi iletiyorsa (IIS URL Rewrite / ARR) sitenin IP adresi HVApiServer `settings.json` ->
   `trustedProxies` değerine yazılır; yazılmazsa bütün personel tek IP sayılır ve 429 alır. `portalProxies`'e yazılmaz.
5. Yalnızca HTTPS. Refresh token şimdilik tarayıcı deposunda; kalıcı hedef sunucunun onu HttpOnly + Secure +
   SameSite=Strict çerezle vermesidir.
