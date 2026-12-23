/* ============================================================================
   HappyVerse - Otel kartında Faturalama alanı otel seçer (22.12.2026)
   Kullanıcı kararı 22.12.2026: [common].[Hotels].[InvoicingID] faturalanacak otelin numarasıdır. 072 alanı
   InvoicingTypes seçim listesine bağlamıştı; bu yüzden kayıtlı otel numarası listede bulunmuyordu.
   Category süzgeci bilerek yoktur: gruplar ve diğer kategoriler (2, 3, 4) de kendi numaralarını taşır.
   Ekran tanımı masaüstü ve web için ortaktır; istemciler yeniden oturum açınca yeni tanımı okur.
   Veri değişmez. Önce 073 çalışmış olmalıdır. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

UPDATE L
SET    L.[TargetEntity]    = 'hotels',
       L.[TargetType]      = 0,
       L.[FilterField]     = '',
       L.[FilterValue]     = 0,
       L.[LabelSets]       = '',
       L.[UpdatedTerminal] = 'HVSERVER',
       L.[UpdatedAt]       = GETDATE()
FROM   [system].[ScreenLookups] AS L
WHERE  L.[Entity] = 'hotels'
AND    L.[Field] = 'InvoicingID'
AND    L.[RecordType] = 0
AND    L.[Active] = 1
AND    (L.[TargetEntity] <> 'hotels' OR L.[LabelSets] <> '');

PRINT CONCAT(N'085: hotels.InvoicingID -> hotels, güncellenen satır: ', @@ROWCOUNT);
GO
