/* ============================================================================
   HappyVerse - SQL kabul testi T029: Kontenjan, kontenjan işlemleri ve geçmişi (Sql\106 - 110)
   Salt okunur: hiçbir tabloya yazmaz. Tekrar tekrar çalıştırılabilir. 108 @Apply = 1 sonrasında çalıştırılır:
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T029_contract_allotments.sql
   Kapsam:
     - Yapı      : veritabanı RCSI açık, synonym'ler bağlı
     - Menü      : 10247 'contracts' ekranını Yield sekmesiyle açar
     - Metinler  : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Karşılaştırma: kontrat ve tür başına gün sayısı ile kontenjan, satılan, release, minimum konaklama ve stop
                   toplamları eski RoomCounts ile aynıdır; eskide yinelenen günden en düşük kontenjan
                   sayılır (aktarımdan sonra eskide değişen kontratlar fark verebilir)
     - Veri      : işlemlerin türü tanınır, satırları otelin kontratınındır
     - Operatör  : kontratın kendi operatörünün satırları kontrat değişince korunur
     - Geçmiş    : aynı günün art arda iki sürümü aynı değeri taşımaz (rastgele bir otel)
     - Hız       : bir ayın tablosu ve bir günün geçmişi; süreler bilgi içindir
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);

DECLARE @FirstDate  date = '20260101';
DECLARE @ContractID int;
DECLARE @HotelID    int;
DECLARE @RoomID     int;
DECLARE @StayDate   date;
DECLARE @Start      datetime2(7);
DECLARE @Rows       int;

/* ---------- Yapı ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'HAPPYALLOTMENTS reads without waiting for writers (RCSI)', N'1',
       CONVERT(nvarchar(20), D.[is_read_committed_snapshot_on]), D.[is_read_committed_snapshot_on]
FROM   sys.databases AS D
WHERE  D.[name] = N'HAPPYALLOTMENTS';

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Allotment synonyms point to a table', N'8', CONVERT(nvarchar(20), COUNT(OBJECT_ID(S.[base_object_name]))),
       IIF(COUNT(OBJECT_ID(S.[base_object_name])) = 8, 1, 0)
FROM   sys.synonyms AS S
WHERE  S.[schema_id] = SCHEMA_ID(N'contract')
AND    S.[name] LIKE N'Allotment%';

/* ---------- Menü ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Menu 10247 opens contracts', N'cores contracts 7',
       CONCAT(M.[Source], N' ', M.[Entity], N' ', M.[EntityType]),
       IIF(M.[Source] = N'cores' AND M.[Entity] = N'contracts' AND M.[EntityType] = N'7', 1, 0)
FROM  (SELECT 1 AS [One]) AS O
       OUTER APPLY (SELECT JSON_VALUE(J.[Json], '$.screen.source') AS [Source],
                           JSON_VALUE(J.[Json], '$.screen.entity') AS [Entity],
                           JSON_VALUE(J.[Json], '$.screen.type')   AS [EntityType]
                    FROM   [system].[System] AS S
                           CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
                    WHERE  S.[SystemID] = 10247) AS M;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(', V.[Entity], N', ', V.[EntityType], N')'), N'10247',
       CONVERT(nvarchar(20), F.[FormID]), IIF(F.[FormID] = 10247, 1, 0)
FROM  (VALUES ('Contracts', 7), ('AllotmentActions', 0), ('AllotmentActionItems', 0)) AS V ([Entity], [EntityType])
       CROSS APPLY (SELECT [system].[EntityFormID](V.[Entity], V.[EntityType]) AS [FormID]) AS F;

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES (N'Yield Management'), (N'Remaining'), (N'Whole Contract'), (N'Allotment Actions'), (N'Free Sale'),
              (N'No Rooms Left'), (N'Undone')) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Eski sistemle karşılaştırma: kontrat x tür ---------- */
SELECT D.[ContractID], D.[IsOperator], COUNT_BIG(*) AS [Days], SUM(CONVERT(bigint, D.[Allotment])) AS [Allotment],
       SUM(CONVERT(bigint, D.[Sold])) AS [Sold], SUM(CONVERT(bigint, D.[ReleaseDays])) AS [ReleaseDays],
       SUM(CONVERT(bigint, D.[MinStay])) AS [MinStay], SUM(CONVERT(bigint, D.[IsStopped])) AS [Stopped]
INTO   #Old
FROM  (SELECT O.[ContractID], IIF(O.[Type] = 101, 0, 1) AS [IsOperator], MIN(ISNULL(O.[Allotment], 0)) AS [Allotment],
              MAX(ISNULL(O.[SoldAllotment], 0)) AS [Sold], MAX(ISNULL(O.[ReleaseDay], 0)) AS [ReleaseDays],
              MAX(ISNULL(O.[MinimumStay], 0)) AS [MinStay], MAX(IIF(O.[StopsSale] > 0, 1, 0)) AS [IsStopped]
       FROM   [contract].[Contracts] AS C
              INNER JOIN [HAPPYCONTRACTS].[tscontract].[RoomCounts] AS O
                      ON  O.[ContractID] = C.[ContractID]
                      AND O.[Type] IN (101, 103)
                      AND O.[IsActive] = 1
                      AND O.[Status] = 1
                      AND O.[PromoID] = 0
                      AND O.[Date] >= @FirstDate
       WHERE  C.[Active] = 1
       AND    C.[ContractID] < 1000001
       GROUP BY O.[ContractID], O.[RoomID], O.[Date], IIF(O.[Type] = 101, 0, 1),
                IIF(O.[Type] = 101, 0, O.[OperatorID])) AS D
GROUP BY D.[ContractID], D.[IsOperator];

SELECT A.[ContractID], IIF(A.[OperatorID] = 0, 0, 1) AS [IsOperator], COUNT_BIG(*) AS [Days],
       SUM(CONVERT(bigint, A.[Allotment])) AS [Allotment], SUM(CONVERT(bigint, A.[Sold])) AS [Sold],
       SUM(CONVERT(bigint, A.[ReleaseDays])) AS [ReleaseDays], SUM(CONVERT(bigint, A.[MinStay])) AS [MinStay],
       SUM(CONVERT(bigint, A.[IsStopped])) AS [Stopped]
INTO   #New
FROM   [contract].[Allotments] AS A
WHERE  A.[ContractID] < 1000001
AND    A.[StayDate] >= @FirstDate
GROUP BY A.[ContractID], IIF(A.[OperatorID] = 0, 0, 1);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Contracts have imported allotment days', N'> 0', CONVERT(nvarchar(40), SUM(N.[Days])),
       IIF(SUM(N.[Days]) > 0, 1, 0)
FROM   #New AS N;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Day counts and totals are the same as in the old system', N'0 different contracts',
       CONCAT(COUNT(X.[ContractID]), N' different contracts (e.g. ', MIN(X.[ContractID]), N')'),
       IIF(COUNT(X.[ContractID]) = 0, 1, 0)
FROM  (SELECT ISNULL(O.[ContractID], N.[ContractID]) AS [ContractID]
       FROM   #Old AS O
              FULL OUTER JOIN #New AS N
                           ON  N.[ContractID] = O.[ContractID]
                           AND N.[IsOperator] = O.[IsOperator]
       WHERE  NOT EXISTS (SELECT O.[Days], O.[Allotment], O.[Sold], O.[ReleaseDays], O.[MinStay], O.[Stopped]
                          INTERSECT
                          SELECT N.[Days], N.[Allotment], N.[Sold], N.[ReleaseDays], N.[MinStay], N.[Stopped])) AS X;

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Contracts have imported allotment actions', N'> 0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] > 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[AllotmentActions] AS A
       WHERE  A.[Active] = 1
       AND    A.[AllotmentActionID] < 1000001) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every action has rows and every row has a contract', N'0', CONVERT(nvarchar(20), X.[N]),
       IIF(X.[N] = 0, 1, 0)
FROM  (SELECT (SELECT COUNT(*)
               FROM   [contract].[AllotmentActions] AS A
               WHERE  A.[Active] = 1
               AND    NOT EXISTS (SELECT 1 FROM [contract].[AllotmentActionItems] AS I
                                  WHERE I.[AllotmentActionID] = A.[AllotmentActionID] AND I.[Active] = 1))
              + (SELECT COUNT(*)
                 FROM  (SELECT DISTINCT I.[ContractID]
                        FROM   [contract].[AllotmentActionItems] AS I
                        WHERE  I.[Active] = 1) AS I
                 WHERE  NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS C WHERE C.[ContractID] = I.[ContractID]))
              AS [N]) AS X;

/* Kontratın kendi operatörünün satırları, kontrat değişince silinecekler arasında olmamalı (Sql\107). */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Rows of the contract''s own operator are kept', N'> 0 contracts, 0 not kept',
       CONCAT(COUNT(*), N' contracts, ', COUNT(*) - SUM(X.[IsKept]), N' not kept'),
       IIF(COUNT(*) > 0 AND SUM(X.[IsKept]) = COUNT(*), 1, 0)
FROM  (SELECT IIF(EXISTS (SELECT 1 FROM [contract].[AllotmentOperators](C.[ContractID]) AS O
                          WHERE O.[OperatorID] = C.[OperatorID]), 1, 0) AS [IsKept]
       FROM   [contract].[Contracts] AS C
       WHERE  C.[Active] = 1
       AND    EXISTS (SELECT 1 FROM [contract].[Allotments] AS A
                      WHERE  A.[HotelID] = C.[HotelID]
                      AND    A.[OperatorID] = C.[OperatorID]
                      AND    A.[ContractID] = C.[ContractID])
       AND    EXISTS (SELECT 1
                      FROM   [contract].[ContractRevisions] AS R
                             INNER JOIN [contract].[ContractRooms] AS K
                                     ON  K.[RevisionID] = R.[RevisionID]
                                     AND K.[Active] = 1
                      WHERE  R.[ContractID] = C.[ContractID]
                      AND    R.[Active] = 1)) AS X;

/* ---------- Geçmiş ve hız: satışı olan rastgele bir gün ---------- */
SELECT TOP (1) @ContractID = N.[ContractID]
FROM   #New AS N
WHERE  N.[IsOperator] = 0
AND    N.[Sold] > 0
ORDER BY NEWID();

SELECT @HotelID = C.[HotelID] FROM [contract].[Contracts] AS C WHERE C.[ContractID] = @ContractID;

SELECT TOP (1) @RoomID = A.[RoomID], @StayDate = A.[StayDate]
FROM   [contract].[Allotments] AS A
WHERE  A.[HotelID] = @HotelID
AND    A.[OperatorID] = 0
AND    A.[ContractID] = @ContractID
AND    A.[Sold] > 0;

IF EXISTS (SELECT 1 FROM [contract].[AllotmentHistory])
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'History keeps only real changes (hotel ', @HotelID, N')'), N'0', CONVERT(nvarchar(20), COUNT(*)),
           IIF(COUNT(*) = 0, 1, 0)
    FROM  (SELECT CONCAT(H.[Allotment], '|', H.[SingleUse], '|', H.[Guaranteed], '|', H.[Sold], '|', H.[ReleaseDays],
                         '|', H.[MinStay], '|', H.[IsStopped]) AS [State],
                  LAG(CONCAT(H.[Allotment], '|', H.[SingleUse], '|', H.[Guaranteed], '|', H.[Sold], '|',
                             H.[ReleaseDays], '|', H.[MinStay], '|', H.[IsStopped]))
                      OVER (PARTITION BY H.[ContractID], H.[RoomID], H.[OperatorID], H.[StayDate]
                            ORDER BY H.[ChangedAt]) AS [Before]
           FROM   [contract].[AllotmentHistory] AS H
           WHERE  H.[HotelID] = @HotelID) AS X
    WHERE  X.[State] = X.[Before];

SET @Start = SYSDATETIME();
SELECT @Rows = COUNT(*)
FROM   [contract].[Allotments] AS A
WHERE  A.[HotelID] = @HotelID
AND    A.[OperatorID] = 0
AND    A.[ContractID] = @ContractID
AND    A.[StayDate] BETWEEN DATEFROMPARTS(YEAR(@StayDate), MONTH(@StayDate), 1) AND EOMONTH(@StayDate);
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (CONCAT(N'Info: one month of contract ', @ContractID), N'-',
        CONCAT(@Rows, N' days in ', DATEDIFF(MICROSECOND, @Start, SYSDATETIME()), N' us'), 1);

SET @Start = SYSDATETIME();
SELECT @Rows = COUNT(*)
FROM   [contract].[AllotmentHistory] AS H
WHERE  H.[HotelID] = @HotelID
AND    H.[ContractID] = @ContractID
AND    H.[RoomID] = @RoomID
AND    H.[OperatorID] = 0
AND    H.[StayDate] = @StayDate;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (CONCAT(N'Info: history of room ', @RoomID, N' on ', @StayDate), N'-',
        CONCAT(@Rows, N' changes in ', DATEDIFF(MICROSECOND, @Start, SYSDATETIME()), N' us'), 1);

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Message nvarchar(400);
DECLARE @Failed  int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total   int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T029: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T029: all ', @Total, N' tests passed.');
GO
