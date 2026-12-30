/* ============================================================================
   HappyVerse - SQL kabul testi T055: Kontrat dashboard'unun özeti (Sql\149)
   Yalnızca okur.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T055_contract_summary.sql
   Kapsam:
     - Yetki     : bilinmeyen kullanıcı 403 alır
     - Satırlar  : 14 gün, 12 hafta, 3 toplam; her başlığın metni ve her dağılım satırının adı vardır
     - Sayılar   : bugün, bu hafta ve geçen hafta grafiklerdeki aynı döneme eşittir
     - Dağılımlar: toplamları konaklama bitişi bugün ya da daha ileri olan kontrat ve aksiyonların sayısına eşittir
   ============================================================================ */
DROP TABLE IF EXISTS #Summary;
GO

SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 5000;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);
DECLARE @Message nvarchar(4000);
DECLARE @Error   int = 0;
DECLARE @Count   int;
DECLARE @Actual  int;
DECLARE @Today   date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                                    WHERE G.[Form] = 10240 AND G.[Grants] BETWEEN 10439 AND 10444));

INSERT @Results VALUES (N'A user can read the contracts', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

BEGIN TRY
    EXECUTE [contract].[GetContractSummaryList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the summary', N'50403', @Error, IIF(@Error = 50403, 1, 0));

CREATE TABLE #Summary
(
    [Kind] varchar(20) COLLATE DATABASE_DEFAULT, [Code] varchar(20) COLLATE DATABASE_DEFAULT, [ID] int,
    [Name] nvarchar(400) COLLATE DATABASE_DEFAULT, [Date] varchar(10) COLLATE DATABASE_DEFAULT,
    [ContractNew] int, [ContractChanged] int, [ActionNew] int, [ActionChanged] int, [Count] int
);
BEGIN TRY
    INSERT #Summary EXECUTE [contract].[GetContractSummaryList] @UserId = @User, @Language = 'TR';
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
INSERT @Results VALUES (N'The summary is read', N'', ISNULL(@Message, N''), IIF(@Message IS NULL, 1, 0));

SET @Message = (SELECT CONCAT(SUM(IIF(S.[Kind] = 'Day', 1, 0)), N', ', SUM(IIF(S.[Kind] = 'Week', 1, 0)), N', ',
                              SUM(IIF(S.[Kind] = 'Total', 1, 0)))
                FROM   #Summary AS S);
INSERT @Results VALUES (N'14 days, 12 weeks and 3 totals', N'14, 12, 3', @Message, IIF(@Message = N'14, 12, 3', 1, 0));

SET @Count = (SELECT COUNT(*) FROM #Summary AS S
              WHERE  S.[Kind] NOT IN ('Day', 'Week', 'Total', 'Imported')
              AND    ISNULL(S.[Name], N'') = N'');
INSERT @Results VALUES (N'Every text and every share has a name', N'0', @Count, IIF(@Count = 0, 1, 0));

SET @Count = (SELECT COUNT(*)
              FROM  (SELECT S.[Kind], S.[Code], S.[ContractNew], S.[ContractChanged], S.[ActionNew], S.[ActionChanged],
                            ROW_NUMBER() OVER (PARTITION BY S.[Kind] ORDER BY S.[Date] DESC) AS [No]
                     FROM   #Summary AS S
                     WHERE  S.[Kind] IN ('Day', 'Week')) AS X
                    INNER JOIN #Summary AS T
                            ON  T.[Kind] = 'Total'
                            AND T.[Code] = CASE WHEN X.[Kind] = 'Day' AND X.[No] = 1 THEN 'Today'
                                                WHEN X.[Kind] = 'Week' AND X.[No] = 1 THEN 'ThisWeek'
                                                WHEN X.[Kind] = 'Week' AND X.[No] = 2 THEN 'LastWeek' END
              WHERE  X.[ContractNew] = T.[ContractNew]
              AND    X.[ContractChanged] = T.[ContractChanged]
              AND    X.[ActionNew] = T.[ActionNew]
              AND    X.[ActionChanged] = T.[ActionChanged]);
INSERT @Results VALUES (N'The totals are equal to the charts', N'3', @Count, IIF(@Count = 3, 1, 0));

SET @Count = (SELECT COUNT(*)
              FROM   [contract].[Contracts] AS C
                     INNER JOIN [contract].[ContractRevisions] AS R
                             ON  R.[ContractID] = C.[ContractID]
                             AND R.[RevisionNo] = 0
                             AND R.[Active] = 1
                             AND R.[DateTo] >= @Today
              WHERE  C.[Active] = 1);
SET @Actual = (SELECT SUM(S.[Count]) FROM #Summary AS S WHERE S.[Kind] = 'ContractStatus');
INSERT @Results VALUES (N'Contracts by status add up to the valid contracts', @Count, @Actual,
                        IIF(@Count = @Actual, 1, 0));
SET @Actual = (SELECT SUM(S.[Count]) FROM #Summary AS S WHERE S.[Kind] = 'HotelStatus');
INSERT @Results VALUES (N'Contracts by hotel status add up to the valid contracts', @Count, @Actual,
                        IIF(@Count = @Actual, 1, 0));

SET @Count = (SELECT COUNT(*)
              FROM   [contract].[ContractActions] AS A
                     INNER JOIN [contract].[Contracts] AS C
                             ON  C.[ContractID] = A.[ContractID]
                             AND C.[Active] = 1
              WHERE  A.[Active] = 1
              AND    A.[DateTo] >= @Today);
SET @Actual = (SELECT ISNULL(SUM(S.[Count]), 0) FROM #Summary AS S WHERE S.[Kind] = 'ActionStatus');
INSERT @Results VALUES (N'Actions by status add up to the valid actions', @Count, @Actual, IIF(@Count = @Actual, 1, 0));
SET @Actual = (SELECT ISNULL(SUM(S.[Count]), 0) FROM #Summary AS S WHERE S.[Kind] = 'ActionCategory');
INSERT @Results VALUES (N'Actions by type add up to the valid actions', @Count, @Actual, IIF(@Count = @Actual, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T055: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T055: all ', @Total, N' tests passed.');
GO
