# HappyVerse for Travel - Masaüstü Uygulaması Kullanım Kılavuzu

## 1. Bu kılavuz hakkında

Bu kılavuz, HappyVerse for Travel yeni nesil **masaüstü uygulamasının** bugün kullanılabilen bölümlerini anlatır. Kılavuz son kullanıcı içindir: ekranların ne işe yaradığını, nasıl kayıt girileceğini ve karşılaşılabilecek uyarıları açıklar.

Kapsam:

- Oturum açma, kendi profilini düzenleme, ana menü ve modül ekranları.
- **Çalışma Alanı (Workspace):** rehber, mesajlaşma, bildirimler, takvim, görevler, notlar ve tanımları.
- **Tanımlamalar (Definitions):** sistem tanımları (yönetici), ortak tanımlar, tur operatörleri, oteller (odalar, oda kombinasyonları, eşleştirmeler, notlar, dosyalar), turlar ve tur operasyon tanımları (tur detayları, alış zamanları, satış parametreleri, rehber otelleri, kokteyl saatleri), transfer şirketleri, personeli, araçları ve rota / bölge ayarları, uçuş şirketleri ve uçuş kodları.
- **Yapay zekâ asistanı.**

Kontrat, fiyat, kontenjan, rezervasyon, operasyon planlama, back office ve online bölümleri henüz geliştirilmektedir; bu kılavuzda yer almaz. Bu modüller menüde görünse de ekranları açıldığında "henüz hazır değil" bilgisi gösterilir. Web ve mobil uygulama da bu sürümde yoktur.

> Not: Ekran adları kılavuzda Türkçe arayüzde göründüğü gibi yazılmıştır; parantez içinde İngilizce adı verilmiştir. Arayüz 16 dilde kullanılabilir; dil değiştirildiğinde menü ve ekran metinleri seçilen dilde görünür. Bazı alan etiketleri henüz çevrilmediği için İngilizce görünebilir.

## 2. Başlarken

### 2.1 Oturum açma

Program açıldığında **Oturum aç** ekranı gelir.

| Alan | Açıklama |
|---|---|
| Kullanıcı adı | Size verilen HappyVerse kullanıcı adı. |
| Parola | Kullanıcı parolanız. Büyük / küçük harf duyarlıdır. |
| Sunucu adresi | HappyVerse sunucusunun adresi, ör. http://sunucu:2301/hv/api/. Bilgi işlem biriminizden alınır; ilk girişten sonra hatırlanır. |
| Oturumu açık tut | İşaretlenirse program bir sonraki açılışta parola sormadan oturumunuzu sürdürür. Ortak kullanılan bilgisayarlarda işaretlemeyin. |

Bilgileri girip **Oturum aç** düğmesine basın. Boş alan bırakılırsa ekranın altında hangi alanın eksik olduğu yazar.

#### Hatalı giriş ve hesap kilidi

- Kullanıcı adı ya da parola yanlışsa "Invalid user name or password" (geçersiz kullanıcı adı veya parola) uyarısı gelir. Güvenlik nedeniyle hangisinin yanlış olduğu söylenmez.
- Art arda çok sayıda hatalı denemede hesap geçici olarak kilitlenir (varsayılan: 10 hatalı denemede 15 dakika; sistem yöneticisi bu değerleri değiştirebilir). Kilit süresi dolunca yeniden deneyebilirsiniz ya da yöneticinize başvurabilirsiniz.

#### Oturum süresi

Program oturumunuzu arka planda kendiliğinden yeniler; çalışırken yeniden giriş yapmanız gerekmez. Parolanız değiştirildiğinde ya da yönetici oturumunuzu kapattığında giriş ekranı yeniden açılır.

### 2.2 Kendi profiliniz

Başlık çubuğunun sağındaki **adınıza ve simgenize** tıklayın. Profil penceresinde:

- **Dil:** arayüz dilini seçin. Kaydettiğinizde menü ve ekranlar yeni dille yeniden kurulur; açık modül kapanır.
- **Simge:** adınızın yanında görünen simgeyi seçin (aramalı liste).
- **Parola değişikliği:** mevcut parola, yeni parola ve yeni parolanın tekrarı. Parola alanlarını boş bırakırsanız parolanız değişmez.

> Not: Parolanızı değiştirdiğinizde güvenlik için bütün oturumlarınız (diğer bilgisayarlardakiler de) kapanır ve yeni parolanızla yeniden giriş yapmanız istenir.

### 2.3 Oturumu kapatma ve programdan çıkış

- **Oturumu kapat (Sign out):** yan menünün en altındadır. Program açık kalır, giriş ekranı gelir.
- **Çıkış (Exit),** pencerenin X düğmesi ya da Alt+F4 programı kapatır; önce onay sorulur. Sunucudan yanıt beklenirken program kapanmaz, işlemin bitmesini bekleyin.

## 3. Ekran düzeni

### 3.1 Başlık çubuğu

Pencerenin en üstündeki şeritte soldan sağa şunlar bulunur:

- **Menü düğmesi:** yan menüyü daraltır ya da genişletir.
- **Yol:** bulunduğunuz yer, ör. "Kontratlar > Otel > Kontrat Girişi". Ana modülü olmayan sayfalarda ürün adıyla başlar, ör. "HappyVerse > Ana Sayfa".
- **Arama kutusu:** yazdıkça yan menüyü süzer; aradığınız ekranı adıyla bulmanın en hızlı yoludur. Bir modülün Dashboard sayfası açıkken kartları da süzer. Başka sayfaya geçince temizlenir.
- **Mesaj göstergesi:** okunmamış mesaj sayınızı gösterir (99 üstü "99+"). Tıklayınca okunmamış mesajı olan konuşma ekranı açılır.
- **Bildirim zili:** okunmamış bildirim sayısı. Tıklayınca Bildirim Merkezi açılır. Bildirim Merkezi'ni açma yetkiniz yoksa zil görünmez.
- **Kullanıcı alanı:** adınız ve simgeniz; tıklayınca profiliniz açılır (2.2).

### 3.2 Ana menü

Soldaki menüde ana modüller yer alır: **Kontratlar, Operasyon, Back Office, Tanımlamalar** ve **Çalışma Alanı**. Ana modüle tıklayınca altındaki alt modüller açılır; aynı anda yalnızca bir grup açık kalır. Alt modüle tıklayınca o modülün ekranı sağ tarafta açılır ve yan menü daralarak yalnızca simgeleri gösterir.

Modüllerin altında **Diğer İşlemler** grubu vardır:

- **Ana Sayfa (Home):** hoş geldiniz ekranı.
- **Oturum (Session):** kullanıcı, dil, sunucu ve bilgisayar adı gibi oturum bilgileri; destek isterken işe yarar.
- **Simgeler / Font icons:** sistemdeki simgelerin listesi (çoğunlukla yöneticiler için).

### 3.3 Modül ekranı ve dashboard

Modülün **Dashboard** sayfası modüldeki ekranları kartlar hâlinde gösterir; her kartta ekranın simgesi ve adı, kayıt varsa sağında sayısı yazar (kayıt yoksa sayı yazılmaz). Karta tıklamak ilgili ekranı açar. Kontratlar > Otel modülünde yalnızca Kontrat Girişi, Kontrat Monitörü, Kontenjan Yönetimi, Kontrat Raporları ve EDF & Giata Control kartları görünür; Odalar, Periyotlar, Fiyatlar, Aksiyonlar ve Özel Fiyatlar kontrat ekranının sekmeleridir, kartları arama kutusuna adları yazılınca çıkar (Kontrat Girişi ve Kontrat Monitörü'ne yetkiniz yok ama bu sekmelerden birine varsa onun kartı hep görünür). Birden çok grubu olan modüllerde (ör. Ortak Tanımlar: Coğrafi, Finansal…) kartlar form kayıtlarındaki grup başlıklarıyla ayrılır. Arama yapınca kartı kalmayan başlık gizlenir. Çalışma Alanı'nda sayılar size göredir (ör. size atanmış işler) ve yeni bildirim geldikçe güncellenir.

Modülün izleme ekranı varsa (adında Monitor ya da Dashboard geçen ekran, ör. Contract Monitor) ve açma yetkiniz varsa modül doğrudan bu ekranla (birden çoksa menüde önce gelenle), yoksa Dashboard sayfasıyla açılır; tek ekranlı modül o ekranla açılır.

Açık ekranın üstündeki **Geri (Back)** düğmesi modülün Dashboard sayfasına döner; diğer ekranlara oradaki kartlardan geçilir. Tanım listelerinde ve FactSheet ekranında kaydedilmemiş değişiklik varsa dönmeden önce sorulur.

### 3.4 Yetkiler: neden bazı öğeler soluk?

- Açma yetkiniz olmayan ekranlar menüde ve kartlarda **soluk** görünür ve tıklanmaz; kartın sağında kilit simgesi durur. Yetkisiz ekranlar gizlenmez; böylece hangi ekrana yetki istemeniz gerektiğini görebilirsiniz (Kontratlar > Otel'de sekme olan ekranların kartları için 3.3'e bakın).
- Bir ekranı açabildiğiniz hâlde düğmeler (Yeni, Kaydet, Sil) kapalıysa o ekranda yalnızca okuma yetkiniz vardır.
- Henüz geliştirilmemiş ekranlar menüde görünür ama "This form is not available yet." (bu form henüz hazır değil) yazısıyla açılır.

Yetki seviyeleri büyükten küçüğe: **Admin, Supervisor, Delete (silme), Update (güncelleme), Create (ekleme), Read (okuma).** Üst seviye alttakileri kapsar. Yetkiler sistem yöneticisi tarafından profil ya da kullanıcı bazında verilir (bkz. 6.1).

### 3.5 Yapay zekâ asistanı (Assistant)

Yan menüde modüllerin altındaki **Assistant (Asistan)** öğesi, programla ilgili sorularınızı yanıtlayan yapay zekâ asistanını açar. Bütün kullanıcılara açıktır.

- **"Nasıl yaparım" soruları:** ör. "Otel nasıl tanımlanır?", "Oda kombinasyonları nasıl üretilir?". Asistan bu kılavuzdaki bilgilerle yanıt verir.
- **Veri soruları:** ör. "Side'deki 4 yıldızlı oteller", "Almanya'daki aktif tur operatörleri". Asistan yalnızca sizin görme yetkinizin olduğu kayıtları gösterir, en çok 50 satır listeler ve kayıtları değiştirmez.
- Soruyu alttaki kutuya yazıp **Enter**'a ya da **Ask** düğmesine basın. Kutunun üstündeki örnek sorulara tıklayarak da sorabilirsiniz.
- Sorular ve yanıtlar yalnızca o oturumda ekranda kalır. Her soru ayrı yanıtlanır; önceki soruya atıf yapmak yerine sorunuzu tam yazın.
- Yanıt yarım kalırsa ya da "daha dar bir soru sorun" uyarısı gelirse soruyu daraltın (ör. bölge ya da yıldız ekleyin). Kısa sürede çok soru sorarsanız bir dakika beklemeniz istenir.

> Not: Asistanın yanıtları hatalı olabilir. Önemli bilgileri ilgili ekrandan kontrol edin. Asistana yolcu adı, pasaport, telefon gibi kişisel veri yazmayın.

## 4. Ortak çalışma şekli

Tanım ekranlarının çoğu aynı düzendedir: bir **liste ekranı** ve kaydı açan bir **giriş formu**. Bu bölümü bir kez öğrendiğinizde diğer ekranlarda da aynı şekilde çalışabilirsiniz. Formların alan alan açıklaması, zorunlu alanlar ve örnek kayıtlar bölüm 7'dedir.

### 4.1 Liste ekranları

| Öğe | İşlevi |
|---|---|
| Arama kutusu | Yazdıkça listeyi süzer; bütün sütunlarda arar (ad, kod, numara…). |
| Süzgeç kutusu | Bazı listelerde arama kutusunun solunda bulunur (ör. Otel / Otel Grubu, operatör türü). İlk seçenek "Tümü" (All). |
| Yan liste | Bazı ekranlarda solda bir seçim listesi vardır (ör. Otel Odaları'nda oteller). Seçilen kayda göre sağdaki liste süzülür. |
| Yenile | Listeyi sunucudan yeniden okur (simgeli düğme; adı ipucunda yazar). |
| Yeni | Yeni kayıt formunu açar. Süzgeçte ya da yan listede seçili değerler yeni kayda önceden yazılır. |
| Detaylar | Seçili kaydı açar. Satıra çift tıklamak da aynı işi yapar. |
| Kapat | Ekranı kapatır. |

- Liste ada göre sıralıdır; bazı ekranlar (sistem tanımları, görevler, takvim) kendi anlamlı sıralarıyla gelir.
- **Durum** sütununda aktif / pasif kayıt simge ve yazıyla gösterilir. Yönetim listelerinde pasif kayıtlar da görünür; seçim listelerinde görünmez.
- Çok dilli adı olan tanımlarda iki ad sütunu vardır: önce İngilizce ad, yanında sizin dilinizdeki ad (sizin diliniz İngilizce ise Türkçe). Başlıkta dil kodu yazar, ör. "İsim (TR)".

### 4.2 Giriş formları

| Düğme | İşlevi |
|---|---|
| New (Yeni) | Formu boşaltıp yeni kayda başlar. Kaydedilmemiş değişiklik varsa önce onay sorar. |
| Save (Kaydet) | Kaydı sunucuya yazar. Kayıt arka planda yapılır; bu sırada form beklemeye geçer. |
| Delete (Sil) | Onay sorduktan sonra kaydı siler. Silinen kayıt listelerden kalkar, ama sistemde geçmişiyle saklanır. |
| Cancel (Vazgeç) | Yapılan değişiklikleri geri alır. Çok dilli formlarda bu düğmenin yerinde Dil Detayları vardır. |
| Close (Kapat) | Formu kapatır. Kaydedilmemiş değişiklik varsa onay sorar. |

- Form açıldığında imleç ilk alandadır. **Enter** bir sonraki alana geçer; alanlar soldan sağa, yukarıdan aşağıya sıralıdır.
- Düğmeler yetkinize göre açılır. Örneğin silme yetkiniz yoksa Delete kapalıdır.
- Sekmeli formlarda sekme değiştirmek formu "değişti" saymaz.
- **Aynı ad ya da kod** başka bir aktif kayıtta varsa kayıt yapılmaz ve uyarı gelir (tekillik kuralı; kapsamı ekrana göre değişir, ör. otel odası adı yalnızca aynı otel içinde tekildir).
- Bazı alanlar yeni kayıttan sonra değiştirilemez (ör. kaydın türü, odanın oteli); formda kilitli görünür.

### 4.3 Seçim alanları

Başka bir kaydı ya da seçim listesindeki bir değeri gösteren alanların sağında **büyüteç** düğmesi vardır. Kutuda seçili kaydın adı yazar; numarası ipucunda görünür.

- Seçim penceresini açmak için: büyütece tıklayın, alana çift tıklayın ya da **F4** tuşuna basın.
- Seçim penceresinde arama kutusu bütün sütunlarda ve numarada arar. **OK** seçer, **Remove** seçimi kaldırır, **Refresh** listeyi yeniler.
- Alandayken **Delete** tuşu seçimi kaldırır.
- Seçim listelerinde yalnızca aktif kayıtlar görünür. Daha önce seçilmiş ama sonradan pasif yapılmış kaydın adı alanda görünmeye devam eder.

### 4.4 Simge, tarih ve onay kutuları

- **Simge (Icon) alanı:** büyüteç, çift tıklama ya da F4 simge listesini açar; ada ya da numaraya göre arayabilirsiniz. Delete simgeyi kaldırır. Simge numarası klavyeden yazılmaz.
- **Tarih alanları:** kutunun solundaki onay işareti kaldırılırsa tarih boş kaydedilir.
- **Private (Özel)** işareti Çalışma Alanı kayıtlarında kaydın yalnızca size görünmesini sağlar (bkz. 5.1).

### 4.5 Dil detayları ve otomatik çeviri

Çok dilli tanımlarda (ör. pansiyon tipleri, oda tipleri, oteller, turlar) formda İngilizce, Türkçe ve sizin dilinizdeki ad ve ipucu alanları bulunur. Diğer diller için **Dil Detayları (Languages Details)** sekmesini ya da düğmesini kullanın:

- Her izinli dil bir satırdır; ad ve ipucu hücrelerini yerinde düzenleyebilirsiniz.
- **Translate (Çevir)** düğmesi boş hücreleri otomatik çeviriyle doldurur, dolu hücrelere dokunmaz. Yalnızca İngilizce ya da yalnızca Türkçe ad doluysa kaynak dil odur; ikisi de doluysa hangisinden çevrileceği sorulur.
- Çeviri sürerken sekme değiştirilemez ve form kapatılamaz. Çevrilemeyen metin olursa sonunda sayısı bildirilir.
- Dil detayları ana formdaki **Save** ile birlikte kaydedilir. İngilizce ve Türkçe dışında boş bırakılan dilin metni kayıttan silinir.

> Not: Otomatik çeviri metni dış bir çeviri servisine gönderir. Kişisel veri (yolcu adı, telefon vb.) içeren metinleri çevirmeyin ve çeviriyi kaydetmeden önce gözden geçirin.

### 4.6 İletişim detayları sekmesi

Şirket, tur operatörü ve otel kartlarında **İletişim Detayları (Communication Details)** sekmesi vardır:

- Adres, ilçe, şehir, ülke, posta kodu, enlem / boylam, web adresi, vergi dairesi ve numarası.
- Genel e-posta, muhasebe e-postası, e-fatura PK adresi, telefon ve faks.
- **Yetkililer** tablosu: ünvan (İletişim Başlıkları tanımından), ad, e-posta, telefon ve GSM.

Buraya girilen bilgiler kaydedildiğinde Çalışma Alanı'ndaki **İletişim Rehberi'ne** kendiliğinden aktarılır. Sekmedeki bilgilerin toplam uzunluğu sınırı aşarsa kayıt yapılmaz ve uyarı gelir.

### 4.7 Çok tablolu ekranlar

Rota ve bölge ayarları ile tur ekranlarının bir kısmı (Tur Detayları, Otel Alış Zamanları, Rehber Otelleri, Kokteyl Saatleri) form açmadan, birbirine bağlı tablolarla çalışır. Ortak kurallar:

- Üstteki (ya da soldaki) tabloda bir satır seçtiğinizde altındaki tablolar o satıra göre yeniden okunur. Ör. Rota Ayarları'nda havalimanı > bölge > alt bölge > otel.
- Beyaz (düzenlenebilir) hücrelere doğrudan yazılır. Hücreden çıktığınızda (başka hücreye geçince ya da tablodan çıkınca) **yalnızca o hücre** hemen kaydedilir; ayrıca Kaydet düğmesi yoktur. Kaydedilemeyen değer eski hâline döner ve hata ekranın başlığında yazar.
- Saat ve süre hücreleri **SS:DD** biçiminde yazılır (ör. 01:15, 08:30). Sayı hücrelerine yalnızca sayı yazılır.
- **Ekle** düğmeleri (Bölge Ekle, Alt Bölge Ekle, Otel Ekle…) bir seçim penceresi açar; seçtiğiniz kayıt üstte seçili satırın altına eklenir. Zaten listede olan kayıt yeniden eklenmez.
- **Listeden sil** seçili satırı onay sorduktan sonra siler. Bir üst kayıt (ör. bölge) silinince altındaki kayıtlar (alt bölgeler, oteller) da silinir.
- Hücreleri düzenlemek ve satır eklemek / silmek için ekranda ekle / güncelle / sil yetkiniz olmalıdır; yalnızca okuma yetkiniz varsa tablolar salt okunur görünür.
- **Yenile** düğmesi bütün tabloları sunucudan yeniden okur.

### 4.8 Mesaj pencereleri

Uyarı, bilgi, hata ve sorular aynı pencereyle gösterilir: üstte mesaj, altında açıklama (ipucu), en altta düğmeler. Sorularda **Yes / No**, diğerlerinde **OK** düğmesi vardır. Esc ya da X ile kapatmak "No" (soru değilse "OK") sayılır. Sunucu bir işlemi reddederse nedeni açıklama satırında yazar.

## 5. Çalışma Alanı (Workspace)

Çalışma Alanı ekibin günlük iletişim ve iş takibi için kullandığı modüldür: rehber, mesajlaşma, bildirimler, takvim, görevler ve notlar. Kişisel ve ekip kayıtları aynı ekranlarda yer alır.

### 5.1 Kişisel ve ekip kayıtları

- **"…-ım / My" ekranları** (Ajandam, İşlerim, Notlarım) size ait kayıtları gösterir. **"Ekip / Team" ekranları** (Ekip Takvimi, Ekip İşleri) ekranı açma yetkisi olan herkesin gördüğü ortak kayıtları gösterir.
- Kayıttaki **Private** işareti kaydı kişisel yapar. İşareti kaldırırsanız kayıt ortak ekrana taşınır; işaretlerseniz kişisel ekrana. Ortak bir kaydı kişisele yalnızca kaydı açan kullanıcı çevirebilir.
- Kaydı bir ekrandan diğerine taşımak için iki ekranda da yetkiniz olmalıdır.

### 5.2 Rehber (Directory)

#### İletişim Rehberi (Contacts)

Şirketlerin, otellerin, tur operatörlerinin, kullanıcıların ve operasyon personelinin (rehber, transferist, şoför) iletişim bilgileri ile sizin eklediğiniz kişilerin tek listesidir.

- Kartlardan gelen kayıtlar (otel, operatör, şirket, kullanıcı, personel) **salt okunurdur**; değiştirmek için ilgili kartın İletişim Detayları sekmesini kullanın. Kart kaydedildiğinde rehber kendiliğinden güncellenir.
- **Yeni** ile kendi kişilerinizi ekleyebilirsiniz: ad, kurum, ünvan, kategori, bölge, telefon, telefon 2, faks, e-posta, adres ve notlar. Private işaretli kişiyi yalnızca siz görürsünüz.
- Arama kutusu ad, kurum, telefon, e-posta gibi bütün sütunlarda arar.

#### Acil Numaralar (Emergency Numbers)

Rehberdeki "acil" kategorili kayıtları (başlangıçta Polis ve Hastane) gösterir. Bir kategoriyi acil yapmak için **Tanımlar > İletişim Kategorileri** ekranında kategoride **Is special** işaretini açın. Bölge alanını doldurursanız ekip bölgeye göre arayabilir.

#### Dağıtım Listeleri (Distribution Lists)

Toplu iletişim için rehber kayıtlarından liste oluşturur. Form iki sekmelidir:

- **General:** liste adı, notlar, simge, Private işareti (işaretli listeyi yalnızca siz görürsünüz).
- **Members (Üyeler):** kategori kutusu (Tümü, Kullanıcılar, Tur Rehberi, Otel Rehberi, Transferist, Şoför, Oteller, Tur Operatörleri, Şirketler, Rehber), arama kutusu ve kişi tablosu. Üye eklemek / çıkarmak için işaret sütununa tıklayın, satıra çift tıklayın ya da **boşluk** tuşuna basın. **Selected** kutusu yalnızca seçilileri gösterir. Üyeler tablonun en üstünde durur.

Değişiklikler formdaki **Save** ile kaydedilir.

### 5.3 Mesajlaşma (Messaging)

Kullanıcılar arasında anlık yazışma ekranıdır. Üç ekran aynı düzendedir: solda konuşmalar ve okunmamış sayıları, sağda mesajlar ve yazma kutusu.

| Ekran | Kullanımı |
|---|---|
| Konuşma (Chat) | İki kullanıcı arasında birebir yazışma. **New** ile kişiyi seçin; o kişiyle daha önce yazışma varsa mevcut konuşma açılır. |
| Grup / Kanal (Channels) | Birden çok kullanıcının yazıştığı kanallar. Kanalı açan kullanıcı kanalın yöneticisidir; **Members** düğmesiyle üyeleri o yönetir. |
| Duyurular (Announcements) | Duyuru kanalına yalnızca kanal yöneticisi yazar; üyeler okur. |

- Mesajı yazma kutusuna yazıp **Send** düğmesine basın ya da **Ctrl+Enter** kullanın.
- Ekran son 50 mesajı gösterir; daha eskiler için **Load earlier messages** düğmesine basın.
- Yeni mesaj geldiğinde ekran ve başlık çubuğundaki mesaj göstergesi anında güncellenir. Bağlantı kısa süre koparsa program kendiliğinden yeniden bağlanır ve listeleri tazeler; mesaj kaybolmaz.
- Kapatılmış bir konuşmaya mesaj yazılamaz. Kanal silme özelliği henüz yoktur.

### 5.4 Bildirim Merkezi (Notifications)

Program sizi şu durumlarda bildirimle uyarır:

- Bir iş **size atandığında**,
- Açtığınız (talep ettiğiniz) bir iş **tamamlandığında**,
- Takvim kaydının **hatırlatma** zamanı geldiğinde.

Kendi yaptığınız değişiklik size bildirim üretmez. Kişisel işler, tekrarlayan işler (checklist) ve mesajlar bildirim üretmez (mesajlar mesaj göstergesinde görünür).

- Başlık çubuğundaki **zil** okunmamış bildirim sayısını gösterir; tıklayınca Bildirim Merkezi açılır.
- Ekranda son 100 bildirim listelenir; okunmamışlar kalın ve solunda noktalıdır.
- Bildirime **çift tıklayın** ya da **Enter**'a basın: ilgili iş ya da takvim kaydı kendi formunda açılır ve bildirim okundu olur.
- **Mark all as read** hepsini okundu yapar; **Unread only** yalnızca okunmamışları gösterir.
- Bildirimler sunucuda üretilir: program kapalıyken gelen bildirimleri bir sonraki girişinizde Bildirim Merkezi'nde bulursunuz.

Hangi bildirimleri alacağınızı **Tanımlar > Bildirim Ayarları** ekranından seçebilirsiniz (5.8).

### 5.5 Takvim (Calendar)

| Ekran | İçeriği |
|---|---|
| Ajandam (My Calendar) | Kişisel kayıtlarınız, sorumlusu ya da katılımcısı olduğunuz ekip etkinlikleri, hatırlatmalarınız ve nöbetleriniz. |
| Ekip Takvimi (Team Calendar) | Ekibin ortak etkinlikleri (toplantı, ziyaret, organizasyon…). |
| Hatırlatmalar (Reminders) | Belli bir zamanda uyarı almak için kayıtlar. |
| Nöbet / Vardiya Çizelgesi (Duty Roster) | Nöbet ve vardiyalar; gün bazındadır. Sorumlu alanı nöbetçidir. |

#### Takvim görünümleri

- **Month (Ay):** pazartesiden başlayan 6 hafta. Günün kutusuna sığmayan kayıtlar "+n" olarak yazar; güne çift tıklamak o haftayı açar.
- **Week (Hafta):** yedi sütun, kayıtlar saat sırasıyla.
- **List (Liste):** standart liste ekranı; arama ve sıralama için.
- **Previous / Today / Next** ile dönemler arasında gezinin. Yalnızca ekrandaki tarih aralığı okunur.
- Kayda çift tıklamak kaydı açar. Günün boş yerine çift tıklamak ya da **New** o güne yeni kayıt açar.

#### Takvim kaydı

| Alan | Açıklama |
|---|---|
| Konu, Etkinlik türü | Etkinlik türleri Tanımlar > Etkinlik Türleri'nden gelir (ör. Toplantı, Yemek). |
| Yer, Bölge | Etkinliğin yeri ve bölgesi. |
| Başlangıç / Bitiş tarihi ve saati | Saat SS:DD biçiminde yazılır (ör. 09:30). İki saat de boşsa ya da **All day** işaretliyse kayıt tüm gün sürer. Bitiş saati yoksa ve günler aynıysa kayıt süresizdir. |
| Sorumlu, Departman | Sorumlu boş bırakılırsa kaydı açan kişidir; kişisel kayıtta her zaman sahibidir. |
| Reminder (Hatırlatma) | Başlangıçtan kaç dakika önce uyarılacağınız. -1 = hatırlatma yok, 0 = başlangıç anında. Yeni kayıtta Bildirim Ayarları'ndaki süreyle (varsayılan 5 dk) gelir; nöbette -1 gelir. |
| Açıklama, Private | Çok satırlı açıklama; Private kaydı kişisel yapar. |

> Not: Bu sürümde tekrarlayan etkinlikler yalnızca ilk tarihinde görünür, katılımcı ekleme ekranı ve sürükle-bırak yoktur.

### 5.6 Görevler (Tasks)

| Ekran | İçeriği |
|---|---|
| İşlerim (My Tasks) | Kişisel işleriniz ve size atanmış ekip işleri. |
| Ekip İşleri (Team Tasks) | Ekibin ortak işleri. |
| Talepler (Requests) | Başka bir birimden ya da kişiden istenen işler (ör. teknik destek, muhasebe talebi). |
| Tekrarlayan İşler (Checklists) | Düzenli yapılan işler için kontrol listeleri; maddeler alt iş olarak girilir. |
| Vardiya Devir Notları (Handover Notes) | Vardiya sonunda bir sonraki ekibe bırakılan notlar (bkz. 5.7). |

#### İş kaydı

| Alan | Açıklama |
|---|---|
| Konu, Kategori | Kategoriler Tanımlar > Görev Kategorileri'nden gelir (Rezervasyon, Kontrat, Transfer, Tur, Misafir İlişkileri, Muhasebe…). |
| Durum | Open (Açık), In Progress (Sürüyor), Waiting (Bekliyor), Completed (Tamamlandı), Cancelled (İptal). Yeni işte Open gelir. |
| Öncelik | Low, Normal, High, Urgent. Yeni işte Normal gelir. |
| İlerleme | Yüzde. İş Completed yapıldığında 100 olur ve tamamlanma tarihi yazılır; durum geri alınırsa tarih silinir. |
| Başlangıç / Bitiş tarihi | Bu sürümde tarihler saat taşımaz. |
| Sorumlu, Departman | İşi bir kullanıcıya atadığınızda kişiye bildirim gider. |
| Üst iş | İş başka bir işin alt maddesiyse üst işin numarası. Alt işi olan iş silinemez. |
| Açıklama, Private | Çok satırlı açıklama; Private işi kişisel yapar (yalnızca siz görürsünüz, bildirim üretmez). |

### 5.7 Notlar (Notes)

| Ekran | Kullanımı |
|---|---|
| Notlarım (My Notes) | Kişisel notlar. Private işaretini kaldırırsanız not, ekranı açma yetkisi olan herkese görünür. |
| Vardiya Devir Notları | Görevler grubundadır. Her zaman ortaktır; tarih alanı vardiya günüdür (boşsa bugün). |
| Mesaj Şablonları (Message Templates) | Sık kullanılan e-posta / mesaj metinleri; ekip ortak kullanır. |

- Başlık boş bırakılırsa metnin ilk dolu satırı başlık olur. Başlık ve metin ikisi birden boşsa kayıt yapılmaz.
- **Pinned (Sabitle)** işaretli notlar listenin en üstünde durur; diğerleri yeniden eskiye sıralanır. Listede metnin ilk 200 karakteri önizleme olarak görünür.
- Paylaşılan Dosyalar (Shared Files) ekranı henüz hazır değildir.

### 5.8 Tanımlar (Definitions)

| Ekran | Kullanımı |
|---|---|
| İletişim Kategorileri | Rehberde kendi eklediğiniz kişilerin kategorileri (Polis, Hastane, Belediye, Kişisel…). **Is special** işaretli kategori Acil Numaralar'da görünür. |
| Görev Kategorileri | İşlerin kategorileri. |
| Etkinlik Türleri | Takvim kayıtlarının türleri. |
| Bildirim Ayarları | Kişisel ayarlarınız (aşağıda). |

#### Bildirim Ayarları (Notification Settings)

- **Notify me when a task is assigned to me:** bana iş atandığında bildir.
- **Notify me when a task I requested is completed:** açtığım iş tamamlandığında bildir.
- **Notify me of calendar reminders:** takvim hatırlatmalarını bildir.
- **Default reminder:** yeni takvim kayıtlarında varsayılan hatırlatma süresi (dakika; -1 = yok).

**Save** ile kaydedin. Ayarlar yalnızca sizi etkiler; kapattığınız türde bildirim üretilmez.

## 6. Tanımlamalar (Definitions)

Tanımlamalar modülü sistemin ana verisini (kullanıcılar, coğrafi ve finansal tanımlar, oteller, operatörler, turlar, transfer ve uçuş şirketleri) içerir. Ekranların çoğu bölüm 4'teki liste + form düzenindedir; burada yalnızca ekrana özgü kurallar anlatılır.

### 6.1 Sistem Tanımları (yöneticiler için)

| Grup | Ekranlar |
|---|---|
| Kütüphane (Library) | **Etiketler (Labels):** ekranlardaki bütün yazıların çok dilli kayıtları. **Mesajlar (Messages):** uyarı ve soru metinleri; mesajın türü (bilgi, uyarı, hata, onay) kayıttan belirlenir. |
| HV Sistem Tasarımı | **Ürünler, Modüller, Formlar, Raporlar:** menünün kaynağıdır. Modül ve form kayıtlarındaki değişiklikler kullanıcı yeniden giriş yaptığında menüye yansır. |
| Profiller / Profil Yetkileri | Kullanıcı profilleri (rol) ve her profilin form bazında yetkileri. |
| Kullanıcılar / Kullanıcı Yetkileri | Kullanıcı kartları (profil, dil, departman, yönetici…) ve kişiye özel yetkiler. Kullanıcıya verilen yetki, profilin aynı formdaki yetkisinin yerine geçer. |
| Otel Online Kullanıcılar, Otel Api | Otel portalı ve entegrasyon (API) kullanıcıları. |

#### Yetki ekranı

- Solda profiller ya da kullanıcılar, sağda seçilen sahibin yetki satırı olan formlar görünür.
- Yeni bir forma yetki vermek için **All forms** kutusunu işaretleyin; bütün formlar listelenir.
- Yetki değerleri: Admin, Supervisor, Delete, Update, Create, Read (formlar için); Preview, Export, Personal Data (raporlar için).
- Yetki değişikliğinin menüde görünmesi için kullanıcının yeniden giriş yapması gerekir.

> Not: Tam yetkili sistem profili ve bu profildeki kullanıcılar yalnızca tam yetkili kullanıcılara görünür ve yalnızca onlar tarafından değiştirilebilir.

### 6.2 Ortak Tanımlar (Common Definitions)

Diğer ekranların seçim alanlarını besleyen tanım listeleridir. Hepsi aynı liste + form düzenindedir; çoğu çok dillidir (4.5).

| Grup | Ekranlar |
|---|---|
| Coğrafi Tanımlamalar | Kıta ve Geniş Alanlar, Ülkeler, Şehirler, Bölgeler, Alt Bölgeler, Havaalanları ve Limanlar, Operasyon Yönleri, Diller, Operasyon Bölgeleri, Havalimanı Terminalleri, Buluşma Yerleri, Şubeler, Pazarlar, Transfer Bölgeleri |
| Finansal Tanımlamalar | Bankalar, Para Birimleri, Vergi Tipi ve Oranları, Birimler, Banka Şubeleri, Kredi Kartları, Ürün Tipi Vergi Oranları |
| Ortak Tanımlar | Pansiyon Tipleri, Oda Tipleri, Operasyonel Gruplar, Kaynak Kodları, Servis Kategorileri, Servis Tipleri, Tur Servis Tipleri, Transfer Ekstraları, Servis Detayları |
| Kategori Tanımları | Otel Sınıfları, Otel Kategorileri, Otel Özellikleri, Otel Aktiviteleri, Otel Binaları, Oda Kategorileri, Oda Manzaraları, Oda Özellikleri, Otel Konum ve Yerleşimi |
| Diğer Tanımlamalar | Departmanlar, Departman Pozisyonları, İletişim Başlıkları (yetkili ünvanları), Puan Başlıkları, Rezervasyon Not Kategorileri, EB Not Formatları, Sezonlar |

- Bağlantılı alanlar: ör. bir şehrin üst kaydı ülkedir, bölgenin üst kaydı şehirdir. Seçim alanları ilgili tanıma bağlıdır.
- **Diller** tanımında "izinli" (Level = 1) diller arayüzde ve çok dilli metinlerde kullanılabilir. Ülke seçimlerinde yalnızca operasyonel ülkeler listelenir.
- **Sezonlar** otel oda eşleştirmelerinde kullanılır.

### 6.3 Tur Operatörleri

Modül açıldığında dashboard gelir; liste **Tur Operatörleri** ekranındadır. Listenin süzgeç kutusu operatör türüne göre süzer. Operatör kodu ve adı bütün operatörler içinde tekildir.

| Sekme | İçeriği |
|---|---|
| General | Kod, çok dilli ad, operatör türü, ülke, pazar, ana operatör, faturalama ve ödeme şekli, GIATA / alter / grup / muhasebe kodları, durum. |
| Details | Min / max fiyat ve konaklama, geçerlilik tarihleri, e-fatura, ana operatöre bağlılık, alış / satışın ana operatörden yapılması, web'de görünür, kontrat yapılır, operasyonel ve entegre (Integrated) işaretleri. |
| Communication Details | Adres, e-posta, telefon, vergi bilgileri ve yetkililer (4.6). |
| Notes | Operatöre bağlı notlar (aşağıda). |

#### Kayda bağlı notlar (Notes sekmesi)

Otel ve operatör kartlarında bulunur. Notlar yeniden eskiye listelenir. **New** ile not yazın, **Save** ile kaydedin, **Delete** ile silin. Bu düğmeler kartın kendi Save düğmesinden bağımsızdır; not hemen kaydedilir. Yeni (henüz kaydedilmemiş) kartta sekme kapalıdır.

> Not: Operatör ekranındaki Kod Eşleştirmeleri, Operatör Etiketleri ve Kokteyl Bilgileri ekranları henüz hazır değildir. Otel eşleştirmeleri Oteller modülündedir (6.4).

### 6.4 Oteller

#### Oteller listesi ve otel kartı

Listenin süzgeç kutusunda **Otel** ya da **Otel Grubu** seçilir. Otel kodu ve adı aynı tür içinde tekildir.

| Sekme | İçeriği |
|---|---|
| General | Kod, çok dilli ad ve ipucu, otel kategorisi, sınıfı, alt bölge, şube, konum, otel grubu, faturalama, ödeme, fiyatlama, süre ve çocuk hesaplama tipi, GIATA / alter / muhasebe kodları, durum. |
| Details | Min / max fiyat ve konaklama, toplam oda / kat / blok, şehre ve havalimanına uzaklık (km ve dakika), geçerlilik tarihleri, yenilenme tarihi, e-fatura. |
| Communication Details | Adres ve iletişim bilgileri, yetkililer (4.6). |
| Notes | Otele bağlı notlar (6.3'teki gibi). |
| Documents | Otele ait dosyalar (aşağıda). |

#### Otel dosyaları (Documents sekmesi)

- **Add File:** bilgisayarınızdan dosya ekler. Dosya başına en çok **30 MB**.
- **Open** (ya da çift tıklama): dosyayı indirip ilgili programla açar.
- **Save as:** dosyayı istediğiniz klasöre kaydeder.
- **Delete:** dosyayı siler (onay sorulur).
- Bir dosyanın içeriği değiştirilemez; yeni sürümü ekleyip eskisini silin. Yeni (kaydedilmemiş) otelde sekme kapalıdır.

> Not: Tanımadığınız kaynaktan gelen dosyaları açmadan önce dikkatli olun.

#### Otel Odaları (Hotel Rooms)

Solda oteller, sağda seçili otelin odaları listelenir. **(All)** seçilirse bütün odalar otel adı sütunuyla görünür. Yeni oda, solda seçili otele açılır.

- Otel seçimi zorunludur ve oda kaydedildikten sonra değiştirilemez.
- Yeni odanın kodu sistem tarafından verilir ve sonradan değişmez (eski sistemden aktarılan odalar kendi kodlarını korur).
- İngilizce ve Türkçe oda adı **aynı otel içinde** tekildir.
- Sıra: otelin normal odaları her kayıttan sonra 1'den başlayarak yeniden numaralanır; 90 ve üzeri sıra numaraları özel odalar içindir ve değiştirilmez.
- Boş bırakılan bazı alanlar (kategori, manzara, süre, kontenjan tipi, çocuk hesaplama, bina) otomatik doldurulur; manzara oda adından tahmin edilir (Sea, Land, Garden, Pool…).

| Sekme | İçeriği |
|---|---|
| General | Otel, oda kodu, çok dilli ad, oda tipi, manzara, bina, oda sayısı, kontenjan, fiyatlama, süre ve çocuk hesaplama tipi, alter / grup / otel / baz kodları, sıra ve durum. |
| Capacity | Min / max yetişkin, çocuk, bebek ve toplam kişi, standart ve toplam yatak, yatak odası, bebek ve çocuk yaşları, çocuk yaş bantları, min / max oda. |
| Details | Min / max fiyat, GIATA kodu, baz değerler, satış ve baz oda bilgileri. |
| Room Combinations | Odanın kişi kombinasyonları (aşağıda). |

#### Oda kombinasyonları (Room Combinations sekmesi)

Oda kaydedildiğinde sistem, kapasite bilgilerinden odanın bütün yetişkin / çocuk kombinasyonlarını kendiliğinden üretir (ör. 2 yetişkin, 2 yetişkin + 1 çocuk…). Sekmede her kombinasyonun sırası, yetişkin ve çocuk sayısı, çocuk ve bebek yaşları, yetişkin ve çocuk çarpanları görünür.

- **Active** ve **Visible** işaretleri tıklandığı anda kaydedilir (formun Save düğmesinden bağımsız).
- Kapasite değişmedikçe işaretleriniz korunur. Kapasiteyi değiştirirseniz kombinasyonlar yeniden üretilir.
- Yetişkinlere özel (Adult Only) otellerde çocuklu kombinasyon üretilmez. Bebekli kombinasyonlar varsayılan olarak görünmez gelir.

#### Eşleştirme ekranları

Tur operatörlerinin kendi otel, oda ve pansiyon kodlarını HappyVerse kayıtlarıyla eşleştirmek için kullanılır. Üç ekran aynı **matris** düzenindedir: satırlar kayıtlar, sütunlar operatörlerdir; hücreye o operatördeki kod yazılır.

| Ekran | Satırlar | Hücre |
|---|---|---|
| Otel Eşleştirme (Hotel Mappings) | Oteller | Bir ya da birden çok kod, ";" ile ayrılır (ör. A12;B07) |
| Otel Oda Eşleştirme (Hotel Room Mappings) | Seçilen otelin odaları; üstten otel ve sezon seçilir | Bir ya da birden çok kod, ";" ile |
| Pansiyon Tipi Kod Eşleştirmeleri (Board Code Mappings) | Pansiyon tipleri | Tek kod (en çok 6 karakter) |

- Hücreye kodu yazıp başka hücreye geçtiğinizde ya da tablodan çıktığınızda kod **hemen kaydedilir**; ayrıca kaydet düğmesi yoktur. Hücreyi boşaltmak eşleşmeyi siler.
- Kaydedilemeyen kod eski değerine döner ve hata ekranın başlığında yazar.
- Oda eşleştirmesinde sezon olarak en yeni sezon seçili gelir; **General** sezondan bağımsız kodlardır.
- GIATA sütununa yazılan ilk otel kodu otel kartındaki GIATA koduna da yazılır.
- Sütunlarda entegrasyonu açık ya da eşleşmesi olan aktif operatörler görünür. Pasif otel / odalar matriste yer almaz.
- Arama kutusu satırları ad ve koda göre süzer. Hücreleri düzenlemek için ekle / güncelle yetkisi gerekir.

#### FactSheet

Otellerin gönderdiği, her biri farklı biçimdeki fact sheet belgelerini ortak alanlara işler. Belgenin kendisi (PDF) saklanır; genel bilgiler, odalar, yeme içme, havuz ve plaj, spa, çocuk ve aktivite bilgileri ayrı ayrı girilir. Otel kartına hiçbir şey yazılmaz.

- Solda FactSheet listesi vardır: otel adı, kodu ya da konseptle arayın, duruma göre süzün (**Taslak**, **Onaylı**, **Arşivlendi**).
- **Yeni:** oteli, sezonu ve geçerlilik dönemini seçip **Kaydet**'e basın. Sezon seçilince dönem sezonun tarihleriyle dolar; belgede farklıysa düzeltin. Otel sonradan değiştirilemez.
- **Belgedeki Oda Sayısı** otel kartındakinden farklıysa kartın sayısı otel adının yanında gösterilir; kart kendiliğinden değişmez.
- **Özellikler:** her satır bir olanaktır. Önce bölümü, sonra standart özelliği seçin; belgedeki adını, ücret durumunu, rezervasyon gereğini, saatini, dönemini ve koşulunu girin. Standart özelliği yoksa yalnızca belgedeki adı yazın. Boş bırakılan alan "belgede belirtilmemiş" demektir.
- **Odalar:** belgedeki oda tipini girin ve otelin tanımlı odalarından karşılık gelenleri işaretleyin (birden çok olabilir).
- **Evraklar:** PDF'i dilini seçerek ekleyin (en çok 30 MB). Tek belge birkaç oteli anlatıyorsa bir kez yükleyin, diğer otellerin FactSheet'inde **Dosya Bağla** ile aynı dosyayı seçin. **Bağlantıyı Kaldır** dosyayı silmez.
- **Yapay Zekâ ile Oku** (**Evraklar**): taslak FactSheet'e bağlı bir PDF'i yapay zekâ servisine gönderip okutur; göndermeden önce sorar. Okuma birkaç dakika sürebilir, bu sırada çalışmaya devam edebilirsiniz. Birkaç oteli anlatan uzun belgelerde (yaklaşık 25 sayfadan fazla) okuma belirgin biçimde pahalılaşır; PDF'i yalnızca otelin ve ortak hizmetlerin sayfalarıyla kaydedip onu ekleyin.
- **Öneriler** sekmesi okuma başlayınca görünür. Belgeden çıkan başlık bilgileri, odalar ve özellikler, dayandıkları alıntı ve sayfa numarasıyla listelenir. Belgeyle karşılaştırın, istediklerinizi işaretleyip **Seçilenleri Ekle**'ye basın; işaretlenmeyenler atılır. Belge başka bir sezona aitse kırmızı bir uyarı ve **Belgedeki Sezon** görünür; satırları eklemeden önce FactSheet'in geçerlilik dönemini düzeltin ya da doğru sezonun belgesini isteyin. FactSheet'te zaten olan satırlar **Zaten Ekli** yazar ve işaretsiz gelir. Aynı bölümde ve sayfada benzer adlı bir özellik varsa satırda **Benzeri Var** ve o özelliğin adı yazar; satır işaretsiz gelir, gerçekten farklıysa işaretleyip ekleyin. Hiçbir satır kendiliğinden eklenmez, FactSheet de kendiliğinden onaylanmaz.
- **Önerilerden Vazgeç** önerileri atar; okuma sürerken basılırsa sonucu beklemeden kapatır. Bekleyen öneri varken yeni belge okutulamaz.
- Üst alanlar, her olanak ve her oda kendi **Kaydet** düğmesiyle ayrı kaydedilir. Kaydedilmemiş değişiklik varken başka kayda geçerseniz sorulur.
- **Onayla:** en az bir olanak ya da oda gerekir. Onaylı FactSheet değiştirilemez; önce **Taslağa Al**'a basın. Aynı otelin onaylı iki FactSheet'inin dönemi çakışamaz: eskisini **Arşivle** ile kapatın.

> Not: Oteller modülündeki Anadolu Turları (Roundtrips) ekranı henüz hazır değildir. FactSheet'ten acentelere çıktı alınması henüz yoktur.

### 6.5 Turlar (Excursions)

| Ekran | İçeriği |
|---|---|
| Turlar (Tours) | Satılan turlar. Notes sekmesinde genel, operasyon, muhasebe, otel, iç ve diğer notlar ile turun yapıldığı haftanın günleri; Regions and operators sekmesinde turun satıldığı bölgeler ve operatörler. |
| Restoranlar, Gezilecek Yerler, Genel / Diğer | Turlarda kullanılan diğer ürün kartları. Gezilecek yerlerde sınıf ve grup alanları açıktır. |
| Rehberler (Guides) | Tur ve otel rehberleri (aşağıda, Operasyon personeli). |
| Tur Şirketleri (Tour Company) | Tur hizmeti alınan şirketler; şirket kartı (General ve Communication Details). |

- Formdaki alanlar ürün tipine göre açılır / kapanır (ör. faturalayan şirket turlarda kapalıdır). Ürün tipi kayıttan sonra değiştirilemez.
- Tur adı ve kodu aynı ürün tipi içinde tekildir.

Turların operasyon bilgileri aşağıdaki ekranlarda girilir. Hepsi çok tablolu ekranlardır (4.7).

#### Tur Detayları (Tour Details)

Bir turun içerdiği hizmetleri (öğle yemeği yapılan restoran, gezilen yerler, diğer hizmetler) tanımlar. Ekranda dört tablo vardır: solda **turlar**, ortada seçili turun **hizmetleri**, sağ üstte **hizmet kategorileri** (Restoranlar, Gezilecek Yerler, Genel / Diğer), sağ altta seçili kategorinin **hizmet kartları**.

- Hizmet eklemek için solda turu, sağ üstte kategoriyi seçin; sağ altta hizmeti seçip **Seçileni Ekle** düğmesine basın ya da hizmete çift tıklayın. Hizmet turun sonuna eklenir (sıra = en büyük sıra + 1, sayı ve gün 1).
- Hizmet satırında **Sıra, Sayı, Gün** (turun kaçıncı günü) ve **Varış Saati** (SS:DD) hücrede düzenlenir.
- Bir hizmet aynı tura bir kez eklenebilir. Hizmeti kaldırmak için satırı seçip **Seçileni sil**'e basın.
- Yalnızca aktif turlar ve aktif hizmet kartları seçilebilir. Hizmet kartları Turlar modülündeki Restoranlar, Gezilecek Yerler ve Genel / Diğer ekranlarında tanımlanır.

#### Otel Alış Zamanları (Pick Up Times)

Turun hangi alt bölgeden ve otelden saat kaçta alınacağını tanımlar. Solda **turlar**, ortada seçili turun **alt bölgeleri**, sağda seçili alt bölgenin **otelleri** vardır. Alt bölge ve otel satırlarında **Saat** ve **Sıra** hücrede düzenlenir.

| Düğme | İşlevi |
|---|---|
| Kopyala | Seçtiğiniz başka bir turun alt bölgelerini (saat ve sıralarıyla) seçili tura kopyalar. Benzer güzergahlı yeni turlarda zaman kazandırır. |
| Bölge Ekle | Seçilen bölgenin bütün aktif alt bölgelerini ekler; sıra alt bölgenin transfer sırasından gelir. |
| Alt Bölge Ekle | Tek bir alt bölge ekler. |
| Otel Ekle | Seçili alt bölgeye o alt bölgenin otellerinden birini ekler. Otelin saati ve sırası boşsa alt bölgeden alınır; sonra otel için ayrıca değiştirilebilir. |
| Listeden sil | Seçili alt bölgeyi ya da oteli siler. Alt bölge silinince o turdaki otelleri de silinir. |

Listede zaten bulunan alt bölge ya da otel yeniden eklenmez; kopyalama ve bölge eklemede olanlar atlanır.

#### Satış Parametreleri (Sales Parameters)

Turların hangi günlerde satışa açık olduğunu gösterir ve tek tek günlerde satışı durdurmanızı sağlar. Ekranda **Başlama Tarihi**'nden itibaren **21 günlük** bir tablo vardır: satırlar turlar, sütunlar günlerdir.

| Hücre rengi | Anlamı |
|---|---|
| Yeşil | Tur o gün çalışıyor ve satışa açık. |
| Kırmızı | O gün için satış durdurulmuş. |
| Boş | Tur o gün çalışmıyor (haftanın günleri dışında). |

- Bir hücreye **tıklamak** (ya da hücre seçiliyken **boşluk** tuşu) o günün satışını durdurur; durdurulmuş hücreye tıklamak satışı yeniden açar. Değişiklik hemen kaydedilir.
- Soldaki **Haftanın günleri** kutuları seçili turun hangi günlerde yapıldığını gösterir. Kutuları değiştirip **Güncelle**'ye basarsanız turun kartındaki tur günleri de değişir.
- Daha ileri tarihleri görmek için Başlama Tarihi'ni değiştirin.

#### Rehber Otelleri (Guides Hotels)

Otel rehberlerinin hangi dönemde hangi otellerden sorumlu olduğunu tanımlar. Solda **rehberler** (aktif otel rehberleri), ortada seçili rehberin **dönemleri** ve rehber kartındaki **tur operatörleri** (salt okunur), sağda seçili dönemin **otelleri** vardır.

- **Dönem eklemek:** ortadaki **Başlama** ve **Bitiş** tarihlerini ve isterseniz **Notlar**'ı doldurup **Ekle**'ye basın. Başlama tarihi bitişten sonra olamaz.
- **Güncelle** seçili dönemin tarihlerini ve notunu değiştirir; dönemin otelleri de yeni tarihleri alır. **Sil** dönemi otelleriyle birlikte siler (onay sorulur).
- **Kopyala:** seçili dönemi otelleriyle birlikte, alanlara yazdığınız yeni tarihlerle aynı rehbere kopyalar (ör. geçen sezonun otel listesini yeni sezona taşımak için).
- **Otel tablosu:** **Bölge Ekle** bölgenin, **Alt Bölge Ekle** alt bölgenin bütün aktif otellerini; **Otel Ekle** tek bir oteli ekler. **Listeden sil** seçili oteli dönemden çıkarır.
- Rehberin tur operatörleri rehber kartındaki Languages and operators sekmesinden gelir; değiştirmek için rehber kartını kullanın (Turlar > Rehberler).
- Alt satırda seçili kaydı en son kimin, hangi bilgisayardan ve ne zaman değiştirdiği yazar.

> Not: Aynı rehberin çakışan dönemleri engellenmez; dönem tarihlerini girerken dikkat edin.

#### Kokteyl Saatleri (Cocktail Times / Cocktail Hours)

Otel rehberinin otellerde yaptığı karşılama kokteylinin (info toplantısı) dil başına yerini ve saatini tanımlar. Aynı ekran **Turlar > Kokteyl Saatleri** ve **Operasyon > Turlar > Kokteyl Saatleri** menülerinden açılır; ikisinden birinde yetkiniz olması yeterlidir.

- Üstte **Otel Rehberi**'ni ve **Giriş Tarihi**'ni seçin. Sağda rehberin o gün kokteyl kaydı olan otelleri listelenir (otel, bölge, kayıt numarası ve dil / saat özeti, ör. "DE 10:30, NL 11:00").
- Kaydı olmayan bir otel için **Tüm Oteller**'i işaretleyin: rehberin dönemindeki bütün oteller gelir; arama kutusuna yazıp **Bul** ile süzebilirsiniz.
- Bir otel seçildiğinde soldaki tabloda kokteyl dilleri satır satır görünür. Her dil için **Buluşma Yeri**, **Info Tarihi** ve **Zaman** (SS:DD) hücrede girilir. Doldurmadığınız diller kaydedilmez.
- **Gün** kutusu: Info Tarihi boş bırakılan satırlara giriş tarihi + bu kadar gün yazılır (ör. Gün = 1 ise info toplantısı girişin ertesi günüdür).
- **Ekle** otel + giriş tarihi için kaydı oluşturur (kayıt varsa günceller), **Güncelle** mevcut kaydı değiştirir, **Sil** o günün kaydını siler (onay sorulur).
- Bir otel + gün için tek kayıt vardır. En az bir dil satırı dolu olmalıdır; saat SS:DD, tarih geçerli bir tarih olmalıdır.

> Not: Eski ekrandaki "Otel Yolcuları" tablosu ve otel listesinin girişlere göre süzülmesi rezervasyon verisine bağlıdır; rezervasyon modülüyle birlikte eklenecektir.

### 6.6 Araç Operasyonu ve Uçuşlar

| Ekran | İçeriği |
|---|---|
| Araç - Transfer Şirketleri | Transfer hizmeti alınan şirketlerin kartları. |
| Operasyon Personeli (Transferists), Sürücüler (Drivers) | Transferist ve şoför kartları (aşağıda). |
| Uçuş Şirketleri (Flight Companies) | Havayolu şirketlerinin kartları (Uçuşlar modülü). |

Şirket kartlarında türü (transfer, uçuş, tur) değiştirilemez; şirket adı aynı tür içinde tekildir. İletişim bilgileri rehbere aktarılır.

#### Araç ve uçak tanımları

| Ekran | İçeriği |
|---|---|
| Araç Markaları, Araç Modelleri, Araç Tipleri, Araç Yakıt Tipleri | Araç sözlüğü. Model bir markaya, araç tipi bir modele bağlanır (ekranın solunda üst kayıt listesi vardır). Model ve tiplerde en az / en çok kişi sayısı; araç tiplerinde kullanım şekli girilir. |
| Uçak Markaları, Uçak Modelleri (Uçuşlar) | Uçak sözlüğü; model markaya bağlanır. |
| Araçlar (Vehicles) | Transfer araçlarının kartları: araç no, plaka, tip / model / marka, yakıt, transfer şirketi, şoför, koltuk sayıları, sigorta ve muayene tarihleri, kilometre bilgileri (7.15). |
| Uçuş Kodları (Flight Codes) | Uçuş numaraları: havayolu, uçak, kalkış / varış havalimanı ve saatleri, aktarma, bağlantı ve dönüş uçuşu (7.16). |

- Sözlük kayıtlarında kod ve ad aynı tür içinde tekildir; tür değiştirilemez.
- Altında aktif model / tip ya da bu tanımı kullanan araç olan kayıt silinemez.

#### Transfer ayarları

| Ekran | İçeriği |
|---|---|
| Çalışma Ayarları (Operational Settings) | Havalimanı ve transfer şirketi bazında transfer planlama süreleri: karşılama, gün değişimi, uçuş ve otel süreleri ile otel ve uçuş sayıları (geliş ve dönüş için ayrı). Süreler dakika olarak girilir (0–1439). Şirket boşsa ayar o havalimanı için geneldir; bir havalimanı + şirket için tek kayıt olur. |
| Operasyon Varsayılanları (Operation Defaults) | Havalimanı ve transfer şirketi bazında sıralı varsayılan satırlar: geliş ve dönüş saati (SS:DD), kodu ve durumu. Havalimanı zorunludur. |
| Rota Ayarları (Route Settings) | Güzergah > bölge > alt bölge > otel sırasıyla transfer sırası, süre, kilometre ve çarpanlar (aşağıda). |
| Havaalanı Bölge Ayarları (Airport Region Settings) | Aynı ekran; havalimanından doğrudan bölge > alt bölge > otel ayarları. |
| Bölge Kombinasyonları (Region Combinations) | Bir şehirdeki bölgeler ve alt bölgeler arasındaki süre, mesafe ve çarpanlar (aşağıda). |

#### Rota Ayarları ve Havaalanı Bölge Ayarları

İki ekran aynı düzendedir ve dört tablodan oluşur (4.7):

- **Sol üst:** Rota Ayarları'nda güzergahlar (ve bağlı oldukları havalimanı), Havaalanı Bölge Ayarları'nda havalimanları (kod, şehir).
- **Sol alt:** seçili güzergahın / havalimanının **bölgeleri**.
- **Sağ üst:** seçili bölgenin **alt bölgeleri**.
- **Sağ alt:** seçili alt bölgenin **otelleri**.

| Hücre | Anlamı |
|---|---|
| Sıra (Order) | Transfer planında alış / bırakış sırası. |
| Süre (Duration) | Havalimanından (güzergahtan) bu noktaya transfer süresi, SS:DD. |
| Kilometre | Mesafe. |
| Çarpan (Multiply) | Fiyat / maliyet hesabında kullanılan çarpan (ondalıklı). |
| Ters Sıra (Reverse Order) | Dönüş transferinde kullanılan sıra. |
| Zone | Transfer bölgesi numarası (bölge ve alt bölgede). |

- **Bölge Ekle**, havalimanının (Rota Ayarları'nda güzergahın havalimanının) şehrindeki bölgelerden seçtirir. Başka şehirdeki bir bölgeyi eklemek için önce **Farklı şehir** kutusunu işaretleyin. Bölge eklenince sistem o bölgenin alt bölgelerini ve otellerini de ekler.
- **Alt Bölge Ekle** seçili bölgenin, **Otel Ekle** seçili alt bölgenin kayıtlarından seçtirir. Yeni satırların sıra, mesafe ve süresi coğrafi tanımlardaki varsayılanlardan gelir.
- **Listeden sil** bölgeyi alt bölgeleri ve otelleriyle, alt bölgeyi otelleriyle birlikte siler.
- Bir güzergah / havalimanı için aynı bölge, alt bölge ya da otel bir kez bulunur.

#### Bölge Kombinasyonları

Üç tablodan oluşur: solda **şehirler**, sağ üstte seçili şehrin **bölge kombinasyonları** (çıkış bölgesi > varış bölgesi), sağ altta seçili kombinasyonun **alt bölge kombinasyonları**. Sıra, süre, kilometre, çarpan, ters sıra ve zone hücrede düzenlenir.

- **Bölge Ekle** şehrin bölgelerinden seçtirir; sistem yeni bölge ile şehrin diğer bölgeleri arasındaki eksik kombinasyonları iki yönde, sıfır değerlerle ekler. Siz yalnızca süre ve mesafeleri doldurursunuz.
- **Alt Bölge Ekle** seçili kombinasyonun çıkış bölgesinin alt bölgelerinden seçtirir; eksik alt bölge kombinasyonları aynı şekilde eklenir.
- Kombinasyonun çıkış ve varış bölgesi sonradan değiştirilemez. Bu ekranda satır silme yoktur.

#### Operasyon personeli (Rehberler, Transferistler, Sürücüler)

- Rehberler ekranında tür olarak Tur Rehberi ya da Otel Rehberi seçilir; listenin süzgeci türe göre süzer. Transferistler ve Sürücüler ekranında tür ekrandan gelir.
- General sekmesi: ad, tür, şirket, kısa kod, kullanıcı adı, telefon, e-posta, cinsiyet, dil, uyruk, profil, doğum tarihi, geçerlilik tarihleri ve notlar.
- **Languages and operators** sekmesi (yalnızca rehberlerde): rehberin konuştuğu operasyonel diller ve çalıştığı operatörler işaretlenir.
- Personelin iletişim bilgileri rehbere aktarılır; dağıtım listelerinde türüne göre (Tur Rehberi, Transferist, Şoför…) seçilebilir.

## 7. Veri girişi ekranları: alan alan

Bu bölüm en çok kullanılan giriş formlarını alan alan anlatır: hangi alan ne işe yarar, hangileri zorunludur, kaydederken hangi kurallar denetlenir. Her ekranın sonunda adım adım bir **örnek kayıt** vardır.

Tablolardaki **Kural** sütununda "Zorunlu" yazan alan boş bırakılırsa kayıt yapılmaz. Kurallar sunucuda denetlenir; masaüstü, web ve mobilde aynıdır.

### 7.1 Bütün formlarda geçerli kurallar

| Kural | Açıklama |
|---|---|
| İngilizce ad zorunludur | Çok dilli tanımlarda (ortak tanımlar, oteller, operatörler, odalar, turlar) **Name (English)** boş bırakılamaz; form imleci bu alana götürür. Türkçe ad isteğe bağlıdır ama girilmesi önerilir. |
| Tekillik | Ad ve (boş değilse) kod, aktif kayıtlar arasında tekildir. Kapsam ekrana göre değişir: tanım türü içinde, otel içinde, aynı üst kayıt altında… Her ekranın tablosunda yazar. |
| Tarih aralığı | Başlangıç ve bitiş tarihi olan formlarda (**Date from / Date to**, başlangıç / bitiş) bitiş tarihi başlangıçtan önce olamaz. |
| Ondalık sayılar | Fiyat, oran, mesafe gibi alanlara yalnızca sayı yazılır; sayı olmayan değerde "… is not a valid number" uyarısı gelir ve imleç o alana gider. Ondalık ayırıcı Windows bölge ayarınızdakidir. |
| Değiştirilemeyen alanlar | Kaydın türü (ör. şirket türü, ürün tipi, personel türü), odanın oteli, notun sahibi gibi alanlar kayıt oluştuktan sonra değişmez; formda kilitlidir. |
| Aynı anda değişiklik | Siz formu açtıktan sonra başka bir kullanıcı aynı kaydı kaydettiyse "The record was changed by another user" uyarısı gelir. Formu kapatıp kaydı yeniden açın, değişikliğinizi tekrar yapın. |
| Uzunluk | Bir alan izin verilenden uzunsa "One of the values is too long" uyarısı gelir; metni kısaltın. |
| Silme | Silinen kayıt listelerden ve seçim pencerelerinden kalkar; geçmişiyle birlikte saklanır, gerekirse yönetici geri getirebilir. |

#### Çoğu formda bulunan ortak alanlar

| Alan | Açıklama |
|---|---|
| Name / Hint (English, Turkish, user language) | Kaydın adı ve kısa açıklaması (ipucu). Sizin diliniz İngilizce ya da Türkçe değilse kendi dilinizin alanı da görünür. Diğer diller Dil Detayları'ndan girilir (4.5). |
| Code | Kısa kod. Raporlarda ve entegrasyonlarda kullanılır; boş bırakılabilir ama doluysa tekildir. |
| Order | Listede sıralama numarası. Boş (0) bırakılabilir. |
| Icon | Listede ve seçimlerde adın yanında görünen simge (4.4). |
| Status | Aktif / pasif. **Pasif** kayıt yönetim listesinde kalır ama seçim pencerelerinde görünmez; kullanımdan kaldırmak istediğiniz ama silmek istemediğiniz kayıtlar için kullanın. |
| Is default | Seçimlerde varsayılan gelecek kayıt. |
| Is special | Ekrana göre özel anlam taşır (ör. İletişim Kategorileri'nde "acil"). |
| Teknik alanlar | **Truva ID, Reference, Category, Level, Details, Group code, Alternative code** gibi alanlar eski sistemden aktarılan bağlantılar ya da ileride kullanılacak alanlardır. Ne olduğunu bilmiyorsanız değiştirmeyin. |

### 7.2 Ortak tanım kaydı (Coğrafi, Finansal, Ortak tanımlar)

Pansiyon tipleri, oda tipleri, ülkeler, şehirler, bankalar, para birimleri gibi bütün tanımlar aynı üç formdan biriyle girilir. Formdaki **Type** alanı açtığınız ekrandan gelir ve değiştirilemez.

| Alan | Açıklama | Kural |
|---|---|---|
| Name (English / Turkish) | Tanımın adı. | Zorunlu. Ortak ve finansal tanımlarda tür içinde tekil; coğrafi tanımlarda **aynı üst kayıt altında** tekil (iki farklı ülkede aynı adlı şehir olabilir). |
| Code | Kısa kod (ör. pansiyon tipinde "AI", ülkede "TR", para biriminde "EUR"). | Tür içinde tekil. |
| Upper ID (coğrafi) | Üst kayıt: şehrin ülkesi, bölgenin şehri, alt bölgenin bölgesi, havalimanının şehri… | Seçim penceresinden seçilir. |
| Refer ID / Alternative ID (coğrafi) | Türe göre ikinci bağlantılar: ülkenin dili ve para birimi, şehrin operasyon bölgesi ve havalimanı, bölgenin buluşma yeri… | Bağlantısı olmayan türde düz numara alanıdır. |
| ISO alpha-2 / alpha-3 / numeric | Ülke ve para birimlerinde uluslararası kodlar (TR / TUR / 792; EUR / 978). |  |
| Latitude / Longitude, Km / Min to center / airport (coğrafi) | Konum ve merkeze / havalimanına uzaklık. Transfer planlamada kullanılacaktır. | Ondalık sayı. |
| Decimals (finansal) | Para biriminin ondalık basamak sayısı. |  |
| Decimal / Integer value, from / to | Türe göre sayısal değerler (ör. finansal tanımlarda vergi oranı aralığı). | Sayı. |
| Level (Diller, Ülkeler) | Dillerde 1 = sistemde kullanılabilen dil; ülke ve şehirlerde 1 = operasyonel kayıt (seçimlerde bunlar listelenir). | Yönetici değiştirir. |

#### Örnek: yeni pansiyon tipi "Ultra All Inclusive"

1. **Tanımlamalar > Ortak Tanımlar > Pansiyon Tipleri** ekranını açın.
2. Arama kutusuna "ultra" yazarak kaydın zaten olmadığını kontrol edin.
3. **Yeni** düğmesine basın. Type alanı pansiyon tipi olarak gelir.
4. Name (English): "Ultra All Inclusive", Name (Turkish): "Ultra Her Şey Dahil", Code: "UAI".
5. Diğer diller için **Dil Detayları** sekmesine geçin ve **Translate** ile boş dilleri doldurun; çevirileri gözden geçirin.
6. **Save** ile kaydedin. Yeni tip, pansiyon eşleştirme matrisinde yeni bir satır olarak görünür.

### 7.3 Kullanıcı kaydı (yöneticiler için)

**Sistem Tanımları > Kullanıcılar** ekranından açılır.

| Alan | Açıklama | Kural |
|---|---|---|
| First name / Last name | Ad ve soyad. | Ad zorunlu. |
| Full name | Ekranlarda görünen ad. Boş bırakılırsa ad + soyad yazılır. |  |
| Login name | Oturum açarken yazılan kullanıcı adı. | Zorunlu; bütün kullanıcılar içinde tekil. |
| New password | Yeni kullanıcının parolası ya da parola sıfırlama. Boş bırakılırsa parola değişmez. | En az 10 karakter (varsayılan; sistem ayarından değişebilir). |
| E-mail, Phone, Title | İletişim bilgileri; rehbere aktarılır. |  |
| Profile ID | Kullanıcının profili (rolü). Yetkiler büyük ölçüde profilden gelir. | Tam yetkili profili yalnızca tam yetkili kullanıcı atayabilir. |
| Manager ID, Department ID | Yöneticisi ve departmanı. |  |
| Language ID | Arayüz dili. Language code kendiliğinden dolar. | Yalnızca izinli diller seçilebilir. |
| Hire date, Birth date, Gender, Marital status | Personel bilgileri (kişisel veri). |  |
| Status, Black list | Pasif ya da kara listedeki kullanıcı oturum açamaz. |  |

- Kendi kullanıcınızı silemezsiniz.
- Yönetici bir kullanıcının parolasını değiştirdiğinde o kullanıcının açık oturumları kapanır.
- Kullanıcının yetkileri **Kullanıcı Yetkileri** ekranından profilin üzerine eklenebilir (6.1).

#### Örnek: yeni rezervasyon personeli

1. **Kullanıcılar** ekranında **Yeni**'ye basın.
2. First name "Ayşe", Last name "Yılmaz", Login name "ayse.yilmaz" yazın.
3. New password alanına en az 10 karakterlik geçici bir parola yazın.
4. Profile ID için büyüteçle "Rezervasyon" profilini, Department ID için departmanı, Language ID için Türkçe'yi seçin.
5. **Save**. Kullanıcıya kullanıcı adını ve geçici parolayı iletin; ilk girişte profilinden parolasını değiştirmesini isteyin (2.2).

### 7.4 Tur operatörü kartı

| Alan | Açıklama | Kural |
|---|---|---|
| Name (English / Turkish) | Operatörün adı. | Zorunlu; bütün operatörler içinde tekil. |
| Code | Operatörün kısa kodu (ör. "TUI-DE"). Eşleştirme ekranlarında sütun başlığında görünür. | Bütün operatörler içinde tekil. |
| Operator type | Operatörün türü (seçim listesi). Listenin süzgeci bu alana göre çalışır. |  |
| Country, Market | Ülkesi ve pazarı (ör. Almanya, DACH pazarı). | Yalnızca operasyonel ülkeler listelenir. |
| Main operator | Grup içindeki ana operatör. Details sekmesindeki **Under main, Buying / Selling to main** işaretleri bu bağlantıyla birlikte kullanılır. |  |
| Invoicing, Payment | Faturalama ve ödeme şekli. |  |
| Giata / Alter / Group / Account code | Dış sistem kodları ve muhasebe hesap kodu. |  |
| Details: Min / Max rate, Min / Max stay | Fiyat ve konaklama süresi sınırları. | Sayı. |
| Details: Date from / Date to | Çalışma döneminin başı ve sonu. | Bitiş başlangıçtan önce olamaz. |
| Details: Visible to web, Contracting, Operational, Integrated | Operatörün web'de görünmesi, kontrat yapılması, operasyonda kullanılması ve entegrasyonunun açık olması. **Integrated** işaretli operatör eşleştirme matrislerinde sütun olarak görünür. |  |

#### Örnek: yeni operatör ve ilk notu

1. **Tanımlamalar > Tur Operatörleri > Tur Operatörleri** listesinde **Yeni**'ye basın.
2. General: Name (English) "Sunny Holidays", Code "SUNNY", Operator type, Country "Germany", Market seçin.
3. Details: Date from olarak sözleşme başlangıcını girin, **Integrated** ve **Operational** işaretlerini açın.
4. Communication Details: adres, genel e-posta, muhasebe e-postası ve telefonu girin; Yetkililer tablosuna satış müdürünü ünvanıyla ekleyin.
5. **Save**. Kart kaydedilince Notes sekmesi açılır.
6. Notes sekmesinde **New**'e basın, "2027 yazı için kontrat görüşmesi 15.01'de" yazıp sekmedeki **Save**'e basın.
7. Kontrol: Çalışma Alanı > İletişim Rehberi'nde "Sunny Holidays" ve yetkilisi görünür.

### 7.5 Otel kartı

| Alan | Açıklama | Kural |
|---|---|---|
| Name (English / Turkish) | Otelin adı. | Zorunlu; aynı tür (otel / otel grubu) içinde tekil. |
| Code | Otelin kısa kodu. | Aynı tür içinde tekil. |
| Hotel category, Class | Otel kategorisi (ör. Resort, City) ve sınıfı (yıldız). | Ortak Tanımlar'dan seçilir. |
| Sub region, Branch office, Location | Alt bölge (transfer ve operasyonda kullanılır), sorumlu şube ve konumu (sahil, merkez…). |  |
| Hotel group | Otelin bağlı olduğu otel grubu / zincir. | Yalnızca otel grubu kayıtları listelenir. |
| Invoicing, Payment | Faturalama ve ödeme şekli. |  |
| Pricing, Duration, Children | Fiyatlama tipi (kişi / oda başı), süre tipi ve çocuk hesaplama yöntemi. Yeni odalara varsayılan olarak geçer. |  |
| Giata code | GIATA kodu. Otel eşleştirmesinde GIATA sütununa yazılan ilk kod buraya da yazılır. |  |
| Alter code, Account code | Alternatif kod ve muhasebe hesap kodu. |  |
| Details: Min / Max rate, Min / Max stay | Fiyat ve konaklama süresi sınırları. | Sayı. |
| Details: Total rooms / floors / blocks | Otelin oda, kat ve blok sayısı. | Sayı. |
| Details: Distance / Minutes to city / airport | Şehir merkezine ve havalimanına uzaklık (km) ve süre (dakika). | Sayı. |
| Details: Date from / Date to, Date renovated | Çalışma dönemi ve yenilenme tarihi. | Bitiş başlangıçtan önce olamaz. |
| Details: Category | Kaydın türü: 1 otel, 2 otel grubu. Listede seçili süzgeçten gelir. | Değiştirmeyin. |

#### Örnek: yeni otel, belgesi ve odaları

1. **Tanımlamalar > Oteller > Oteller** listesinde süzgeçte **Otel**'i seçin ve **Yeni**'ye basın.
2. General: Name (English) "Blue Bay Resort", Code "BLUEBAY", Class "5*", Hotel category, Sub region "Kemer", Branch office ve Hotel group seçin. Pricing, Duration ve Children alanlarını otelin kontrat yapısına göre seçin.
3. Details: oda sayısını, havalimanına uzaklığı (km ve dakika) girin.
4. Communication Details: adres, telefon, rezervasyon ve muhasebe e-postası, yetkililer (Satış Müdürü, Ön Büro Müdürü…).
5. **Save**. Notes ve Documents sekmeleri açılır.
6. Documents: **Add File** ile otelin fact sheet PDF'ini ekleyin (en çok 30 MB). Belgedeki bilgileri alan alan işlemek için **FactSheet** ekranını kullanın (bkz. 6.4).
7. Odaları girmek için 7.6'ya geçin.

### 7.6 Otel odası

**Oteller > Otel Odaları** ekranında soldan oteli seçip **Yeni**'ye basın; otel alanı dolu gelir.

| Alan | Açıklama | Kural |
|---|---|---|
| Hotel | Odanın oteli. | Zorunlu; kayıttan sonra değiştirilemez. |
| Name (English / Turkish) | Oda adı (ör. "Double Room Sea View"). | Zorunlu (İngilizce); İngilizce ve Türkçe ad **aynı otelde** tekil. |
| Room code | Yeni odada sistem verir; değiştirilemez. | Otomatik. |
| Order | Otel içindeki sıra. Normal odalar kayıttan sonra 1..N diye yeniden numaralanır; 90 ve üzeri özel odalar içindir. |  |
| Room type, Room view, Building | Oda tipi (DBL, SGL, FAM…), manzarası ve binası. Boş bırakılırsa varsayılan yazılır; manzara oda adından tahmin edilir. |  |
| Room count | Otelde bu tipten kaç oda olduğu. | Sayı. |
| Allotment type, Pricing, Duration, Children | Kontenjan tipi, fiyatlama, süre ve çocuk hesaplama yöntemi. | Boşsa varsayılan yazılır. |
| Alter / Group / Hotel / Base code | Oda için alternatif kodlar. Boş bırakılırsa sıra numarası; baz kodu boşsa odanın kendi kodu yazılır. |  |
| Capacity: Min / Max adult, child, infant | Odada kalabilecek en az ve en çok yetişkin, çocuk ve bebek sayısı. | Sayı. |
| Capacity: Std bed, Total beds, Min / Max pax | Standart yatak sayısı, toplam yatak ve toplam kişi sınırı. Max pax 0 ise yetişkin + çocuk üst sınırı alınır; Std bed boşsa en az yetişkin sayısı yazılır. | Sayı. |
| Capacity: Age of infant / child, Child ages | Bebek yaşı üst sınırı ve çocuk yaş bantları (her çocuk için bantlar ve indirim yüzdeleri). Bebek yaşı boşsa otelin diğer odalarından alınır. |  |
| Capacity: Min / Max rooms | Bir rezervasyonda en az / en çok oda. | Sayı. |

#### Oda kombinasyonlarının üretimi

Oda her kaydedildiğinde sistem kapasiteye göre bütün kişi kombinasyonlarını üretir. Kurallar:

- Yetişkin + çocuk sayısı **Max pax**'ı geçmez; yetişkinlere özel otelde çocuklu kombinasyon üretilmez.
- Yetişkin çarpanı: 1 yetişkin 1,5; standart yatağa kadar yetişkin sayısı; standart yatağın üstündeki her yetişkin 0,7.
- Çocuk çarpanı her çocuğun yaş bandındaki indirimden hesaplanır (ör. %100 indirim = 0, %50 indirim = 0,5).
- Bebekli kombinasyonlar görünmez (Visible kapalı) gelir. **Active / Visible** işaretleri sekmede tıklandığı anda kaydedilir ve kapasite değişmedikçe korunur.

#### Örnek: deniz manzaralı çift kişilik oda

1. **Otel Odaları** ekranında soldan "Blue Bay Resort"u seçin, **Yeni**'ye basın.
2. General: Name (English) "Double Room Sea View", Name (Turkish) "Deniz Manzaralı Çift Kişilik Oda", Room type "DBL", Room view "Sea".
3. Capacity: Min adult 1, Max adult 3, Max child 2, Max pax 4, Std bed 2, Age of infant 2; çocuk yaş bantlarını girin (ör. 1. çocuk 0–6,99 %100, 7–12,99 %50).
4. **Save**.
5. **Room Combinations** sekmesini açın; 1+0, 2+0, 2+1, 2+2, 3+0, 3+1… kombinasyonlarının üretildiğini ve çarpanları kontrol edin. Satmak istemediğiniz kombinasyonun **Active** işaretini kaldırın.

### 7.7 Eşleştirme girişi

Eşleştirme ekranlarında form yoktur; kodlar doğrudan matris hücresine yazılır (6.4). Sunucu kuralları:

- Otel, oda, operatör, sezon ve pansiyon tipi geçerli ve aktif olmalıdır.
- Bir operatör için bir otel (odada otel + sezon + oda) bir kez eşleşir; aynı hücreye ikinci kayıt açılmaz, mevcut kayıt güncellenir.
- Otel ve oda hücrelerine birden çok kod ";" ile yazılır; aynı kod birden çok otelde kullanılabilir. Pansiyon hücresinde tek kod (en çok 6 karakter) olur.

#### Örnek: yeni otelin operatör kodları

1. **Oteller > Otel Eşleştirme** ekranında arama kutusuna "blue bay" yazın.
2. "SUNNY" sütunundaki hücreye tıklayıp operatörün otel kodunu yazın (ör. "AYT1234"). İki kod varsa "AYT1234;AYT1235".
3. Tab ile ya da fareyle başka hücreye geçin: kod kaydedilir. Hata olursa hücre eski değerine döner ve başlıkta neden yazar.
4. GIATA sütununa GIATA kodunu yazın; otel kartındaki GIATA kodu da güncellenir.
5. **Otel Oda Eşleştirme** ekranında otel olarak "Blue Bay Resort"u, sezon olarak 2027'yi seçin ve oda kodlarını aynı şekilde girin.

### 7.8 Tur ve ürün kartı

| Alan | Açıklama | Kural |
|---|---|---|
| Name (English / Turkish), Code | Turun / ürünün adı ve kodu. | İngilizce ad zorunlu; ad ve kod aynı ürün tipi içinde tekil. |
| Product type | Tur, restoran, gezilecek yer ya da genel. Açtığınız ekrandan gelir. | Kayıttan sonra değiştirilemez. |
| Region from | Turlarda kalkış şehri (operasyonel şehirler); diğer ürünlerde alt bölge. Region to ve Region alanları buradan doldurulur. |  |
| Branch office, Total days / hours / kilometer | Turu düzenleyen şube, süre ve mesafe (yalnızca turlarda). | Sayı. |
| Invoicing company | Faturayı kesen tur şirketi (turlar dışındaki ürünlerde). |  |
| Class, Group | Yalnızca gezilecek yerlerde: yerin sınıfı ve türü (müze, ören yeri…). |  |
| Date from / Date to, Min / Max stay | Satış dönemi ve süre sınırları. | Bitiş başlangıçtan önce olamaz. |
| Notes sekmesi (turlar) | Genel, operasyon, muhasebe, otel, iç ve diğer notlar; turun yapıldığı günler (Pazartesi–Pazar). | Notların toplam uzunluğu sınırlıdır; aşılırsa uyarı gelir. |
| Regions and operators sekmesi (turlar) | Turun satıldığı bölgeler ve operatörler (işaretli listeler), serbest metin detaylar. | Uzunluk sınırı var. |

#### Örnek: Pamukkale turu

1. **Turlar > Turlar** ekranında **Yeni**.
2. Name (English) "Pamukkale Day Trip", Code "PAM01", Region from "Antalya", Total days 1, Total kilometer 520.
3. Notes sekmesinde operasyon notu ("Alış 05:00, kahvaltı yolda") ve tur günlerini (Salı, Cuma) işaretleyin.
4. Regions and operators sekmesinde turun satıldığı bölgeleri ve operatörleri işaretleyin.
5. **Save**.

### 7.9 Şirket kartı (tur, transfer, uçuş şirketleri)

| Alan | Açıklama | Kural |
|---|---|---|
| Company name | Şirketin kısa / ticari adı. | Zorunlu; aynı tür içinde tekil. |
| Official name | Resmî ünvanı (fatura için). |  |
| Code | Kısa kod. | Aynı tür içinde tekil. |
| Company role | Şirketin türü; açtığınız ekrandan gelir. | Kilitli, değiştirilemez. |
| Main company, Country | Bağlı olduğu ana şirket ve ülkesi. |  |
| Payment method, Payment day type, Payment day, Payment currency, Credit limit | Ödeme koşulları: ödeme şekli, vade tipi ve günü, ödeme para birimi, kredi limiti. | Sayı alanları. |
| Opened / Closing date | Çalışmaya başlama ve bitiş tarihi. |  |
| Accounting, Operational, Black list | Muhasebede ve operasyonda kullanılır işaretleri; kara liste. |  |
| Communication Details | Adres, vergi dairesi / numarası, e-posta, telefon, yetkililer. | Rehbere aktarılır. |

### 7.10 Operasyon personeli (rehber, transferist, şoför)

| Alan | Açıklama | Kural |
|---|---|---|
| Name | Personelin adı soyadı. | Zorunlu; aynı tür içinde tekil. |
| Type | Tur Rehberi, Otel Rehberi, Transferist, Şoför. Rehberler ekranında seçilir; diğer ekranlarda ekrandan gelir. | Yalnızca yeni kayıtta seçilir. |
| Company | Çalıştığı şirket (transfer / tur şirketi). |  |
| Short code, User name | Kısa kod ve (varsa) sistemdeki kullanıcı adı. |  |
| Phone, E-Mail | İletişim; rehbere aktarılır. |  |
| Gender, Language, Nationality, Birthdate | Kişisel bilgiler. Language yalnızca operasyonel dillerden seçilir. |  |
| Profile | Mobil / portal kullanımı için profil. |  |
| Date from / Date to | Çalışma dönemi (ör. sezonluk sözleşme). | Bitiş başlangıçtan önce olamaz. |
| Languages and operators (rehberler) | Konuştuğu diller ve çalıştığı operatörler (işaretli listeler), serbest metin detaylar. | Uzunluk sınırı var. |

#### Örnek: Almanca konuşan tur rehberi

1. **Turlar > Rehberler** ekranında **Yeni**.
2. Name "Mehmet Demir", Type "Tour Guide", Phone ve E-Mail, Date from / Date to olarak sezon başı ve sonu.
3. Languages and operators sekmesinde Almanca ve İngilizce'yi, çalıştığı operatörleri işaretleyin.
4. **Save**. Rehber, İletişim Rehberi'nde ve dağıtım listelerinin "Tour Guide" kategorisinde görünür.

### 7.11 Rehbere kişi ekleme

| Alan | Açıklama | Kural |
|---|---|---|
| Contact name | Kişi ya da kurumun adı. | Zorunlu |
| Phone, Phone 2, E-Mail | İletişim bilgileri. | En az bir telefon ya da e-posta zorunlu. Aynı ad ve telefonla ikinci kayıt açılamaz. |
| Organisation, Title | Kurumu ve ünvanı. |  |
| Category | Rehber kategorisi (Polis, Hastane, Belediye, Kişisel…). Acil kategorideki kayıt Acil Numaralar'da görünür. |  |
| Region | Bölgesi; acil numaraları bölgeye göre bulmak için. |  |
| Fax, Address, Notes | Ek bilgiler. |  |
| Private | İşaretliyse kaydı yalnızca siz görürsünüz. |  |

#### Örnek: bölge hastanesini acil numaralara ekleme

1. **Çalışma Alanı > Rehber > Acil Numaralar** ekranında **Yeni**.
2. Contact name "Kemer Devlet Hastanesi", Category "Hospital", Region "Kemer", Phone, Address.
3. **Save**. Kayıt hem Acil Numaralar'da hem İletişim Rehberi'nde görünür.

### 7.12 İş (görev) kaydı

| Alan | Açıklama | Kural |
|---|---|---|
| Subject | İşin başlığı. | Zorunlu |
| Category | İş kategorisi (Rezervasyon, Transfer, Muhasebe…). |  |
| Status, Priority | Durum ve öncelik. Boş bırakılırsa Open ve Normal yazılır. | Listedeki değerlerden biri olmalı. |
| Progress | Tamamlanma yüzdesi. Status Completed olunca 100 olur; tamamlanmamış işte en çok 99 tutulur. |  |
| Start date / End date | Başlangıç ve bitiş (son) tarihi. | Bitiş başlangıçtan önce olamaz. |
| Responsible | İşin atandığı kullanıcı; atandığında bildirim alır. |  |
| Department | İlgili departman. |  |
| Type | İşin ekranı (iş, talep, tekrarlayan iş); açtığınız ekrandan gelir. | Formda kilitli. |
| Parent task | Üst işin numarası; tekrarlayan işlerin maddeleri için. | Geçerli bir iş olmalı. |
| Description | Ayrıntılı açıklama (çok satırlı). |  |
| Private | Kişisel iş: yalnızca siz görürsünüz, bildirim üretmez. | Ortak işi yalnızca açan kişi kişisele çevirebilir. |

#### Örnek: transfer saat değişikliği için ekip işi

1. **Çalışma Alanı > Görevler > Ekip İşleri** ekranında **Yeni**.
2. Subject "Sunny Holidays 12.07 varış transfer saatleri güncellenecek", Category "Transfer", Priority "High".
3. End date olarak işin son gününü, Responsible olarak transfer sorumlusunu seçin; Description'a uçuş bilgisini yazın.
4. **Save**. Sorumlu kişiye bildirim gider ve iş onun İşlerim ekranında görünür.
5. Sorumlu işi bitirince Status'u **Completed** yapar; siz "açtığınız iş tamamlandı" bildirimi alırsınız.

### 7.13 Takvim kaydı

| Alan | Açıklama | Kural |
|---|---|---|
| Subject | Etkinliğin başlığı. | Zorunlu |
| Start date | Başlangıç günü. | Zorunlu |
| Start time / End time | Saat SS:DD biçiminde (ör. 09:30). | Biçim dışı saat kabul edilmez. |
| End date | Bitiş günü; boşsa başlangıç günü. | Bitiş başlangıçtan önce olamaz. |
| All day | Tüm gün süren kayıt; saatler yok sayılır. |  |
| Event type, Place, Region | Tür, yer ve bölge. |  |
| Responsible, Department | Sorumlu (nöbette nöbetçi) ve departman. | Boşsa kaydı açan. |
| Reminder | Kaç dakika önce hatırlatılacağı; -1 yok. |  |
| Private | Kişisel kayıt. | Ortak kaydı yalnızca açan kişi kişisele çevirebilir. |

#### Örnek: operatör ziyareti toplantısı

1. **Takvim > Ekip Takvimi** ekranında toplantı gününe çift tıklayın (ya da **New**).
2. Subject "Sunny Holidays ürün müdürü ziyareti", Event type "Meeting", Place "Merkez ofis toplantı salonu".
3. Start time 10:00, End time 11:30, Reminder 30.
4. **Save**. Toplantıdan 30 dakika önce sorumlu kişiye hatırlatma bildirimi gelir.

### 7.14 Not ve dağıtım listesi

- **Not:** Title ya da Note (metin) alanlarından en az biri zorunludur; başlık boşsa metnin ilk satırı başlık olur. Date devir notlarında vardiya günüdür. Pinned notu listenin üstüne sabitler.
- **Dağıtım listesi:** Name zorunludur. Üyeler yalnızca rehberdeki aktif kayıtlardan seçilir; başkasının kişisel (Private) kaydı listeye eklenemez.

#### Örnek: vardiya devir notu

1. **Görevler > Vardiya Devir Notları** ekranında **Yeni**. Date bugünün tarihiyle gelir.
2. Note alanına açık kalan işleri yazın: "Oda 312 geç çıkış onaylandı; 02:30 havalimanı transferi şoförü teyit edilecek."
3. **Save**. Sonraki vardiya notu aynı ekranda en üstte görür.

### 7.15 Araç kartı

| Alan | Açıklama | Kural |
|---|---|---|
| Vehicle No | Aracın iç numarası. | Zorunlu; bütün araçlar içinde tekil. |
| Plate | Plaka. | Boş değilse tekil. |
| Name | Aracın adı (ör. "Sprinter 16+1 - 07 ABC 123"). | Zorunlu |
| Vehicle Type, Model, Brand | Araç tipi, modeli ve markası. Model boşsa tipin modeli, marka boşsa modelin markası yazılır. | Seçimler birbiriyle tutarlı olmalı (tipin modeli, modelin markası). |
| Fuel Type | Yakıt tipi. |  |
| Transfer Company, Driver | Aracın ait olduğu transfer şirketi ve şoförü (Sürücüler ekranından). |  |
| Operation Type | Aracın operasyondaki kullanımı (seçim listesi). |  |
| Total Seats, Minimum Pax, Max pax | Koltuk sayısı ve taşıyabileceği en az / en çok yolcu. Boşsa araç tipindeki kişi aralığı yazılır. | Sayı. |
| Phone | Araçtaki telefon. |  |
| Date from / Date to | Aracın hizmette olduğu dönem. | Bitiş başlangıçtan önce olamaz. |
| Details: Traffic / Vehicle Insurance, Vehicle Check Date, Check Duration | Trafik sigortası, kasko ve muayene tarihleri, muayene süresi. |  |
| Details: Kilometer, Begin / End Kilometer, Consumption, Fuel Limit | Kilometre ve yakıt bilgileri. | Sayı. |
| Details: RFID, Net ID, Tag ID, Barcode | Araç takip ve tanıma kodları. |  |

### 7.16 Uçuş kodu

| Alan | Açıklama | Kural |
|---|---|---|
| Flight Code | Uçuş numarası (ör. "XQ 140"). | Zorunlu; tekil. |
| Name | Uçuşun adı. Boş bırakılırsa koddan ve rotadan oluşturulur. |  |
| Carrier Company, Aircraft | Havayolu (Uçuş Şirketleri) ve uçak modeli. |  |
| Origin Airport, Takeoff | Kalkış havalimanı ve kalkış saati (SS:DD). |  |
| Destination Airport, Landing | Varış havalimanı ve iniş saati (SS:DD). |  |
| Transfer Airport, Transfer landing / takeoff | Aktarmalı uçuşta ara havalimanı ve oradaki iniş / kalkış saatleri. |  |
| Connection, Return flight | Bağlantı uçuşu ve dönüş uçuşu (başka uçuş kodları). | Başka uçuşun bağlantısı olan uçuş silinemez. |
| Seats, Max seats | Koltuk sayıları. | Sayı. |
| Date from / Date to | Uçuşun geçerli olduğu dönem. | Bitiş başlangıçtan önce olamaz. |
| IATA code, Connection code, Alter code | Ek kodlar. Havalimanı kodları seçilen havalimanından yazılır. |  |

### 7.17 Örnek: yeni bölge için transfer ayarları

Antalya Havalimanı'ndan hizmet verilen yeni bir bölgenin transfer sürelerini tanımlamak:

1. **Tanımlamalar > Araç Operasyonu > Havaalanı Bölge Ayarları** ekranını açın; sol üstte "Antalya Airport" satırını seçin.
2. Sol alttaki bölgeler tablosunun **Bölge Ekle** düğmesine basın, listeden bölgeyi (ör. "Kemer") seçin. Bölge; alt bölgeleri ve otelleriyle birlikte eklenir.
3. Kemer satırında **Süre** hücresine 01:00, **Kilometre** hücresine 45, **Sıra** hücresine transfer sırasını yazın. Her hücreden çıktığınızda değer kaydedilir.
4. Sağ üstte Kemer'in alt bölgeleri görünür. Her alt bölge için süre ve kilometreyi düzeltin (ör. Göynük 00:50 / 38 km, Tekirova 01:15 / 60 km).
5. Bir alt bölge seçip sağ alttaki otellerin sıra ve sürelerini kontrol edin. Listede olmayan yeni bir otel için **Otel Ekle**'yi kullanın.
6. Aynı bölge bir güzergahta da kullanılıyorsa **Rota Ayarları** ekranında güzergahı seçip aynı adımları uygulayın.
7. Bölgeler arası süreler için **Bölge Kombinasyonları**'nda şehri (Antalya) seçin; **Bölge Ekle** ile Kemer'i ekleyin ve oluşan kombinasyonların süre ve kilometrelerini doldurun.

### 7.18 Örnek: yeni bir turun operasyon tanımları

7.8'de oluşturulan "Pamukkale Day Trip" turunun operasyon bilgilerini girmek:

1. **Turlar > Tur Detayları:** solda turu seçin. Sağ üstte **Restoranlar** kategorisini, sağ altta öğle yemeği yapılan restoranı seçip **Seçileni Ekle**'ye basın. Aynı şekilde **Gezilecek Yerler**'den Pamukkale Travertenleri ve Hierapolis'i ekleyin. Hizmet satırlarında Gün = 1 ve **Varış Saati** (ör. 11:30, 13:00) girin.
2. **Turlar > Otel Alış Zamanları:** solda turu seçin. Benzer bir tur varsa **Kopyala** ile onun alış noktalarını alın; yoksa **Bölge Ekle** ile Kemer, Antalya Merkez gibi bölgeleri ekleyin. Alt bölge satırlarında alış **Saat**'ini (ör. 04:45) ve **Sıra**'yı düzenleyin; gerekirse alt bölgeyi seçip otel bazında saatleri değiştirin.
3. **Turlar > Satış Parametreleri:** turu seçin, **Haftanın günleri**'nde Salı ve Cuma'yı işaretleyip **Güncelle**'ye basın. Tabloda bu günler yeşil görünür. Kontenjan dolan bir günün hücresine tıklayarak satışı durdurun (kırmızı).

## 8. Sık karşılaşılan uyarılar

| Uyarı / durum | Nedeni ve çözümü |
|---|---|
| Geçersiz kullanıcı adı veya parola | Bilgileri kontrol edin; Caps Lock açık olmasın. Parolanızı unuttuysanız yöneticinize başvurun. |
| Hesap geçici olarak kilitlendi | Çok sayıda hatalı deneme yapıldı. Kilit süresi dolunca (varsayılan 15 dk) yeniden deneyin. |
| Oturum geçersiz; yeniden giriş yapın | Parolanız değişti ya da oturumunuz kapatıldı. Yeniden giriş yapın. |
| Sunucuya bağlanılamıyor | Sunucu adresini ve ağ bağlantınızı kontrol edin; sorun sürerse bilgi işlem birimine başvurun. |
| Aynı ad / kod zaten var | Tekillik kuralı. Farklı bir ad ya da kod girin veya mevcut kaydı kullanın. |
| Yetkiniz yok | Bu işlem için yetkiniz bulunmuyor. Yöneticinizden ilgili formda yetki isteyin. |
| This form is not available yet | Ekran henüz geliştirilmedi (bkz. bölüm 10). |
| Kayıt değiştirilemez / bu alan değiştirilemez | Kaydın türü, odanın oteli, eşleştirmenin anahtarı gibi alanlar kayıttan sonra değişmez; gerekiyorsa yeni kayıt açın. |
| Rehber kaydı salt okunur | Kayıt bir karttan (otel, operatör, kullanıcı…) geliyor. Kartın İletişim Detayları sekmesinden değiştirin. |
| Dosya çok büyük | Otel dosyaları en çok 30 MB olabilir. |
| Alt işi olan iş silinemez | Önce alt işleri silin ya da başka işe bağlayın. |
| Saat biçimi hatalı | Takvimde saati SS:DD biçiminde yazın (ör. 14:00). |

Beklenmeyen bir hata mesajında bir **referans numarası** görürseniz bunu not edip destek ekibine iletin; hata kaydını bu numarayla bulurlar. Programın kendi kayıtları bilgisayarınızda %APPDATA%\HappyVerse\Desktop\Logs klasöründedir.

## 9. Klavye kısayolları

| Tuş | Nerede | İşlevi |
|---|---|---|
| Enter | Giriş formları | Sonraki alana geçer |
| F4 / çift tıklama | Seçim ve simge alanları | Seçim penceresini açar |
| Delete | Seçim ve simge alanları | Seçimi kaldırır |
| Çift tıklama | Listeler | Seçili kaydı açar |
| Ctrl+Enter | Mesajlaşma | Mesajı gönderir |
| Enter / çift tıklama | Bildirim Merkezi | Bildirimin kaydını açar, okundu yapar |
| Boşluk | Dağıtım listesi üyeleri | Kişiyi seçer / seçimi kaldırır |
| Boşluk / tıklama | Satış Parametreleri | Günün satışını durdurur / açar |
| Enter | Asistan | Soruyu gönderir |
| Tab / başka hücre | Çok tablolu ekranlar, eşleştirme | Hücredeki değeri kaydeder |
| Esc | Mesaj pencereleri | Pencereyi kapatır (No / OK) |
| Alt+F4 | Ana pencere | Programdan çıkış (onaylı) |

## 10. Henüz kullanılamayan bölümler

Aşağıdaki bölümler menüde görünür, ancak bu sürümde ekranları hazır değildir. Geliştirildikçe bu kılavuza eklenecektir.

- **Kontratlar:** otel, tur, transfer ve hizmet kontratları, yield.
- **Operasyon:** rezervasyon, tur ve transfer operasyonu, online işlemler (Operasyon > Turlar altındaki Kokteyl Saatleri hazırdır).
- **Back Office:** hesaplaşma, fatura, ödeme ve muhasebe ekranları.
- **Çalışma Alanı:** Paylaşılan Dosyalar.
- **Tanımlamalar:** operatör kod eşleştirmeleri, operatör etiketleri, kokteyl bilgileri (operatör); Anadolu Turları; uçuş planı ve uçuş kontenjanı; operatör API kullanıcıları.
- **Raporlar** ve **web / mobil** uygulamalar.
