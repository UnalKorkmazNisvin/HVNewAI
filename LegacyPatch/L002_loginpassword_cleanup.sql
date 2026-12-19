/* ============================================================================
   L002 - Giriş günlüğündeki eski parolaların silinmesi (geri alınamaz)

   L001'den önce girilen her parola (hatalı denemeler dahil) [UsersLogins].[LoginPassword]
   kolonunda duruyor. Bu betik kolonu boş metne çevirir; satırlar ve diğer kolonlar kalır.
   Tek UPDATE ile çalışır (HAPPYCORES kopyasında 87.020 satır); yoğun saatte çalıştırmayın.
   Önce L001 uygulanmalı, yoksa yeni girişler kolonu yeniden doldurur.
   Çalıştırmadan önce yedek alın.

   Hedef tablo sqlcmd değişkeniyle verilir:
     HAPPYCORES kopyası : -v LoginsTable="[system].[UsersLogins]"
     Eski canlı sistem  : -v LoginsTable="[tssystem].[UsersLogins]"

   sqlcmd -S <sunucu> -d <veritabanı> -E -C -b -v LoginsTable="[system].[UsersLogins]" -i L002_loginpassword_cleanup.sql
   ============================================================================ */
SET NOCOUNT ON;
GO
IF (COL_LENGTH(N'$(LoginsTable)', N'LoginPassword') IS NULL)
BEGIN
  THROW 50000, N'L002: hedef tabloda LoginPassword kolonu yok.', 1;
END
IF EXISTS (SELECT 1 FROM sys.tables WHERE [object_id] = OBJECT_ID(N'$(LoginsTable)') AND [temporal_type] = 2)
BEGIN
  PRINT N'UYARI: tablo temporal; eski değerler geçmiş tablosunda kalır ve ayrıca temizlenmelidir.';
END
GO
UPDATE $(LoginsTable) SET
       [LoginPassword] = N''
WHERE  [LoginPassword] <> N'';
PRINT N'L002: ' + CONVERT(nvarchar(20), @@ROWCOUNT) + N' satır temizlendi.';
GO
