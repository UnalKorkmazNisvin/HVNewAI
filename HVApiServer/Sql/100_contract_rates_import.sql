/* ============================================================================
   HappyVerse - Kontrat fiyatlarının eski sistemden aktarımı (HAPPYCONTRACTS.tscontract.RoomRates; 25.12.2026)
   Bu script yalnızca yordamları oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 097 ve 099 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldContractRooms] @Apply = 1;   -- önce dönemler ve odalar (097)
              EXECUTE [contract].[ImportOldContractRates];              -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [contract].[ImportOldContractRates] @Apply = 1;   -- aktarır
              EXECUTE [contract].[CompareOldContractRates];             -- iki sistemin fiyatlarını karşılaştırır
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca değişen satır yazılır; eskide kalkan fiyat burada da
              Active = 9 olur. Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : aktarılmış kontratların odaları x kendi fiyatı olan dönemleri. Başka dönemin fiyatını kullanan dönemin
              eskide kalmış kendi satırları alınmaz (eski sistem de onları kullanmaz).
   Fiyat    : oda fiyatı (RoomRates tip 100) eskide saklandığı gibi yazılır; oda satırı eksikse birim fiyat
              kombinasyon satırlarından alınır. Kombinasyon fiyatının (tip 101) yalnızca
              hesaptan ayrılanı yazılır: dönemde farklı olan çarpan ve elle yazılmış fiyat.
   Koruma   : 'ContractEntryOpen' = 1 ise çalışmaz (422); kapsamda hiç fiyat yoksa durur. Yalnızca eski numaralı
              kayıtlara dokunur.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) gözden geçirilecek kayıtlar (aktarılmıştır)
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldContractRates]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID    int         = 1000001;    -- dönem ve oda (096)
    DECLARE @FirstNewBigID int         = 10000001;   -- kombinasyon (096) ve fiyat (099)
    DECLARE @Terminal      varchar(60) = 'IMPORT';
    DECLARE @Result        int;

    DECLARE @Counts   TABLE ([Table] varchar(40) NOT NULL, [Action] varchar(10) NOT NULL, [Rows] int NOT NULL);
    DECLARE @Warnings TABLE ([Kind] varchar(40) NOT NULL, [ContractID] int NOT NULL, [Detail] nvarchar(300) NOT NULL);

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are entered in this system now; the import is closed.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        /* ---------- Kapsam: oda x kendi fiyatı olan dönem ---------- */
        SELECT X.[ContractRoomID], P.[PeriodID], R.[RevisionID], R.[ContractID], X.[RoomID], X.[ContractCode],
               X.[BaseFormula] AS [RoomFormula]
        INTO   #Cells
        FROM   [contract].[Contracts] AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[Active] = 1
               INNER JOIN [contract].[ContractRooms] AS X
                       ON  X.[RevisionID] = R.[RevisionID]
                       AND X.[Active] = 1
               INNER JOIN [contract].[ContractPeriods] AS P
                       ON  P.[RevisionID] = R.[RevisionID]
                       AND P.[Active] = 1
                       AND P.[MainPeriodID] IS NULL
        WHERE  C.[Active] = 1
        AND    X.[ContractRoomID] < @FirstNewID
        AND    P.[PeriodID] < @FirstNewID;

        CREATE UNIQUE CLUSTERED INDEX [IX_Cells] ON #Cells ([RevisionID], [RoomID], [PeriodID]);

        /* ---------- Oda fiyatları ---------- */
        SELECT O.[RatesID] AS [RateID], S.[ContractRoomID], S.[PeriodID], S.[RevisionID], S.[RoomID], S.[ContractID],
               S.[ContractCode], S.[RoomFormula],
               IIF(O.[BaseRate] < 0, 0, O.[BaseRate]) AS [BaseRate],
               IIF(O.[UnitRate] < 0, 0, O.[UnitRate]) AS [UnitRate],
               CONVERT(varchar(20), F.[Formula]) COLLATE DATABASE_DEFAULT AS [Formula],
               F.[Text] COLLATE DATABASE_DEFAULT AS [OldFormula],
               IIF(O.[BaseRate] < 0 OR O.[UnitRate] < 0, 1, 0) AS [IsNegative],
               ROW_NUMBER() OVER (PARTITION BY S.[ContractRoomID], S.[PeriodID] ORDER BY O.[RatesID] DESC) AS [No]
        INTO   #Rates
        FROM   [HAPPYCONTRACTS].[tscontract].[RoomRates] AS O
               INNER JOIN #Cells AS S
                       ON  S.[RevisionID] = O.[ContractID]
                       AND S.[RoomID] = O.[RoomID]
                       AND S.[PeriodID] = O.[PeriodID]
               CROSS APPLY [contract].[OldFormula](O.[BaseFormula]) AS F
        WHERE  O.[Type] = 100
        AND    O.[PaxOrder] = 10
        AND    O.[PromoID] = 0
        AND    O.[Level] = 1
        AND    O.[Status] = 1
        AND    O.[IsActive] = 1;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'PriceRepeated', S.[ContractID],
               CONCAT(COUNT(*), N' repeated prices of revision ', S.[RevisionID], N'; the last one was imported.')
        FROM   #Rates AS S
        WHERE  S.[No] > 1
        GROUP BY S.[ContractID], S.[RevisionID];

        DELETE FROM #Rates WHERE [No] > 1;

        /* Oda satırı (tip 100) eskide hiç oluşmamış, kombinasyon satırları (tip 101) var: birim fiyat onlardan alınır.
           Hücre, ilk kombinasyon satırının numarasını taşır. */
        INSERT INTO #Rates ([RateID], [ContractRoomID], [PeriodID], [RevisionID], [RoomID], [ContractID],
                            [ContractCode], [RoomFormula], [BaseRate], [UnitRate], [Formula], [OldFormula],
                            [IsNegative], [No])
        SELECT MIN(O.[RatesID]), S.[ContractRoomID], S.[PeriodID], S.[RevisionID], S.[RoomID], S.[ContractID],
               S.[ContractCode], S.[RoomFormula], MAX(O.[UnitRate]), MAX(O.[UnitRate]), '', '', 0, 1
        FROM   #Cells AS S
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[RoomRates] AS O
                       ON  O.[ContractID] = S.[RevisionID]
                       AND O.[RoomID] = S.[RoomID]
                       AND O.[PeriodID] = S.[PeriodID]
        WHERE  O.[Type] = 101
        AND    O.[PromoID] = 0
        AND    O.[Level] = 1
        AND    O.[Status] = 1
        AND    O.[IsActive] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Rates AS T
                           WHERE T.[ContractRoomID] = S.[ContractRoomID] AND T.[PeriodID] = S.[PeriodID])
        GROUP BY S.[ContractRoomID], S.[PeriodID], S.[RevisionID], S.[RoomID], S.[ContractID], S.[ContractCode],
                 S.[RoomFormula]
        HAVING MAX(O.[UnitRate]) > 0;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'RoomPriceMissing', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') of revision ', S.[RevisionID], N': in ',
                      COUNT(*), N' periods the room price was taken from its combinations.')
        FROM   #Rates AS S
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[RoomRates] AS O
                       ON O.[RatesID] = S.[RateID]
        WHERE  O.[Type] = 101
        GROUP BY S.[ContractID], S.[RevisionID], S.[RoomID], S.[ContractCode];

        CREATE UNIQUE CLUSTERED INDEX [IX_Rates] ON #Rates ([RevisionID], [RoomID], [PeriodID]);
        CREATE UNIQUE INDEX [IX_Rates_ID] ON #Rates ([RateID]);

        IF NOT EXISTS (SELECT 1 FROM #Rates AS S WHERE S.[UnitRate] > 0)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The old system has no contract price in scope. Nothing was imported.';

        /* ---------- Kombinasyon fiyatları: yalnızca hesaptan ayrılan ---------- */
        SELECT O.[RatesID] AS [RatePaxID], K.[ContractPaxID], S.[PeriodID], S.[ContractID], S.[UnitRate],
               NULLIF(CONVERT(numeric(8, 3), O.[AdultMultiply]), K.[AdultMultiply]) AS [AdultMultiply],
               NULLIF(CONVERT(numeric(7, 3), O.[ChildMultiply]), K.[ChildMultiply]) AS [ChildMultiply],
               NULLIF(IIF(O.[AdultRate] < 0, 0, O.[AdultRate]),
                      CONVERT(numeric(15, 3), S.[UnitRate] * O.[AdultMultiply])) AS [AdultRate],
               NULLIF(IIF(O.[ChildRate] < 0, 0, O.[ChildRate]),
                      CONVERT(numeric(15, 3), S.[UnitRate] * O.[ChildMultiply])) AS [ChildRate],
               ROW_NUMBER() OVER (PARTITION BY K.[ContractPaxID], S.[PeriodID] ORDER BY O.[RatesID] DESC) AS [No]
        INTO   #RatePaxes
        FROM   [HAPPYCONTRACTS].[tscontract].[RoomRates] AS O
               INNER JOIN #Rates AS S
                       ON  S.[RevisionID] = O.[ContractID]
                       AND S.[RoomID] = O.[RoomID]
                       AND S.[PeriodID] = O.[PeriodID]
               INNER JOIN [contract].[ContractRoomPaxes] AS K
                       ON  K.[ContractRoomID] = S.[ContractRoomID]
                       AND K.[PaxOrder] = O.[PaxOrder]
                       AND K.[Active] = 1
        WHERE  O.[Type] = 101
        AND    O.[PromoID] = 0
        AND    O.[Level] = 1
        AND    O.[Status] = 1
        AND    O.[IsActive] = 1;

        CREATE UNIQUE CLUSTERED INDEX [IX_RatePaxes] ON #RatePaxes ([ContractPaxID], [PeriodID], [No]);

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'PaxPriceMissing', S.[ContractID],
               CONCAT(COUNT(*), N' prices of revision ', S.[RevisionID],
                      N' were not in the old system; they are calculated here.')
        FROM   #Rates AS S
               INNER JOIN [contract].[ContractRoomPaxes] AS K
                       ON  K.[ContractRoomID] = S.[ContractRoomID]
                       AND K.[Active] = 1
                       AND K.[IsOpen] = 1
        WHERE  S.[UnitRate] > 0
        AND    NOT EXISTS (SELECT 1 FROM #RatePaxes AS P
                           WHERE P.[ContractPaxID] = K.[ContractPaxID] AND P.[PeriodID] = S.[PeriodID])
        GROUP BY S.[ContractID], S.[RevisionID];

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'ManualPrice', 0,
               CONCAT(SUM(IIF(P.[AdultRate] IS NOT NULL OR P.[ChildRate] IS NOT NULL, 1, 0)),
                      N' combination prices differ from the calculation and were imported as typed; ',
                      SUM(IIF(P.[AdultMultiply] IS NOT NULL OR P.[ChildMultiply] IS NOT NULL, 1, 0)),
                      N' cells have their own multipliers; total ', COUNT(*), N' combination prices.')
        FROM   #RatePaxes AS P
        WHERE  P.[No] = 1;

        DELETE FROM #RatePaxes
        WHERE  [No] > 1
        OR     COALESCE([AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate]) IS NULL;

        CREATE UNIQUE INDEX [IX_RatePaxes_ID] ON #RatePaxes ([RatePaxID]);

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'FormulaUnusual', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') of revision ', S.[RevisionID], N': "',
                      S.[OldFormula], N'" was imported as "', S.[Formula], N'" in ', COUNT(*), N' periods.')
        FROM   #Rates AS S
        WHERE  S.[OldFormula] <> S.[Formula]
        AND    S.[UnitRate] > 0
        GROUP BY S.[ContractID], S.[RevisionID], S.[RoomID], S.[ContractCode], S.[OldFormula], S.[Formula]
        UNION ALL
        SELECT 'NegativePrice', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') of revision ', S.[RevisionID], N': ',
                      COUNT(*),
                      N' negative prices were imported as 0.')
        FROM   #Rates AS S
        WHERE  S.[IsNegative] = 1
        GROUP BY S.[ContractID], S.[RevisionID], S.[RoomID], S.[ContractCode]
        UNION ALL
        SELECT 'PriceNotCalculated', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') of revision ', S.[RevisionID], N': ',
                      COUNT(*),
                      N' prices do not follow from the base price and the formula "', S.[Formula],
                      N'"; the old price was kept.')
        FROM   #Rates AS S
        WHERE  S.[UnitRate] <> [contract].[ApplyFormula](S.[BaseRate], S.[Formula])
        AND    S.[IsNegative] = 0
        GROUP BY S.[ContractID], S.[RevisionID], S.[RoomID], S.[ContractCode], S.[Formula]
        UNION ALL
        SELECT 'BasePriceDiffers', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') of revision ', S.[RevisionID],
                      N': in ', COUNT(*),
                      N' periods the base price is not the price of room ', B.[ContractCode],
                      N'; it stays until that price changes.')
        FROM   #Rates AS S
               INNER JOIN [contract].[ContractRooms] AS X
                       ON X.[ContractRoomID] = S.[ContractRoomID]
               INNER JOIN #Rates AS B
                       ON  B.[RevisionID] = S.[RevisionID]
                       AND B.[RoomID] = X.[BaseRoomID]
                       AND B.[PeriodID] = S.[PeriodID]
        WHERE  B.[UnitRate] <> S.[BaseRate]
        GROUP BY S.[ContractID], S.[RevisionID], S.[RoomID], S.[ContractCode], B.[ContractCode]
        UNION ALL
        SELECT 'NoPrice', S.[ContractID], CONCAT(N'Revision ', S.[RevisionID], N' has no price.')
        FROM   #Cells AS S
               LEFT JOIN #Rates AS T
                      ON  T.[RevisionID] = S.[RevisionID]
                      AND T.[RoomID] = S.[RoomID]
                      AND T.[PeriodID] = S.[PeriodID]
        GROUP BY S.[ContractID], S.[RevisionID]
        HAVING ISNULL(MAX(T.[UnitRate]), 0) = 0;

        -- Fiyatı ve kendi formülü olmayan hücre yazılmaz.
        DELETE FROM #Rates
        WHERE  [BaseRate] = 0
        AND    [UnitRate] = 0
        AND    [Formula] = [RoomFormula];

        IF EXISTS (SELECT 1 FROM #Rates AS S WHERE S.[RateID] >= @FirstNewBigID)
           OR EXISTS (SELECT 1 FROM #RatePaxes AS S WHERE S.[RatePaxID] >= @FirstNewBigID)
            EXECUTE [system].[RaiseError] 422, 0, N'The price numbers of the old system are too big to keep.';

        /* ---------- Eskide kalkanlar ---------- */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRatePaxes] AS T
        WHERE  T.[Active] = 1
        AND    T.[RatePaxID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #RatePaxes AS S WHERE S.[RatePaxID] = T.[RatePaxID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRatePaxes', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRates] AS T
        WHERE  T.[Active] = 1
        AND    T.[RateID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #Rates AS S WHERE S.[RateID] = T.[RateID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRates', 'Deleted', @@ROWCOUNT);

        /* ---------- Yazma: önce değişen, sonra yeni satırlar ---------- */
        UPDATE T
        SET    [ContractRoomID] = S.[ContractRoomID], [PeriodID] = S.[PeriodID], [BaseRate] = S.[BaseRate],
               [BaseFormula] = NULLIF(S.[Formula], S.[RoomFormula]), [UnitRate] = S.[UnitRate],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRates] AS T
               INNER JOIN #Rates AS S
                       ON S.[RateID] = T.[RateID]
        WHERE  NOT EXISTS (SELECT T.[ContractRoomID], T.[PeriodID], T.[BaseRate], T.[BaseFormula], T.[UnitRate],
                                  T.[Active]
                           INTERSECT
                           SELECT S.[ContractRoomID], S.[PeriodID], S.[BaseRate],
                                  NULLIF(S.[Formula], S.[RoomFormula]), S.[UnitRate], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRates', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractRates]
               ([RateID], [ContractRoomID], [PeriodID], [BaseRate], [BaseFormula], [UnitRate], [CreatedTerminal])
        SELECT S.[RateID], S.[ContractRoomID], S.[PeriodID], S.[BaseRate], NULLIF(S.[Formula], S.[RoomFormula]),
               S.[UnitRate], @Terminal
        FROM   #Rates AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractRates] AS T WHERE T.[RateID] = S.[RateID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRates', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ContractPaxID] = S.[ContractPaxID], [PeriodID] = S.[PeriodID], [AdultMultiply] = S.[AdultMultiply],
               [ChildMultiply] = S.[ChildMultiply], [AdultRate] = S.[AdultRate], [ChildRate] = S.[ChildRate],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRatePaxes] AS T
               INNER JOIN #RatePaxes AS S
                       ON S.[RatePaxID] = T.[RatePaxID]
        WHERE  NOT EXISTS (SELECT T.[ContractPaxID], T.[PeriodID], T.[AdultMultiply], T.[ChildMultiply],
                                  T.[AdultRate], T.[ChildRate], T.[Active]
                           INTERSECT
                           SELECT S.[ContractPaxID], S.[PeriodID], S.[AdultMultiply], S.[ChildMultiply],
                                  S.[AdultRate], S.[ChildRate], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRatePaxes', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractRatePaxes]
               ([RatePaxID], [ContractPaxID], [PeriodID], [AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate],
                [CreatedTerminal])
        SELECT S.[RatePaxID], S.[ContractPaxID], S.[PeriodID], S.[AdultMultiply], S.[ChildMultiply], S.[AdultRate],
               S.[ChildRate], @Terminal
        FROM   #RatePaxes AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractRatePaxes] AS T WHERE T.[RatePaxID] = S.[RatePaxID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRatePaxes', 'Inserted', @@ROWCOUNT);

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT W.[Kind], W.[ContractID], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[ContractID], W.[Detail];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* Yeni hesabın ([contract].[RoomPrices]) verdiği kombinasyon fiyatlarını eski sistemin sakladığı fiyatlarla
   karşılaştırır. Salt okunur. Eskideki her satıra bakar; eksi fiyat 0 sayılır (aktarımdaki gibi).
   Sonuçlar: 1) özet   2) farklı fiyatlar (en çok @Top satır) */
CREATE OR ALTER PROCEDURE [contract].[CompareOldContractRates]
(
    @Top int = 200
)
AS
BEGIN
    SET NOCOUNT ON;

    CREATE TABLE #Compared
    (
        [ContractID]    int            NOT NULL,
        [RevisionID]    int            NOT NULL,
        [RoomID]        int            NOT NULL,
        [PeriodID]      int            NOT NULL,
        [PaxOrder]      smallint       NOT NULL,
        [OldAdultRate]  numeric(15, 3) NOT NULL,
        [OldChildRate]  numeric(15, 3) NOT NULL,
        [NewAdultRate]  numeric(15, 3) NULL,
        [NewChildRate]  numeric(15, 3) NULL
    );

    WITH Old AS
    (
        SELECT O.[ContractID] AS [RevisionID], O.[RoomID], O.[PeriodID], O.[PaxOrder],
               IIF(O.[AdultRate] < 0, 0, O.[AdultRate]) AS [AdultRate],
               IIF(O.[ChildRate] < 0, 0, O.[ChildRate]) AS [ChildRate],
               ROW_NUMBER() OVER (PARTITION BY O.[ContractID], O.[RoomID], O.[PeriodID], O.[PaxOrder]
                                  ORDER BY O.[RatesID] DESC) AS [No]
        FROM   [HAPPYCONTRACTS].[tscontract].[RoomRates] AS O
        WHERE  O.[Type] = 101
        AND    O.[PromoID] = 0
        AND    O.[Level] = 1
        AND    O.[Status] = 1
        AND    O.[IsActive] = 1
    )
    INSERT INTO #Compared ([ContractID], [RevisionID], [RoomID], [PeriodID], [PaxOrder], [OldAdultRate],
                           [OldChildRate], [NewAdultRate], [NewChildRate])
    SELECT R.[ContractID], O.[RevisionID], O.[RoomID], O.[PeriodID], O.[PaxOrder], O.[AdultRate], O.[ChildRate],
           V.[AdultRate], V.[ChildRate]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[Active] = 1
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[RevisionID] = R.[RevisionID]
                   AND X.[Active] = 1
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON  P.[RevisionID] = R.[RevisionID]
                   AND P.[MainPeriodID] IS NULL
                   AND P.[Active] = 1
           INNER JOIN Old AS O
                   ON  O.[RevisionID] = R.[RevisionID]
                   AND O.[RoomID] = X.[RoomID]
                   AND O.[PeriodID] = P.[PeriodID]
                   AND O.[No] = 1
           OUTER APPLY (SELECT Y.[AdultRate], Y.[ChildRate]
                        FROM   [contract].[RoomPrices](R.[RevisionID]) AS Y
                        WHERE  Y.[ContractRoomID] = X.[ContractRoomID]
                        AND    Y.[PeriodID] = P.[PeriodID]
                        AND    Y.[PaxOrder] = O.[PaxOrder]) AS V
    WHERE  C.[Active] = 1;

    SELECT COUNT(DISTINCT S.[ContractID]) AS [Contracts], COUNT(*) AS [Prices],
           SUM(IIF(S.[NewAdultRate] = S.[OldAdultRate] AND S.[NewChildRate] = S.[OldChildRate], 1, 0)) AS [Equal],
           SUM(IIF(S.[NewAdultRate] <> S.[OldAdultRate] OR S.[NewChildRate] <> S.[OldChildRate], 1, 0)) AS [Different],
           SUM(IIF(S.[NewAdultRate] IS NULL, 1, 0)) AS [Missing]
    FROM   #Compared AS S;

    SELECT TOP (@Top) S.[ContractID], S.[RevisionID], S.[RoomID], S.[PeriodID], S.[PaxOrder], S.[OldAdultRate],
           S.[NewAdultRate], S.[OldChildRate], S.[NewChildRate]
    FROM   #Compared AS S
    WHERE  S.[NewAdultRate] IS NULL
    OR     S.[NewAdultRate] <> S.[OldAdultRate]
    OR     S.[NewChildRate] <> S.[OldChildRate]
    ORDER BY S.[ContractID], S.[RevisionID], S.[RoomID], S.[PeriodID], S.[PaxOrder];
END
GO
