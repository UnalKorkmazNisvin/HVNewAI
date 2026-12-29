/* ============================================================================
   HappyVerse - Karşılaştırma K146: EDF belgeleri eski yordamla aynı mı?
   Önce 146 ve R001 çalışmış olmalıdır. Kalıcı tabloya yazmaz; tekrar çalıştırılabilir. Eski yordamı çalıştırabilen
   bir hesap gerekir (HAPPYCONTRACTS.[tscontract].[tspExportEdfTest]). Eski yordam kontrat başına saniyeler sürer.
     sqlcmd -S NISWIN52\MSSQLSERVER01 -d HAPPYCORES -E -b -I -f 65001 -W -s "|" -i K146_compare_old_edf_xml.sql

   Ne yapar: yayındaki, aktarılan fiyatlardan rastgele @Count tanesinin üç belgesini iki sistemde hazırlar ve satır
             satır karşılaştırır. Satırın girintisine ve belgedeki yerine bakılmaz; aynı satırın kaç kez geçtiğine bakılır.
   Sonuç   : 1) belge başına sayılar   2) farklı satırlar (en çok 200): [Old] ve [New] satırın geçme sayısı
             [Known] 1: 146'nın başında yazılı fark (kontrat numarasına özel eski satırlar, kışta FileKey).
             Beklenen: [Known] 0 olan fark yoktur. İki sistemin verisi son aktarımdan sonra ayrıldıysa fark olağandır.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Count int = 10;

DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                                    WHERE G.[Form] = 10249 AND G.[Grants] BETWEEN 10439 AND 10444));

CREATE TABLE #Picks ([RevisionID] int NOT NULL, [OperatorID] int NOT NULL, [ContractID] int NOT NULL,
                     PRIMARY KEY ([RevisionID], [OperatorID]));
CREATE TABLE #Old
(
    [RecNum]     int,
    [HotelID]    int,
    [HotelName]  varchar(400)  COLLATE DATABASE_DEFAULT,
    [HotelCode]  varchar(100)  COLLATE DATABASE_DEFAULT,
    [Type]       int,
    [Order]      int,
    [Text]       nvarchar(max) COLLATE DATABASE_DEFAULT,
    [RevisionID] int           NOT NULL DEFAULT ((0)),
    [OperatorID] int           NOT NULL DEFAULT ((0)),
    [Document]   tinyint       NOT NULL DEFAULT ((0))
);
CREATE TABLE #New
(
    [RevisionID] int, [ContractID] int, [OperatorID] int, [Document] tinyint,
    [HotelName]  nvarchar(400) COLLATE DATABASE_DEFAULT, [TruvaID] int, [RoomCount] int,
    [XmlText]    nvarchar(max) COLLATE DATABASE_DEFAULT
);
DECLARE @Batch nvarchar(max);

INSERT #Picks ([RevisionID], [OperatorID], [ContractID])
SELECT TOP (@Count) R.[RevisionID], O.[OperatorID], C.[ContractID]
FROM   [contract].[ContractRevisions] AS R
       INNER JOIN [contract].[Contracts] AS C
               ON  C.[ContractID] = R.[ContractID]
               AND C.[Active] = 1
       INNER JOIN [common].[Hotels] AS H
               ON  H.[HotelID] = C.[HotelID]
               AND JSON_QUERY(IIF(ISJSON(H.[Commons]) = 1, H.[Commons], N'{}'), N'$.commonaddress') IS NOT NULL
       CROSS APPLY (SELECT TOP (1) K.[OperatorID]
                    FROM   [contract].[ContractRoomShares] AS K
                           INNER JOIN [contract].[EdfOperators]() AS E
                                   ON E.[OperatorID] = K.[OperatorID]
                    WHERE  K.[ContractID] = C.[ContractID]
                    AND    K.[IsOpen] = 1
                    AND    K.[IsExporting] = 1
                    AND    K.[Active] = 1
                    ORDER BY NEWID()) AS O
WHERE  R.[Active] = 1
AND    R.[Status] = 1
AND    R.[DateTo] > GETDATE()
AND    R.[RevisionID] < 1000001   -- yeni sistemde açılan kontratın eskide karşılığı yoktur
AND    C.[ContractID] < 1000001
ORDER BY NEWID();

/* Eski parametre 1: tek kontrat. İki yordam da kontrat başına bir sonuç döndürür. */
SELECT @Batch = STRING_AGG(CONVERT(nvarchar(max), CONCAT(
                    N'INSERT #Old ([RecNum], [HotelID], [HotelName], [HotelCode], [Type], [Order], [Text]) ',
                    N'EXECUTE [HAPPYCONTRACTS].[tscontract].[tspExportEdfTest] 1, ', P.[OperatorID], N', 0, ',
                    P.[RevisionID], N', 0, '''', ''', D.[Request], N''', ''K146'', ''TRY''; ',
                    N'UPDATE #Old SET [RevisionID] = ', P.[RevisionID], N', [OperatorID] = ', P.[OperatorID],
                    N', [Document] = ', D.[Document], N' WHERE [Document] = 0; ',
                    N'INSERT #New EXECUTE [contract].[GetEdfDocumentsList] @User, ''EN'', ', P.[RevisionID], N', ',
                    P.[OperatorID], N', ', D.[Document], N';')), N' ')
FROM   #Picks AS P
       CROSS JOIN (VALUES (1, 'GetContracts'), (2, 'GetMinStay'), (3, 'GetAllotment')) AS D ([Document], [Request]);

EXECUTE sys.sp_executesql @Batch, N'@User int', @User = @User;

WITH OldLines AS
(
    SELECT O.[RevisionID], O.[OperatorID], O.[Document], LTRIM(RTRIM(O.[Text])) AS [Line], COUNT(*) AS [Count]
    FROM   #Old AS O
    WHERE  LTRIM(RTRIM(O.[Text])) <> N''
    GROUP BY O.[RevisionID], O.[OperatorID], O.[Document], LTRIM(RTRIM(O.[Text]))
),
NewLines AS
(
    -- Eski metin XML'e uygun yazılmıyordu: karşılaştırmada işaretler geri çevrilir.
    SELECT N.[RevisionID], N.[OperatorID], N.[Document], X.[Line], COUNT(*) AS [Count]
    FROM   #New AS N
           CROSS APPLY STRING_SPLIT(REPLACE(N.[XmlText], NCHAR(13), N''), NCHAR(10)) AS S
           CROSS APPLY (SELECT LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(S.[value], N'&lt;', N'<'), N'&gt;', N'>'),
                                                           N'&quot;', N'"'), N'&amp;', N'&'))) AS [Line]) AS X
    WHERE  X.[Line] <> N''
    GROUP BY N.[RevisionID], N.[OperatorID], N.[Document], X.[Line]
)
SELECT ISNULL(O.[RevisionID], N.[RevisionID]) AS [RevisionID], ISNULL(O.[OperatorID], N.[OperatorID]) AS [OperatorID],
       ISNULL(O.[Document], N.[Document]) AS [Document], ISNULL(O.[Count], 0) AS [Old], ISNULL(N.[Count], 0) AS [New],
       ISNULL(O.[Line], N.[Line]) AS [Line]
INTO   #Compared
FROM   OldLines AS O
       FULL OUTER JOIN NewLines AS N
               ON  N.[RevisionID] = O.[RevisionID]
               AND N.[OperatorID] = O.[OperatorID]
               AND N.[Document] = O.[Document]
               AND N.[Line] = O.[Line];

SELECT P.[ContractID], C.[RevisionID], C.[OperatorID], C.[Document], SUM(C.[Old]) AS [OldLines],
       SUM(C.[New]) AS [NewLines], SUM(IIF(C.[Old] <> C.[New], 1, 0)) AS [Different]
FROM   #Compared AS C
       INNER JOIN #Picks AS P
               ON  P.[RevisionID] = C.[RevisionID]
               AND P.[OperatorID] = C.[OperatorID]
GROUP BY P.[ContractID], C.[RevisionID], C.[OperatorID], C.[Document]
ORDER BY C.[RevisionID], C.[OperatorID], C.[Document];

SELECT TOP (200) P.[ContractID], C.[RevisionID], C.[OperatorID], C.[Document], C.[Old], C.[New],
       CONVERT(tinyint, IIF((C.[Line] LIKE N'<Guest%'
                             AND C.[RevisionID] IN (104484, 104525, 104298, 104485, 104486, 104487, 103998, 103087,
                                                    105612))
                            OR (C.[Line] LIKE N'<BasicData %' AND S.[CommonCode] LIKE 'W%'), 1, 0)) AS [Known],
       LEFT(C.[Line], 300) AS [Line]
FROM   #Compared AS C
       INNER JOIN #Picks AS P
               ON  P.[RevisionID] = C.[RevisionID]
               AND P.[OperatorID] = C.[OperatorID]
       INNER JOIN [contract].[Contracts] AS K
               ON K.[ContractID] = P.[ContractID]
       INNER JOIN [system].[Commons] AS S
               ON S.[CommonID] = K.[SeasonID]
WHERE  C.[Old] <> C.[New]
ORDER BY [Known], C.[RevisionID], C.[OperatorID], C.[Document], C.[Line];
GO
