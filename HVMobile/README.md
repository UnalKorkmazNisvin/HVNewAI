# HVMobile

HappyVerse mobil istemcisi: Delphi 12 FireMonkey (Android / iOS; Windows'ta deneme için de derlenir).
Arka uç HVApiServer'dır; masaüstü ve web ile aynı uçlar (`auth/*`, `v1/entities/*`). `ClientType` = 3.

> Kod Delphi derleyicisinden geçirilmedi. İlk derlemede çıkan hatayı olduğu gibi iletin.

## İlk açılış

1. IDE'de `HVMobile.dpr`'ı açın; `.dproj` IDE tarafından oluşturulur.
2. Projects penceresinde hedef platformlara **Android 64-bit** (ve gerekirse iOS) ekleyin. Hızlı deneme için
   Windows 64-bit de çalışır.
3. Android: Project > Options > Application > Version Info'da paket adını (`com.nisvin.happyverse` gibi) verin.
4. `AndroidManifest.template.xml` (ilk Android derlemesinde proje klasöründe oluşur) içinde `<application`
   etiketine ekleyin:
   - `android:allowBackup="false"` : şifreli oturum dosyası yedeğe girmesin (Keystore anahtarı zaten yedeklenmez;
     yedekten dönen dosya çözülemez ve yok sayılır).
   - Yalnızca geliştirmede, sunucu HTTPS değilse `android:usesCleartextTraffic="true"`. Android 9+ düz HTTP'yi
     varsayılan olarak engeller; üretimde HTTPS kullanılır ve bu satır kaldırılır.
5. iOS'ta düz HTTP için Version Info'ya `NSAppTransportSecurity` istisnası gerekir (yalnızca geliştirme).

## Sunucu adresi

Giriş ekranındaki **Server settings** ile girilir ve cihazda saklanır.

| Ortam | Adres |
|---|---|
| Android öykünücüsü | `http://10.0.2.2:2301/hv/api/` (varsayılan) |
| Gerçek cihaz (aynı ağ) | `http://<sunucunun IP'si>:2301/hv/api/` |
| Windows deneme | `http://127.0.0.1:2301/hv/api/` (varsayılan) |

Gerçek cihazdan erişim için sunucuda 2301 portuna gelen bağlantıya Windows Firewall'da izin verilmelidir.

## Yapı

```
HVMobile.dpr
Source/Core/uMobileApiClient.pas   HTTP (THTTPClient), oturum, token yenileme, v1 liste
Source/Core/uMobileApiJson.pas     JSON ayrıştırma ve arama (FMX'siz; HVTests dener)
Source/Core/uMobileSettings.pas    settings.json (sunucu adresi, son kullanıcı)
Source/Core/uMobileTokenStore.pas  "Beni hatırla" refresh token'ı (uMobileSecureStore ile)
Source/Core/uMobileSecureStore.pas Android Keystore (AES-256/GCM), iOS Keychain, Windows DPAPI
Source/Core/uMobileLog.pas         logcat / konsol + Logs\mobile-yyyymmdd.log
Source/Core/uMobilePaths.pas       dosya yerleri
Source/Core/uMobileTheme.pas       uDesignTokens (TColor) -> FMX TAlphaColor
Source/Forms/fMobileMain.*         giriş, operasyon listesi, sunucu ayarı (tek form, üç sekme)
```

Masaüstünden paylaşılanlar: `uJsonHelper`, `uDesignTokens` (HVDesktop\Source\Core).

## Davranış

- Ağ çağrıları `TTask` ile arka planda; sonuç `TThread.Queue` ile ana thread'e döner.
- Access token bellekte; süresi dolmadan 30 sn önce ya da 401'de bir kez yenilenir. Refresh token tek kullanımlık
  olduğu için yenileme kilitlidir. Yalnızca sunucunun 401'i oturumu siler; ağ hatası silmez.
- Operasyon listesi: `GetOperationsList` sayfalama almadığı için tümü bir kez çekilir; arama (kod, ad, üst kayıt,
  kullanım; Türkçe İ/ı doğru) cihazda yapılır. Listeyi aşağı çekmek yeniler.
- Refresh token Android'de Keystore anahtarıyla AES-GCM şifreli dosyada, iOS'ta Keychain'de, Windows'ta DPAPI ile
  saklanır. Çözülemeyen kayıt silinir ve giriş ekranı açılır. İlk sürümün düz metin `session.dat` dosyası ilk
  açılışta güvenli depoya taşınıp silinir.
- Listede tür adı ve durum (1 Active, 0 Passive) gösterilir; Category yalnızca araç tiplerinde kullanımın sırası olduğu
  ve kullanım metni ayrıca geldiği için gösterilmez.
- `MustChangePassword` olan kullanıcı mobilde parola değiştiremez; masaüstü ya da web yönlendirmesi gösterilir.

## Bilinen eksikler / sonraki adımlar

- iOS Keychain kodu Mac / iOS derlemesinden geçmedi (yalnızca Android ve Windows denenebilir durumda).
- Arayüz metinleri İngilizce sabit; caption sistemiyle yerelleştirme sonra.
- Anlık bildirim (WebSocket, `realtime/ticket`) ve push bildirim henüz yok.
