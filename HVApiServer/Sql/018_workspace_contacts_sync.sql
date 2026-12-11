/* ============================================================================
   HappyVerse - İletişim rehberi: var olan iletişim kayıtlarının [workspace].[Contacts] tablosuna ilk aktarımı
   Önce 017_workspace_contacts.sql çalıştırılmış olmalı. Kaynak kartlara dokunmaz.
   Tekrar çalıştırılabilir: ikinci çalıştırmada eklenecek ya da güncellenecek satır kalmaz.
   Beklenen satır sayısı (03.12.2026, HAPPYCORES): 6.908
     genel 1.612 (şirket 54, otel 1.491, operatör 67), muhasebe 1.028 (4 / 977 / 47),
     yetkili 2.795 (11 / 2.766 / 18), kullanıcı 1.473 (UserType 1031: 156, 1033: 1.317).
   Buna [operation].[Persons] satırları eklenir (tabloda 313 kayıt var; telefonu ya da e-postası dolu
   olanların sayısı ölçülemedi).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

EXECUTE [workspace].[SyncContacts] 0, 0, 0, N'HVSERVER';
GO

-- Denetim: kaynağa göre aktif satır sayısı.
SELECT C.[SourceType], C.[OwnerType], COUNT(*) AS [Rows],
       SUM(IIF(C.[Phone] <> N'', 1, 0)) AS [WithPhone],
       SUM(IIF(C.[Email] <> N'', 1, 0)) AS [WithEmail]
FROM   [workspace].[Contacts] AS C
WHERE  C.[Active] = 1
GROUP BY C.[SourceType], C.[OwnerType]
ORDER BY C.[SourceType], C.[OwnerType];
GO
