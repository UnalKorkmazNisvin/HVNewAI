/* HappyVerse API Server - yetkiler
   Bu dosyanın yerini saklı yordam script'leri aldı; API artık tablolara doğrudan erişmez.
   Yetkiler 003_caption_procedures.sql ve 004_auth_procedures.sql dosyalarının sonundadır.
   Daha önce verilen tablo yetkileri geri alınabilir (hesap adını kendi ortamınıza göre değiştirin): */
-- REVOKE SELECT, INSERT, UPDATE ON tssystem.Captions FROM [hv_api];
-- REVOKE UPDATE ON OBJECT::tssystem.CaptionID FROM [hv_api];
-- REVOKE SELECT ON tssystem.Users FROM [hv_api];
-- REVOKE SELECT, INSERT, UPDATE ON SCHEMA::auth FROM [hv_api];
