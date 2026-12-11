/* ============================================================================
   HappyVerse - Workspace tanımları: başlangıç iş kategorileri ([system].[Commons] CommonType 1143, Task Categories)
   [workspace].[Tasks].[TaskTypeID] bu türdeki bir [CommonID] değeridir. Tanım ekranı: Workspace > Definitions >
   Task Categories (form 10487; yetki satırı 020_system_contact_categories.sql ile eklenir).
   Tekrar çalıştırılabilir: yalnızca kodu (CommonCode) tabloda olmayan satırları ekler; ekrandan değiştirilmiş ya da
   silinmiş (Active = 9) kayıtlara dokunmaz, silinmiş kaydı yeniden eklemez.
   Numara [system].[CommonID] sequence'inden (kolon varsayılanı) alınır. Sequence'in vereceği sıradaki 100 numaradan
   biri tabloda varsa ekleme anahtar çakışması verirdi; o durumda satırlar eklenmez ve uyarı yazılır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

IF EXISTS (SELECT 1
           FROM   [system].[Commons] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CommonID]')
           WHERE  C.[CommonID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CommonID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Task categories were NOT added: the next [system].[CommonID] values are already in use.';
ELSE
    INSERT INTO [system].[Commons] ([CommonType], [CommonCode], [CommonName], [Order], [CreatedBy], [CreatedTerminal])
    SELECT 1143, V.[Code],
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           V.[Order], 0, 'HVSERVER'
    FROM  (VALUES
                (N'101', N'Reservation',     N'Rezervasyon',         1),
                (N'103', N'Contract',        N'Kontrat',             2),
                (N'105', N'Transfer',        N'Transfer',            3),
                (N'107', N'Excursion',       N'Tur',                 4),
                (N'109', N'Guest Relations', N'Misafir İlişkileri',  5),
                (N'111', N'Accounting',      N'Muhasebe',            6),
                (N'113', N'Sales',           N'Satış',               7),
                (N'115', N'Supplier',        N'Tedarikçi',           8),
                (N'117', N'Technical',       N'Teknik',              9),
                (N'119', N'Administration',  N'İdari',              10),
                (N'121', N'HappyVerse',      N'HappyVerse',         11),
                (N'123', N'Human Resources', N'İnsan Kaynakları',   12),
                (N'125', N'Other',           N'Diğer',              13)
          ) AS V ([Code], [NameEN], [NameTR], [Order])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Commons] AS C
                       WHERE  C.[CommonType] = 1143
                       AND    C.[CommonCode] = V.[Code]);
GO

-- Denetim: türdeki aktif kayıtlar.
SELECT C.[CommonID], C.[CommonCode], T.TextEN, T.TextTR, C.[Order]
FROM   [system].[Commons] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CommonName], 'TR') AS T
WHERE  C.[CommonType] = 1143
AND    C.[Active] = 1
ORDER BY C.[Order], C.[CommonID];
GO
