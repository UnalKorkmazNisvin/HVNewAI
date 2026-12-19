# Eski canlı sistem için güvenlik yaması

Yeni sistem (HVApiServer, `auth` şeması, PBKDF2) bu betiklere ihtiyaç duymaz. Bunlar eski masaüstü
programının kullandığı login yordamı içindir ve yeni sistemin geçişlerinden (`HVApiServer/Sql`) ayrı tutulur.

| Betik | Ne yapar | Geri alınır mı |
|---|---|---|
| `L001_userlogin_hardening.sql` | Login yordamında parolasız yönetici girişini kaldırır, parolanın günlüğe yazılmasını ve istemciye geri dönmesini durdurur | Evet (eski metin yeniden uygulanarak) |
| `L002_loginpassword_cleanup.sql` | Günlükte birikmiş eski parolaları siler | Hayır, önce yedek alın |

Sıra: önce HAPPYCORES kopyasında (`[system].[UserLogin]`), eski program o veritabanına bağlanıp denenir;
sonra canlıda. Canlıdaki yordam metni L001'deki eski metinle karşılaştırılmadan uygulanmaz.

## Uygulamadan önce bilinmesi gerekenler

- `happyverse.admin` ile giriş artık `[tssystem].[Users]` içindeki gerçek kayıt ve parolayla olur. Bu kayıt
  yoksa önce oluşturulmalı, yoksa bu adla giriş yapılamaz.
- Login sonucundaki `UserPassword` kolonu boş döner. Eski program bu değeri sonraki çağrılarda
  kullanıyorsa (ör. oturum yenileme), o akış bozulur; deneme ortamında doğrulayın.
- Parolanın istemcide tuzsuz MD5 ile gönderilip olduğu gibi karşılaştırılması kalır; bu, eski programın
  değişmesini gerektirir.
- `Users` / `UsersHistory` içindeki eski parola değerleri bu yamanın kapsamında değildir.
- 06.12 raporu canlıdaki yordamda sabit bir token ile karşılaştırma olduğunu söylüyor; HAPPYCORES
  kopyasında bu yok. Canlı metin farklıysa L001 o farka göre uyarlanmadan uygulanmaz.
