/* ============================================================================
   HappyVerse - Eski login yordamı kopyasının kaldırılması (İ14, 19.12.2026)
   Kullanıcı kararı 19.12.2026: [system].[UserLogin] silinir.
   Bu yordam eski sistemin login yordamının kopyasıdır ve 'happyverse.admin' için parolasız giriş
   dalı, parolayı günlüğe yazma ve istemciye geri döndürme davranışlarını taşır. Yeni sistem
   (auth şeması, HVApiServer) onu çağırmaz; 19.12.2026'da API, masaüstü, testler ve system / core
   şemalarındaki yordam metinlerinde çağrısı yoktu.
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET NOCOUNT ON;
GO
DROP PROCEDURE IF EXISTS [system].[UserLogin];
GO
PRINT N'083: [system].[UserLogin] kaldırıldı.';
GO
