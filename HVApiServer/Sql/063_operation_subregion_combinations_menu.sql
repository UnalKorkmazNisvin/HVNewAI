/* ============================================================================
   HappyVerse - Sub Region Combinations (12294) menüden kaldırılır (06.12.2026)
   Tekrar çalıştırılabilir. Önce 000-062 script'leri çalışmış olmalıdır.

   Kullanıcı kararı (06.12.2026): alt bölge kombinasyonları artık Bölge Kombinasyonları (12248) ekranındadır ve
   SubRegions yetkisi 12248 üzerinden çözülür (062). Form kaydı silinmez, pasif yapılır (Status = 0): menü yalnızca
   Status = 1 formları gösterir (uSystemCatalog). Geri almak için Status = 1 yazmak yeterlidir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

UPDATE S
SET    S.[Status]          = 0,
       S.[UpdatedTerminal] = LEFT(HOST_NAME(), 60),
       S.[UpdatedAt]       = GETDATE()
FROM   [system].[System] AS S
WHERE  S.[SystemID] = 12294
AND    S.[Type]     = 1013
AND    S.[Status]  <> 0;

/* Kontrol: 12294 pasif (Status 0), Bölge Kombinasyonları (12248) aktif (Status 1). */
SELECT S.[SystemID], S.[Status], S.[Active]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (12248, 12294)
ORDER BY S.[SystemID];
GO
