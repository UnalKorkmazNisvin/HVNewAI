# HAPPYCORES veritabanı inceleme raporu

Tarih: 25.11.2026 · Kaynak: `HAPPYVERSECORES.sql` (şema script'i, DB adı `HAPPYCORES-LBR`) ve dört envanter CSV'si · Kapsam: yalnızca metadata, veri okunmadı.

## Özet

1. **Kimlik doğrulama güvensiz.** Parolalar düz metin saklanıyor, girilen her parola (hatalı denemeler dahil) log tablosuna yazılıyor ve login sonucu parolayı istemciye geri döndürüyor. Sabit bir yönetici kullanıcı adı için parola kontrolü yapılmadan oturum açılıyor. Web ve mobil geçişinden önce kapatılması gereken tek konu bu.
2. **Veri bütünlüğünü veritabanı korumuyor.** 161 tabloda 0 foreign key, 0 check constraint var; iş anahtarında unique index yalnızca 3 tabloda. Tüm bütünlük stored procedure'lerdeki `COUNT(*)` kontrollerine bağlı ve bunlar `READ UNCOMMITTED` altında çalışıyor.
3. **İş mantığının tamamı veritabanında.** 134 stored procedure var, en büyüğü 130 KB. Tek procedure içinde 256'ya kadar `@Request` dalı bulunuyor. Yeni sistemde API katmanına taşınacak asıl yük burada.
4. **Veritabanının yaklaşık %70'i log ve history.** 1.440 MB'ın 499 MB'ı temporal history, 507 MB'ı üç log tablosu.
5. **Rezervasyon, kontrat ve fiyat bu veritabanında değil.** Procedure'ler `HAPPYCONTRACTS` ve `HAPPYBOOKS` veritabanlarına gidiyor. Çakışan rezervasyon, kontenjan ve kur incelemesi için o iki veritabanının da aynı şekilde çıkarılması gerekiyor.

## 1. Envanter

| Öğe | Sayı |
|---|---|
| Tablo | 161 (100 ana, 61 temporal history) |
| Kolon | 4.152 |
| Index | 217 (126 clustered, 91 nonclustered) |
| Stored procedure / function / view | 134 / 3 / 4 |
| DDL trigger | 1 (`ddlDatabaseLogger`) |
| Sequence | 54 |
| Schema | 9 |
| Toplam boyut / satır | 1.440 MB / 1,87 milyon |
| Boş tablo | 59 |

Schema bazında dağılım:

| Schema | Tablo | Satır | MB |
|---|---|---|---|
| tscommon | 53 | 1.169.868 | 724,0 |
| tssystem | 32 | 316.415 | 451,3 |
| system | 10 | 27.319 | 171,6 |
| dbo | 6 | 19.250 | 65,5 |
| excursion | 19 | 300.113 | 16,3 |
| operation | 24 | 34.518 | 9,8 |
| extranet | 13 | 261 | 1,4 |
| common | 4 | 0 | 0,0 |

Veritabanı ayarları: compatibility level 150 (SQL Server 2022'de 160 kullanılabilir), `READ_COMMITTED_SNAPSHOT OFF`, `QUERY_STORE OFF`, recovery `SIMPLE`.

## 2. Yapısal bulgular

### 2.1 Bütünlük

- **Foreign key yok.** Script'te tek bir `FOREIGN KEY` geçmiyor. Sonu `ID` ile biten 557 kolonun 294'ünün default değeri `0`; yani "ilişki yok" bilgisi `NULL` yerine `0` ile tutuluyor. Bu haliyle FK eklenemez; önce `0` değerlerinin `NULL`'a çevrilmesi gerekir.
- **Check constraint yok.** `DateFrom <= DateTo`, oran aralığı, durum kodu gibi kurallar yalnızca procedure içinde.
- **İş anahtarı unique değil.** PK dışında unique index yalnızca `tscommon.Compania`, `extranet.BookingAck` ve `extranet.Notification` tablolarında var. Otel kodu, Giata kodu, oda kodu gibi alanların tekilliği `tspCrudHotels` içinde `SELECT COUNT(*)` ile kontrol ediliyor; `READ UNCOMMITTED` altında iki eşzamanlı kayıt aynı kodu alabilir.
- **PK'siz 16 ana tablo** (history hariç): `dbo.Rooms`, `dbo.Hotels`, `dbo.HotelUsers`, `dbo.HotelOpMail`, `dbo.HotelOpMailx`, `dbo.CommonRoomCodes`, `tscommon.RoomCodeOld`, `tscommon.OperatorLabels`, `system.ErrorLogs`, `tssystem.CoreLoger` ve altı `_Bak_` tablosu.
- **Heap 18 ana tablo.** En büyükleri `system.DatabaseLogs` (168,7 MB) ve `tssystem.DatabaseLoger` (119,5 MB).

### 2.2 Tekrarlar ve kalıntılar

- **Aynı isimli tablolar farklı schema'larda:** `Rooms` ve `Hotels` (`dbo`, `tscommon`), `Captions` (`system`, `tssystem`), `Persons` (`common`, `operation`), `Parameters` (`system`, `operation`, `tssystem`).
- **Kopya tablolar:** `tscommon.Hotelsx`, `tscommon.RoomsOrg`, `tscommon.OTBSejourRoomTypesex` ve altı `_Bak_2026…` tablosu. `tscommon.Rooms` 6.389 satırken `RoomsOrg` 13.180, `dbo.Rooms` 13.199 satır.
- **59 boş tablo.** `common` schema'sının tamamı boş.
- **Paralel schema'lar:** `system` ve `tssystem`, `common` ve `tscommon` aynı işi iki kez yapıyor. `system.CoreProcedures`, `system.CoreProceduresNew` ve `tssystem.tspCoreProcedures` neredeyse aynı metin; `CrudCompany` ile `tspCrudCompany` de öyle.
- **Adlandırma tutarsız:** aktiflik bayrağı 37 tabloda `IsActive`, 28 tabloda `Active`; tipi 57 tabloda `tinyint`, 8 tabloda `bit`.

### 2.3 Veri tipleri

- 4.152 kolonun 893'ü nullable. `DateFrom` / `DateTo` kolonlarının 40'ından 26'sı nullable.
- `datetime` (179 kolon) ile `datetime2` (270 kolon) karışık kullanılıyor; `UserDate` her tabloda `datetime`.
- Saat bilgisi üç farklı biçimde: `excursion.PickUpTimes.Time` `datetime`, `operation.Flights.TakeOff` / `Landing` `varchar(5)`, extranet tablolarında `datetime2`.
- Tutar ve oran kolonlarında altı farklı ölçek var: `numeric(15,2)`, `(18,2)`, `(12,2)`, `(18,3)`, `(18,4)`, `(15,3)`.
- `float` yalnızca `dbo.CommonRoomCodes` tablosunda (Excel import kalıntısı).
- `tscommon.RoomPaxes` çocuk yaş kademelerini `Child1From … Child5Disc` olarak 15 tekrarlı kolonda tutuyor; `ChildNFrom` `smallint`, `ChildNTo` `numeric(6,2)`.
- Dosyalar veritabanında: `HotelFiles`, `OperatorFiles`, `RoomFiles` tablolarında `varbinary(max)` (şu an boş).
- JSON, `varchar(480)` / `varchar(8000)` kolonlarda saklanıyor (`Details`, `Mappings`); 77 procedure JSON fonksiyonu kullanıyor.

### 2.4 Index

- **Index'siz ilişki kolonu:** `ID` ile biten ve hiçbir index'in ilk kolonu olmayan 329 kolon var. Satır sayısı yüksek olanlar: `excursion.TSMappings.MainID` / `MappingID` (211.942), `tssystem.UserActions.LoginID` (118.287), `excursion.HotelPickUps.ExcursionID` / `HotelID` (83.986), `tscommon.ExcursionPickUp.ExcursionID` / `ProductID` (83.986).
- **Çakışan index'ler:**
  - `tscommon.Rooms`: `Rooms_IsActive`, `Rooms_Idx101`, `Rooms_101` ve adsız index'in dördü de `IsActive` ile başlıyor; tabloda toplam 11 nonclustered index var.
  - `tssystem.System`: `System_Idx103` ve `System_Idx105` aynı anahtar.
  - `tssystem.Captions`: `Captions_111` ve `Captions_Idx301` aynı anahtar.
  - `tscommon.MappsRoom_OperatorID`, PK'nin ilk kolonuyla aynı.
- **Düşük seçicilikli tek kolon index'ler:** `IsActive`, `Status`, `Active` üzerinde 8 ayrı index.
- **Adı düzeltilmemiş üç index:** `<Name of Missing Index, sysname,>` adıyla `operation.RouteHotels`, `tscommon.Rooms` ve `tssystem.Geographics` üzerinde (SSMS missing index şablonu olduğu gibi çalıştırılmış).
- **Geniş anahtarlı index'ler:** `RouteHotels_Main` 9 anahtar kolon, `Captions_Idx101` 9 anahtar kolon.

### 2.5 Boyut

| Tablo | Satır | MB |
|---|---|---|
| tscommon.RoomsHistory | 190.168 | 341,0 |
| tssystem.UserActions | 118.287 | 218,8 |
| system.DatabaseLogs | 24.922 | 168,7 |
| tssystem.DatabaseLoger | 6.668 | 119,5 |
| tscommon.Rooms | 6.389 | 89,0 |

`tscommon.Rooms` 6.389 satır için 89 MB, yani satır başına yaklaşık 14 KB; history'si 30 kat satır tutuyor. 61 history tablosunda retention tanımlı olup olmadığı script'ten görülmüyor.

## 3. Veritabanındaki iş mantığı

### 3.1 Güvenlik (kritik)

`tssystem.tspUsersLogins` ve `system.UsersLogins` üzerinden:

- `tssystem.Users.Password` `nvarchar(240)` ve login'de `[Password] = @pvcPassword` ile karşılaştırılıyor; procedure'lerde hash fonksiyonu kullanımı yok.
- Girilen parola her denemede `tssystem.UsersLogins.LoginPassword` kolonuna yazılıyor (5.713 satır). Hatalı denemeler de dahil.
- Başarılı login sonucu `UserPassword` kolonuyla parolayı istemciye geri gönderiyor.
- `Users`, `operation.Persons` ve `common.Persons` temporal olduğundan eski parolalar `…History` tablolarında da duruyor.
- `@pvcUserName = 'happyverse.admin'` geldiğinde istek `AdminLogin` dalına yönleniyor ve bu dalda parola karşılaştırması yapılmadan token üretiliyor.
- Procedure içinde sabit bir token değeriyle karşılaştırma var.
- `extranet.UserExt.TotpSecret` `varchar(200)`; şifreli olup olmadığı şemadan anlaşılmıyor.

### 3.2 Mimari kalıp

- Her procedure `@Request` parametresiyle çok amaçlı çalışıyor: `tspGetCapLabels` 256, `tspGetLabelSets` 233, `tspGetCommons` 50, `tspGetGeographics` 31 farklı dal içeriyor. Tek plan cache girdisi tüm dallar için kullanılıyor.
- En büyük procedure'ler: `dbo.tspTRestTours` 130 KB, `tscommon.tspCrudRooms` 118 KB, `tssystem.tspGetCapLabels` 60 KB, `tscommon.tspSetRoomPaxes` 55 KB.
- 134 procedure'ün 120'den fazlası `SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED` ile başlıyor; yazma yapan `Crud` procedure'leri de dahil. 19 procedure ayrıca `NOLOCK` kullanıyor.
- 68 procedure transaction açıyor, hiçbiri `XACT_ABORT ON` kullanmıyor.
- Hata yönetimi tutarlı: 128 procedure'de `TRY…CATCH` ve merkezi `ErrorLoger` var.
- Cursor, dinamik SQL (`EXEC(@sql)`, `sp_executesql`) ve `xp_cmdshell` yok.
- Sonuçlar procedure içinde string birleştirme ve `FOR JSON` ile JSON olarak üretiliyor; sunum biçimi veritabanında.
- `system.CoreProcedures` kolon metadata'sından Delphi tipleri ve procedure metni üreten bir kod üretici.
- Sabit ID'ler kod içinde: `ContractID = 102506`, `OperatorID = 1127`, `CategoryID = 100571`, `UserType = 1031` gibi.

### 3.3 Veritabanları arası bağımlılık

- `[HAPPYCONTRACTS].[tscontract].…` 68, `[HAPPYBOOKS].[books].…` 39 yerde üç parçalı adla çağrılıyor.
- Procedure'ler kendi veritabanını da `[HAPPYCORES].…` olarak sabit adla çağırıyor (250'den fazla yerde). Script'in alındığı veritabanının adı `HAPPYCORES-LBR`; bu kopyada o sorgular başka bir veritabanını okur.
- `ddlDatabaseLogger` her DDL işlemini XML ile `system.DatabaseLogs` tablosuna yazıyor.

### 3.4 Kimlik üretimi

54 sequence, 27 identity kolon ve iki procedure'de (`tspCrudRooms`, `tspTRestTours`) `MAX(...) + 1` birlikte kullanılıyor. `MAX + 1`, `READ UNCOMMITTED` altında aynı numarayı iki kez üretebilir.

## 4. Sektörel doğruluk

Bu veritabanı ana veri tutuyor: otel, oda, pax kombinasyonu, operatör eşleştirme, tur, transfer rotası, kullanıcı. Bulabildiklerim:

- **Tarih aralığı:** `DateFrom` / `DateTo` `date` tipinde, bu doğru. Ancak `tssystem.TaxRates` üzerinde PK dışında index yok ve `CrudTaxRates` içinde aynı ürün ve vergi tipi için çakışan dönem kontrolü görmedim; aynı tarihe iki KDV oranı tanımlanabilir.
- **Oda kodu geçmişi:** `tscommon.RoomCodeOld` (`OldCode`, `ValidUntil`) ile eski kod dönüşümü tutuluyor; tablo PK'siz ve heap.
- **Para birimi:** `tscommon.Compania` para birimlerini `int` ID olarak (`LocalCurrency`, `FirstCurrency`…), `tscommon.MappsRoom` ise `varchar(3)` kod olarak (`Currency`, `ContractCurrency`) tutuyor. Bu veritabanında kur tablosu yok.
- **Pax ve çocuk yaşı:** yaş kademesi doğrulaması `tspCrudRooms` içinde JSON üzerinden yapılıyor; tabloda kısıt yok.
- **Kampanya tarihi:** `vw_TodayDiscounts` ve `sp_CheckCampaignStatus` satış tarihini `BETWEEN SalesFrom AND SalesTo` ile kontrol ediyor ve tek kontrata sabitlenmiş.

Çakışan rezervasyon, kontenjan düşme, gecelik fiyat ve kur çevirimi `HAPPYBOOKS` ve `HAPPYCONTRACTS` içinde; bu dosyalardan incelenemedi.

## 5. İş yükü

İncelenemedi. Query Store kapalı. Index kullanım sayaçları 217 index'in yalnızca 24'ünde dolu ve hepsi tek scan gösteriyor; çıktı yeni başlatılmış bir instance'tan ya da kullanılmayan bir kopyadan alınmış. Kullanılmayan index kararı bu veriyle verilemez.

Üretim veritabanında çalıştırılacaklar:

```sql
ALTER DATABASE CURRENT SET QUERY_STORE = ON (OPERATION_MODE = READ_WRITE, QUERY_CAPTURE_MODE = AUTO);

-- En az bir hafta sonra: en pahalı sorgular
SELECT TOP (30)
       OBJECT_SCHEMA_NAME(q.object_id) + '.' + OBJECT_NAME(q.object_id) AS ObjectName,
       SUM(rs.count_executions) AS Executions,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000.0 AS bigint) AS TotalMs,
       CAST(SUM(rs.avg_logical_io_reads * rs.count_executions) AS bigint) AS TotalReads,
       MIN(qt.query_sql_text) AS SampleText
FROM sys.query_store_query q
JOIN sys.query_store_query_text qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan p ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats rs ON rs.plan_id = p.plan_id
GROUP BY q.object_id, q.query_hash
ORDER BY TotalMs DESC;
```

## 6. Öneriler

### Hemen (mevcut sistemde)

1. Parolaları hash'e çevirin (uygulama katmanında Argon2id ya da PBKDF2), `UsersLogins.LoginPassword` kolonunu boşaltıp kaldırın, login sonucundan `UserPassword` alanını çıkarın, history tablolarındaki eski parolaları temizleyin.
2. `AdminLogin` dalını ve sabit token karşılaştırmasını kaldırın; mevcut tüm parolaları ve token'ları yenileyin.
3. Query Store'u açın, üretimden index kullanım çıktısını yeniden alın.
4. Log tablolarına retention koyun: `UserActions`, `DatabaseLogs`, `DatabaseLoger`. Temporal tablolara `HISTORY_RETENTION_PERIOD` tanımlayın.

### Yeni sistem için hedef şema

1. `0` yerine `NULL`, ardından gerçek foreign key'ler ve iş anahtarlarında unique index (otel kodu, Giata kodu, otel + oda kodu, operatör + eşleştirme kodu).
2. Tarih aralıklarına check constraint; dönemli tablolarda (vergi oranı, sezon, fiyat) çakışmayı engelleyen kontrol.
3. `READ_COMMITTED_SNAPSHOT ON` ve procedure'lerden `READ UNCOMMITTED` / `NOLOCK` kaldırma. Bu, okuma tutarlılığını kilitlenme olmadan sağlar.
4. Tek schema seti: `system` / `tssystem` ve `common` / `tscommon` birleştirilir; `dbo` altındaki kopyalar, `x` / `Org` / `_Bak_` tabloları ve 59 boş tablo taşınmaz.
5. `@Request` dallı procedure'ler işlem başına ayrı uç noktaya bölünür. İş kuralları (kod tekilliği, pax doğrulama, kontrat varken pasife alma) API katmanına; JSON biçimlendirme veritabanından çıkar.
6. Tek tip sözlük: `IsActive bit`, `datetime2(3)`, saat için `time`, tutar için tek ölçek, para birimi için tek temsil.
7. `RoomPaxes` çocuk kademeleri ayrı satırlara (`RoomPaxChildTier`) taşınır.
8. Veritabanı adları kod içinde sabit olmaz; çok kiracılı kurulumda `HAPPYCORES-LBR` gibi kopyalar bu yüzden yanlış veritabanını okuyor.

### Taşıma sırası önerisi

Kimlik doğrulama → ana veri (otel, oda, operatör, coğrafya) → eşleştirmeler → tur ve transfer → kontrat ve rezervasyon (diğer iki veritabanı incelendikten sonra).

## 7. Eksik kalanlar

- `HAPPYCONTRACTS` ve `HAPPYBOOKS` için aynı script ve CSV'ler.
- Üretimden Query Store ve index kullanım verisi.
- Foreign key CSV'si gelmedi; script'te FK olmadığı için sonucu değiştirmiyor.
- Delphi tarafında bu procedure'lerin nasıl çağrıldığı (hangi `@Request` değerleri canlıda kullanılıyor); ölü dalları ayıklamak için kaynak kod gerekli.
