/* ============================================================================
   HVMcpServer için salt okunur login.
   Parola dosyada durmaz; sqlcmd ortam değişkenini betik değişkeni olarak okur:
     set HVMCP_PASSWORD=<parola>
     sqlcmd -S NISWIN52\MSSQLSERVER01 -d master -E -C -b -i create_reader_login.sql
     set HVMCP_PASSWORD=
   Aynı parola Claude masaüstünde uzantının Password alanına girilir (Credential Manager).
   Login zaten varsa parolası değişmez; değiştirmek için rotate_reader_password.sql.
   Tekrar çalıştırılabilir (login / kullanıcı varsa yeniden oluşturulmaz; yetkiler yeniden verilir).
   ============================================================================ */
USE [master];
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE [name] = N'hv_mcp_reader')
    CREATE LOGIN [hv_mcp_reader] WITH PASSWORD = N'$(HVMCP_PASSWORD)', CHECK_POLICY = ON, DEFAULT_DATABASE = [HAPPYCORES];
GO
USE [HAPPYCORES];
GO
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE [name] = N'hv_mcp_reader')
    CREATE USER [hv_mcp_reader] FOR LOGIN [hv_mcp_reader];
GO

-- Okuma ve tanım görme (yordam / fonksiyon metinleri): yalnızca system ve core şemaları.
GRANT SELECT, VIEW DEFINITION ON SCHEMA::[system] TO [hv_mcp_reader];
GRANT SELECT, VIEW DEFINITION ON SCHEMA::[core]   TO [hv_mcp_reader];

-- common şeması (01.12.2026): önce yalnızca tanım görme (tablo, kolon, yordam metni; veri okunmaz).
-- Tablolar incelenip kişisel / gizli kolonlar (parola, token vb.) belirlendikten sonra SELECT yetkisi
-- bu kolonlar DENY edilerek ayrıca verilir.
GRANT VIEW DEFINITION ON SCHEMA::[common] TO [hv_mcp_reader];

-- Eski tscommon şeması: yalnızca tanım görme (eski yordamlardan alanların anlamını çıkarmak için; veri okunmaz).
-- 139_drop_legacy_ts_schemas.sql çalıştıysa şema yoktur.
IF SCHEMA_ID(N'tscommon') IS NOT NULL
    GRANT VIEW DEFINITION ON SCHEMA::[tscommon] TO [hv_mcp_reader];

-- common şemasında veri okuma: kişi tablosundaki parola ve token kolonları hariç.
GRANT SELECT ON SCHEMA::[common] TO [hv_mcp_reader];
DENY SELECT ON OBJECT::[common].[Persons]        ([Password], [Token]) TO [hv_mcp_reader];
DENY SELECT ON OBJECT::[common].[PersonsHistory] ([Password], [Token]) TO [hv_mcp_reader];

-- auth şemasına (parola özetleri, refresh token'lar, giriş denemeleri) hiçbir yetki verilmez;
-- yanlışlıkla verilecek bir yetkiye karşı açıkça da kapatılır.
DENY SELECT ON SCHEMA::[auth] TO [hv_mcp_reader];

-- Eski parola ve token kolonları okunamaz (güncel tablo ve temporal geçmiş tablosu).
DENY SELECT ON OBJECT::[system].[Users]        ([Password], [Token]) TO [hv_mcp_reader];
DENY SELECT ON OBJECT::[system].[UsersHistory] ([Password], [Token]) TO [hv_mcp_reader];

-- Eski giriş günlüğündeki parola / token ve kullanıcı işlemlerindeki token okunamaz (19.12.2026).
DENY SELECT ON OBJECT::[system].[UsersLogins] ([LoginPassword], [LoginToken]) TO [hv_mcp_reader];
DENY SELECT ON OBJECT::[system].[UserActions] ([Token]) TO [hv_mcp_reader];
GO
