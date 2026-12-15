# HVTests – HappyVerse test altyapısı

DUnitX konsol projesi (Delphi 13, Win64/Win32) ve SQL kabul testleri. Kapsam şimdilik HAPPYCORES ve yeni sistemin (HVApiServer, HVDesktop, HVMcpServer) çekirdek katmanlarıdır.

## Klasörler

| Yol | İçerik |
|---|---|
| `HVTests.dpr / .dproj` | Test projesi. Üretim unit'leri `..\HVApiServer`, `..\HVDesktop`, `..\HVMcpServer` altından `in` yoluyla alınır; kopya yoktur. |
| `Source\Api` | Sunucu: `uApiCrypto`, `uApiPassword`, `uApiJwt`, `uApiErrorMapper`; AI asistanı: `uAiClaude`, `uAiTools`, `uAiRateLimiter`, `uAiKnowledge`; MCP: `uMcpSqlGuard` |
| `Source\Desktop` | İstemci: `uUserGrants`, `uLabelSets`, `uJsonHelper` |
| `Source\Contracts` | Katmanlar arası sözleşme: form kayıtlarının ekranı (`Details.screen`, `075`) ↔ `[system].[EntityFormID]`, ekran tanımlarının yordam → sunucu JSON'u → masaüstü yolu (`TestScreenDefsContract`), entity ↔ yordam imzaları (veritabanlı, `Integration`) |
| `Sql` | T-SQL kabul testleri (`T001_core_rules.sql`, `T002_ai_assistant_tools.sql`); salt okunur |
| `RunTests.bat` | Derle + çalıştır + (isteğe bağlı) SQL testleri |

## Çalıştırma

IDE: `HVTests.dproj` açılır, F9. Konsol çıktısında başarısız test kırmızı görünür.

Komut satırı:

```bat
RunTests.bat
RunTests.bat --exclude:Integration
```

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

## Kurallar

- Her test unit'i `initialization` içinde `TDUnitX.RegisterTestFixture` çağırır ve `HVTests.dpr`'ye eklenir.
- Testler canlı veriye yazmaz. Veri değiştiren bir senaryo gerekirse test veritabanı kopyasında, transaction + `ROLLBACK` ile yazılır.
- Test verisinde kullanılan numaralar (CaptionID 99999, 900001 …) tablodaki kayıtlar değildir; gerçek CaptionID / FormID gerektiren yerde tablodaki değer kullanılır ve yanına not düşülür.
- Yeni ekran (form kaydının `Details.screen`'i + `EntityFormID`) ya da yeni entity (`C_ENTITIES` + yordamlar) eklendiğinde sözleşme testleri kendiliğinden kapsar; ayrıca test yazmak gerekmez.
- Yeni sunucu kuralı (yordam) için `Sql\T0nn_<konu>.sql` eklenir: `@Results` tablosu, sonda başarısızlık varsa `THROW 50000`.

## Üretim kodunda yapılan değişiklikler (test edilebilirlik)

- `uApiErrorMapper`: `SplitMessage` unit içi yordamdan `TApiErrorMapper.SplitMessage` (public, static) oldu; davranış aynı.
- `uFormPages`: `TFormPages.Pages` eklendi (listenin kopyası).

## Sonraki adımlar

- `uEntityRepository.BindParams` / `RowToJson` için FireDAC `TFDMemTable` ile birim testi (JSON → parametre tipleri, tarih biçimi).
- RoomPaxes kuralları ve Workspace yordamları için `T003`, `T004` (test veritabanında, `ROLLBACK` ile).
- Mass assignment denetimi: her `Crud…` yordamının istemciden doldurulabilen parametre listesinin onaylı bir listeyle karşılaştırılması.
