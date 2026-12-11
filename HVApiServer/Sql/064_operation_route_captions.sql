/* ============================================================================
   HappyVerse - Operation: Havaalanı Bölge / Rota Ayarları (fRouteSettings) ve Bölge Kombinasyonları
   (fRegionCombinations) ekranlarının koddaki sabit metinleri (caption kayıtları)
   Kayıtlar [Group] 1003, [Lines] 1003, [Order] 1359..1363 (06.12.2026).
   CaptionID sıra numarasına göre verilir (NEXT VALUE FOR ... OVER (ORDER BY [Order])); bu script'ten önce
   başka caption eklenmediyse numaralar 23723..23727 olur ve formlardaki C_CAP_* sabitleriyle eşleşir.
   Sondaki denetim sorgusunda numaralar farklı çıkarsa formlardaki sabitler güncellenmelidir.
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
        ([CaptionID], [CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level], [IconID])
    SELECT NEXT VALUE FOR [system].[CaptionID] OVER (ORDER BY V.[Order]),
           1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1359, N'Different city',                       N'Farklı şehir'),
                (1360, N'Enter a whole number (0 or more).',    N'Tam sayı girin (0 veya daha büyük).'),
                (1361, N'Enter the duration as HH:MM.',         N'Süreyi SS:DD biçiminde girin.'),
                (1362, N'Enter a number (0 or more).',          N'Sayı girin (0 veya daha büyük).'),
                (1363, N'Saved.',                               N'Kaydedildi.')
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
    AND    [Order] BETWEEN 1359 AND 1363
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

-- Denetim: eklenen kayıtlar. Beklenen CaptionID: 1359 = 23723 ... 1363 = 23727.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1003
AND    C.[Lines] = 1003
AND    C.[Order] BETWEEN 1359 AND 1363
ORDER BY C.[Order];
GO
