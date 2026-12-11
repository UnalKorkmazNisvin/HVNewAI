/* ============================================================================
   HappyVerse - [system].[EntityFormID]: sabit eşleme, [system].[EntityForms] devre dışı (05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER).

   Kullanıcı kararı 05.12.2026: menü ve ekranlar yalnızca [system].[System] (modüller 1012, formlar 1013)
   kayıtlarından kurulur; [system].[EntityForms] tablosu kullanılmaz. İstemci tabloyu zaten okumuyordu
   (HVDesktop uFormPages.C_PAGES). Sunucuda tek bağımlılık yetki kontrolüydü: [system].[RequireGrant] formu
   bu fonksiyondan alır. Eşleme artık burada sabittir; tablo silinmez, yalnızca okunmaz ve yazılmaz.
     - Değerler 05.12.2026'daki tablo satırlarıdır (114 satır), şu farklarla:
       Operators -> 10174, Hotels -> 10183. Order = 0 kayıtlar (10172, 10181) modülün dashboard'u ve grup
       başlığıdır, ekran açmaz (kullanıcı kararı 05.12.2026).
     - Yeni ekran: satır buraya ve uFormPages.C_PAGES listesine eklenir.
     - 'EntityForms' satırı alınmadı: System > Entities ekranı ve tablonun yordamları kapalıdır (0).
     - 'RecordNotes' tabloda yoktu (Sql\048, kayda bağlı notlar): tür = NotesType, form = sahibin listesi.
     - 007 bu fonksiyonu yalnızca yoksa (boş gövdeyle) oluşturur; 007 yeniden çalışırsa bu tanım ezilmez.
   Kural değişmedi: türün kendi satırı varsa o, yoksa tablonun Type = 0 satırı; hiçbiri yoksa 0 (işlem kapalı).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Kontrol: birkaç eşleme (beklenen 10183, 10174, 10187, 10183, 0). */
SELECT [system].[EntityFormID]('Hotels', 0)        AS [Hotels],
       [system].[EntityFormID]('Operators', 0)     AS [Operators],
       [system].[EntityFormID]('MappsRoom', 0)     AS [MappsRoom],
       [system].[EntityFormID]('RecordNotes', 101) AS [RecordNotes101],
       [system].[EntityFormID]('Unknown', 0)       AS [Unknown];
GO
