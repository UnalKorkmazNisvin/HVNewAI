/* ============================================================================
   HappyVerse - Otel kontratlarının dönem ve oda ekranları (Contract Periods 10242, Contract Rooms 10241)
   Tekrar çalıştırılabilir. Önce 096 (tablolar ve yordamlar) ve R001 (form eşlemesi) çalışmış olmalıdır.

   Amaç    : İki menü kaydı kontrat ekranını kendi sekmesiyle açar ve ekranın yeni metinleri eklenir. Tablo ya da
             yordam değişmez.
   Ekran   : 'contracts' ekranı (095). [EntityType], [system].[EntityFormID]('Contracts', tip) ile aynı formu verir:
             2 = Periods sekmesi (10242), 3 = Rooms sekmesi (10241).
   İstemci : Sekmeleri tanıyan masaüstü ve web sürümü gerekir. Menü, istemcilerde yeniden girişte değişir.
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
        ([CaptionID], [CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level],
         [IconID])
    SELECT NEXT VALUE FOR [system].[CaptionID] OVER (ORDER BY V.[Order]),
           1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1701, N'Revision', N'Revizyon'),
                (1702, N'Guaranteed', N'Garantili'),
                (1703, N'Selling Room', N'Satış Odası'),
                (1704, N'Max Pax', N'Max Kişi'),
                (1705, N'Allotment Pool', N'Kontenjan Havuzu')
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
    AND    [Order] BETWEEN 1701 AND 1705
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: iki form da kontrat ekranını açar. */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"contracts","type":', V.[EntityType], N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 098',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10242, 2), (10241, 3)) AS V ([FormID], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'contracts'
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: iki menü kaydı, yetki satırları ve eklenen metin sayısı. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants],
       (SELECT COUNT(*) FROM [system].[Captions] AS C
        WHERE C.[Group] = 1003 AND C.[Lines] = 1003 AND C.[Order] BETWEEN 1701 AND 1705) AS [Captions]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10241, 10242)
ORDER BY S.[SystemID];
GO
