/* ============================================================================
   HappyVerse - Hotel Settings (10225) ve Route Sub Region Settings (12295) menüden kaldırılır (06.12.2026)
   Tekrar çalıştırılabilir. Önce 000-060 script'leri çalışmış olmalıdır.

   Kullanıcı kararı (06.12.2026): bu iki formun verisi artık Rota Ayarları (10224, Type 101) ve Havaalanı Bölge
   Ayarları (12260, Type 103) ekranlarındadır. Form kayıtları silinmez, pasif yapılır (Status = 0): menü yalnızca
   Status = 1 formları gösterir (uSystemCatalog). Geri almak için Status = 1 yazmak yeterlidir.
   [system].[EntityFormID] içindeki türsüz satırlar (RouteSubRegions 12295, RouteHotels 10225) yalnızca türü
   bilinmeyen çağrılar için kalır; ekranlar Type 101 / 103 satırlarını kullanır.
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
WHERE  S.[SystemID] IN (10225, 12295)
AND    S.[Type]     = 1013
AND    S.[Status]  <> 0;

/* Kontrol: iki form pasif (Status 0), Rota ve Havaalanı Bölge Ayarları aktif (Status 1). */
SELECT S.[SystemID], S.[Status], S.[Active]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10224, 10225, 12260, 12295)
ORDER BY S.[SystemID];
GO
