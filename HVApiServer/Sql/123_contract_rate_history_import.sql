/* ============================================================================
   HappyVerse - Fiyat geçmişinin eski sistemden aktarımı (HAPPYCONTRACTS.tscontract.RoomRatesHistory; 27.12.2026)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 100 ve 122 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldContractRateHistory];              -- deneme: okur, sayar, yazmaz
              EXECUTE [contract].[ImportOldContractRateHistory] @Apply = 1;   -- aktarır
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca farkı yazar. Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : bu sisteme aktarılmış fiyatların ([contract].[ContractRates], 100) hücreleri ve kombinasyonları.
   Yazılan  : fiyatın, çarpanın ya da formülün gerçekten değiştiği anlar. Eskide aynı değerle yinelenen sürümler,
              ara kayıtlar (Level 0) ve ilk fiyattan önceki boş sürümler atlanır. Eksi fiyat 0 yazılır.
              Eski ekran bir kaydı art arda birkaç sürüm olarak yazar: bir saniyeden kısa süren sürüm ara durumdur,
              yalnızca sonuncusu alınır.
   Süre     : eski geçmiş yaklaşık 58 milyon satırdır; birkaç dakika sürebilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldContractRateHistory]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewBigID int = 10000001;   -- fiyat (099)
    DECLARE @Read          bigint;
    DECLARE @Kept          bigint;
    DECLARE @Deleted       bigint = 0;
    DECLARE @Inserted      bigint = 0;
    DECLARE @Result        int;

    /* ---------- Hücrelerin eski numaraları ---------- */
    CREATE TABLE #Cells
    (
        [RatesID]        int NOT NULL,
        [ContractPaxID]  int NOT NULL,
        [ContractRoomID] int NOT NULL,
        [PeriodID]       int NOT NULL,
        PRIMARY KEY CLUSTERED ([RatesID], [ContractPaxID])
    );

    INSERT INTO #Cells ([RatesID], [ContractPaxID], [ContractRoomID], [PeriodID])
    SELECT T.[RateID], 0, T.[ContractRoomID], T.[PeriodID]
    FROM   [contract].[ContractRates] AS T
    WHERE  T.[Active] = 1
    AND    T.[RateID] < @FirstNewBigID;

    IF @@ROWCOUNT = 0
        EXECUTE [system].[RaiseError] 422, 0, N'There is no imported price. Run ImportOldContractRates first.';

    INSERT INTO #Cells ([RatesID], [ContractPaxID], [ContractRoomID], [PeriodID])
    SELECT Y.[RatesID], Y.[ContractPaxID], Y.[ContractRoomID], Y.[PeriodID]
    FROM  (SELECT O.[RatesID], K.[ContractPaxID], T.[ContractRoomID], T.[PeriodID],
                  ROW_NUMBER() OVER (PARTITION BY K.[ContractPaxID], T.[PeriodID] ORDER BY O.[RatesID] DESC) AS [No]
           FROM   [contract].[ContractRates] AS T
                  INNER JOIN [contract].[ContractRooms] AS X
                          ON X.[ContractRoomID] = T.[ContractRoomID]
                  INNER JOIN [contract].[ContractRoomPaxes] AS K
                          ON  K.[ContractRoomID] = T.[ContractRoomID]
                          AND K.[Active] = 1
                  INNER JOIN [HAPPYCONTRACTS].[tscontract].[RoomRates] AS O
                          ON  O.[ContractID] = X.[RevisionID]
                          AND O.[RoomID] = X.[RoomID]
                          AND O.[PeriodID] = T.[PeriodID]
                          AND O.[PaxOrder] = K.[PaxOrder]
           WHERE  T.[Active] = 1
           AND    T.[RateID] < @FirstNewBigID
           AND    O.[Type] = 101
           AND    O.[PromoID] = 0
           AND    O.[Level] = 1
           AND    O.[Status] = 1
           AND    O.[IsActive] = 1) AS Y
    WHERE  Y.[No] = 1;

    /* ---------- Eski sürümler; şimdiki satır da bir sürümdür ---------- */
    SELECT C.[ContractRoomID], C.[PeriodID], C.[ContractPaxID], O.[ValidFrom] AS [ChangedAt], O.[ValidTo], O.[UserID],
           O.[UserTerminal],
           CASE WHEN C.[ContractPaxID] > 0 THEN 0
                WHEN O.[Type] = 100 THEN IIF(O.[BaseRate] < 0, 0, O.[BaseRate])
                ELSE IIF(O.[UnitRate] < 0, 0, O.[UnitRate]) END AS [BaseRate],
           IIF(C.[ContractPaxID] = 0 AND O.[Type] = 100, ISNULL(O.[BaseFormula], ''), '')
               COLLATE DATABASE_DEFAULT AS [OldFormula],
           IIF(O.[UnitRate] < 0, 0, O.[UnitRate]) AS [UnitRate],
           IIF(C.[ContractPaxID] = 0, 0, O.[AdultMultiply]) AS [AdultMultiply],
           IIF(C.[ContractPaxID] = 0, 0, O.[ChildMultiply]) AS [ChildMultiply],
           IIF(C.[ContractPaxID] = 0 OR O.[AdultRate] < 0, 0, O.[AdultRate]) AS [AdultRate],
           IIF(C.[ContractPaxID] = 0 OR O.[ChildRate] < 0, 0, O.[ChildRate]) AS [ChildRate]
    INTO   #Read
    FROM   #Cells AS C
           INNER JOIN (SELECT H.[RatesID], H.[Type], H.[BaseRate], H.[UnitRate], H.[AdultRate], H.[ChildRate],
                              H.[AdultMultiply], H.[ChildMultiply], H.[BaseFormula], H.[UserID], H.[UserTerminal],
                              H.[ValidFrom], H.[ValidTo]
                       FROM   [HAPPYCONTRACTS].[tscontract].[RoomRatesHistory] AS H
                       WHERE  H.[Level] = 1
                       AND    H.[IsActive] = 1
                       AND    H.[ValidTo] >= DATEADD(SECOND, 1, H.[ValidFrom])
                       UNION ALL
                       SELECT R.[RatesID], R.[Type], R.[BaseRate], R.[UnitRate], R.[AdultRate], R.[ChildRate],
                              R.[AdultMultiply], R.[ChildMultiply], R.[BaseFormula], R.[UserID], R.[UserTerminal],
                              R.[ValidFrom], R.[ValidTo]
                       FROM   [HAPPYCONTRACTS].[tscontract].[RoomRates] AS R) AS O
                   ON O.[RatesID] = C.[RatesID];
    SET @Read = @@ROWCOUNT;

    SELECT D.[OldFormula], CONVERT(varchar(20), F.[Formula]) COLLATE DATABASE_DEFAULT AS [Formula]
    INTO   #Formulas
    FROM  (SELECT DISTINCT R.[OldFormula] FROM #Read AS R) AS D
           CROSS APPLY [contract].[OldFormula](D.[OldFormula]) AS F;

    /* ---------- Yalnızca değişen değerler ---------- */
    SELECT Z.[ContractRoomID], Z.[PeriodID], Z.[ContractPaxID], Z.[ChangedAt], ISNULL(Z.[UserID], 0) AS [UserID],
           ISNULL(Z.[UserTerminal], '') COLLATE DATABASE_DEFAULT AS [UserTerminal],
           CONVERT(numeric(15, 2), Z.[BaseRate]) AS [BaseRate], Z.[Formula] AS [BaseFormula],
           CONVERT(numeric(15, 2), Z.[UnitRate]) AS [UnitRate],
           CONVERT(numeric(8, 3), Z.[AdultMultiply]) AS [AdultMultiply],
           CONVERT(numeric(7, 3), Z.[ChildMultiply]) AS [ChildMultiply],
           CONVERT(numeric(15, 3), Z.[AdultRate]) AS [AdultRate],
           CONVERT(numeric(15, 3), Z.[ChildRate]) AS [ChildRate]
    INTO   #Kept
    FROM  (SELECT S.*,
                  LAG(S.[Shown]) OVER (PARTITION BY S.[ContractRoomID], S.[PeriodID], S.[ContractPaxID]
                                       ORDER BY S.[ChangedAt]) AS [Previous]
           FROM  (SELECT R.*, F.[Formula],
                         CONCAT(R.[BaseRate], '|', F.[Formula], '|', R.[UnitRate], '|', R.[AdultMultiply], '|',
                                R.[ChildMultiply], '|', R.[AdultRate], '|', R.[ChildRate]) AS [Shown],
                         ROW_NUMBER() OVER (PARTITION BY R.[ContractRoomID], R.[PeriodID], R.[ContractPaxID],
                                                         R.[ChangedAt]
                                            ORDER BY R.[ValidTo] DESC) AS [No]
                  FROM   #Read AS R
                         INNER JOIN #Formulas AS F
                                 ON F.[OldFormula] = R.[OldFormula]) AS S
           WHERE  S.[No] = 1) AS Z
    WHERE  Z.[Previous] <> Z.[Shown]
    OR     (Z.[Previous] IS NULL AND (Z.[UnitRate] > 0 OR Z.[AdultRate] > 0 OR Z.[ChildRate] > 0));
    SET @Kept = @@ROWCOUNT;

    DROP TABLE #Read;

    CREATE UNIQUE CLUSTERED INDEX [IX_Kept] ON #Kept ([ContractRoomID], [PeriodID], [ContractPaxID], [ChangedAt]);

    /* ---------- Yazma: önce artık olmayan ya da değişen, sonra eksik satırlar ---------- */
    IF @Apply = 1
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION;

            EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                                @LockOwner = 'Transaction', @LockTimeout = 0;
            IF @Result < 0
                EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

            DELETE T
            FROM   [contract].[RateHistory] AS T
            WHERE  NOT EXISTS (SELECT 1
                               FROM   #Kept AS S
                               WHERE  S.[ContractRoomID] = T.[ContractRoomID]
                               AND    S.[PeriodID] = T.[PeriodID]
                               AND    S.[ContractPaxID] = T.[ContractPaxID]
                               AND    S.[ChangedAt] = T.[ChangedAt]
                               AND    S.[UserID] = T.[UserID]
                               AND    S.[UserTerminal] = T.[UserTerminal]
                               AND    S.[BaseRate] = T.[BaseRate]
                               AND    S.[BaseFormula] = T.[BaseFormula]
                               AND    S.[UnitRate] = T.[UnitRate]
                               AND    S.[AdultMultiply] = T.[AdultMultiply]
                               AND    S.[ChildMultiply] = T.[ChildMultiply]
                               AND    S.[AdultRate] = T.[AdultRate]
                               AND    S.[ChildRate] = T.[ChildRate]);
            SET @Deleted = @@ROWCOUNT;

            INSERT INTO [contract].[RateHistory] WITH (TABLOCK)
                   ([ContractRoomID], [PeriodID], [ContractPaxID], [ChangedAt], [UserID], [UserTerminal], [BaseRate],
                    [BaseFormula], [UnitRate], [AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate])
            SELECT S.[ContractRoomID], S.[PeriodID], S.[ContractPaxID], S.[ChangedAt], S.[UserID], S.[UserTerminal],
                   S.[BaseRate], S.[BaseFormula], S.[UnitRate], S.[AdultMultiply], S.[ChildMultiply], S.[AdultRate],
                   S.[ChildRate]
            FROM   #Kept AS S
            WHERE  NOT EXISTS (SELECT 1
                               FROM   [contract].[RateHistory] AS T
                               WHERE  T.[ContractRoomID] = S.[ContractRoomID]
                               AND    T.[PeriodID] = S.[PeriodID]
                               AND    T.[ContractPaxID] = S.[ContractPaxID]
                               AND    T.[ChangedAt] = S.[ChangedAt])
            ORDER BY S.[ContractRoomID], S.[PeriodID], S.[ContractPaxID], S.[ChangedAt];
            SET @Inserted = @@ROWCOUNT;

            COMMIT TRANSACTION;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW;
        END CATCH;
    END;

    SELECT IIF(@Apply = 1, 'Applied', 'Trial (nothing written)') AS [Mode],
           (SELECT COUNT(*) FROM #Cells) AS [Cells], @Read AS [OldVersions], @Kept AS [Changes],
           @Deleted AS [Deleted], @Inserted AS [Inserted];
END
GO
