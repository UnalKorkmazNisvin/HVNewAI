/* ============================================================================
   HappyVerse - Operatör kartının Payment alanı (23.12.2026)
   PaymentID'de saklanan numaralar (17463, 17464) CompanyPaymentType seçim listesindedir; alan PaymentType listesine
   (13914-13916) bağlı olduğu için ad yerine numara görünüyordu. Bağlantı doğru listeye çevrilir; operatör kayıtları
   değişmez. Details JSON'ındaki paymentMethod (13914 ...) PaymentType listesinde kalır.
   İstemciler yeniden oturum açınca yeni tanımı okur. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

UPDATE L
SET    L.[LabelSets]       = 'CompanyPaymentType',
       L.[UpdatedTerminal] = 'HVSERVER',
       L.[UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[ScreenLookups] AS L
WHERE  L.[Entity] = 'operators'
AND    L.[Field] = 'PaymentID'
AND    L.[Active] = 1
AND    L.[LabelSets] <> 'CompanyPaymentType';

PRINT CONCAT(N'087: operators.PaymentID bağlantısı, güncellenen satır: ', @@ROWCOUNT);
GO
