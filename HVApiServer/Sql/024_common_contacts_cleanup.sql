/* ============================================================================
   HappyVerse - Temizlik: [common] şemasında kalan eski rehber nesneleri
   Rehber 03.12.2026'da [workspace] şemasına alındı (017_workspace_contacts.sql). Taşınmadan önceki 017 / 018
   sürümleri veritabanında bir kez çalıştırıldığı için [common].[Contacts] (7.049 satır), [common].[ContactsHistory],
   [common].[ContactID] ve [common].[SyncContacts] geride kaldı. Hiçbir yordam bunları çağırmıyor.
   - Önce 018_workspace_contacts_sync.sql çalışmış olmalıdır: [workspace].[Contacts] boşsa script hiçbir şeyi
     silmez (rehber verisi tek kopyada kalmasın diye).
   - Silinen veri kartlardan üretilmiş kopyadır; kartlardaki iletişim detaylarına dokunulmaz.
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM [workspace].[Contacts])
    PRINT N'Nothing was dropped: [workspace].[Contacts] is empty. Run 018_workspace_contacts_sync.sql first.';
ELSE
BEGIN
    IF OBJECT_ID(N'[common].[SyncContacts]', N'P') IS NOT NULL
        DROP PROCEDURE [common].[SyncContacts];

    IF OBJECT_ID(N'[common].[Contacts]', N'U') IS NOT NULL
    BEGIN
        -- Temporal tablo önce sürümlemeden çıkarılır; geçmiş tablosu ayrıca silinir.
        ALTER TABLE [common].[Contacts] SET (SYSTEM_VERSIONING = OFF);
        DROP TABLE [common].[Contacts];
    END;

    IF OBJECT_ID(N'[common].[ContactsHistory]', N'U') IS NOT NULL
        DROP TABLE [common].[ContactsHistory];

    IF EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[common].[ContactID]'))
        DROP SEQUENCE [common].[ContactID];
END;
GO
