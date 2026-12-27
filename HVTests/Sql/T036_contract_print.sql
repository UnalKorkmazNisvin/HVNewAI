/* ============================================================================
   HappyVerse - SQL kabul testi T036: Kontrat çıktısı (Sql\119)
   Yalnızca okur, hiçbir şeyi değiştirmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T036_contract_print.sql
   Kapsam (en çok odası, dönemi, aksiyonu ve revizyonu olan kontratlardan 24 çıktı):
     - Yetki     : bilinmeyen kullanıcı 403; olmayan kontrat ve başka kontratın revizyonu 404 alır
     - Yapı      : her çıktıda bir başlık vardır, hücreler geçerli JSON'dır
     - Fiyatlar  : odaların dönem fiyatları [contract].[RoomPrices] ile aynıdır
     - Eksiksiz  : her oda fiyat, oda ve çocuk sayfalarında, her dönem dönemler sayfasında bir kez vardır
     - Seçenekler: kapatılan bölümler ve ortalamalar çıkmaz
     - Operatör  : belge paylaşılan operatörün adına, ona açık odalar ve onun EB aksiyonlarıyla hazırlanır
   ============================================================================ */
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

/* ---------- Yetki ---------- */
DECLARE @User  int = (SELECT MIN(U.[UsersID])
                      FROM   [system].[Users] AS U
                      WHERE  EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                                     WHERE G.[Form] = 10240 AND G.[Grants] BETWEEN 10439 AND 10444));
DECLARE @Error    int;
DECLARE @Contract int = (SELECT MIN(C.[ContractID]) FROM [contract].[Contracts] AS C WHERE C.[Active] = 1);
DECLARE @Revision int = (SELECT MIN(R.[RevisionID]) FROM [contract].[ContractRevisions] AS R
                         WHERE R.[ContractID] <> @Contract AND R.[Active] = 1);

INSERT @Results VALUES (N'A user can read contracts', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractPrintsList] @UserId = -1, @ContractID = @Contract;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot print', N'50403', @Error, IIF(@Error = 50403, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractPrintsList] @UserId = @User, @ContractID = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown contract is refused', N'50404', @Error, IIF(@Error = 50404, 1, 0));

IF @Revision IS NOT NULL
BEGIN
    SET @Error = 0;
    BEGIN TRY
        EXECUTE [contract].[GetContractPrintsList] @UserId = @User, @ContractID = @Contract, @RevisionID = @Revision;
    END TRY
    BEGIN CATCH
        SET @Error = ERROR_NUMBER();
    END CATCH
    INSERT @Results VALUES (N'A revision of another contract is refused', N'50404', @Error,
                            IIF(@Error = 50404, 1, 0));
END;

/* ---------- Çıktılar ---------- */
CREATE TABLE #Picks ([RevisionID] int NOT NULL PRIMARY KEY, [ContractID] int NOT NULL);
CREATE TABLE #Prints
(
    [LineID]     bigint,
    [Block]      varchar(30)   COLLATE DATABASE_DEFAULT,
    [Cells]      nvarchar(max) COLLATE DATABASE_DEFAULT,
    [RowHeight]  numeric(9, 2),
    [RevisionID] int           NOT NULL DEFAULT ((0))
);
DECLARE @Batch  nvarchar(max);
DECLARE @Start  datetime2(3);
DECLARE @Picks  int;
DECLARE @Actual int;
DECLARE @Rows   int;

BEGIN TRY
    INSERT #Picks ([RevisionID], [ContractID])
    SELECT X.[RevisionID], X.[ContractID]
    FROM  (SELECT R.[RevisionID], R.[ContractID],
                  ROW_NUMBER() OVER (ORDER BY N.[Rooms] DESC, R.[RevisionID])                    AS [ByRooms],
                  ROW_NUMBER() OVER (ORDER BY N.[Periods] DESC, R.[RevisionID])                  AS [ByPeriods],
                  ROW_NUMBER() OVER (ORDER BY R.[RevisionNo] DESC, R.[RevisionID])               AS [ByRevision],
                  ROW_NUMBER() OVER (ORDER BY N.[Actions] * IIF(R.[RevisionNo] = 0, 1, 0) DESC, R.[RevisionID])
                                                                                                 AS [ByActions]
           FROM   [contract].[ContractRevisions] AS R
                  INNER JOIN [contract].[Contracts] AS C
                          ON C.[ContractID] = R.[ContractID]
                  CROSS APPLY (SELECT (SELECT COUNT(*) FROM [contract].[ContractRooms] AS O
                                       WHERE O.[RevisionID] = R.[RevisionID] AND O.[Active] = 1) AS [Rooms],
                                      (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS P
                                       WHERE P.[RevisionID] = R.[RevisionID] AND P.[Active] = 1) AS [Periods],
                                      (SELECT COUNT(*) FROM [contract].[ContractActions] AS A
                                       WHERE A.[ContractID] = R.[ContractID] AND A.[Active] = 1) AS [Actions]) AS N
           WHERE  R.[Active] = 1
           AND    C.[Active] = 1) AS X
    WHERE  X.[ByRooms] <= 6
    OR     X.[ByPeriods] <= 6
    OR     X.[ByRevision] <= 6
    OR     X.[ByActions] <= 6;
    SET @Picks = @@ROWCOUNT;

    SELECT @Batch = STRING_AGG(CONVERT(nvarchar(max), CONCAT(
                        N'INSERT #Prints ([LineID], [Block], [Cells], [RowHeight]) ',
                        N'EXECUTE [contract].[GetContractPrintsList] @User, ''EN'', ', P.[ContractID], N', ',
                        P.[RevisionID], N'; UPDATE #Prints SET [RevisionID] = ', P.[RevisionID],
                        N' WHERE [RevisionID] = 0;')), N' ')
    FROM   #Picks AS P;
    SET @Start = SYSDATETIME();
    EXECUTE sys.sp_executesql @Batch, N'@User int', @User = @User;
    SET @Rows = DATEDIFF(MILLISECOND, @Start, SYSDATETIME()) / NULLIF(@Picks, 0);
    INSERT @Results VALUES (N'A printout is prepared in time (average ms)', N'< 1000', @Rows,
                            IIF(@Rows < 1000, 1, 0));

    SELECT @Actual = COUNT(*) FROM #Prints AS P WHERE P.[Block] = 'Header';
    INSERT @Results VALUES (N'Every printout has one header', @Picks, @Actual,
                            IIF(@Actual = @Picks AND @Picks > 0, 1, 0));

    SELECT @Actual = COUNT(*) FROM #Prints AS P WHERE ISNULL(ISJSON(P.[Cells]), 0) = 0;
    INSERT @Results VALUES (N'The cells are valid JSON', 0, @Actual, IIF(@Actual = 0, 1, 0));

    /* Fiyatlar: aynı kodlu odalar olabileceğinden oda, kod ve fiyat birlikte sayılır. */
    SELECT X.[RevisionID], X.[RoomCode], X.[Price], COUNT(*) AS [Count]
    INTO   #Expected
    FROM  (SELECT K.[RevisionID], O.[ContractCode] AS [RoomCode], CONVERT(numeric(15, 2), P.[UnitRate]) AS [Price]
           FROM   #Picks AS K
                  CROSS APPLY [contract].[RoomPrices](K.[RevisionID]) AS P
                  INNER JOIN [contract].[ContractRooms] AS O
                          ON  O.[ContractRoomID] = P.[ContractRoomID]
                          AND O.[Active] = 1
                  INNER JOIN [contract].[ContractPeriods] AS D
                          ON  D.[PeriodID] = P.[PeriodID]
                          AND D.[MainPeriodID] IS NULL
           GROUP BY K.[RevisionID], O.[ContractRoomID], O.[ContractCode], P.[PeriodID],
                    CONVERT(numeric(15, 2), P.[UnitRate])) AS X
    WHERE  X.[Price] <> 0
    GROUP BY X.[RevisionID], X.[RoomCode], X.[Price];

    SELECT P.[RevisionID], J.[RoomCode], TRY_CONVERT(numeric(15, 2), V.[value]) AS [Price], COUNT(*) AS [Count]
    INTO   #Actual
    FROM   #Prints AS P
           CROSS APPLY OPENJSON(P.[Cells]) WITH ([RoomCode] nvarchar(100) N'$.Code') AS J
           CROSS APPLY OPENJSON(P.[Cells]) AS V
    WHERE  P.[Block] = 'RateRoom'
    AND    V.[key] LIKE N'P[0-9]%'
    AND    V.[value] <> N'-'
    GROUP BY P.[RevisionID], J.[RoomCode], TRY_CONVERT(numeric(15, 2), V.[value]);

    SELECT @Rows = COUNT(*), @Actual = SUM(IIF(E.[Count] = A.[Count], 0, 1))
    FROM   #Expected AS E
           FULL JOIN #Actual AS A
                  ON  A.[RevisionID] = E.[RevisionID]
                  AND A.[RoomCode] = E.[RoomCode]
                  AND A.[Price] = E.[Price];
    INSERT @Results VALUES (N'Prices are those of RoomPrices', CONCAT(@Rows, N' prices, 0 differences'),
                            CONCAT(@Rows, N' prices, ', ISNULL(@Actual, 0), N' differences'),
                            IIF(@Rows > 0 AND @Actual = 0, 1, 0));

    /* Odalar ve dönemler: hiçbiri atlanmaz, tekrarlanmaz. */
    SELECT @Actual = COUNT(*)
    FROM   #Picks AS K
           CROSS APPLY (SELECT (SELECT COUNT(*) FROM [contract].[ContractRooms] AS O
                                WHERE O.[RevisionID] = K.[RevisionID] AND O.[Active] = 1) AS [Rooms],
                               (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS D
                                WHERE D.[RevisionID] = K.[RevisionID] AND D.[Active] = 1) AS [Periods],
                               (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS D
                                WHERE D.[RevisionID] = K.[RevisionID] AND D.[Active] = 1
                                AND   D.[MainPeriodID] IS NULL) AS [Prices]) AS E
           CROSS APPLY (SELECT ISNULL(SUM(IIF(P.[Block] = 'RateRoom', 1, 0)), 0)  AS [RateRooms],
                               ISNULL(SUM(IIF(P.[Block] = 'RoomsRow', 1, 0)), 0)  AS [RoomRows],
                               ISNULL(SUM(IIF(P.[Block] = 'ChildRoom', 1, 0)), 0) AS [ChildRooms],
                               ISNULL(SUM(IIF(P.[Block] = 'PeriodsRow', 1, 0)), 0) AS [PeriodRows]
                        FROM   #Prints AS P
                        WHERE  P.[RevisionID] = K.[RevisionID]) AS A
    WHERE  A.[RoomRows] <> E.[Rooms]
    OR     A.[ChildRooms] <> E.[Rooms]
    OR     A.[RateRooms] <> E.[Rooms] * IIF(E.[Prices] = 0, 1, (E.[Prices] + 11) / 12)
    OR     A.[PeriodRows] <> E.[Periods];
    INSERT @Results VALUES (N'No room and no period is lost or repeated', N'0 printouts',
                            CONCAT(@Actual, N' printouts'), IIF(@Actual = 0, 1, 0));

    /* Seçenekler: hepsi kapalı */
    TRUNCATE TABLE #Prints;
    INSERT #Prints ([LineID], [Block], [Cells], [RowHeight])
    EXECUTE [contract].[GetContractPrintsList] @UserId = @User, @ContractID = @Contract, @Combinations = 0, @Rooms = 0,
            @Periods = 0, @ChildPolicies = 0, @OtherTerms = 0, @RoomFeatures = 0, @Averages = 0, @HotelChain = 0;
    SELECT @Actual = COUNT(*)
    FROM   #Prints AS P
    WHERE  P.[Block] IN ('RatePax', 'RoomsTitle', 'RoomsRow', 'PeriodsTitle', 'PeriodsRow', 'ChildTitle', 'ChildRoom',
                         'ChildAges', 'TermsEN', 'TermsTR', 'FeaturesTitle', 'FeaturesRow')
    OR     ISNULL(JSON_VALUE(P.[Cells], '$.AverageTitle'), N'') <> N''
    OR     JSON_VALUE(P.[Cells], '$.Average') IS NOT NULL
    OR     ISNULL(JSON_VALUE(P.[Cells], '$.ChainTitle'), N'') <> N'';
    SELECT @Rows = COUNT(*) FROM #Prints AS P WHERE P.[Block] IN ('Header', 'RateRoom', 'Remarks');
    INSERT @Results VALUES (N'Unselected parts are not printed', N'0 lines', CONCAT(@Actual, N' lines'),
                            IIF(@Actual = 0 AND @Rows > 2, 1, 0));

    /* Tur operatörü bazlı: önce ona kapalı odası olan paylaşımlar */
    TRUNCATE TABLE #Prints;
    SELECT TOP (12) S.[ShareID], S.[ContractID], S.[OperatorID], R.[RevisionID], N.[Rooms], E.[Early]
    INTO   #Shares
    FROM   [contract].[ContractShares] AS S
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[ContractID] = S.[ContractID]
                   AND C.[Active] = 1
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = S.[ContractID]
                   AND R.[RevisionNo] = 0
                   AND R.[Active] = 1
           CROSS APPLY (SELECT COUNT(*) AS [All], SUM(IIF(H.[IsOpen] = 0, 0, 1)) AS [Rooms]
                        FROM   [contract].[ContractRooms] AS O
                               LEFT JOIN [contract].[ContractRoomShares] AS H
                                      ON  H.[ContractID] = S.[ContractID]
                                      AND H.[RoomID] = O.[RoomID]
                                      AND H.[OperatorID] = S.[OperatorID]
                                      AND H.[Active] = 1
                        WHERE  O.[RevisionID] = R.[RevisionID]
                        AND    O.[Active] = 1) AS N
           CROSS APPLY (SELECT COUNT(*) AS [Early]
                        FROM   [contract].[ContractActions] AS A
                               INNER JOIN [contract].[ContractActionOperators] AS O
                                       ON  O.[ActionID] = A.[ActionID]
                                       AND O.[OperatorID] = S.[OperatorID]
                                       AND O.[IsBuying] = 1
                                       AND O.[Active] = 1
                        WHERE  A.[ContractID] = S.[ContractID]
                        AND    A.[Active] = 1
                        AND    A.[TakenID] = 14308
                        AND    A.[CategoryID] = 14108) AS E
    WHERE  S.[Active] = 1
    ORDER BY IIF(N.[Rooms] < N.[All], 0, 1), E.[Early] DESC, S.[ShareID];
    SET @Picks = @@ROWCOUNT;

    -- [RevisionID] kolonu burada paylaşımın numarasını tutar.
    SELECT @Batch = STRING_AGG(CONVERT(nvarchar(max), CONCAT(
                        N'INSERT #Prints ([LineID], [Block], [Cells], [RowHeight]) ',
                        N'EXECUTE [contract].[GetContractPrintsList] @User, ''EN'', ', S.[ContractID], N', 0, ',
                        S.[OperatorID], N'; UPDATE #Prints SET [RevisionID] = ', S.[ShareID],
                        N' WHERE [RevisionID] = 0;')), N' ')
    FROM   #Shares AS S;
    EXECUTE sys.sp_executesql @Batch, N'@User int', @User = @User;

    SELECT @Actual = COUNT(*)
    FROM   #Shares AS S
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = S.[OperatorID]
           CROSS APPLY (SELECT ISNULL(SUM(IIF(P.[Block] = 'RoomsRow', 1, 0)), 0) AS [Rooms],
                               ISNULL(SUM(IIF(P.[Block] = 'EarlyRow', 1, 0)), 0) AS [Early],
                               MAX(IIF(P.[Block] = 'Header', JSON_VALUE(P.[Cells], '$.OperatorCode'), NULL)) AS [Code]
                        FROM   #Prints AS P
                        WHERE  P.[RevisionID] = S.[ShareID]) AS A
    WHERE  A.[Rooms] <> S.[Rooms]
    OR     A.[Early] <> S.[Early]
    OR     ISNULL(A.[Code], N'') <> O.[OperatorCode];
    INSERT @Results VALUES (N'Operator based: its name, open rooms and EB actions', CONCAT(@Picks, N' shares, 0 wrong'),
                            CONCAT(@Picks, N' shares, ', @Actual, N' wrong'),
                            IIF(@Actual = 0 AND @Picks > 0, 1, 0));
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetContractPrintsList] @UserId = @User, @ContractID = @Contract, @OperatorID = 2147483647;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An operator without a share is refused', N'50404', @Error, IIF(@Error = 50404, 1, 0));

INSERT @Results VALUES (N'The printout runs without an error', N'', ISNULL(@Message, N''),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T036: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T036: all ', @Total, N' tests passed.');
GO
