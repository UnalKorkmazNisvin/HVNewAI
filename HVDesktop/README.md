# HVDesktop

HappyVerse masaüstü istemcisi (Delphi 12, VCL). Şimdilik iki form içerir: oturum açma ve ana form.
`HVApiServer` üzerindeki kimlik doğrulama uçlarını kullanır.

> Kod Delphi derleyicisinden geçirilmedi; DFM dosyaları elle yazıldı. İlk açılışta hata çıkarsa mesajı iletin.

## Derleme

1. `HVDesktop.dpr` dosyasını IDE'de açın; `.dproj` dosyasını IDE oluşturur.
2. **Project > Options > Application > Appearance** altında `Windows11 Modern Light` stilini işaretleyin.
   İşaretlenmezse uygulama Windows'un varsayılan görünümüyle açılır.
3. Üçüncü parti bileşen gerekmez (HTTP için `System.Net.HttpClient`, JSON için `System.JSON`).

## Tasarım

WinUI 3 temel alındı: Windows 11 VCL stili, Segoe UI Variable yazı tipi (Windows 10'da Segoe UI),
8 px'lik aralık düzeni, 32 px düğme yüksekliği, hata için InfoBar benzeri panel, bekleme için
`TActivityIndicator` (ProgressRing karşılığı), solda gezinme paneli.

## Davranış

- Parola hash'lenmeden, yalnızca login isteğinin gövdesinde gönderilir; diskte ya da bellekte tutulmaz.
  Üretimde sunucu adresi `https://` olmalıdır.
- "Oturumu açık tut" işaretlenirse refresh token Windows DPAPI ile geçerli kullanıcıya özel şifrelenip
  `%AppData%\HappyVerse\Desktop\session.dat` dosyasına yazılır; sonraki açılışta giriş formu atlanır.
- Sunucu parolanın değiştirilmesini istiyorsa (`MustChangePassword`) girişten hemen sonra parola değiştirme penceresi
  (`fChangePassword`) açılır; saklanan oturum sürdürülürken de aynısı olur. Parola değişmeden ana form açılmaz, `Sign out`
  giriş formuna döner. Değişince yeni parolayla kendiliğinden yeniden oturum açılır. Sunucu tarafı ve geçiş sırası:
  `HVApiServer\README.md`, "Parolasını değiştirmesi gereken kullanıcı".
- Access token süresi dolmak üzereyken ya da sunucu 401 döndüğünde istemci oturumu kendisi yeniler.
- İstekler arka planda yapılır; arayüz donmaz.
- Log: `%AppData%\HappyVerse\Desktop\Logs`. Parola ve token loglanmaz.

## Klavye kısayolları

Ortak set (İ8, `Source\Core\uShortcuts.pas`). Kısayol, odaktaki alanın bulunduğu ekranda çalışır; gömülü bir listede
F5 o listeyi yeniler. Ekran o komutu bağlamamışsa ya da düğme kapalıysa bir şey olmaz.

| Tuş | Komut | Nerede |
|---|---|---|
| Ctrl+N | Yeni kayıt | Liste ekranları, kayıt formları |
| Ctrl+S | Kaydet | Kayıt formları |
| Ctrl+F | Arama kutusuna git | Liste ekranları; liste dışında üst şeritteki arama |
| F5 | Yenile | Liste ekranları |
| Ctrl+K | Komut paleti: açılabilen formlar, yazdıkça süzülür, Enter açar | Ana form (açık modal pencere yokken) |
| Esc | Kapat / vazgeç | Modal pencereler (Cancel düğmesi) |

Yeni bir ekranda: `TShortcuts.Bind(Self, scNew, btnNew);` (scSave, scSearch, scRefresh aynı biçimde).

## Ana formdaki "Oturum" sayfası

API'yi denemek içindir: `auth/me`, `auth/refresh`, `health`, `auth/logout-all` çağrıları ve yanıtları.
