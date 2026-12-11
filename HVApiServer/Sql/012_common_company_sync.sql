/* ============================================================================
   HappyVerse - [common].[Company]: kolonların iletişim detaylarıyla (Commons JSON'ı) eşitlenmesi
   İletişim detayları esastır (karar: 01.12.2026). Aynı bilgiyi taşıyan kolonlar (PostalAddress, TaxNo,
   TaxOffice, Email, EInvEmail, Phone, Fax, Www) JSON'daki değerlerle güncellenir.
   İki adım: (1) JSON'da boş ama kolonda dolu olan değerler JSON'a taşınır (veri kaybı olmasın);
             (2) kolonlar JSON'daki değerlerle eşitlenir.
   - Yalnızca Commons kolonu geçerli JSON olan ve en az bir kolonu farklı olan satırlar güncellenir.
   - JSON'da bulunmayan anahtarın kolonu değişmez. Metinler kolon uzunluğuna kesilir.
   - Tekrar çalıştırılabilir: ikinci çalıştırmada güncellenecek satır kalmaz.
   - Yeni kayıtlarda eşitlemeyi [common].[CrudCompany] yapar (011_common_company.sql).
   Tablo temporal olduğu için güncellenen satırların eski hâli geçmiş tablosuna yazılır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

/* 1) JSON'da boş (ya da hiç olmayan) ama kolonda dolu olan değerler önce JSON'a taşınır: iletişim detayları
      sayfası yalnızca JSON'ı gösterdiği için, taşınmayan değer ilk kayıtta kolondan da silinirdi.
      Üst nesneler (commonaddress, email, phone, other) kayıtta varsa yazılır; JSON_MODIFY üst nesne oluşturmaz. */
-- Her alan ayrı ve yalın bir UPDATE'tir (iç içe tek ifade SQL Server'ın ifade sınırını aşıyor: hata 8632).
-- Geçersiz JSON'da JSON_VALUE / JSON_MODIFY hata verir: metin CASE ile süzülür (geçersizse NULL).
DECLARE @Rows int = 0;

UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.address', CAST(C.[PostalAddress] AS nvarchar(300)))
FROM   [common].[Company] AS C
WHERE  C.[PostalAddress] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.address'), '') = '';
SET @Rows += @@ROWCOUNT;

UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.taxno', CAST(C.[TaxNo] AS nvarchar(20)))
FROM   [common].[Company] AS C
WHERE  C.[TaxNo] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.taxno'), '') = '';
SET @Rows += @@ROWCOUNT;

UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.taxoffice', CAST(C.[TaxOffice] AS nvarchar(60)))
FROM   [common].[Company] AS C
WHERE  C.[TaxOffice] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.taxoffice'), '') = '';
SET @Rows += @@ROWCOUNT;

UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.email.main', CAST(C.[Email] AS nvarchar(120)))
FROM   [common].[Company] AS C
WHERE  C.[Email] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.email.main'), '') = '';
SET @Rows += @@ROWCOUNT;

UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.phone.main', CAST(C.[Phone] AS nvarchar(60)))
FROM   [common].[Company] AS C
WHERE  C.[Phone] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.phone.main'), '') = '';
SET @Rows += @@ROWCOUNT;

UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.other.main', CAST(C.[Fax] AS nvarchar(60)))
FROM   [common].[Company] AS C
WHERE  C.[Fax] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.other.main'), '') = '';
SET @Rows += @@ROWCOUNT;

UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.www', CAST(C.[Www] AS nvarchar(60)))
FROM   [common].[Company] AS C
WHERE  C.[Www] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.www'), '') = '';
SET @Rows += @@ROWCOUNT;

-- E-fatura adresi: iki anahtar da (eInvoice, eski kayıtlardaki einvoice) boşsa yazılır.
UPDATE C
SET    C.[Commons] = JSON_MODIFY(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                                 '$.commonaddress.email.eInvoice', CAST(C.[EInvEmail] AS nvarchar(120)))
FROM   [common].[Company] AS C
WHERE  C.[EInvEmail] <> ''
AND    ISJSON(C.[Commons]) = 1
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.email.eInvoice'), '') = ''
AND    ISNULL(JSON_VALUE(CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END,
                         '$.commonaddress.email.einvoice'), '') = '';
SET @Rows += @@ROWCOUNT;

-- Bir satır birden çok alan için güncellenmiş olabilir: sayı, yapılan güncelleme sayısıdır.
SELECT @Rows AS JsonUpdates;
GO

/* 2) Kolonlar JSON'daki değerlerle eşitlenir. */
UPDATE C
SET    C.[PostalAddress] = J.[PostalAddress],
       C.[TaxNo]         = J.[TaxNo],
       C.[TaxOffice]     = J.[TaxOffice],
       C.[Email]         = J.[Email],
       C.[EInvEmail]     = J.[EInvEmail],
       C.[Phone]         = J.[Phone],
       C.[Fax]           = J.[Fax],
       C.[Www]           = J.[Www]
FROM   [common].[Company] AS C
-- Geçersiz JSON'da JSON_VALUE hata verir: metin önce CASE ile süzülür (geçersizse NULL, sonuç da NULL).
CROSS APPLY (SELECT CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END AS Doc) AS D
CROSS APPLY (SELECT ISNULL(LEFT(JSON_VALUE(D.Doc, '$.commonaddress.address'), 300), C.[PostalAddress])
                        AS [PostalAddress],
                    ISNULL(LEFT(JSON_VALUE(D.Doc, '$.commonaddress.taxno'), 20), C.[TaxNo]) AS [TaxNo],
                    ISNULL(LEFT(JSON_VALUE(D.Doc, '$.commonaddress.taxoffice'), 60), C.[TaxOffice])
                        AS [TaxOffice],
                    ISNULL(LEFT(JSON_VALUE(D.Doc, '$.commonaddress.email.main'), 120), C.[Email]) AS [Email],
                    ISNULL(LEFT(ISNULL(JSON_VALUE(D.Doc, '$.commonaddress.email.eInvoice'),
                                       JSON_VALUE(D.Doc, '$.commonaddress.email.einvoice')), 120),
                           C.[EInvEmail]) AS [EInvEmail],
                    ISNULL(LEFT(JSON_VALUE(D.Doc, '$.commonaddress.phone.main'), 60), C.[Phone]) AS [Phone],
                    ISNULL(LEFT(JSON_VALUE(D.Doc, '$.commonaddress.other.main'), 60), C.[Fax]) AS [Fax],
                    ISNULL(LEFT(JSON_VALUE(D.Doc, '$.commonaddress.www'), 60), C.[Www]) AS [Www]) AS J
WHERE  D.Doc IS NOT NULL
AND    (C.[PostalAddress] <> J.[PostalAddress]
        OR C.[TaxNo]      <> J.[TaxNo]
        OR C.[TaxOffice]  <> J.[TaxOffice]
        OR C.[Email]      <> J.[Email]
        OR C.[EInvEmail]  <> J.[EInvEmail]
        OR C.[Phone]      <> J.[Phone]
        OR C.[Fax]        <> J.[Fax]
        OR C.[Www]        <> J.[Www]);

SELECT @@ROWCOUNT AS UpdatedRows;
GO
