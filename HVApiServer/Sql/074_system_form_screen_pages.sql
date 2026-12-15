/* ============================================================================
   HappyVerse - Form kaydıyla birlikte ekran listesi satırı (14.12.2026)
   Bir kez çalışır (numaralı script). Önce 073 çalışmış olmalıdır.
   System > Forms'ta (Type 1013) form kaydı eklenirken / düzenlenirken açacağı ekran (tablo adı + kayıt türü)
   aynı formda girilir; [system].[CrudSystem] [system].[ScreenPages] satırını ekler, günceller ya da (ekran
   boşaltılınca, form silinince) silinmiş işaretler. Ekranı değiştirmek yalnızca tam yetkili profile açıktır
   (ekran listesi yazması gibi; 073); değişmeyen ekran yetki istemez. [system].[GetSystemItem] ScreenEntity /
   ScreenRecordType kolonlarını döndürür. Yordamların önceki tanımı 007'dedir; gövde aynen alınıp yalnızca bu
   bölümler eklendi.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/* [system].[GetSystemItem]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[GetSystemItem]: see 075';
GO
/* [system].[CrudSystem]: tanımı 075_system_forms_single_point.sql'dedir. Bir nesne tek numaralı script'te tanımlanır
   (TestSqlScriptsContract); sonraki script şemayı değiştirdiği için tanım oraya taşındı (Ö4, 15.12.2026). */
PRINT N'[system].[CrudSystem]: see 075';
GO
