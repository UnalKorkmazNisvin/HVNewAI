/* ============================================================================
   HappyVerse - Operation > Persons: giriş formunun (fPersonEdit) eksik etiketleri (caption kayıtları)
   Kayıtlar [Group] 1003, [Lines] 1003, [Order] 1356..1358 (kullanıcı kararı 05.12.2026).
   CaptionID sequence'ten gelir; script çalıştıktan sonra numaralar formun Tag değerlerine yazılır
   (Tools\specs\persons.py, ardından form yeniden üretilir).
   Tekrar çalıştırılabilir: aynı [Group] + [Lines] + [Order] değerinde kayıt varsa eklemez.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1
           FROM   [system].[Captions] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CaptionID]')
           WHERE  C.[CaptionID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CaptionID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Captions were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    INSERT INTO [system].[Captions]
        ([CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level], [IconID])
    SELECT 1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                -- Persons giriş formu (TfrmPersonEdit)
                (1356, N'Truva ID',                             N'Truva No'),
                (1357, N'Items',                                N'Öğeler'),
                (1358, N'Languages and operators',              N'Diller ve operatörler')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                       WHERE  C.[Group] = 1003
                       AND    C.[Lines] = 1003
                       AND    C.[Order] = V.[Order]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1356 AND 1358
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

-- Denetim: eklenen kayıtlar.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1003
AND    C.[Lines] = 1003
AND    C.[Order] BETWEEN 1356 AND 1358
ORDER BY C.[Order];
GO
