/* ============================================================================
   HappyVerse - [common].[HotelFiles]: otel dosyaları, veritabanında (05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 047_system_entityformid_fixed.sql çalışmış olmalıdır.

   Kullanıcı kararı 05.12.2026: dosya [File] (varbinary(max)) kolonunda saklanır; [FilePath] yalnızca dosya
   adıdır (yol değil). Dosya başına üst sınır 10 MB (10.485.760 bayt).
   API ikili veriyi taşımadığı için dosya JSON'da Base64 metnidir: yazarken @FileContent, okurken
   [FileContent] (yalnızca tek kayıt yordamı; liste dosyayı taşımaz, [FileSize] verir).
   Tablo temporal'dır: dosya satırı değiştiğinde ya da silindiğinde (Active = 9) eski satır dosyasıyla
   birlikte tarihçe tablosuna kopyalanır. Bu yüzden dosyanın kendisi UPDATE ile değişmez (yeni dosya
   eklenir, eskisi silinir); UPDATE yalnızca açıklama ve sırayı değiştirir.
   [FileType]: tanımlı değil, varsayılan (1) bırakılır.
   Yetki: [system].[EntityFormID]('HotelFiles', 0) = Hotels 10183. Liste ve dosya Read (10444), CREATE 10443,
   UPDATE 10442, DELETE 10441.

   Yordamlar: GetHotelFilesList (otelin dosyaları, dosyasız), GetHotelFilesItem (dosya dahil), CrudHotelFiles.
   İ5 (19.12.2026): dosya ayrı tabloya ([common].[HotelFileContents]) ve API'de Base64'süz akışa taşındı;
   üç yordam 081'dedir, burada yalnızca index kalır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Otelin dosyaları bu indeksle okunur. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE [name] = N'IX_common_HotelFiles_Hotel'
               AND [object_id] = OBJECT_ID(N'[common].[HotelFiles]'))
    CREATE INDEX [IX_common_HotelFiles_Hotel]
        ON [common].[HotelFiles] ([HotelID], [Active])
        INCLUDE ([FileOrder]);
GO

PRINT N'[common].[GetHotelFilesList]: see 081';
PRINT N'[common].[GetHotelFilesItem]: see 081';
PRINT N'[common].[CrudHotelFiles]: see 081';
GO
