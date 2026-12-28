# HVTests – HappyVerse test altyapısı

DUnitX konsol projesi (Delphi 13, Win64/Win32) ve SQL kabul testleri. Kapsam şimdilik HAPPYCORES ve yeni sistemin (HVApiServer, HVDesktop, HVMcpServer) çekirdek katmanlarıdır.

## Klasörler

| Yol | İçerik |
|---|---|
| `HVTests.dpr / .dproj` | Test projesi. Üretim unit'leri `..\HVApiServer`, `..\HVDesktop`, `..\HVMcpServer` altından `in` yoluyla alınır; kopya yoktur. |
| `Source\Api` | Sunucu: `uApiCrypto`, `uApiPassword`, `uApiJwt`, `uApiErrorMapper`; AI asistanı: `uAiClaude`, `uAiTools`, `uAiRateLimiter`, `uAiKnowledge`; FactSheet okuma: `uFactsheetPrompt`; MCP: `uMcpSqlGuard` |
| `Source\Desktop` | İstemci: `uUserGrants`, `uLabelSets`, `uJsonHelper`, `uListLayouts`, `uShortcuts`, `uViewState`; Türkçe sözlük (`TestLanguageDictionary`); rezervasyon pencerelerinin açılışı ve küçük ekran yerleşimi (`TestBookingForms`, `Ui`: pencereler kısa süre görünür, oturumlu bir masaüstü ister; `--exclude:Ui` ile atlanır); girişteki parola değiştirme penceresi (`TestChangePasswordForm`, `Ui`) |
| `Source\Contracts` | Katmanlar arası sözleşme: form kayıtlarının ekranı (`Details.screen`, `075`) ↔ `[system].[EntityFormID]`, ekran tanımlarının yordam → sunucu JSON'u → masaüstü yolu (`TestScreenDefsContract`), entity ↔ yordam imzaları (veritabanlı, `Integration`) |
| `Sql` | T-SQL kabul testleri (`T001` … `T023`); salt okunur. Common: `T018`, `T020`, `T022`, `T023`; Workspace: `T021` |
| `Factsheet` | FactSheet okumasının referans karşılaştırması (`compare.mjs`) ve belgeyle karşılaştırılmış satırlar (`references`) |
| `RunTests.bat` | Derle + çalıştır + (isteğe bağlı) SQL testleri |

## Çalıştırma

IDE: `HVTests.dproj` açılır, F9. Konsol çıktısında başarısız test kırmızı görünür.

Komut satırı:

```bat
RunTests.bat
RunTests.bat --exclude:Integration
```

Auth akışı testi (`TestAuthFlow`, `Integration`) çalışan API'ye gider; yalnızca auth kayıtları (token, giriş denemesi) yazar:

```bat
set HV_TEST_API=http://localhost:2301/hv/api/
set HV_TEST_USER=<test kullanıcısı>
set HV_TEST_PASSWORD=<parolası>
```

Test bir kez yanlış parola dener, ardından doğru girişle sayaç sıfırlanır; kilitlenmeye yakın bir kullanıcıyla çalıştırılmaz. Masaüstünün kayıtlı oturumuna dokunmaz. Değişkenlerden biri yoksa atlanır.

Veritabanı testlerini açmak için (yalnızca okur, kayıt yazmaz):

```bat
set HV_TEST_DB=Server=.;Database=HAPPYCORES;OSAuthent=Yes
set HV_TEST_SQL_SERVER=.
RunTests.bat
```

PowerShell'de `set` çalışmaz (hata vermeden PowerShell değişkeni tanımlar, exe görmez); `$env:` kullanılır:

```powershell
$env:HV_TEST_DB = "Server=.;Database=HAPPYCORES;OSAuthent=Yes"
$env:HV_TEST_SQL_SERVER = "."
.\RunTests.bat
```

`Server` adlandırılmış instance ise `Server=MAKINE\INSTANCE` yazılır. ODBC Driver 18 bağlantıyı varsayılan olarak şifreler; sunucu sertifikası güvenilir bir yetkiliden değilse ("Sertifika zinciri güvenilmeyen bir yetkili tarafından verildi") yerel geliştirmede sona `;ODBCAdvanced=TrustServerCertificate=yes` eklenir (API sunucusundaki `dbTrustServerCertificate` ayarının karşılığı). Aynı durumda `sqlcmd` için `-C` gerekir.

`HV_TEST_DB` yoksa `Integration` testleri "geçti (atlandı)" olarak görünür. Sonuçlar NUnit XML olarak `Win64\Debug\HVTests-results.xml` dosyasına da yazılır (CI için). Başarısız test varsa çıkış kodu 1'dir.

Test exe'si depo kökünü kendi klasöründen yukarı doğru `HVApiServer\Sql` arayarak bulur; exe başka yere kopyalanırsa `HV_REPO_ROOT` verilir.

## FactSheet okumasının referans karşılaştırması

Okuma modeli (`AiFactsheetModel`) ya da talimat (`uFactsheetPrompt`) değişince referansı olan bir belge yeniden okutulur ve öneri, belgeyle karşılaştırılmış satırlarla karşılaştırılır. Script yalnızca okur; okuma ücretli olduğu için `RunTests.bat` bunu çalıştırmaz.

```bat
node HVTests\Factsheet\compare.mjs 1017 --server NISWIN52\MSSQLSERVER01
```

- Sayı `ProposalID`'dir; birden çok verilebilir. Silinmiş öneri de karşılaştırılır. `--server` yoksa `HV_TEST_SQL_SERVER` kullanılır; sertifika hatasında `--trust`, ayrıntı için `--all` eklenir.
- Referans otel adı ve sezonla seçilir: Kamelya Collection 2027 yaz (Aishen bütünüyle; Selin ve Fulya için ortak satırlar) ve Granada Luxury Belek 2027 yaz.
- Çıktı: eksik satırlar, yanlış değerler, okunmamış değerler, belgede dayanağı görünmeyen değerler ve karşılığı olmayan satırlar. Çıkış kodu 0 fark yok, 1 fark var, 2 karşılaştırılamadı.
- Eşleme ada, sayfaya ve değerlere göredir; başka sözcüklerle yazılmış bir satır eksik görünebilir. Karar belgeye bakılarak verilir.
- Referans satırında `open` belgenin kendisiyle çeliştiği ya da yoruma açık alanları (karşılaştırılmaz), `place` tesisin otelini, `ownOnly` yalnızca referans otelinin satırını gösterir; `aliases` satırın başka okumalarda görülen adlarıdır. Belgede yeni bir satır bulunursa referansa elle eklenir.

## Kurallar

- Her test unit'i `initialization` içinde `TDUnitX.RegisterTestFixture` çağırır ve `HVTests.dpr`'ye eklenir.
- Testler canlı veriye yazmaz. Veri değiştiren bir senaryo gerekirse test veritabanı kopyasında, transaction + `ROLLBACK` ile yazılır.
- Test verisinde kullanılan numaralar (CaptionID 99999, 900001 …) tablodaki kayıtlar değildir; gerçek CaptionID / FormID gerektiren yerde tablodaki değer kullanılır ve yanına not düşülür.
- Yeni ekran (form kaydının `Details.screen`'i + `EntityFormID`) ya da yeni entity (`C_ENTITIES` + yordamlar) eklendiğinde sözleşme testleri kendiliğinden kapsar; ayrıca test yazmak gerekmez.
- Yeni sunucu kuralı (yordam) için `Sql\T0nn_<konu>.sql` eklenir: `@Results` tablosu, sonda başarısızlık varsa `THROW 50000`.

## Üretim kodunda yapılan değişiklikler (test edilebilirlik)

- `uApiErrorMapper`: `SplitMessage` unit içi yordamdan `TApiErrorMapper.SplitMessage` (public, static) oldu; davranış aynı.
- `uFormPages`: `TFormPages.Pages` eklendi (listenin kopyası).
- `uEntityRepository`: `BindParams` (artık `TFDParams` alır) ve `RowToJson` public class yordamları oldu; davranış aynı (İ12).

## Sonraki adımlar

- Veri yazan senaryolar (ör. eski `RowVersion` ile güncellemenin 409 dönmesi, RoomPaxes üretimi): test veritabanı kopyasında, transaction + `ROLLBACK` ile.
