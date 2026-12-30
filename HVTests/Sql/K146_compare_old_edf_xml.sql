/* ============================================================================
   HappyVerse - Karşılaştırma K146: EDF belgeleri eski yordamla aynı mı?
   Önce 146 ve R001 çalışmış olmalıdır. Kalıcı tabloya yazmaz; tekrar çalıştırılabilir. Eski yordamı çalıştırabilen
   bir hesap gerekir (HAPPYCONTRACTS.[tscontract].[tspExportEdfTest]). Eski yordam kontrat başına saniyeler sürer.
     sqlcmd -S NISWIN52\MSSQLSERVER01 -d HAPPYCORES -E -b -I -f 65001 -W -s "|" -i K146_compare_old_edf_xml.sql

   Ne yapar: yayındaki, aktarılan fiyatlardan rastgele @Count tanesinin üç belgesini iki sistemde hazırlar ve satır
             satır karşılaştırır. Satırın girintisine ve belgedeki yerine bakılmaz; kaç kez geçtiğine bakılır.
   Sonuç   : 1) belge başına sayılar ([Unknown]: açıklaması olmayan fark)
             2) farklı satırlar (en çok 200): [Old] ve [New] satırın geçme sayısı
             [Known] 1: 146'nın başında yazılı fark (kontrat numarasına özel eski satırlar, kışta FileKey, min
             konaklamanın oda kodları ve revizyondaki günleri, ters ya da tarihsiz release aralıkları, fiyatı ortak
             dönemlerin sonrakinde eskinin atladığı 2. ve 3. çocuk satırları, eskide aynı güne birden çok kontenjan
             satırı olan günler, eskinin 0,00 fiyatla yazdığı dönemler, eskinin başka odadan kalan tutarla ya da baştaki
             odalarda boş tutarla karşılaştırıp atladığı çocuk satırları, eskinin kestiği telefon ve şehir, yeni
             sistemde sonradan değiştirilen otel kartının adres ve iletişim satırları).
             Beklenen: [Known] 0 olan fark yoktur. İki sistemin verisi son aktarımdan sonra ayrıldıysa fark olağandır.
   ============================================================================ */
/* Aynı pencerede önceki çalışmadan kalan geçici tablolar */
DROP TABLE IF EXISTS #Picks, #Old, #New, #Compared, #Repeated;
GO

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
    -- Eskide etiketin içinde fazladan boşluk vardır (" />", " >", iki boşluk); anlamı yoktur, sayılmaz.
    SELECT O.[RevisionID], O.[OperatorID], O.[Document], X.[Line], COUNT(*) AS [Count]
    FROM   #Old AS O
           CROSS APPLY (SELECT REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(O.[Text])), N'  ', N' '), N' />', N'/>'),
                                       N'" >', N'">') AS [Line]) AS X
    WHERE  X.[Line] <> N''
    GROUP BY O.[RevisionID], O.[OperatorID], O.[Document], X.[Line]
),
NewLines AS
(
    -- Eski metin XML'e uygun yazılmıyordu: karşılaştırmada işaretler geri çevrilir.
    SELECT N.[RevisionID], N.[OperatorID], N.[Document], X.[Line], COUNT(*) AS [Count]
    FROM   #New AS N
           CROSS APPLY STRING_SPLIT(REPLACE(N.[XmlText], NCHAR(13), N''), NCHAR(10)) AS S
           CROSS APPLY (SELECT REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(S.[value])), N'  ', N' '),
                                       N'&lt;', N'<'), N'&gt;', N'>'), N'&quot;', N'"'), N'&amp;', N'&') AS [Line]) AS X
    WHERE  X.[Line] <> N''
    GROUP BY N.[RevisionID], N.[OperatorID], N.[Document], X.[Line]
)
SELECT ISNULL(O.[RevisionID], N.[RevisionID]) AS [RevisionID], ISNULL(O.[OperatorID], N.[OperatorID]) AS [OperatorID],
       ISNULL(O.[Document], N.[Document]) AS [Document], ISNULL(O.[Count], 0) AS [Old], ISNULL(N.[Count], 0) AS [New],
       CONVERT(tinyint, 0) AS [Known], ISNULL(O.[Line], N.[Line]) AS [Line]
INTO   #Compared
FROM   OldLines AS O
       FULL OUTER JOIN NewLines AS N
               ON  N.[RevisionID] = O.[RevisionID]
               AND N.[OperatorID] = O.[OperatorID]
               AND N.[Document] = O.[Document]
               AND N.[Line] = O.[Line];

/* Eskinin atladığı satırlar: fiyatı ortak dönemlerin sonrakinde 2. ve 3. çocuk. Eskisi satırı aynı fiyat dönemi için
   yalnızca bir kez yazıyor, tarihe bakmıyordu. */
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
WHERE  C.[Document] = 1
AND    C.[New] > C.[Old]
AND    C.[Line] LIKE N'<GuestCharge % MaxCount="[23]" % PersonType="C" Start="%'
AND    EXISTS (SELECT 1
               FROM   [contract].[ContractPeriods] AS P
                      INNER JOIN [contract].[ContractPeriods] AS E
                              ON  E.[RevisionID] = P.[RevisionID]
                              AND ISNULL(E.[MainPeriodID], E.[PeriodID]) = ISNULL(P.[MainPeriodID], P.[PeriodID])
                              AND E.[DateFrom] < P.[DateFrom]
                              AND E.[Active] = 1
               WHERE  P.[RevisionID] = C.[RevisionID]
               AND    P.[Active] = 1
               AND    C.[Line] LIKE CONCAT(N'% Start="', CONVERT(char(10), P.[DateFrom], 23), N'" End="',
                                           CONVERT(char(10), P.[DateTo], 23), N'"%'));

/* Eskinin yanlış karşılaştırıp atladığı çocuk satırları: odanın en az yetişkinli fiyatında o çocuk sayısı yoksa eskisi
   farkı önceki satırdan ya da odadan kalan tutarla karşılaştırıyor, tesadüfen eşitse yazmıyordu. Aynı tutar eski
   belgede başka bir çocuk satırında geçmiyorsa fark bilinen sayılmaz. */
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
       CROSS APPLY (SELECT LEFT(C.[Line], CHARINDEX(N' MaxCount="', C.[Line])) AS [Amount]) AS A
WHERE  C.[Document] = 1
AND    C.[New] > C.[Old]
AND    C.[Line] LIKE N'<GuestCharge % MaxCount="[1-3]" % PersonType="C" Start="%'
AND    C.[Line] NOT LIKE N'%/>'
AND    EXISTS (SELECT 1
               FROM   #Compared AS X
               WHERE  X.[RevisionID] = C.[RevisionID]
               AND    X.[OperatorID] = C.[OperatorID]
               AND    X.[Document] = 1
               AND    X.[Old] > 0
               AND    X.[Line] <> C.[Line]
               AND    X.[Line] LIKE N'<GuestCharge % PersonType="C" Start="%'
               AND    LEFT(X.[Line], LEN(A.[Amount]) + 1) = A.[Amount])
AND    EXISTS (SELECT 1
               FROM   #Picks AS P
                      INNER JOIN [contract].[ContractRoomShares] AS S
                              ON  S.[ContractID] = P.[ContractID]
                              AND S.[OperatorID] = P.[OperatorID]
                              AND S.[IsOpen] = 1
                              AND S.[IsExporting] = 1
                              AND S.[Active] = 1
                      INNER JOIN [contract].[ContractRooms] AS R
                              ON  R.[RevisionID] = P.[RevisionID]
                              AND R.[RoomID] = S.[RoomID]
                              AND R.[Active] = 1
                      INNER JOIN [contract].[ContractRoomPaxes] AS K
                              ON  K.[ContractRoomID] = R.[ContractRoomID]
                              AND K.[IsOpen] = 1
                              AND K.[Active] = 1
                      CROSS APPLY (SELECT IIF(EXISTS (SELECT 1 FROM [contract].[ContractRoomPaxes] AS Y
                                                      WHERE  Y.[ContractRoomID] = R.[ContractRoomID]
                                                      AND    Y.[Adult] = 1 AND Y.[Child] = 0
                                                      AND    Y.[IsOpen] = 1 AND Y.[Active] = 1),
                                              1, R.[AdultMin]) AS [StdAdult]) AS D
               WHERE  P.[RevisionID] = C.[RevisionID]
               AND    P.[OperatorID] = C.[OperatorID]
               AND    K.[Adult] > D.[StdAdult]
               AND    C.[Line] LIKE CONCAT(N'% MaxCount="', K.[Child], N'" MinCount=%')
               AND    NOT EXISTS (SELECT 1
                                  FROM   [contract].[ContractRoomPaxes] AS Y
                                  WHERE  Y.[ContractRoomID] = R.[ContractRoomID]
                                  AND    Y.[Adult] = D.[StdAdult]
                                  AND    Y.[Child] = K.[Child]
                                  AND    Y.[IsOpen] = 1
                                  AND    Y.[Active] = 1));

/* Karşılaştırılacak tutar, en az yetişkinli fiyatında aynı yaşta aynı sayıda çocuk olan ilk odada oluşur. Belgede ondan
   önce gelen odaların, böyle oda yoksa bütün odaların çocuk satırlarını eskisi hiç yazmıyordu. Fazla satır, bu odaların
   o çocuk sayısı ve yaşındaki kombinasyonlarından çoksa fark bilinen sayılmaz. */
WITH Rooms AS
(
    SELECT P.[RevisionID], P.[OperatorID], R.[ContractRoomID], R.[AdultMin],
           ROW_NUMBER() OVER (PARTITION BY P.[RevisionID], P.[OperatorID]
                              ORDER BY R.[ContractCode], R.[RoomID]) AS [No]
    FROM   #Picks AS P
           INNER JOIN [contract].[ContractRoomShares] AS S
                   ON  S.[ContractID] = P.[ContractID]
                   AND S.[OperatorID] = P.[OperatorID]
                   AND S.[IsOpen] = 1
                   AND S.[IsExporting] = 1
                   AND S.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS R
                   ON  R.[RevisionID] = P.[RevisionID]
                   AND R.[RoomID] = S.[RoomID]
                   AND R.[Active] = 1
),
Paxes AS
(
    SELECT F.[RevisionID], F.[OperatorID], F.[No], K.[Adult], K.[Child],
           MIN(IIF(K.[Adult] = 1 AND K.[Child] = 0, 1, F.[AdultMin])) OVER (PARTITION BY F.[ContractRoomID],
                                                                            F.[OperatorID]) AS [StdAdult],
           CONVERT(int, CASE K.[Child] WHEN 1 THEN K.[Child1To] WHEN 2 THEN K.[Child2To] ELSE K.[Child3To] END)
               AS [MaxAge],
           CASE K.[Child] WHEN 1 THEN K.[Child1From] WHEN 2 THEN K.[Child2From] ELSE K.[Child3From] END AS [AgeFrom],
           CASE K.[Child] WHEN 1 THEN K.[Child1To] WHEN 2 THEN K.[Child2To] ELSE K.[Child3To] END AS [AgeTo]
    FROM   Rooms AS F
           INNER JOIN [contract].[ContractRoomPaxes] AS K
                   ON  K.[ContractRoomID] = F.[ContractRoomID]
                   AND K.[IsOpen] = 1
                   AND K.[Active] = 1
),
FirstMatch AS
(
    SELECT K.[RevisionID], K.[OperatorID], MIN(K.[No]) AS [No]
    FROM   Paxes AS K
           INNER JOIN Paxes AS Y
                   ON  Y.[RevisionID] = K.[RevisionID]
                   AND Y.[OperatorID] = K.[OperatorID]
                   AND Y.[No] = K.[No]
                   AND Y.[Adult] = Y.[StdAdult]
                   AND Y.[Child] = K.[Child]
                   AND Y.[AgeFrom] = K.[AgeFrom]
                   AND Y.[AgeTo] = K.[AgeTo]
    WHERE  K.[Adult] > K.[StdAdult]
    AND    K.[Child] BETWEEN 1 AND 3
    GROUP BY K.[RevisionID], K.[OperatorID]
)
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
WHERE  C.[Document] = 1
AND    C.[New] > C.[Old]
AND    C.[Line] LIKE N'<GuestCharge % MaxCount="[1-3]" % PersonType="C" Start="%'
AND    C.[Line] NOT LIKE N'%/>'
AND    C.[New] - C.[Old] <= (SELECT COUNT(*)
                             FROM   Paxes AS K
                             WHERE  K.[RevisionID] = C.[RevisionID]
                             AND    K.[OperatorID] = C.[OperatorID]
                             AND    K.[Adult] > K.[StdAdult]
                             AND    K.[Child] BETWEEN 1 AND 3
                             AND    C.[Line] LIKE CONCAT(N'% MaxCount="', K.[Child], N'" MinCount=% MaxAge="',
                                                         K.[MaxAge], N'" PersonType=%')
                             AND    NOT EXISTS (SELECT 1
                                                FROM   FirstMatch AS M
                                                WHERE  M.[RevisionID] = K.[RevisionID]
                                                AND    M.[OperatorID] = K.[OperatorID]
                                                AND    M.[No] <= K.[No]));

/* O satırların kişi sınırı varsa alt satırları da sayılır. */
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
       CROSS APPLY (SELECT ISNULL(SUM(X.[New] - X.[Old]), 0) AS [Skipped]
                    FROM   #Compared AS X
                    WHERE  X.[RevisionID] = C.[RevisionID]
                    AND    X.[OperatorID] = C.[OperatorID]
                    AND    X.[Document] = 1
                    AND    X.[Known] = 1
                    AND    X.[Line] LIKE N'<GuestCharge %'
                    AND    X.[Line] NOT LIKE N'%/>') AS R
WHERE  C.[Document] = 1
AND   ((C.[Line] IN (N'<GuestRestrictions>', N'</GuestRestrictions>', N'</GuestCharge>')
        AND C.[New] - C.[Old] = R.[Skipped] AND R.[Skipped] > 0)
       OR (C.[Line] LIKE N'<GuestRestriction MinPerson=%' AND C.[New] - C.[Old] BETWEEN 1 AND R.[Skipped]));

/* Eskide aynı oda ve güne birden çok kontenjan satırı olan günler: aktarım en düşüğünü tutar, eski belge rastgele
   birini yazar. Desenler bu günler çıkarılınca aynıysa fark bilinendir. */
SELECT DISTINCT P.[RevisionID], P.[OperatorID], X.[Date] AS [StayDate]
INTO   #Repeated
FROM   #Picks AS P
       CROSS APPLY (SELECT R.[RoomID], CONVERT(date, R.[Date]) AS [Date]
                    FROM   [HAPPYCONTRACTS].[tscontract].[RoomCounts] AS R
                    WHERE  R.[ContractID] = P.[ContractID]
                    AND    R.[OperatorID] = P.[OperatorID]
                    AND    R.[Type] = 103
                    AND    R.[IsActive] = 1
                    GROUP BY R.[RoomID], CONVERT(date, R.[Date])
                    HAVING COUNT(*) > 1) AS X;

WITH Numbers AS
(
    SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS [No] FROM sys.all_columns
),
Patterns AS
(
    SELECT C.[RevisionID], C.[OperatorID], C.[Line], C.[Old], C.[New], M.[Masked]
    FROM   #Compared AS C
           CROSS APPLY (SELECT CHARINDEX(N'" PatternLength="', C.[Line]) AS [End],
                               CHARINDEX(N'" Start="', C.[Line]) AS [Start]) AS A
           CROSS APPLY (SELECT SUBSTRING(C.[Line], 21, A.[End] - 21) AS [Pattern],
                               CONVERT(int, SUBSTRING(C.[Line], A.[End] + 17, A.[Start] - A.[End] - 17)) AS [Length],
                               CONVERT(date, SUBSTRING(C.[Line], A.[Start] + 9, 10)) AS [DateFrom]) AS B
           CROSS APPLY (SELECT STRING_AGG(D.[Digits], N' ') WITHIN GROUP (ORDER BY D.[No]) AS [Masked]
                        FROM  (SELECT N.[No], CONVERT(nvarchar(max), IIF(R.[StayDate] IS NULL,
                                          SUBSTRING(B.[Pattern], N.[No] * B.[Length] + 1, B.[Length]),
                                          N'*')) AS [Digits]
                               FROM   Numbers AS N
                                      LEFT JOIN #Repeated AS R
                                             ON  R.[RevisionID] = C.[RevisionID]
                                             AND R.[OperatorID] = C.[OperatorID]
                                             AND R.[StayDate] = DATEADD(DAY, N.[No], B.[DateFrom])
                               WHERE  N.[No] * B.[Length] < LEN(B.[Pattern])) AS D) AS M
    WHERE  C.[Document] = 3
    AND    C.[Old] <> C.[New]
    AND    C.[Line] LIKE N'<Allotment Pattern="[0-9]%" PatternLength="[1-9]%" Start="%'
    AND    EXISTS (SELECT 1 FROM #Repeated AS E
                   WHERE E.[RevisionID] = C.[RevisionID] AND E.[OperatorID] = C.[OperatorID])
),
Sums AS
(
    SELECT P.[RevisionID], P.[OperatorID], P.[Line],
           SUM(P.[Old] - P.[New]) OVER (PARTITION BY P.[RevisionID], P.[OperatorID], P.[Masked]) AS [Left]
    FROM   Patterns AS P
)
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
       INNER JOIN Sums AS S
               ON  S.[RevisionID] = C.[RevisionID]
               AND S.[OperatorID] = C.[OperatorID]
               AND S.[Line] = C.[Line]
               AND S.[Left] = 0
WHERE  C.[Document] = 3;

/* Eskinin 0,00 fiyatla yazdığı dönemler: baz fiyatı 0 olan bölüm, onu saran satırlar ve aynı günlerin 0,00 kişi
   farkları. Eksik bölüm sayısı 0,00 baz fiyat sayısından farklıysa hiçbiri bilinen sayılmaz. */
WITH Zeros AS
(
    SELECT C.[RevisionID], C.[OperatorID],
           SUM(IIF(C.[Line] LIKE N'<BaseCharge Amount="0.00" %', C.[Old] - C.[New], 0)) AS [Bases],
           SUM(IIF(C.[Line] LIKE N'<Section Start=%', C.[Old] - C.[New], 0)) AS [Sections]
    FROM   #Compared AS C
    WHERE  C.[Document] = 1
    GROUP BY C.[RevisionID], C.[OperatorID]
)
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
       INNER JOIN Zeros AS Z
               ON  Z.[RevisionID] = C.[RevisionID]
               AND Z.[OperatorID] = C.[OperatorID]
               AND Z.[Bases] > 0
               AND Z.[Sections] = Z.[Bases]
WHERE  C.[Document] = 1
AND    C.[Old] > C.[New]
AND   (C.[Line] LIKE N'<BaseCharge Amount="0.00" %'
       OR C.[Line] LIKE N'<Section Start=%'
       OR ((C.[Line] IN (N'</Section>', N'</BaseCharges>') OR C.[Line] LIKE N'<BaseCharges %')
           AND C.[Old] - C.[New] = Z.[Bases])
       OR (C.[Line] LIKE N'<GuestCharge % Amount="0.00" %'
           AND EXISTS (SELECT 1
                       FROM   #Compared AS S
                       WHERE  S.[RevisionID] = C.[RevisionID]
                       AND    S.[OperatorID] = C.[OperatorID]
                       AND    S.[Document] = 1
                       AND    S.[Old] > S.[New]
                       AND    S.[Line] LIKE N'<Section Start=%'
                       AND    C.[Line] LIKE CONCAT(N'% ', SUBSTRING(S.[Line], 10, 35), N'%'))));

/* Otelin adres ve iletişim satırları. Eski satır, kartın yeni sistemdeki bugünkü ya da önceki bir halinin eskinin
   kestiği uzunluktaki değeriyse ve yeni satır kartın bugünkü değeriyse fark bilinir: kart yeni sistemde sonradan
   değişmiştir ya da eskisi metni kesmiştir. Eski satır kartın geçmişinde yoksa fark bilinen sayılmaz. */
WITH Cards AS
(
    SELECT DISTINCT P.[RevisionID], P.[OperatorID], F.[Tag], V.[IsCurrent], L.[OldLine], L.[NewLine]
    FROM   #Picks AS P
           INNER JOIN [contract].[Contracts] AS K
                   ON K.[ContractID] = P.[ContractID]
           INNER JOIN (SELECT H.[HotelID], H.[Commons], IIF(H.[ValidTo] > SYSUTCDATETIME(), 1, 0) AS [IsCurrent]
                       FROM   [common].[Hotels] FOR SYSTEM_TIME ALL AS H) AS V
                   ON V.[HotelID] = K.[HotelID]
           CROSS APPLY (SELECT IIF(ISJSON(V.[Commons]) = 1, V.[Commons], N'{}') AS [Json]) AS J
           -- Uzunluklar eski yordamın değişkenlerindendir.
           CROSS APPLY (VALUES (N'Street',  256, JSON_VALUE(J.[Json], '$.commonaddress.address')),
                               (N'ZipCode', 10,  JSON_VALUE(J.[Json], '$.commonaddress.postcode')),
                               (N'City',    20,  JSON_VALUE(J.[Json], '$.commonaddress.city')),
                               (N'Phone',   30,  JSON_VALUE(J.[Json], '$.commonaddress.phone.main')),
                               (N'Email',   120, JSON_VALUE(J.[Json], '$.commonaddress.email.main')),
                               (N'Website', 256, JSON_VALUE(J.[Json], '$.commonaddress.www')))
                       AS F ([Tag], [Length], [Value])
           CROSS APPLY (SELECT REPLACE(CONCAT(N'<', F.[Tag], N'>', LEFT(F.[Value], F.[Length]), N'</', F.[Tag], N'>'),
                                       N'  ', N' ') AS [OldLine],
                               REPLACE(CONCAT(N'<', F.[Tag], N'>', F.[Value], N'</', F.[Tag], N'>'),
                                       N'  ', N' ') AS [NewLine]) AS L
)
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
       INNER JOIN Cards AS N
               ON  N.[RevisionID] = C.[RevisionID]
               AND N.[OperatorID] = C.[OperatorID]
               AND N.[IsCurrent] = 1
       INNER JOIN Cards AS O
               ON  O.[RevisionID] = N.[RevisionID]
               AND O.[OperatorID] = N.[OperatorID]
               AND O.[Tag] = N.[Tag]
       INNER JOIN #Compared AS X
               ON  X.[RevisionID] = C.[RevisionID]
               AND X.[OperatorID] = C.[OperatorID]
               AND X.[Document] = C.[Document]
WHERE  C.[Old] <> C.[New]
AND   ((C.[Line] = O.[OldLine] AND C.[Old] > C.[New] AND X.[Line] = N.[NewLine] AND X.[New] > X.[Old])
       OR (C.[Line] = N.[NewLine] AND C.[New] > C.[Old] AND X.[Line] = O.[OldLine] AND X.[Old] > X.[New]));

/* Diğer bilinen farklar (146'nın başında yazılıdır). Eskinin bitişi başlangıcından önce olan release aralıkları,
   onları saran satırlarla birlikte sayılır. Belgede daha önce değişen gün yoksa eskisi bu aralığın başlangıcını
   bulamaz: tarih satırı boş (NULL) kalır, saran satırlar yine yazılır. */
UPDATE C
SET    [Known] = 1
FROM   #Compared AS C
       INNER JOIN #Picks AS P
               ON  P.[RevisionID] = C.[RevisionID]
               AND P.[OperatorID] = C.[OperatorID]
       INNER JOIN [contract].[Contracts] AS K
               ON K.[ContractID] = P.[ContractID]
       INNER JOIN [system].[Commons] AS S
               ON S.[CommonID] = K.[SeasonID]
       CROSS APPLY (SELECT IIF(C.[Document] = 1 AND C.[Line] LIKE N'<DateRestriction ApplyTo="Arrival" Start="%'
                               AND SUBSTRING(C.[Line], CHARINDEX(N' End="', C.[Line]) + 6, 10)
                                   < SUBSTRING(C.[Line], CHARINDEX(N' Start="', C.[Line]) + 8, 10), 1, 0)
                               AS [IsReversed]) AS V
       CROSS APPLY (SELECT COUNT(*) AS [Empty]
                    FROM   #Old AS E
                    WHERE  E.[RevisionID] = C.[RevisionID]
                    AND    E.[OperatorID] = C.[OperatorID]
                    AND    E.[Document] = C.[Document]
                    AND    E.[Order] % 10000 = 1199   -- release satırları
                    AND    E.[Text] IS NULL) AS E
       CROSS APPLY (SELECT ISNULL(SUM(X.[Old] - X.[New]), 0) + E.[Empty] AS [Reversed]
                    FROM   #Compared AS X
                    WHERE  X.[RevisionID] = C.[RevisionID]
                    AND    X.[OperatorID] = C.[OperatorID]
                    AND    X.[Document] = C.[Document]
                    AND    X.[Line] LIKE N'<DateRestriction ApplyTo="Arrival" Start="%'
                    AND    SUBSTRING(X.[Line], CHARINDEX(N' End="', X.[Line]) + 6, 10)
                           < SUBSTRING(X.[Line], CHARINDEX(N' Start="', X.[Line]) + 8, 10)) AS R
WHERE  C.[Old] <> C.[New]
AND   ((C.[Line] LIKE N'<Guest%'
        AND C.[RevisionID] IN (104484, 104525, 104298, 104485, 104486, 104487, 103998, 103087, 105612))
       OR (C.[Line] LIKE N'<BasicData %' AND S.[CommonCode] LIKE 'W%')
       OR (C.[Document] = 2 AND (P.[ContractID] <> P.[RevisionID] OR C.[Line] LIKE N'<MinStays %'))
       OR (V.[IsReversed] = 1 AND C.[Old] > C.[New])
       OR (C.[Document] = 1 AND C.[Line] IN (N'<Restriction>', N'</Restriction>', N'</DateRestrictions>')
           AND C.[Old] - C.[New] = R.[Reversed])
       OR (C.[Document] = 1 AND C.[Line] LIKE N'<DateRestrictions ReleaseTime=%'
           AND C.[Old] - C.[New] BETWEEN 1 AND R.[Reversed]));

SELECT P.[ContractID], C.[RevisionID], C.[OperatorID], C.[Document], SUM(C.[Old]) AS [OldLines],
       SUM(C.[New]) AS [NewLines], SUM(IIF(C.[Old] <> C.[New], 1, 0)) AS [Different],
       SUM(IIF(C.[Old] <> C.[New] AND C.[Known] = 0, 1, 0)) AS [Unknown]
FROM   #Compared AS C
       INNER JOIN #Picks AS P
               ON  P.[RevisionID] = C.[RevisionID]
               AND P.[OperatorID] = C.[OperatorID]
GROUP BY P.[ContractID], C.[RevisionID], C.[OperatorID], C.[Document]
ORDER BY C.[RevisionID], C.[OperatorID], C.[Document];

SELECT TOP (200) P.[ContractID], C.[RevisionID], C.[OperatorID], C.[Document], C.[Old], C.[New], C.[Known],
       LEFT(C.[Line], 300) AS [Line]
FROM   #Compared AS C
       INNER JOIN #Picks AS P
               ON  P.[RevisionID] = C.[RevisionID]
               AND P.[OperatorID] = C.[OperatorID]
WHERE  C.[Old] <> C.[New]
ORDER BY C.[Known], C.[RevisionID], C.[OperatorID], C.[Document], C.[Line];
GO
