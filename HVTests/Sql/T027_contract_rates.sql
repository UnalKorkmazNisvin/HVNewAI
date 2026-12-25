/* ============================================================================
   HappyVerse - SQL kabul testi T027: Otel kontratlarının fiyatları (Sql\099, 100, 101)
   Salt okunur: hiçbir tabloya yazmaz. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T027_contract_rates.sql
   Kapsam:
     - Menü     : 10243 'contracts' ekranını açar; tipi [system].[EntityFormID] ile aynı formu verir
     - Metinler : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Formül   : örnek formüllerin çözümü ve sonucu, eski formülün yeni karşılığı
     - Veri     : fiyatlar kendi revizyonunun oda ve dönemine bağlıdır; eksi fiyat yoktur
   Eski sistemle karşılaştırma ayrı yordamdadır: EXECUTE [contract].[CompareOldContractRates];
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

DECLARE @Message nvarchar(4000);

/* ---------- Menü ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Menu ', V.[FormID], N' opens contracts'),
       CONCAT(N'cores contracts ', V.[EntityType]),
       CONCAT(M.[Source], N' ', M.[Entity], N' ', M.[EntityType]),
       IIF(M.[Source] = N'cores' AND M.[Entity] = N'contracts' AND M.[EntityType] = V.[EntityType], 1, 0)
FROM  (VALUES (10243, 4)) AS V ([FormID], [EntityType])
       OUTER APPLY (SELECT JSON_VALUE(J.[Json], '$.screen.source')                    AS [Source],
                           JSON_VALUE(J.[Json], '$.screen.entity')                    AS [Entity],
                           TRY_CONVERT(int, JSON_VALUE(J.[Json], '$.screen.type'))    AS [EntityType]
                    FROM   [system].[System] AS S
                           CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
                    WHERE  S.[SystemID] = V.[FormID]) AS M;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(Contracts, ', V.[EntityType], N')'), CONVERT(nvarchar(20), V.[FormID]),
       CONVERT(nvarchar(20), F.[FormID]), IIF(F.[FormID] = V.[FormID], 1, 0)
FROM  (VALUES (10243, 4)) AS V ([FormID], [EntityType])
       CROSS APPLY (SELECT [system].[EntityFormID]('Contracts', V.[EntityType]) AS [FormID]) AS F;

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES
             (N'Prices'),
             (N'Combinations'),
             (N'* multiplier of the period, ! price typed by hand')
      ) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Formül ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Formula 100 ', V.[Formula]), CONVERT(nvarchar(20), V.[Price]),
       CONVERT(nvarchar(20), CONVERT(numeric(15, 2), A.[Price])), IIF(A.[Price] = V.[Price], 1, 0)
FROM  (VALUES ('', 100.00), ('*1.25', 125.00), ('x 1,25', 125.00), ('+5', 105.00), ('-5', 95.00), ('*1.5+10', 160.00))
           AS V ([Formula], [Price])
       CROSS APPLY (SELECT [contract].[ApplyFormula](100, V.[Formula]) AS [Price]) AS A;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Formula is valid: ', V.[Formula]), CONVERT(nvarchar(1), V.[IsValid]), CONVERT(nvarchar(1), P.[IsValid]),
       IIF(P.[IsValid] = V.[IsValid], 1, 0)
FROM  (VALUES ('*1.25', 1), ('97', 0), ('SAP', 0), ('9+', 0), ('+1+2+3', 0)) AS V ([Formula], [IsValid])
       CROSS APPLY [contract].[FormulaParts](V.[Formula]) AS P;

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Rooms have imported prices', N'> 0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] > 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractRates] AS T
       WHERE  T.[Active] = 1
       AND    T.[UnitRate] > 0) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The room and the period of a price are in the same revision',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractRates] AS T
              INNER JOIN [contract].[ContractRooms] AS R
                      ON R.[ContractRoomID] = T.[ContractRoomID]
              INNER JOIN [contract].[ContractPeriods] AS P
                      ON P.[PeriodID] = T.[PeriodID]
       WHERE  T.[Active] = 1
       AND    R.[Active] = 1
       AND    P.[Active] = 1
       AND    P.[RevisionID] <> R.[RevisionID]) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The combination and the period of an exception are in the same revision',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractRatePaxes] AS E
              INNER JOIN [contract].[ContractRoomPaxes] AS K
                      ON K.[ContractPaxID] = E.[ContractPaxID]
              INNER JOIN [contract].[ContractRooms] AS R
                      ON R.[ContractRoomID] = K.[ContractRoomID]
              INNER JOIN [contract].[ContractPeriods] AS P
                      ON P.[PeriodID] = E.[PeriodID]
       WHERE  E.[Active] = 1
       AND    R.[Active] = 1
       AND    P.[Active] = 1
       AND    P.[RevisionID] <> R.[RevisionID]) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'No price is negative',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT (SELECT COUNT(*)
               FROM   [contract].[ContractRates] AS T
               WHERE  T.[Active] = 1
               AND    (T.[BaseRate] < 0 OR T.[UnitRate] < 0))
              + (SELECT COUNT(*)
                 FROM   [contract].[ContractRatePaxes] AS E
                 WHERE  E.[Active] = 1
                 AND    (E.[AdultRate] < 0 OR E.[ChildRate] < 0)) AS [N]) AS X;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T027: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T027: all ', @Total, N' tests passed.');
GO
