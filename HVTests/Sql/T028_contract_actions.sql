/* ============================================================================
   HappyVerse - SQL kabul testi T028: Otel kontratlarının aksiyonları (Sql\102, 103, 104, 105)
   Salt okunur: hiçbir tabloya yazmaz. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T028_contract_actions.sql
   Kapsam:
     - Menü      : 10244 ve 10245 'contracts' ekranını açar; tipleri [system].[EntityFormID] ile aynı formu verir
     - Metinler  : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Seçenekler: aktarılan aksiyonların türü, uygulaması ve etkisi seçim listesindedir
     - Veri      : aksiyonun odaları ve operatörleri kontratınındır; birleşmeyen çift aynı kontrattadır
     - Hesap     : konaklamaya uyan aksiyon yoksa toplam, kontrat fiyatıdır
   Eski sistemle karşılaştırma ayrı script'tedir: K104_compare_old_action_prices.sql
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
FROM  (VALUES (10244, 5), (10245, 6)) AS V ([FormID], [EntityType])
       OUTER APPLY (SELECT JSON_VALUE(J.[Json], '$.screen.source')                    AS [Source],
                           JSON_VALUE(J.[Json], '$.screen.entity')                    AS [Entity],
                           TRY_CONVERT(int, JSON_VALUE(J.[Json], '$.screen.type'))    AS [EntityType]
                    FROM   [system].[System] AS S
                           CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
                    WHERE  S.[SystemID] = V.[FormID]) AS M;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(Contracts, ', V.[EntityType], N')'), CONVERT(nvarchar(20), V.[FormID]),
       CONVERT(nvarchar(20), F.[FormID]), IIF(F.[FormID] = V.[FormID], 1, 0)
FROM  (VALUES (10244, 5), (10245, 6)) AS V ([FormID], [EntityType])
       CROSS APPLY (SELECT [system].[EntityFormID]('Contracts', V.[EntityType]) AS [FormID]) AS F;

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES
             (N'Actions'),
             (N'Affect to Rate'),
             (N'Calculation Order'),
             (N'Condition'),
             (N'Conflicting Promos'),
             (N'Payments'),
             (N'Not Combinable'),
             (N'Conflict')
      ) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Seçenekler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Every value is in the choices: ', V.[Kind]), N'0', CONVERT(nvarchar(20), COUNT(X.[ID])),
       IIF(COUNT(X.[ID]) = 0, 1, 0)
FROM  (VALUES ('ActionCategory'), ('ActionApplication'), ('ActionAffecting'), ('ActionAmount'), ('ActionStatus'))
           AS V ([Kind])
       OUTER APPLY (SELECT DISTINCT K.[ID]
                    FROM   [contract].[ContractActions] AS A
                           CROSS APPLY (SELECT CASE V.[Kind] WHEN 'ActionCategory' THEN A.[CategoryID]
                                                             WHEN 'ActionApplication' THEN A.[ApplicationID]
                                                             WHEN 'ActionAffecting' THEN A.[AffectingID]
                                                             WHEN 'ActionAmount' THEN A.[AmountTypeID]
                                                             ELSE A.[Status] END AS [ID]) AS K
                    WHERE  A.[Active] = 1
                    AND    NOT EXISTS (SELECT 1
                                       FROM   [contract].[ContractOptions]() AS O
                                       WHERE  O.[Kind] = V.[Kind]
                                       AND    O.[ID] = K.[ID])) AS X
GROUP BY V.[Kind];

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Contracts have imported actions', N'> 0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] > 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N] FROM [contract].[ContractActions] AS A WHERE A.[Active] = 1) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The rooms of an action are in its contract',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractActionRooms] AS X
              INNER JOIN [contract].[ContractActions] AS A
                      ON  A.[ActionID] = X.[ActionID]
                      AND A.[Active] = 1
       WHERE  X.[Active] = 1
       AND    NOT EXISTS (SELECT 1
                          FROM   [contract].[ContractRevisions] AS R
                                 INNER JOIN [contract].[ContractRooms] AS K
                                         ON  K.[RevisionID] = R.[RevisionID]
                                         AND K.[RoomID] = X.[RoomID]
                                         AND K.[Active] = 1
                          WHERE  R.[ContractID] = A.[ContractID]
                          AND    R.[Active] = 1)) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The operators of an action use its contract',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractActionOperators] AS X
              INNER JOIN [contract].[ContractActions] AS A
                      ON  A.[ActionID] = X.[ActionID]
                      AND A.[Active] = 1
              LEFT JOIN [contract].[ContractOperators]() AS O
                     ON  O.[ContractID] = A.[ContractID]
                     AND O.[OperatorID] = X.[OperatorID]
       WHERE  X.[Active] = 1
       AND    O.[OperatorID] IS NULL) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Actions that cannot be combined are in the same contract',
       N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N]
       FROM   [contract].[ContractActionCombos] AS X
              INNER JOIN [contract].[ContractActions] AS A
                      ON A.[ActionID] = X.[ActionID]
              INNER JOIN [contract].[ContractActions] AS B
                      ON B.[ActionID] = X.[OtherActionID]
       WHERE  X.[Active] = 1
       AND    (A.[ContractID] <> B.[ContractID] OR A.[Active] <> 1 OR B.[Active] <> 1)) AS X;

/* ---------- Hesap: rastgele 200 konaklama ----------
   Satış günü 1990 olan konaklamaya hiçbir aksiyon uymaz; toplam kontrat fiyatıdır. */
DECLARE @Stays  [contract].[StayList];
DECLARE @Totals TABLE ([StayID] int, [IsPriced] int, [BaseTotal] numeric(38, 3), [FinalTotal] numeric(38, 3));

INSERT INTO @Stays ([StayID], [RevisionID], [IsBuying], [OperatorID], [RoomID], [BoardID], [ContractPaxID], [SoldDate],
                    [ArrivalDate], [Nights], [Adult], [Child])
SELECT ROW_NUMBER() OVER (ORDER BY X.[ActionID]), X.[RevisionID], O.[IsBuying], O.[OperatorID], K.[RoomID], X.[BoardID],
       K.[ContractPaxID], '19900101', X.[DateFrom], 5, K.[Adult], K.[Child]
FROM  (SELECT TOP (200) A.[ActionID], R.[RevisionID], C.[BoardID], R.[DateFrom]
       FROM   [contract].[ContractActions] AS A
              INNER JOIN [contract].[Contracts] AS C
                      ON  C.[ContractID] = A.[ContractID]
                      AND C.[Active] = 1
              INNER JOIN [contract].[ContractRevisions] AS R
                      ON  R.[ContractID] = C.[ContractID]
                      AND R.[RevisionNo] = 0
                      AND R.[Active] = 1
       WHERE  A.[Active] = 1
       AND    DATEDIFF(DAY, R.[DateFrom], R.[DateTo]) > 5
       ORDER BY NEWID()) AS X
       CROSS APPLY (SELECT TOP (1) Y.[OperatorID], Y.[IsBuying]
                    FROM   [contract].[ContractActionOperators] AS Y
                    WHERE  Y.[ActionID] = X.[ActionID]
                    AND    Y.[Active] = 1
                    ORDER BY Y.[ActionOperatorID]) AS O
       CROSS APPLY (SELECT TOP (1) Z.[RoomID], P.[ContractPaxID], P.[Adult], P.[Child]
                    FROM   [contract].[ContractRooms] AS Z
                           INNER JOIN [contract].[ContractRoomPaxes] AS P
                                   ON  P.[ContractRoomID] = Z.[ContractRoomID]
                                   AND P.[Active] = 1
                                   AND P.[IsOpen] = 1
                    WHERE  Z.[RevisionID] = X.[RevisionID]
                    AND    Z.[Active] = 1
                    ORDER BY Z.[ContractRoomID], P.[ContractPaxID]) AS K;

INSERT INTO @Totals ([StayID], [IsPriced], [BaseTotal], [FinalTotal])
EXECUTE [contract].[CalcStayPrices] @Stays, @View = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Stays have a contract price', N'> 0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] > 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N] FROM @Totals AS T WHERE T.[IsPriced] = 1) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Without an action the price does not change', N'0', CONVERT(nvarchar(20), X.[N]), IIF(X.[N] = 0, 1, 0)
FROM  (SELECT COUNT(*) AS [N] FROM @Totals AS T WHERE T.[FinalTotal] <> T.[BaseTotal]) AS X;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T028: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T028: all ', @Total, N' tests passed.');
GO
