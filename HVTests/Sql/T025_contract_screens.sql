/* ============================================================================
   HappyVerse - SQL kabul testi T025: Otel kontratı ekranları (Sql\095)
   Salt okunur: hiçbir tabloya yazmaz. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -f 65001 -i T025_contract_screens.sql
   Kapsam:
     - Menü     : 10239 ve 10240 'contracts' ekranını açar; tipleri [system].[EntityFormID] ile aynı formu verir
     - Metinler : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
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
FROM  (VALUES (10239, 1), (10240, 0)) AS V ([FormID], [EntityType])
       OUTER APPLY (SELECT JSON_VALUE(J.[Json], '$.screen.source')                    AS [Source],
                           JSON_VALUE(J.[Json], '$.screen.entity')                    AS [Entity],
                           TRY_CONVERT(int, JSON_VALUE(J.[Json], '$.screen.type'))    AS [EntityType]
                    FROM   [system].[System] AS S
                           CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
                    WHERE  S.[SystemID] = V.[FormID]) AS M;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(Contracts, ', V.[EntityType], N')'), CONVERT(nvarchar(20), V.[FormID]),
       CONVERT(nvarchar(20), F.[FormID]), IIF(F.[FormID] = V.[FormID], 1, 0)
FROM  (VALUES (10239, 1), (10240, 0)) AS V ([FormID], [EntityType])
       CROSS APPLY (SELECT [system].[EntityFormID]('Contracts', V.[EntityType]) AS [FormID]) AS F;

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES
             (N'First Price'),
             (N'Revisions'),
             (N'Cancellation Terms'),
             (N'Days Before Arrival'),
             (N'Penalty Nights'),
             (N'Select a contract.'),
             (N'Signed By'),
             (N'Signed for the Hotel By'),
             (N'Shareable'),
             (N'Contracts are still entered in the old system. This screen is view only.')
      ) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T025: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T025: all ', @Total, N' tests passed.');
GO
