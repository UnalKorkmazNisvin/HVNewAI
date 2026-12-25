/* ============================================================================
   HappyVerse - SQL kabul testi T026: Otel kontratlarının dönemleri ve odaları (Sql\096, 097, 098)
   Salt okunur: hiçbir tabloya yazmaz. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -f 65001 -i T026_contract_rooms.sql
   Kapsam:
     - Menü     : 10242 ve 10241 'contracts' ekranını açar; tipleri [system].[EntityFormID] ile aynı formu verir
     - Metinler : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Veri     : aktarılan dönemler, odalar ve operatör payları birbiriyle tutarlıdır. Dönemlerdeki boşluk ve
                çakışmaları aktarımın uyarı listesi (ImportOldContractRooms) verir.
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
FROM  (VALUES (10242, 2), (10241, 3)) AS V ([FormID], [EntityType])
       OUTER APPLY (SELECT JSON_VALUE(J.[Json], '$.screen.source')                    AS [Source],
                           JSON_VALUE(J.[Json], '$.screen.entity')                    AS [Entity],
                           TRY_CONVERT(int, JSON_VALUE(J.[Json], '$.screen.type'))    AS [EntityType]
                    FROM   [system].[System] AS S
                           CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
                    WHERE  S.[SystemID] = V.[FormID]) AS M;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(Contracts, ', V.[EntityType], N')'), CONVERT(nvarchar(20), V.[FormID]),
       CONVERT(nvarchar(20), F.[FormID]), IIF(F.[FormID] = V.[FormID], 1, 0)
FROM  (VALUES (10242, 2), (10241, 3)) AS V ([FormID], [EntityType])
       CROSS APPLY (SELECT [system].[EntityFormID]('Contracts', V.[EntityType]) AS [FormID]) AS F;

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES
             (N'Revision'),
             (N'Guaranteed'),
             (N'Selling Room'),
             (N'Max Pax'),
             (N'Allotment Pool')
      ) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'A price period has its own price and the same revision',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractPeriods] AS P
              INNER JOIN [contract].[ContractPeriods] AS M
                      ON M.[PeriodID] = P.[MainPeriodID]
       WHERE  P.[Active] = 1
       AND    (M.[Active] <> 1 OR M.[MainPeriodID] IS NOT NULL OR M.[RevisionID] <> P.[RevisionID])) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Contract rooms belong to the hotel of the contract',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractRooms] AS X
              INNER JOIN [contract].[ContractRevisions] AS R
                      ON R.[RevisionID] = X.[RevisionID]
              INNER JOIN [contract].[Contracts] AS C
                      ON C.[ContractID] = R.[ContractID]
              INNER JOIN [common].[Rooms] AS K
                      ON K.[RoomID] = X.[RoomID]
       WHERE  X.[Active] = 1
       AND    K.[HotelID] <> C.[HotelID]) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Base and selling rooms are in the same revision',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractRooms] AS X
              CROSS APPLY (VALUES (X.[BaseRoomID]), (X.[SellingRoomID])) AS V ([RoomID])
       WHERE  X.[Active] = 1
       AND    V.[RoomID] IS NOT NULL
       AND    NOT EXISTS (SELECT 1
                          FROM   [contract].[ContractRooms] AS B
                          WHERE  B.[RevisionID] = X.[RevisionID]
                          AND    B.[RoomID] = V.[RoomID]
                          AND    B.[Active] = 1)) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Room shares belong to a room and an operator of the contract',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractRoomShares] AS X
       WHERE  X.[Active] = 1
       AND    (NOT EXISTS (SELECT 1
                           FROM   [contract].[ContractRevisions] AS R
                                  INNER JOIN [contract].[ContractRooms] AS Y
                                          ON  Y.[RevisionID] = R.[RevisionID]
                                          AND Y.[RoomID] = X.[RoomID]
                                          AND Y.[Active] = 1
                           WHERE  R.[ContractID] = X.[ContractID]
                           AND    R.[Active] = 1)
               OR NOT EXISTS (SELECT 1
                              FROM   [contract].[ContractShares] AS S
                              WHERE  S.[ContractID] = X.[ContractID]
                              AND    S.[OperatorID] = X.[OperatorID]
                              AND    S.[Active] = 1))) AS X;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T026: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T026: all ', @Total, N' tests passed.');
GO
