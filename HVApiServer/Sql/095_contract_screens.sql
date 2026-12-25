/* ============================================================================
   HappyVerse - Otel kontratı ekranları (Contract Monitor 10239, Contract Entry 10240)
   Tekrar çalıştırılabilir. Önce 093 (tablolar ve yordamlar) çalışmış olmalıdır.

   Amaç    : İki menü kaydı, kontrat ekranını açar ve ekranın yeni metinleri eklenir. Tablo ya da yordam değişmez.
   Ekran   : İkisi de 'contracts' ekranıdır; [EntityType], [system].[EntityFormID]('Contracts', tip) ile aynı
             formu verir: 0 = Contract Entry (10240), 1 = Contract Monitor (10239).
             Kontrat girişi 5. aşamaya kadar eski sistemdedir; ekran yalnızca görüntüler.
   İstemci : Ekranı tanıyan masaüstü ve web sürümü gerekir. Menü, istemcilerde yeniden girişte değişir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Ekran metinleri (label, 1003). Web metinleri İngilizcesiyle eşler; numara koda yazılmaz. Masaüstünün aynı
   metinleri tr.json'dadır. Yalnızca İngilizcesi label'larda olmayan metin eklenir. */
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
                (1651, N'First Price', N'İlk Fiyat'),
                (1652, N'Revisions', N'Revizyonlar'),
                (1653, N'Cancellation Terms', N'İptal Koşulları'),
                (1654, N'Days Before Arrival', N'Girişten Önceki Gün'),
                (1655, N'Penalty Nights', N'Ceza Gecesi'),
                (1656, N'Select a contract.', N'Bir kontrat seçin.'),
                (1657, N'Signed By', N'İmzalayan'),
                (1658, N'Signed for the Hotel By', N'Otel Adına İmzalayan'),
                (1659, N'Shareable', N'Paylaşılabilir'),
                (1660, N'Contracts are still entered in the old system. This screen is view only.', N'Kontrat girişi hâlâ eski sistemde yapılıyor. Bu ekran yalnızca görüntüler.')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                              CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                       WHERE  C.[CaptionType] = 1003
                       AND    C.[Active] = 1
                       AND    T.TextEN = V.[NameEN]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1651 AND 1660
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: iki form da kontrat ekranını açar. */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"contracts","type":', V.[EntityType], N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 095',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10240, 0), (10239, 1)) AS V ([FormID], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'contracts'
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: iki menü kaydı, yetki satırları ve eklenen metin sayısı. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants],
       (SELECT COUNT(*) FROM [system].[Captions] AS C
        WHERE C.[Group] = 1003 AND C.[Lines] = 1003 AND C.[Order] BETWEEN 1651 AND 1660) AS [Captions]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10239, 10240)
ORDER BY S.[SystemID];
GO
