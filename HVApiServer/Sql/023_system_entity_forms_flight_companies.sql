/* ============================================================================
   HappyVerse - [system].[EntityForms]: uçak şirketlerinin form numarası (karar: 03.12.2026)
   10214 numaralı form kaydı Workspace > Calendar > Reminders oldu; uçak şirketlerinin (Company, tür 6)
   formu 11253'tür (Flights > Flight Companies; yetki satırları zaten bu numaradadır).
   Tekrar çalıştırılabilir: yalnızca hâlâ 10214 taşıyan satırı değiştirir.
   İstemci: HVDesktop\Source\Core\uFormPages.pas içindeki C_PAGES satırı da 11253 yapıldı.
   ============================================================================ */
SET NOCOUNT ON;
GO

UPDATE [system].[EntityForms]
SET    [FormID] = 11253
WHERE  [Entity] = 'Company'
AND    [Type]   = 6
AND    [FormID] = 10214;

SELECT @@ROWCOUNT AS UpdatedRows;
GO
