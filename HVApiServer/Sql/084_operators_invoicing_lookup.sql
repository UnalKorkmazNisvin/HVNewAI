/* ============================================================================
   HappyVerse - Operatör kartında Faturalama alanı operatör seçer (22.12.2026)
   Kullanıcı kararı 22.12.2026: [common].[Operators].[InvoicingID] faturalanacak operatörün numarasıdır ve
   aktif operatörlerden seçilir. 072 alanı InvoicingTypes seçim listesine bağlamıştı; bu yüzden kayıtlı
   operatör numarası listede bulunmuyordu.
   Ekran tanımı masaüstü ve web için ortaktır; istemciler yeniden oturum açınca yeni tanımı okur.
   Veri değişmez. Önce 073 çalışmış olmalıdır. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

UPDATE L
SET    L.[TargetEntity]    = 'operators',
       L.[TargetType]      = 0,
       L.[FilterField]     = '',
       L.[FilterValue]     = 0,
       L.[LabelSets]       = '',
       L.[UpdatedTerminal] = 'HVSERVER',
       L.[UpdatedAt]       = GETDATE()
FROM   [system].[ScreenLookups] AS L
WHERE  L.[Entity] = 'operators'
AND    L.[Field] = 'InvoicingID'
AND    L.[RecordType] = 0
AND    L.[Active] = 1
AND    (L.[TargetEntity] <> 'operators' OR L.[LabelSets] <> '');

PRINT CONCAT(N'084: operators.InvoicingID -> operators, güncellenen satır: ', @@ROWCOUNT);
GO
