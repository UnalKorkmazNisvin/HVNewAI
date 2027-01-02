/* ============================================================================
   HappyVerse - Tur kontratlarının eski sistemden aktarımı (HAPPYCONTRACTS.excursion -> [excursion]; 30.12.2026)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 150 çalışmış olmalıdır.

   Kullanım : EXECUTE [excursion].[ImportOldTourContracts];               -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [excursion].[ImportOldTourContracts] @Apply = 1;    -- aktarır
              Eski veritabanı aynı sunucudadır; çalıştıran kullanıcının HAPPYCONTRACTS'ta okuma yetkisi olmalıdır.
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca değişen satır yazılır; eskide silinen kayıt burada da
              Active = 9 olur. Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : bütün aktif kontratlar, promosyonlar, fiyatlar ve paylaşımlar (süresi geçenler de).
   Koruma   : 'TourContractEntryOpen' = 1 ise çalışmaz (422); kaynakta kontrat hiç yoksa durur. Yalnızca eski numaralı
              kayıtlara (< 1.000.001) dokunur.
   Taşınmayan: silinmiş kontratın fiyatları ve paylaşımları (sayısı uyarılardadır); eskide hep boş olan alanlar
              (Ratio, Factor, Total, PaymentID ...): dolarsa 'FieldsDropped' uyarısı çıkar. Satış satırının Status
              değeri eski ekranda güvenilir değildi, okunmaz; Status'u 1 olmayan alış satırı eski hesapta
              kullanılmadığı için taşınmaz.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) aktarılmayan kayıtlar, nedeniyle
              3) gözden geçirilecek kayıtlar (aktarılmıştır).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [excursion].[ImportOldTourContracts]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID int         = 1000001;   -- yeni numaraların başlangıcı (150, sequence'ler)
    DECLARE @Terminal   varchar(60) = 'IMPORT';
    DECLARE @Result     int;

    -- Tablo değişkenleri ROLLBACK'ten etkilenmez: denemede de sayılar raporlanır.
    DECLARE @Counts   TABLE ([No] int IDENTITY(1, 1), [Table] varchar(40), [Action] varchar(12), [Rows] int);
    DECLARE @Skipped  TABLE ([Table] varchar(40), [OldID] int, [ContractID] int, [Reason] varchar(40));
    DECLARE @Warnings TABLE ([Kind] varchar(40), [ContractID] int, [Detail] nvarchar(200));

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'TourContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Tour contracts are entered in this system now; the import is closed.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'excursion.tourcontracts', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        /* ---------- Kaynak ----------
           14601 alış, 14604 satış, 14605 satış promosyonu, 14606 alış promosyonu. Eski kontratta MainID 0 ya da kendi
           numarasıdır; promosyonda tarafın öteki alanı boştur. */
        SELECT O.[ContractsID] AS [ContractID], CONVERT(int, O.[CategoryID]) AS [CategoryID],
               IIF(O.[CategoryID] IN (14605, 14606), O.[MainID], NULL) AS [MainID], O.[CompanyID],
               IIF(O.[CategoryID] = 14601, O.[ProviderID], NULL) AS [ProviderID],
               IIF(O.[CategoryID] = 14604, O.[OperatorID], NULL) AS [OperatorID], O.[CurrencyID], O.[RateBaseID],
               O.[AreaID], O.[DateFrom], O.[DateTo], O.[SalesFrom], O.[SalesTo],
               IIF(O.[Signed] < '19010101', NULL, O.[Signed]) AS [Signed], ISNULL(O.[Adult], 0) AS [AdultRate],
               ISNULL(O.[Child], 0) AS [ChildRate], ISNULL(O.[AgeFrom], 0) AS [AgeFrom],
               ISNULL(O.[AgeTo], 0) AS [AgeTo], ISNULL(O.[Notes], N'') AS [Notes],
               IIF(ISNULL(O.[Ratio], 0) <> 0 OR ISNULL(O.[Factor], 0) <> 0 OR ISNULL(O.[Total], 0) <> 0
                   OR ISNULL(O.[PaymentID], 0) <> 0 OR ISNULL(O.[InvoicingID], 0) <> 0, 1, 0) AS [Dropped],
               CONVERT(varchar(40), NULL) AS [Reason]
        INTO   #Contracts
        FROM   [HAPPYCONTRACTS].[excursion].[Contracts] AS O
        WHERE  O.[Active] = 1
        AND    O.[CategoryID] IN (14601, 14604, 14605, 14606);

        CREATE UNIQUE CLUSTERED INDEX [IX_Contracts] ON #Contracts ([ContractID]);

        IF NOT EXISTS (SELECT 1 FROM #Contracts AS S WHERE S.[MainID] IS NULL)
            EXECUTE [system].[RaiseError] 422, 0, N'The old system has no tour contract. Nothing was imported.';

        UPDATE S
        SET    [Reason] = CASE
                   WHEN S.[ContractID] >= @FirstNewID THEN 'NumberTooBig'
                   WHEN Y.[CompanyID] IS NULL         THEN 'CompanyMissing'
                   WHEN S.[CategoryID] = 14601 AND V.[CompanyID] IS NULL  THEN 'SupplierMissing'
                   WHEN S.[CategoryID] = 14604 AND O.[OperatorID] IS NULL THEN 'OperatorMissing'
                   WHEN F.[FinancialID] IS NULL       THEN 'CurrencyMissing'
                   WHEN G.[GeographicID] IS NULL      THEN 'AreaMissing'
                   WHEN S.[DateFrom] > S.[DateTo] OR S.[SalesFrom] > S.[SalesTo] THEN 'DatesReversed'
                   WHEN S.[AdultRate] < 0 OR S.[ChildRate] < 0 OR S.[AgeFrom] < 0 OR S.[AgeFrom] > S.[AgeTo]
                        THEN 'ValueOutOfRange'
                   WHEN NOT EXISTS (SELECT 1 FROM [excursion].[TourContractOptions]() AS P
                                    WHERE  P.[ID] = S.[RateBaseID]
                                    AND    P.[Kind] = IIF(S.[MainID] IS NULL, 'RateBase', 'Discount'))
                        THEN 'CalculationMethodUnknown'
               END
        FROM   #Contracts AS S
               LEFT JOIN [common].[Company] AS Y ON Y.[CompanyID] = S.[CompanyID]
               LEFT JOIN [common].[Company] AS V ON V.[CompanyID] = S.[ProviderID]
               LEFT JOIN [common].[Operators] AS O ON O.[OperatorID] = S.[OperatorID]
               LEFT JOIN [system].[Financials] AS F ON F.[FinancialID] = S.[CurrencyID] AND F.[FinancialType] = 1132
               LEFT JOIN [system].[Geographics] AS G ON G.[GeographicID] = S.[AreaID] AND G.[GeographicType] = 1119;

        -- Promosyonun tarafı kontratındandır.
        UPDATE S
        SET    [ProviderID] = M.[ProviderID],
               [OperatorID] = M.[OperatorID],
               [Reason]     = CASE WHEN M.[ContractID] IS NULL THEN 'MainContractDeleted'
                                   WHEN M.[Reason] IS NOT NULL THEN 'MainContractNotImported'
                                   ELSE S.[Reason] END
        FROM   #Contracts AS S
               LEFT JOIN #Contracts AS M
                      ON  M.[ContractID] = S.[MainID]
                      AND M.[CategoryID] = IIF(S.[CategoryID] = 14605, 14604, 14601)
        WHERE  S.[CategoryID] IN (14605, 14606);

        SELECT X.[CostsID] AS [CostID], X.[ContractsID] AS [ContractID], X.[ProductID], X.[Adult], X.[Single],
               X.[Extra], X.[Child], X.[ChildEx], X.[AgeFrom], X.[AgeTo], X.[Vat],
               CASE WHEN E.[ExcursionID] IS NULL THEN 'ServiceMissing'
                    WHEN X.[CostsID] >= @FirstNewID OR X.[Adult] < 0 OR X.[Single] < 0 OR X.[Extra] < 0
                         OR X.[Child] < 0 OR X.[ChildEx] < 0 OR X.[AgeFrom] < 0 OR X.[AgeFrom] > X.[AgeTo]
                         OR X.[Vat] NOT BETWEEN 0 AND 100 THEN 'ValueOutOfRange'
                    WHEN ROW_NUMBER() OVER (PARTITION BY X.[ContractsID], X.[ProductID]
                                            ORDER BY X.[CostsID] DESC) > 1 THEN 'Repeated' END AS [Reason]
        INTO   #Costs
        FROM   [HAPPYCONTRACTS].[excursion].[Costs] AS X
               INNER JOIN #Contracts AS C
                       ON  C.[ContractID] = X.[ContractsID]
                       AND C.[Reason] IS NULL
                       AND X.[Types] = IIF(C.[CategoryID] = 14601, 101, 103)
                       AND C.[CategoryID] IN (14601, 14606)
               LEFT JOIN [common].[Excursions] AS E
                      ON E.[ExcursionID] = X.[ProductID]
        WHERE  X.[Active] = 1
        AND    X.[Status] = 1;

        SELECT X.[SalesID] AS [SaleID], X.[ContractsID] AS [ContractID], X.[ExcursionID], X.[OriginID] AS [RegionID],
               X.[Adult], X.[Single], X.[Extra], X.[Child], X.[ChildEx], X.[AgeFrom], X.[AgeTo],
               CASE WHEN E.[ExcursionID] IS NULL THEN 'TourMissing'
                    WHEN G.[GeographicID] IS NULL THEN 'RegionMissing'
                    WHEN X.[SalesID] >= @FirstNewID OR X.[Adult] < 0 OR X.[Single] < 0 OR X.[Extra] < 0
                         OR X.[Child] < 0 OR X.[ChildEx] < 0 OR X.[AgeFrom] < 0 OR X.[AgeFrom] > X.[AgeTo]
                         THEN 'ValueOutOfRange'
                    WHEN ROW_NUMBER() OVER (PARTITION BY X.[ContractsID], X.[ExcursionID], X.[OriginID]
                                            ORDER BY X.[SalesID] DESC) > 1 THEN 'Repeated' END AS [Reason]
        INTO   #Sales
        FROM   [HAPPYCONTRACTS].[excursion].[Sales] AS X
               INNER JOIN #Contracts AS C
                       ON  C.[ContractID] = X.[ContractsID]
                       AND C.[Reason] IS NULL
                       AND X.[Types] = IIF(C.[CategoryID] = 14604, 101, 103)
                       AND C.[CategoryID] IN (14604, 14605)
               LEFT JOIN [common].[Excursions] AS E
                      ON E.[ExcursionID] = X.[ExcursionID]
               LEFT JOIN [system].[Geographics] AS G
                      ON  G.[GeographicID] = X.[OriginID]
                      AND G.[GeographicType] = 1114
        WHERE  X.[Active] = 1;

        -- Kontratın kendi operatörü ayrıca yazılmaz; kontratın tarihiyle aynı olan tarih NULL olur.
        SELECT X.[SharesID] AS [ShareID], X.[ContractID], X.[OperatorID],
               NULLIF(X.[DateFrom], C.[DateFrom]) AS [DateFrom], NULLIF(X.[DateTo], C.[DateTo]) AS [DateTo],
               NULLIF(X.[SalesFrom], C.[SalesFrom]) AS [SalesFrom], NULLIF(X.[SalesTo], C.[SalesTo]) AS [SalesTo],
               CASE WHEN O.[OperatorID] IS NULL THEN 'OperatorMissing'
                    WHEN X.[SharesID] >= @FirstNewID OR X.[DateFrom] > X.[DateTo] OR X.[SalesFrom] > X.[SalesTo]
                         THEN 'ValueOutOfRange'
                    WHEN ROW_NUMBER() OVER (PARTITION BY X.[ContractID], X.[OperatorID]
                                            ORDER BY X.[SharesID] DESC) > 1 THEN 'Repeated' END AS [Reason]
        INTO   #Shares
        FROM   [HAPPYCONTRACTS].[excursion].[Shares] AS X
               INNER JOIN #Contracts AS C
                       ON  C.[ContractID] = X.[ContractID]
                       AND C.[Reason] IS NULL
                       AND C.[CategoryID] IN (14604, 14605)
                       AND C.[OperatorID] <> X.[OperatorID]
               LEFT JOIN [common].[Operators] AS O
                      ON O.[OperatorID] = X.[OperatorID]
        WHERE  X.[Active] = 1
        AND    X.[Status] = 1;

        INSERT INTO @Skipped ([Table], [OldID], [ContractID], [Reason])
        SELECT 'TourContracts', S.[ContractID], ISNULL(S.[MainID], S.[ContractID]), S.[Reason]
        FROM   #Contracts AS S WHERE S.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'TourCosts', S.[CostID], S.[ContractID], S.[Reason] FROM #Costs AS S WHERE S.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'TourSales', S.[SaleID], S.[ContractID], S.[Reason] FROM #Sales AS S WHERE S.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'TourShares', S.[ShareID], S.[ContractID], S.[Reason] FROM #Shares AS S WHERE S.[Reason] IS NOT NULL;

        /* ---------- Eskide silinenler ----------
           Aktarılamayan (@Skipped) kaydın ve aktarılamayan kontratın satırlarının buradaki eski hali silinmez; kontratı
           eskide silinen promosyon ise burada da silinir.
           Önce silinir: aynı hizmetin eski satırı yenisiyle değişmişse tekil dizin takılmaz. */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourCosts] AS T
        WHERE  T.[Active] = 1
        AND    T.[CostID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Costs AS S WHERE S.[CostID] = T.[CostID])
        AND    NOT EXISTS (SELECT 1 FROM #Contracts AS C
                           WHERE  C.[ContractID] = T.[ContractID] AND C.[Reason] <> 'MainContractDeleted');
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourCosts', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourSales] AS T
        WHERE  T.[Active] = 1
        AND    T.[SaleID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Sales AS S WHERE S.[SaleID] = T.[SaleID])
        AND    NOT EXISTS (SELECT 1 FROM #Contracts AS C
                           WHERE  C.[ContractID] = T.[ContractID] AND C.[Reason] <> 'MainContractDeleted');
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourSales', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourShares] AS T
        WHERE  T.[Active] = 1
        AND    T.[ShareID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Shares AS S WHERE S.[ShareID] = T.[ShareID])
        AND    NOT EXISTS (SELECT 1 FROM #Contracts AS C
                           WHERE  C.[ContractID] = T.[ContractID] AND C.[Reason] <> 'MainContractDeleted');
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourShares', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourContracts] AS T
        WHERE  T.[Active] = 1
        AND    T.[ContractID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Contracts AS S WHERE S.[ContractID] = T.[ContractID]
                           AND   (S.[Reason] IS NULL OR S.[Reason] <> 'MainContractDeleted'));
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourContracts', 'Deleted', @@ROWCOUNT);

        DELETE FROM #Contracts WHERE [Reason] IS NOT NULL;
        DELETE FROM #Costs WHERE [Reason] IS NOT NULL;
        DELETE FROM #Sales WHERE [Reason] IS NOT NULL;
        DELETE FROM #Shares WHERE [Reason] IS NOT NULL;

        /* ---------- Yazma ----------
           Kontratlarda önce yeniler: var olan promosyon yeni bir kontrata bağlanabilir. */
        INSERT INTO [excursion].[TourContracts]
               ([ContractID], [CategoryID], [MainID], [CompanyID], [ProviderID], [OperatorID], [CurrencyID],
                [RateBaseID], [AreaID], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed], [AdultRate],
                [ChildRate], [AgeFrom], [AgeTo], [Notes], [CreatedTerminal])
        SELECT S.[ContractID], S.[CategoryID], S.[MainID], S.[CompanyID], S.[ProviderID], S.[OperatorID],
               S.[CurrencyID], S.[RateBaseID], S.[AreaID], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo],
               S.[Signed], S.[AdultRate], S.[ChildRate], S.[AgeFrom], S.[AgeTo], S.[Notes], @Terminal
        FROM   #Contracts AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS T WHERE T.[ContractID] = S.[ContractID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourContracts', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [CategoryID] = S.[CategoryID], [MainID] = S.[MainID], [CompanyID] = S.[CompanyID],
               [ProviderID] = S.[ProviderID], [OperatorID] = S.[OperatorID], [CurrencyID] = S.[CurrencyID],
               [RateBaseID] = S.[RateBaseID], [AreaID] = S.[AreaID], [DateFrom] = S.[DateFrom], [DateTo] = S.[DateTo],
               [SalesFrom] = S.[SalesFrom], [SalesTo] = S.[SalesTo], [Signed] = S.[Signed],
               [AdultRate] = S.[AdultRate], [ChildRate] = S.[ChildRate], [AgeFrom] = S.[AgeFrom], [AgeTo] = S.[AgeTo],
               [Notes] = S.[Notes], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourContracts] AS T
               INNER JOIN #Contracts AS S
                       ON S.[ContractID] = T.[ContractID]
        WHERE  NOT EXISTS (SELECT T.[CategoryID], T.[MainID], T.[CompanyID], T.[ProviderID], T.[OperatorID],
                                  T.[CurrencyID], T.[RateBaseID], T.[AreaID], T.[DateFrom], T.[DateTo], T.[SalesFrom],
                                  T.[SalesTo], T.[Signed], T.[AdultRate], T.[ChildRate], T.[AgeFrom], T.[AgeTo],
                                  T.[Notes] COLLATE Latin1_General_BIN2, T.[Active]
                           INTERSECT
                           SELECT S.[CategoryID], S.[MainID], S.[CompanyID], S.[ProviderID], S.[OperatorID],
                                  S.[CurrencyID], S.[RateBaseID], S.[AreaID], S.[DateFrom], S.[DateTo], S.[SalesFrom],
                                  S.[SalesTo], S.[Signed], S.[AdultRate], S.[ChildRate], S.[AgeFrom], S.[AgeTo],
                                  S.[Notes] COLLATE Latin1_General_BIN2, 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourContracts', 'Updated', @@ROWCOUNT);

        UPDATE T
        SET    [ContractID] = S.[ContractID], [ProductID] = S.[ProductID], [Adult] = S.[Adult], [Single] = S.[Single],
               [Extra] = S.[Extra], [Child] = S.[Child], [ChildEx] = S.[ChildEx], [AgeFrom] = S.[AgeFrom],
               [AgeTo] = S.[AgeTo], [Vat] = S.[Vat], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourCosts] AS T
               INNER JOIN #Costs AS S
                       ON S.[CostID] = T.[CostID]
        WHERE  NOT EXISTS (SELECT T.[ContractID], T.[ProductID], T.[Adult], T.[Single], T.[Extra], T.[Child],
                                  T.[ChildEx], T.[AgeFrom], T.[AgeTo], T.[Vat], T.[Active]
                           INTERSECT
                           SELECT S.[ContractID], S.[ProductID], S.[Adult], S.[Single], S.[Extra], S.[Child],
                                  S.[ChildEx], S.[AgeFrom], S.[AgeTo], S.[Vat], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourCosts', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TourCosts]
               ([CostID], [ContractID], [ProductID], [Adult], [Single], [Extra], [Child], [ChildEx], [AgeFrom],
                [AgeTo], [Vat], [CreatedTerminal])
        SELECT S.[CostID], S.[ContractID], S.[ProductID], S.[Adult], S.[Single], S.[Extra], S.[Child], S.[ChildEx],
               S.[AgeFrom], S.[AgeTo], S.[Vat], @Terminal
        FROM   #Costs AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TourCosts] AS T WHERE T.[CostID] = S.[CostID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourCosts', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ContractID] = S.[ContractID], [ExcursionID] = S.[ExcursionID], [RegionID] = S.[RegionID],
               [Adult] = S.[Adult], [Single] = S.[Single], [Extra] = S.[Extra], [Child] = S.[Child],
               [ChildEx] = S.[ChildEx], [AgeFrom] = S.[AgeFrom], [AgeTo] = S.[AgeTo], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourSales] AS T
               INNER JOIN #Sales AS S
                       ON S.[SaleID] = T.[SaleID]
        WHERE  NOT EXISTS (SELECT T.[ContractID], T.[ExcursionID], T.[RegionID], T.[Adult], T.[Single], T.[Extra],
                                  T.[Child], T.[ChildEx], T.[AgeFrom], T.[AgeTo], T.[Active]
                           INTERSECT
                           SELECT S.[ContractID], S.[ExcursionID], S.[RegionID], S.[Adult], S.[Single], S.[Extra],
                                  S.[Child], S.[ChildEx], S.[AgeFrom], S.[AgeTo], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourSales', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TourSales]
               ([SaleID], [ContractID], [ExcursionID], [RegionID], [Adult], [Single], [Extra], [Child], [ChildEx],
                [AgeFrom], [AgeTo], [CreatedTerminal])
        SELECT S.[SaleID], S.[ContractID], S.[ExcursionID], S.[RegionID], S.[Adult], S.[Single], S.[Extra], S.[Child],
               S.[ChildEx], S.[AgeFrom], S.[AgeTo], @Terminal
        FROM   #Sales AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TourSales] AS T WHERE T.[SaleID] = S.[SaleID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourSales', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ContractID] = S.[ContractID], [OperatorID] = S.[OperatorID], [DateFrom] = S.[DateFrom],
               [DateTo] = S.[DateTo], [SalesFrom] = S.[SalesFrom], [SalesTo] = S.[SalesTo], [Active] = 1,
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourShares] AS T
               INNER JOIN #Shares AS S
                       ON S.[ShareID] = T.[ShareID]
        WHERE  NOT EXISTS (SELECT T.[ContractID], T.[OperatorID], T.[DateFrom], T.[DateTo], T.[SalesFrom],
                                  T.[SalesTo], T.[Active]
                           INTERSECT
                           SELECT S.[ContractID], S.[OperatorID], S.[DateFrom], S.[DateTo], S.[SalesFrom],
                                  S.[SalesTo], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourShares', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TourShares]
               ([ShareID], [ContractID], [OperatorID], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [CreatedTerminal])
        SELECT S.[ShareID], S.[ContractID], S.[OperatorID], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo],
               @Terminal
        FROM   #Shares AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TourShares] AS T WHERE T.[ShareID] = S.[ShareID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourShares', 'Inserted', @@ROWCOUNT);

        /* ---------- Gözden geçirilecekler ---------- */
        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'FarEndDate', C.[ContractID],
               CONCAT(N'The tour dates end on ', CONVERT(varchar(10), C.[DateTo], 23), N'.')
        FROM   #Contracts AS C
        WHERE  C.[DateTo] > DATEADD(YEAR, 5, SYSUTCDATETIME())
        UNION ALL
        SELECT 'FieldsDropped', C.[ContractID],
               N'Ratio, Factor, Total, PaymentID or InvoicingID has a value; it is not imported.'
        FROM   #Contracts AS C
        WHERE  C.[Dropped] = 1
        UNION ALL
        SELECT 'PromotionOutsideContract', P.[ContractID], CONCAT(N'The dates are outside contract ', P.[MainID], N'.')
        FROM   #Contracts AS P
               INNER JOIN #Contracts AS M
                       ON M.[ContractID] = P.[MainID]
        WHERE  P.[DateFrom] < M.[DateFrom] OR P.[DateTo] > M.[DateTo]
        OR     P.[SalesFrom] < M.[SalesFrom] OR P.[SalesTo] > M.[SalesTo]
        UNION ALL
        SELECT 'NoPrice', C.[ContractID], N'The contract is still valid but has no price.'
        FROM   #Contracts AS C
        WHERE  C.[DateTo] >= CONVERT(date, SYSUTCDATETIME())
        AND    NOT EXISTS (SELECT 1 FROM #Costs AS X WHERE X.[ContractID] = C.[ContractID] AND X.[Adult] > 0)
        AND    NOT EXISTS (SELECT 1 FROM #Sales AS X WHERE X.[ContractID] = C.[ContractID] AND X.[Adult] > 0)
        UNION ALL
        SELECT 'Overlap', C.[ContractID], CONCAT(N'Overlaps with record ', X.[ContractID], N'.')
        FROM   #Contracts AS C
               INNER JOIN #Contracts AS X
                       ON  X.[ContractID] > C.[ContractID]
                       AND X.[CategoryID] = C.[CategoryID]
                       AND X.[CompanyID] = C.[CompanyID]
                       AND ISNULL(X.[ProviderID], X.[OperatorID]) = ISNULL(C.[ProviderID], C.[OperatorID])
                       AND X.[CurrencyID] = C.[CurrencyID]
                       AND X.[AreaID] = C.[AreaID]
                       AND ISNULL(X.[MainID], 0) = ISNULL(C.[MainID], 0)
                       AND (C.[MainID] IS NULL OR X.[RateBaseID] = C.[RateBaseID])
                       AND X.[DateFrom] <= C.[DateTo] AND X.[DateTo] >= C.[DateFrom]
                       AND X.[SalesFrom] <= C.[SalesTo] AND X.[SalesTo] >= C.[SalesFrom]
        UNION ALL
        SELECT V.[Kind], 0, CONCAT(V.[Rows], N' row(s) not imported: their contract is deleted in the old system.')
        FROM  (SELECT 'CostsOfDeletedContract' AS [Kind], COUNT(*) AS [Rows]
               FROM   [HAPPYCONTRACTS].[excursion].[Costs] AS X
               WHERE  X.[Active] = 1
               AND    NOT EXISTS (SELECT 1 FROM [HAPPYCONTRACTS].[excursion].[Contracts] AS C
                                  WHERE C.[ContractsID] = X.[ContractsID] AND C.[Active] = 1)
               UNION ALL
               SELECT 'SalesOfDeletedContract', COUNT(*)
               FROM   [HAPPYCONTRACTS].[excursion].[Sales] AS X
               WHERE  X.[Active] = 1
               AND    NOT EXISTS (SELECT 1 FROM [HAPPYCONTRACTS].[excursion].[Contracts] AS C
                                  WHERE C.[ContractsID] = X.[ContractsID] AND C.[Active] = 1)
               UNION ALL
               SELECT 'SharesOfDeletedContract', COUNT(*)
               FROM   [HAPPYCONTRACTS].[excursion].[Shares] AS X
               WHERE  X.[Active] = 1
               AND    NOT EXISTS (SELECT 1 FROM [HAPPYCONTRACTS].[excursion].[Contracts] AS C
                                  WHERE C.[ContractsID] = X.[ContractID] AND C.[Active] = 1)) AS V
        WHERE  V.[Rows] > 0;

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT S.[Table], S.[OldID], S.[ContractID], S.[Reason]
        FROM   @Skipped AS S
        ORDER BY S.[Table], S.[Reason], S.[ContractID], S.[OldID];

        SELECT W.[Kind], W.[ContractID], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[ContractID];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
