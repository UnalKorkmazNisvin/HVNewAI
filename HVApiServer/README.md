# HVApiServer

HappyVerse'in yeni REST API sunucusu (TMS XData, Delphi 12). İki çalıştırılabilir dosyadan oluşur:

| Proje | Tür | Görev |
|---|---|---|
| `HVApiService.exe` | Windows servisi | XData sunucusu; kimlik doğrulama ve sağlık uçları |
| `HVApiManager.exe` | Bildirim alanı uygulaması | Servisi başlatır/durdurur, durumunu gösterir, ayarları düzenler |

Servis Session 0'da çalıştığı için bildirim alanı simgesi gösteremez; bu yüzden yönetim ayrı bir uygulamadır.

> **Durum:** Kod Delphi derleyicisinden geçirilmedi. İlk derlemede aşağıdaki "Doğrulanacak noktalar" bölümüne bakın.

## Klasörler

```
HVApiService.dpr / HVApiManager.dpr
Source/Core      Ayarlar, log, DPAPI, parola hash'i, JWT, veritabanı havuzu (iki proje ortak kullanır)
Source/Server    XData servisleri (auth, health), barındırıcı, Windows servis modülü
Source/Manager   Tray uygulaması, ayar formu, servis kontrolü
Sql              Veritabanı script'leri
```

## Derleme

1. `HVApiService.dpr` ve `HVApiManager.dpr` dosyalarını IDE'de açın; `.dproj` dosyalarını IDE oluşturur.
2. Hedef platformu Win64 yapın. TMS XData/Sparkle kütüphane yolları mevcut `HVSystemService` projesindekiyle aynıdır.
3. İki exe aynı klasöre derlenmeli ("Servisi kur" menüsü `HVApiService.exe` dosyasını kendi klasöründe arar).

## Kurulum

1. Script'ler `Tools\RunSql.ps1` ile uygulanır: numaralı script'ler (`NNN_*.sql`) bir kez ve sırayla çalışır, `[system].[SchemaVersions]` tablosuna yazılır; `R0nn_*.sql` (tek tanımlı ortak nesneler: `EntityFormID`, dashboard sayıları) her seferinde en sonda çalışır. Mevcut veritabanında ilk kez: `.\Tools\RunSql.ps1 -Server <sunucu> -Baseline`; sonrasında: `.\Tools\RunSql.ps1 -Server <sunucu>` (günlükte olmayanları listeler ve çalıştırmadan önce sorar; gözetimsiz kurulumda `-Yes`). `-Reapply` / `-Accept` yalnızca adı verilen script'leri işler; önce `-WhatIf` ile planı görün. Elle (sqlcmd ile) çalıştırılan script günlüğe yazılmaz. Elle çalıştırılacaksa sıra: `000_raise_error.sql`, `001_auth_schema.sql`, `003_caption_procedures.sql`, `004_auth_procedures.sql`, `005_auth_users_fk.sql`, `006_user_grants.sql`, `007_system_crud_procedures.sql`. Delphi kodunda SQL metni yoktur; servis yalnızca bu dosyalardaki saklı yordamları çağırır (`uApiStoredProc.pas`). Yeni bir sorgu gerektiğinde önce yordamı yazılır, sonra repository'den adıyla çağrılır.
2. `HVApiManager.exe` → **Ayarlar…**: veritabanı bilgilerini girin, bağlantıyı test edin, kaydedin. JWT anahtarı ilk açılışta otomatik üretilir.
3. **Servisi kur**, ardından **Başlat**.
4. Servis yönetici olmayan bir hesapla çalışacaksa URL rezervasyonu gerekir:
   `netsh http add urlacl url=http://+:2301/hv/api/ user="NT SERVICE\HVApiService"`
5. Ayar klasörünü yalnızca yöneticiler ve servis hesabı okuyabilsin:
   `icacls "%ProgramData%\HappyVerse\ApiServer" /inheritance:r /grant Administrators:(OI)(CI)F SYSTEM:(OI)(CI)F "NT SERVICE\HVApiService":(OI)(CI)M`
6. **Eski parolaları aktar…**: `system.Users.Password` değerlerini yeni tabloya taşır (aşağıya bakın).

Hata ayıklama: `HVApiService.exe /debug` servisi kurmadan aynı kodu ön planda çalıştırır.

Ayarlar: `%ProgramData%\HappyVerse\ApiServer\settings.json`. Veritabanı parolası, JWT anahtarı ve pepper DPAPI (makine kapsamı) ile şifreli yazılır. Loglar aynı klasörün `Logs` alt klasöründedir; parola, token ve hash loglanmaz.

## Uçlar

Taban adres varsayılan olarak `http://sunucu:2301/hv/api/`.

| Uç | Yetki | Açıklama |
|---|---|---|
| `POST auth/login` | Anonim | `{UserName, Password, ClientType, DeviceName}` → access + refresh token |
| `POST auth/refresh` | Anonim | `{RefreshToken}` → yeni çift; eski refresh token geçersiz olur |
| `POST auth/logout` | Anonim | `{RefreshToken}` → o cihazdaki oturumu kapatır |
| `POST auth/logout-all` | Token | Kullanıcının tüm cihazlardaki oturumlarını kapatır |
| `POST auth/change-password` | Token | `{CurrentPassword, NewPassword}`; tüm oturumlar kapanır |
| `GET auth/me` | Token | Oturumdaki kullanıcı |
| `GET health` | Anonim | Sunucu ve veritabanı durumu |
| `GET v1/meta/entities` | Token | Tablo listesi ve desteklenen işlemler (list/item/save/delete) |
| `GET v1/meta/screens` | Token | Ekran tanımları (`[system].[Screen*]`, `072`): form numarası → ekran, liste sütunları, yan liste, seçim kutusu, arama bağlantıları. İstemci açılışta bir kez okur. Düzenleme: `v1/entities/screendefs`, `screenlookups` (`073`; yazma yalnızca tam yetkili profil). Form → ekran eşlemesi form kaydının `Details.screen` JSON'undadır (`075`): System > Forms giriş formu ekranı, liste tanımını ve arama bağlantılarını birlikte yazar (`CrudSystem` `@ScreenDefJson` / `@LookupsJson`) |
| `GET v1/meta/entities/{Name}` | Token | Yordam parametreleri (ad, tip, uzunluk, rol: key/paging/filter/field) ve liste/kayıt kolonları; SQL kataloğundan okunur (`[system].[GetProcedureMetadata]`) |
| `POST v1/entities/{Name}/list` | Token | Gövde doğrudan JSON: süzgeçler + `Search`, `SortBy`, `Page`, `PageSize` → `{"items":[...],"total":n}` |
| `GET v1/entities/{Name}/{Id}?Language=TR` | Token | `{"item":{...}}`, yoksa 404 |
| `POST v1/entities/{Name}` / `PUT v1/entities/{Name}/{Id}` | Token | Gövde doğrudan JSON (alanlar; güncellemede `Version`) → `{"value": id}` |
| `DELETE v1/entities/{Name}/{Id}` | Token | Silinmiş işaretler |
| `POST hotelfiles/upload?HotelID=&FileName=&FileDetail=&FileOrder=` | Token | Otel dosyası yükleme (`081`): gövde dosyanın kendisi (`application/octet-stream`, en çok 10 MB, aşan 413) → `{"value": FileID}`. Base64 yok; açıklama, sıra, liste ve silme `hotelfiles` entity'sindedir |
| `GET hotelfiles/{FileID}/content` | Token | Dosyanın kendisi; `Content-Disposition` dosya adı, `X-HV-Sha256` SHA-256 özeti (hex) |
| `POST sales/search` | Token | İç kullanım satış sorgusu (alış fiyatı da döner; Contracts okuma yetkisi). `GET sales/status`: bellek durumu |
| `POST integration/search` | API anahtarı | Entegratör satış sorgusu: `X-Api-Key` başlığı ve `{"HotelIDs":[30961],"ArrivalDate":"2027-06-19","Nights":7,"Adult":2,"ChildAges":[7]}` → `{"items":[...],"total":n}`. Operatör anahtarınkidir, satış günü bugündür; alış bilgisi dönmez. Konaklama iki kontrata yayılıyorsa teklifte `NextContractID`, `NextRevisionID`, `NextDate`, `NextBoardID`, `NextPaxID` de vardır: o geceden sonrası ikinci kontratındır, pansiyonu farklı olabilir. 401 anahtar geçersiz, 429 dakikalık sınır aşıldı |
| `POST bookings`, `PUT bookings/{Id}` | Token | Rezervasyon kaydı; gövde `Sql\130`'daki `SaveBooking` belgesidir, güncellemede `rowVersion` zorunludur → `{"bookingID":n,"status":1,"rowVersion":n,"isExisting":false,"rooms":[...]}`. Yeni kayıtta istemcinin bir kez ürettiği `requestID` (GUID) verilirse aynı istek yinelendiğinde ilk kaydın sonucu döner (`isExisting` ve `isRepeated` true). Yetki form 10294 |
| `GET bookings/{Id}`, `GET bookings/{Id}/guests` | Token | Kart (doğum tarihi, pasaport, telefon, mail yok) ve misafirlerin bütün bilgileri. İkincisi Update yetkisi ister; okuyan `[booking].[BookingGuestReads]`'e yazılır |
| `GET bookings/{Id}/cancel-preview`, `POST bookings/{Id}/cancel`, `/reopen`, `/no-show`, `/lock`, `/unlock` | Token | Ceza önizlemesi, iptal, geri açma, no-show, elle kilit. Gövdede tanınmayan alan 400'dür. Liste ve geçmiş: `v1/entities/bookings/list`, `v1/entities/bookingchanges/list` |
| `POST bookings/confirmations/sent`, `POST bookings/confirmations/{Id}/answer` | Token | Otel teyidinin elle takibi: telefonla ya da portaldan bildirilen istekler ve otelin cevabı (`Sql\134`). İkisi de otele bir şey göndermez. İş listesi `v1/entities/bookingconfirmations/list`, kartın geçmişi `v1/entities/bookingroomconfirmations/list` |
| `POST bookings/confirmations/mail-again` | Token | Maili gönderilemeyen ya da sonucu bilinmeyen istekleri yeniden sıraya koyar (`Sql\135`); maili `uBookingJobs` gönderir. `BookingConfirmationMail` 0 iken 422 |
| `POST integration/bookings`, `GET` / `PUT integration/bookings/{Id}`, `GET .../cancel-preview`, `POST .../cancel` | API anahtarı | Entegratörün rezervasyonu; yalnızca anahtarın operatörünün kayıtları (başkasınınki 404). Aynı voucher ya da aynı `requestID` yinelenirse ilk kaydın sonucu döner (`isExisting`); `requestID` başka operatörün kaydındaysa 409. Yer yoksa istek (status 2) yazılır. Fiyat verilemez, alış bilgisi dönmez |
| `GET hotel/me`, `POST hotel/confirmations/list`, `GET hotel/confirmations/{Id}`, `POST hotel/confirmations/answer` | Token (otel) | Otel portalı (`Sql\136`, `HVWeb/portal`): kullanıcının otelleri, teyit istekleri, ayrıntı ve cevap. Oteller her istekte token'daki kullanıcıdan bulunur; başka otelin isteği 404, personel 403. `BookingEntryOpen` = 0 iken cevap 422 |

`ClientType`: 1 masaüstü, 2 web, 3 mobil. Access token `Authorization: Bearer <token>` başlığıyla gönderilir.

## Otel portalı

- Giriş `POST auth/login`, gövdede `"Portal": true`; `UserName` e-posta adresidir. Portalın parolası ayrıdır (`[auth].[PortalAccounts]`, `Sql\137`): `[auth].[UserCredential]`'daki eski parola portalda geçmez, o tablo portal için okunmaz ve değişmez.
- Hesap e-posta adresidir (büyük/küçük harf ve I/İ/ı farkı yok). Aynı adresteki otel kullanıcıları tek parolayla girer ve otellerini birlikte görür; kayıtlara numarası en küçük etkin kullanıcı yazılır.
- Otel kullanıcısı (tipi 1033 ya da profili `UserGroupPortal` aralığında) `Portal` olmadan giremez. Grubu bilinmeyen (profili tanımsız) kullanıcı hiç giremez (`[auth].[LoginGroupOf]`, `Sql\136`).
- Otel kullanıcısının token'ı yalnızca `auth/` ve `hotel/` yollarında geçer; öteki her yol 403'tür (`uApiPortalGuard`, token'daki `ugroup`). Grubu olmayan eski token 401 alır, istemci yeniler.
- Başarısız portal girişlerinin hepsi (kilit de) aynı 401'dir ve süresi tam saniyeye tamamlanır.

**Parola bağlantısı (ilk giriş ve "parolamı unuttum")**

- `POST auth/portal-link` `{"Email":"...","Language":"TR"}` → 204. Cevap adresin kayıtlı olup olmadığını belli etmez; adrese arka planda bakılır (`uPortalPasswordMails`). Mail kapalıysa her adreste 422.
- `POST auth/portal-password` `{"Token":"...","NewPassword":"..."}` → 204; bağlantı kullanılmış ya da eskimişse 410, parola zayıfsa 400. Adresin açık oturumları ve öteki bağlantıları kapanır; verilmiş access token'lar süreleri dolana kadar (15 dakika) geçerlidir.
- Bağlantı 60 dakika geçerli ve tek kullanımlıktır; veritabanında yalnızca SHA-256 özeti durur. Sınırlar: IP başına saatte 10 istek; adres başına aynı anda en çok 5 geçerli bağlantı, bunların en çok 2'si aynı IP'den; toplam saatte `PortalPasswordMailPerHour` (200) mail.
- Adresin sınırını başkası doldurabilir ama oteli dışarıda bırakamaz: sınır yalnızca geçerli bağlantılarla sayılır, yani doluysa otelin posta kutusunda çalışan bağlantılar vardır. Kullanılan ve gidemeyen bağlantılar yer tutmaz. Ekran, eldeki bağlantıların da geçerli olduğunu yazar.
- **Otellere duyuru parça parça yapılır.** Yaklaşık 1.230 adres vardır ve saatte 200 bağlantı çıkar; hepsine birden duyurulursa sınır dolar ve kalanlara mail gitmez (ekran bunu söylemez, log'da `no mail for this request` yazar). Saatte en çok 150 otele duyurun ya da o gün için `PortalPasswordMailPerHour` değerini SMTP2GO'nun saatlik sınırının altında kalarak yükseltin. Son bir saatte çıkan mail: `SELECT COUNT(*) FROM [auth].[PortalPasswordLinks] WHERE [CreatedAt] > DATEADD(HOUR, -1, SYSUTCDATETIME());`
- Bir otel kullanıcısının e-posta adresi değişince açık oturumları kapanır (`[system].[CrudUsers]`, `Sql\007`); verilmiş access token en çok 15 dakika daha geçer. Adresi doğrudan `UPDATE` ile değiştiren `[auth].[RevokeUserTokens]` da çağırmalıdır.
- Mailin çıkması için hepsi gerekir: `PortalPasswordMail` = 1 (`[system].[SystemParameters]`, kurulumda 0; `BookingConfirmationMail`'den bağımsız), `mailApiKey`, `mailSender` ve `portalUrl` ayarları, mailin gideceği yer (`mailTestAddress` ya da `mailToHotels`). SMTP2GO'da tıklama izleme (click tracking) bu maillerde kapalı olmalıdır: bağlantıyı kendi adresiyle değiştirir.

**Müşteriye göre ayarlar:** her müşterinin kurulumu ayrıdır, derleme aynıdır. Müşteriye özgü olanlar:

| Nerede | Ne |
|---|---|
| `settings.json` | `portalUrl`, `portalProxies`, `companyName`, `mailApiKey`, `mailSender`, `mailTemplateNew`, `mailTemplateCancelled`, `mailTestAddress`, `mailToHotels`. Varsayılan gönderen adres ve şablon yoktur; boşsa mail çıkmaz. Hepsi yönetim uygulamasından girilir (**Hotel mail** ve **Hotel portal** sekmeleri; `trustedProxies` de oradadır) |
| `[system].[SystemParameters]` | `ContractCompanyID`: yeni kontratta önerilen ve eski kontrat aktarımının (`Sql\094`) kullandığı şirket. `Sql\093` Suntalya'nın veritabanında 1381, başka müşteride 0 (öneri yok) ile ekler. Masaüstünden önce 093 çalıştırılır; satırı bulamayan ekran şirketi boş getirir |
| Portal sitesinin `customer/` klasörü | `brand.json` (ad, logo, renk, alt satır), logo dosyası, `rewritemaps.config` (API sunucusunun adresi). Örneği `customer.example/`; ayrıntı HVWeb/README.md |

**Kurulum:** `Sql\007` (yeniden), `Sql\134`, `Sql\135`, `Sql\136`, `Sql\137`, sonra servis ve `HVApiManager`. `136` ya da `137` çalışmamışsa servis başlamaz ve hangi script'in eksik olduğunu yazar.

**İnternete açma** (`HVWeb/portal/public/web.config` örneği):

- API doğrudan açılmaz; portalın IIS sitesi yalnızca `hv/api/auth/` ve `hv/api/hotel/` yollarını API'ye iletir.
- `portalProxies`: o sitenin API'ye bağlandığı IP adresleri. Buradan gelen istek dışarıdan sayılır: iç yollar ve swagger 403'tür, giriş yalnızca `"Portal": true` ile, token yalnızca otel kullanıcısınınsa geçer. `X-Forwarded-For`'a yalnızca bu adreslerden gelince güvenilir. Personelin de kullandığı bir vekil (HVWeb'in sitesi gibi) buraya yazılmaz: portal ayrı makinede ya da ayrı IP'de olur.
- `trustedProxies`: personelin kullandığı vekilin IP adresi. HVWeb'in sitesi `hv/api/` isteklerini API'ye iletiyorsa (URL Rewrite / ARR) API bütün personeli o tek IP'den görür; 15 dakikada 30 hatalı giriş ya da dakikada `authRateLimitPerMinute` (30) giriş ve yenileme isteğinden sonra herkes 429 alır. Doğru kurulum: o sitenin API'ye bağlandığı IP `trustedProxies`'e yazılır, `portalProxies`'e yazılmaz (yazılırsa personel dışarıdan sayılıp 403 alır); aynı adres ikisinde birden olursa servis başlamaz. ARR `X-Forwarded-For` başlığını kendisi ekler. HVWeb API'ye tarayıcıdan doğrudan bağlanıyorsa (`VITE_HV_API_BASE`) liste boş kalır. Denetim: iki ayrı bilgisayardan girince istek log'unda iki ayrı IP görünmelidir. Aynı NAT arkasındaki ofis yine tek IP'dir; orada `authRateLimitPerMinute` yükseltilir.
- `portalUrl`: portalın dışarıdan `https://` adresi; maildeki bağlantı buradan yazılır, isteğin `Host` başlığından değil.
- Üretimde `swaggerEnabled` = false ve `baseUrl` https.
- Portal ayrı adresten yayımlanıyorsa kaynağı `corsOrigins` listesine eklenir; aynı kökten yayımlamada gerekmez.

**Parola kuralları (personel ve otel; yöneticinin kullanıcı kaydından verdiği parola dahil):** en az `minPasswordLength` karakter; ad, e-posta, kurulumun firma adı (`companyName`), sık kullanılan sözcükler ve ardışık diziler çıkarıldıktan sonra kalan kısım zayıfsa kabul edilmez (`uApiPasswordPolicy`). Aynı parola 15 dakikada 10 kez ya da tek IP'den 30 kez başarısız denenirse 429 (`uApiLoginThrottle`; servis yeniden başlayınca sıfırlanır).

**Parolasını değiştirmesi gereken kullanıcı:** web ve mobil token'ı yalnızca parola değiştirme ve çıkış yollarında geçer (403 `PasswordChangeRequired`). HVDesktop bu kullanıcıya girişte parola değiştirme penceresini açar. Masaüstü token'ının (`ClientType` 1) sunucuda da kısıtlanması `requireDesktopPasswordChange` ayarına bağlıdır (varsayılan `false`), çünkü pencereyi tanımayan eski HVDesktop'ta kısıtlı kullanıcı giriş yapar ama hiçbir ekranı açamaz. Geçiş sırası:

1. Servis ve `HVApiManager` ayar `false` iken kurulur. Eski HVDesktop aynen çalışır, parolası yenilenen personel kilitlenmez.
2. Yeni HVDesktop bütün bilgisayarlara dağıtılır. Bayrağı dolu personel ilk girişte parolasını değiştirir.
3. Log'da `signed in on the desktop with a password that has to be changed` satırı kimin hangi gün bayrakla girdiğini gösterir. Yeni sürümde de ilk girişte bir kez yazılır; aynı kullanıcı için yineleniyorsa o kişi eski sürümdedir ya da pencereden çıkmıştır.
4. Eski sürüm kalmayınca `settings.json` içinde `requireDesktopPasswordChange` = `true` yapılır ve servis yeniden başlatılır. Eski sürümde kalan biri kilitlenirse HVWeb'den girip parolasını değiştirir ya da ayar `false`'a alınır.

`ClientType` istemcinin beyanıdır: ayar `false` iken zorlamayı yalnızca HVDesktop yapar, doğrudan API çağıran bir istemci 1 yazarak kısıtı aşabilir. HVMobile'da parola değiştirme ekranı yoktur; kullanıcı önce masaüstünde ya da HVWeb'de değiştirir.

## Rezervasyon görevleri

Servis açıkken arka planda çalışır (`uBookingJobs`). Rezervasyon girişi kapalıyken (`BookingEntryOpen` = 0) dördü de bir şey yapmaz. `FillBookingRates` elle çağrılınca giriş kapalıyken de çalışır.

- **Opsiyon:** 2 dakikada bir süresi dolan opsiyonları bırakır (`ExpireOptions`). Bırakılamayan kayıt `[booking].[OptionFailures]` tablosundadır; aynı hatası günde bir kez loglanır.
- **Kur:** 30 dakikada bir, bülteni sonradan gelen tutarların EUR karşılığını yazar (`FillBookingRates`).
- **Gece denetimi:** 03:00–06:00 arasında, gecede bir, kontenjanın `Sold` sayısını rezervasyonlarla karşılaştırır (`CompareAllotments`). Farkları log dosyasına yazar (`Allotment check`), düzeltmez.
- **Otel maili:** dakikada bir, bekleyen teyit isteklerini otele bildirir (`TakeConfirmationMail`, `uBookingMailer`). Otel başına tek mail gider, iptaller ayrı maildir. Kurulumda kapalıdır; çıkması için beşi birden gerekir:
  1. `BookingEntryOpen` = 1,
  2. `BookingConfirmationMail` = 1 (`[system].[SystemParameters]`). Mailde yalnızca oda sayısı yazar, ayrıntı otel portalındadır: portal yeni veritabanını okumadan açılmaz,
  3. yönetim uygulamasında **Ayarlar → Hotel mail**: SMTP2GO anahtarı (`mailApiKey`, dosyada DPAPI ile şifreli), gönderen adres (`mailSender`) ve iki şablonun numarası (`mailTemplateNew`, `mailTemplateCancelled`). Şablonlar müşterinin kendi SMTP2GO hesabındadır; `{{PartnerName}}`, `{{NewCount}}`, `{{CompanyName}}` ve `{{PortalUrl}}` değerlerini kullanabilir. Anahtar koda, SQL'e ve git'e yazılmaz,
  4. otel kartında rezervasyon maili (`[booking].[ImportHotelMailAddresses]` boş olanları portal kullanıcılarından bir kez doldurur; `;` ile birden çok adres yazılabilir),
  5. mailin gideceği yer (aynı sekme): deneme adresi (`mailTestAddress`) ya da **Send to the real hotel addresses** (`mailToHotels`). İkisi de boşsa teyit ve portal parolası dahil hiçbir mail çıkmaz; ikisi birden seçilemez.

  **Deneme modu:** `mailTestAddress` doluyken bütün mailler yalnızca o adrese gider, konuları `[TEST]` ile başlar; otelin adresi sağlayıcıya hiç gönderilmez. `[booking].[ConfirmationMails]` yine otelin adresini gösterir ve istek otele bildirilmiş sayılır. Bu modda `portalUrl` `http://localhost:5174/` olabilir. Servis açılışında log'da `Hotel mails are in test mode` yazar.

  Dakikada en çok 5 (`BookingConfirmationMailPerMinute`), saatte en çok 100 mail çıkar (`BookingConfirmationMailPerHour`); ikisi de `[system].[SystemParameters]`'tadır ve servis yeniden başlatılmadan geçerli olur. Her mailden önce bağlantı denenir ve iki anahtar yeniden okunur: gönderim açıkken kapatılırsa sıradaki mail çıkmaz.

  Sağlayıcının almadığı mail 5, 15, 60, sonra 240 dakikada bir yeniden denenir. Sonucu okunamayan mail kendiliğinden yinelenmez; teyit listesinde görünür. Hata metni `[booking].[ConfirmationMails]` tablosundadır; log'da yalnızca mail ve otel numarası vardır.

  Geçiş sırası: önce `Sql\134`'ün son hâli ve `Sql\135`, sonra `[booking].[ImportConfirmations]` `@Apply = 1`, en son giriş açılır. 134 import'tan sonra çalıştırılırsa özet formülü değiştiği için bildirilmiş odalar "değişti" görünür; import yinelenir. `HVApiManager` servisle birlikte kurulmalıdır: eski yönetim uygulaması ayarı kaydederse tanımadığı `mailApiKey`, `mailSender`, `mailTemplateNew`, `mailTemplateCancelled`, `mailTestAddress`, `mailToHotels`, `companyName`, `portalProxies`, `portalUrl`, `trustedProxies` ve `requireDesktopPasswordChange` silinir.

## Güvenlik tasarımı

- **Parola:** PBKDF2-HMAC-SHA256 (Windows CNG), kullanıcı başına 16 bayt salt, varsayılan 600.000 iterasyon. İstemci parolayı hash'lemeden, yalnızca TLS üzerinden gönderir. Argon2id'e geçiş için yalnızca `uApiPassword.pas` değişir.
- **Access token:** HS256 JWT, varsayılan 15 dakika. Doğrulamayı `TJwtMiddleware` yapar.
- **Refresh token:** 256 bit rastgele değer; veritabanında yalnızca SHA-256'sı durur. Her yenilemede döner. Kullanılmış bir token yeniden gelirse oturumun tüm zinciri iptal edilir.
- **Kilit:** Art arda hatalı parola eşiği aşılınca hesap süreli kilitlenir.
- **Bilinmeyen kullanıcı:** Aynı süre harcanır ve aynı hata mesajı döner.
- **Yönetici arka kapısı yok:** Eski `AdminLogin` dalının karşılığı yoktur; yönetici de normal kullanıcıdır.

### Eski parolaların aktarımı

Eski istemci parolayı MD5'e çevirip saklıyor. Aktarım bu değeri PBKDF2 ile sarar (`HashScheme = 1`); kullanıcı ilk girişinde API parolanın MD5'ini aynı biçimde üretip doğrular ve kaydı `PBKDF2(parola)` biçimine (`HashScheme = 2`) yükseltir. Kimse parola sıfırlamaz.

Bunun çalışması için **Ayarlar → Kimlik doğrulama → Eski istemcinin MD5 biçimi** eski istemcinin ürettiği metinle birebir aynı olmalı (kodlama ve büyük/küçük harf). Yanlış seçilirse aktarılan kullanıcılar giriş yapamaz; veri bozulmaz, ayarı düzeltmek yeterlidir.

## Güvenlik ayarları (CORS, WebSocket, TLS)

`settings.json` alanları:

| Alan | Anlamı |
|---|---|
| `corsEnabled` | CORS ara katmanı açık mı. |
| `corsOrigins` | İzin verilen tarayıcı kaynakları, virgülle ayrılmış: `"https://web.happyverse.com,https://localhost:5173"`. Boşsa hiçbir kaynağa izin verilmez; `"*"` hepsine izin verir (yalnızca geliştirme). Masaüstü ve mobil istemci Origin göndermediği için etkilenmez. |
| `realtimeEnabled` | Anlık bildirim (WebSocket) açık mı (varsayılan `true`). WebSocket REST ile aynı http.sys adresinde ve portta çalışır: `<baseUrl>realtime/ws`. Ayrı port, PEM sertifika ya da OpenSSL DLL'i gerekmez; REST https ise WebSocket de `wss` olur. |
| `realtimeMaxConnections` | Aynı anda açık WebSocket sayısı (varsayılan 200, en çok 400). Her bağlantı bir http.sys iş parçacığını tutar; sınır REST isteklerine iş parçacığı bırakmak içindir. Dolunca yeni bağlantı 503 alır. |
| `saleMemoryEnabled` | Satış sorgusunun belleği (`POST sales/search`) açık mı (varsayılan `false`). Açıkken kontrat, fiyat ve kontenjan servis açılınca belleğe yüklenir ve birkaç saniyede bir güncellenir; `Sql\113` çalışmış olmalıdır. Durum: `GET sales/status`. |

WebSocket kimliği:

- Masaüstü: el sıkışmada `Authorization: Bearer <access token>` başlığı (REST ile aynı JWT doğrulaması).
- Tarayıcı / mobil: önce `POST realtime/ticket` (`[Authorize]`) ile 30 saniyelik, tek kullanımlık bilet alınır, sonra `wss://sunucu/hv/api/realtime/ws?ticket=<bilet>` adresine bağlanılır (bilet yanıtındaki `port` ve `path`). Access token adrese yazılmaz. Tarayıcıdan gelen bağlantının `Origin` değeri `corsOrigins` listesinde olmalıdır.

REST için HTTPS (http.sys): `baseUrl` `https://+:443/hv/api/` yapılır ve sertifika bağlanır:

```
netsh http add sslcert ipport=0.0.0.0:443 certhash=<parmak izi> appid={<herhangi bir GUID>}
```

REST https olduğunda WebSocket de aynı sertifikayla `wss` olur; ayrıca bir şey yapılmaz. Eski 2302 portu ve güvenlik duvarı kuralı artık gerekmez.

## Entegratör anahtarları

- `HVApiManager` → **API keys...** (`Sql\114`): operatör, ad, dakikadaki istek sınırı ve isteğe bağlı bitiş günüyle anahtar üretilir. Anahtar yalnızca o anda görünür; veritabanında SHA-256 özeti durur. Kaybolursa yenisi üretilir, eskisi iptal edilir.
- İptal ve süre sonu servise en geç yaklaşık 30 saniyede yansır (geçerli anahtarlar bellektedir; veritabanına ulaşılamazsa son okunan anahtarlar geçerli kalır).
- Anahtarın sınırı yalnızca `integration/...` yolunda geçerlidir ve IP başına genel sınırın yerine geçer.
- Anahtar her istekte açık gider: uç dışarıya yalnızca HTTPS ile açılmalıdır.
- Başarılı satış aramaları tek tek loglanmaz; çağıran başına dakikada bir `Search summary: key=3 count=... avg=... max=...` satırı yazılır. Yavaş ve hatalı istekler tek tek yazılır.

## Doğrulanacak noktalar (ilk derlemede)

Kod, TMS XData/Sparkle kaynakları görülmeden yazıldı. Şu çağrılar belgelerden bilinen biçimde kullanıldı; sürümünüzde imza farklıysa derleyici burada duracaktır:

| Dosya | Çağrı |
|---|---|
| `uApiHost.pas` | `THttpSysServer.Create`, `AddModule`, `TXDataServerModule.Create(BaseUrl)` |
| `uApiHost.pas` | `TApiCorsMiddleware.Create` (`uApiCors.pas`), `TCompressMiddleware.Create`, `TJwtMiddleware.Create(TBytes)` |
| `uApiHost.pas` | `RegisterOpenAPIService`, `RegisterSwaggerUIService` |
| `AuthServiceImp.pas` | `TXDataOperationContext.Current.Request.RemoteIp` ve `.User.Claims.Find('sub').AsString` |
| `AuthServiceImp.pas` | `EXDataHttpException.Create(StatusCode, Message)`, `EXDataHttpUnauthorized.Create(Message)` |
| `AuthService.pas` | `[FromBody]` ile tek nesne parametresi |
| `EntityV1Service.pas` | Route parametreleriyle birlikte ham gövde için `TStream` parametresi; `[FromQuery] Language` gönderilmediğinde boş gelmesi |

Ayrıca: `TJwtMiddleware` süresi dolmuş (`exp`) token'ı reddediyor mu, bir test isteğiyle doğrulayın.

## Henüz yok

- İki adımlı doğrulama (TOTP). Tablo kolonları ayrıldı.
- Web istemcisi için refresh token'ın `HttpOnly` cookie ile taşınması; şimdilik gövdede döner.
- IP başına hız sınırı (hesap kilidi var).
- HTTPS bağlaması kurulumda elle yapılır (bkz. Güvenlik ayarları); yönetim uygulamasında `corsOrigins` ve sertifika alanları henüz yok, `settings.json`'dan girilir.
- Mevcut iş servislerinin (`WinService` altındaki birimler) bu sunucuya taşınması.
- DUnitX testleri (PBKDF2 için RFC test vektörleri dahil).
