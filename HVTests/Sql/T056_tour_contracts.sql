/* ============================================================================
   HappyVerse - SQL kabul testi T056: Tur kontratları ve fiyatları (Sql\\150)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T056_tour_contracts.sql
   Kapsam:
     - Yetki      : iki tür doğru forma bağlıdır; bilinmeyen kullanıcı 403; giriş kapalıyken kayıt 422
     - Metinler   : seçenekler ve ekran metinleri label'larda vardır
     - Tutarlılık : aktif fiyat, paylaşım ve promosyonun kontratı da aktiftir
     - Alış       : kontrat tedarikçinin hizmetleriyle açılır; yetişkin fiyatı ötekilere yayılır; çakışma 409; promosyon
                    fiyatı; eski RowVersion 409; silme alt kayıtları da siler
     - Satış      : turlar ve bölgeler, bölgelere yayılan fiyat, paylaşım, fiyatların kopyalanması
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
DECLARE @Error   int = 0;

/* ---------- Eşleme, metinler, tutarlılık ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(TourContracts, ', V.[Type], N')'), V.[FormID],
       [system].[EntityFormID]('TourContracts', V.[Type]),
       IIF([system].[EntityFormID]('TourContracts', V.[Type]) = V.[FormID], 1, 0)
FROM  (VALUES (0, 0), (1, 10254), (2, 10257)) AS V ([Type], [FormID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Options without a caption', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM   [excursion].[TourContractOptions]() AS P
WHERE  NOT EXISTS (SELECT 1 FROM [system].[Captions] AS T WHERE T.[CaptionID] = P.[ID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES (N'Promotion Prices'), (N'Promotion Operators'), (N'Copy Prices From'), (N'Child %')) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Active rows of a deleted contract', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM  (SELECT T.[ContractID] FROM [excursion].[TourCosts] AS T WHERE T.[Active] = 1
       UNION ALL
       SELECT T.[ContractID] FROM [excursion].[TourSales] AS T WHERE T.[Active] = 1
       UNION ALL
       SELECT T.[ContractID] FROM [excursion].[TourShares] AS T WHERE T.[Active] = 1
       UNION ALL
       SELECT T.[MainID] FROM [excursion].[TourContracts] AS T WHERE T.[Active] = 1 AND T.[MainID] IS NOT NULL) AS X
       INNER JOIN [excursion].[TourContracts] AS C
               ON C.[ContractID] = X.[ContractID]
WHERE  C.[Active] <> 1;

/* ---------- Yetki ---------- */
DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  2 = (SELECT COUNT(DISTINCT G.[Form])
                                 FROM   [system].[UserGrantRows](U.[UsersID]) AS G
                                 WHERE  G.[Form] IN (10254, 10257)
                                 AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'TourContractEntryOpen'), 0);

INSERT @Results VALUES (N'A user can delete costs and selling rates', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourContractsList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the contracts', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTourSalesList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the selling rates', N'50403', @Error, IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[CrudTourCosts] @CostID = 0, @UserId = -1, @UserTerminal = 'T056', @Request = 'XX';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Invalid Request', N'50400', @Error, IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 1, @UserId = @User, @UserTerminal = 'T056',
                                            @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Saving is refused while the entry is closed', IIF(@WasOpen = 1, N'50400', N'50422'), @Error,
                        IIF(@Error = IIF(@WasOpen = 1, 50400, 50422), 1, 0));

/* ---------- Kayıt denemeleri (geri alınır) ---------- */
DECLARE @Ids TABLE ([ItemID] int, [RequestResult] int);
DECLARE @CompanyID int, @ProviderID int, @OperatorID int, @OtherID int, @CurrencyID int, @AreaID int, @Services int;
DECLARE @CostContract int, @CostPromo int, @SaleContract int, @SaleCopy int, @CostID int, @SaleID int, @Old bigint;
DECLARE @Tour int, @Regions int;

SELECT @CompanyID = MIN(Y.[CompanyID]) FROM [common].[Company] AS Y WHERE Y.[CategoryID] = 10392 AND Y.[Active] = 1;
SELECT TOP (1) @ProviderID = E.[InvoicingID], @Services = COUNT(*)
FROM   [common].[Excursions] AS E
       INNER JOIN [common].[Company] AS Y
               ON Y.[CompanyID] = E.[InvoicingID] AND Y.[Active] = 1
WHERE  E.[Active] = 1
AND    E.[CategoryID] IN (10403, 10404, 10409)
GROUP BY E.[InvoicingID]
ORDER BY COUNT(*) DESC, E.[InvoicingID];
SELECT @OperatorID = MIN(O.[OperatorID]), @OtherID = MAX(O.[OperatorID])
FROM   [common].[Operators] AS O WHERE O.[Active] = 1 AND O.[Status] = 1;
SELECT @CurrencyID = MIN(F.[FinancialID]) FROM [system].[Financials] AS F
WHERE  F.[FinancialType] = 1132 AND F.[Active] = 1 AND F.[Status] = 1;
SELECT @AreaID = MIN(G.[GeographicID]) FROM [system].[Geographics] AS G
WHERE  G.[GeographicType] = 1119 AND G.[Active] = 1;

BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TourContractEntryOpen';

    -- Alış kontratı
    INSERT @Ids EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 1, @CompanyID = @CompanyID,
        @ProviderID = @ProviderID, @CurrencyID = @CurrencyID, @RateBaseID = 14181, @AreaID = @AreaID,
        @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101', @SalesTo = '20901231', @ChildRate = 50,
        @AgeFrom = 5, @AgeTo = 11.99, @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @CostContract = MAX([ItemID]) FROM @Ids; DELETE @Ids;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A cost contract starts with the services of the supplier', @Services, COUNT(*),
           IIF(COUNT(*) = @Services AND @Services > 0, 1, 0)
    FROM   [excursion].[TourCosts] AS T WHERE T.[ContractID] = @CostContract AND T.[Active] = 1 AND T.[AgeTo] = 11.99;

    SELECT @CostID = MIN(T.[CostID]) FROM [excursion].[TourCosts] AS T WHERE T.[ContractID] = @CostContract;
    SELECT @Old = CONVERT(bigint, T.[Version]) FROM [excursion].[TourCosts] AS T WHERE T.[CostID] = @CostID;
    INSERT @Ids EXECUTE [excursion].[CrudTourCosts] @CostID = @CostID, @Adult = 25, @RowVersion = @Old, @UserId = @User,
        @UserTerminal = 'T056', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The adult price fills the others', N'25.00 25.00 25.00 12.50',
           CONCAT_WS(N' ', T.[Adult], T.[Single], T.[Extra], T.[Child]),
           IIF(T.[Adult] = 25 AND T.[Single] = 25 AND T.[Extra] = 25 AND T.[Child] = 12.5, 1, 0)
    FROM   [excursion].[TourCosts] AS T WHERE T.[CostID] = @CostID;
    INSERT @Ids EXECUTE [excursion].[CrudTourCosts] @CostID = @CostID, @Child = 10, @UserId = @User,
        @UserTerminal = 'T056', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A child price changes only itself', N'25.00 10.00', CONCAT_WS(N' ', T.[Adult], T.[Child]),
           IIF(T.[Adult] = 25 AND T.[Child] = 10, 1, 0)
    FROM   [excursion].[TourCosts] AS T WHERE T.[CostID] = @CostID;

    -- Alış promosyonu: tutar indirimi
    DELETE @Ids;
    INSERT @Ids EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @MainID = @CostContract, @RateBaseID = 15981,
        @DateFrom = '20900601', @DateTo = '20900630', @SalesFrom = '20900101', @SalesTo = '20900630', @AdultRate = 5,
        @ChildRate = 20, @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @CostPromo = MAX([ItemID]) FROM @Ids; DELETE @Ids;
    INSERT @Ids EXECUTE [excursion].[CrudTourCosts] @CostID = 0, @ContractID = @CostPromo, @UserId = @User,
        @UserTerminal = 'T056', @Request = 'CREATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The promotion takes only priced services, reduced and not below 0', N'1: 20.00 0.00',
           CONCAT(COUNT(*), N': ', MAX(T.[Adult]), N' ', MAX(T.[Child])),
           IIF(COUNT(*) = 1 AND MAX(T.[Adult]) = 20 AND MAX(T.[Child]) = 0, 1, 0)
    FROM   [excursion].[TourCosts] AS T WHERE T.[ContractID] = @CostPromo AND T.[Active] = 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The promotion takes the supplier of its contract', @ProviderID, C.[ProviderID],
           IIF(C.[ProviderID] = @ProviderID AND C.[CategoryID] = 14606, 1, 0)
    FROM   [excursion].[TourContracts] AS C WHERE C.[ContractID] = @CostPromo;

    -- Satış kontratı
    DELETE @Ids;
    INSERT @Ids EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 2, @CompanyID = @CompanyID,
        @OperatorID = @OperatorID, @CurrencyID = @CurrencyID, @RateBaseID = 14181, @AreaID = @AreaID,
        @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101', @SalesTo = '20901231', @ChildRate = 50,
        @AgeFrom = 5, @AgeTo = 12, @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @SaleContract = MAX([ItemID]) FROM @Ids; DELETE @Ids;

    SELECT TOP (1) @Tour = T.[ExcursionID], @Regions = COUNT(*)
    FROM   [excursion].[TourSales] AS T WHERE T.[ContractID] = @SaleContract AND T.[Active] = 1
    GROUP BY T.[ExcursionID] ORDER BY COUNT(*) DESC, T.[ExcursionID];
    INSERT @Results VALUES (N'A selling contract starts with tours in more than one region', N'> 1', @Regions,
                            IIF(@Regions > 1, 1, 0));

    SELECT @SaleID = MIN(T.[SaleID]) FROM [excursion].[TourSales] AS T
    WHERE  T.[ContractID] = @SaleContract AND T.[ExcursionID] = @Tour;
    INSERT @Ids EXECUTE [excursion].[CrudTourSales] @SaleID = @SaleID, @Adult = 40, @UserId = @User,
        @UserTerminal = 'T056', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The price goes to the regions without a price', @Regions, COUNT(*), IIF(COUNT(*) = @Regions, 1, 0)
    FROM   [excursion].[TourSales] AS T
    WHERE  T.[ContractID] = @SaleContract AND T.[ExcursionID] = @Tour AND T.[Adult] = 40 AND T.[Child] = 20;
    INSERT @Ids EXECUTE [excursion].[CrudTourSales] @SaleID = @SaleID, @Adult = 50, @UserId = @User,
        @UserTerminal = 'T056', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A region with a price keeps it', @Regions - 1, COUNT(*), IIF(COUNT(*) = @Regions - 1, 1, 0)
    FROM   [excursion].[TourSales] AS T
    WHERE  T.[ContractID] = @SaleContract AND T.[ExcursionID] = @Tour AND T.[Adult] = 40;

    INSERT @Ids EXECUTE [excursion].[CrudTourContracts] @ContractID = @SaleContract, @AgeTo = 13, @UserId = @User,
        @UserTerminal = 'T056', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'New contract ages go to the prices', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
    FROM   [excursion].[TourSales] AS T
    WHERE  T.[ContractID] = @SaleContract AND T.[Active] = 1 AND T.[AgeTo] <> 13;

    INSERT @Ids EXECUTE [excursion].[CrudTourShares] @ShareID = 0, @ContractID = @SaleContract, @OperatorID = @OtherID,
        @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The contract is shared with another operator', N'1', COUNT(*), IIF(COUNT(*) = 1, 1, 0)
    FROM   [excursion].[TourShares] AS S
    WHERE  S.[ContractID] = @SaleContract AND S.[OperatorID] = @OtherID AND S.[Active] = 1 AND S.[DateFrom] IS NULL;

    -- Fiyatlarıyla kopyalanan kontrat
    DELETE @Ids;
    INSERT @Ids EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 2, @SourceID = @SaleContract,
        @CompanyID = @CompanyID, @OperatorID = @OtherID, @CurrencyID = @CurrencyID, @RateBaseID = 14181,
        @AreaID = @AreaID, @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101',
        @SalesTo = '20901231', @ChildRate = 50, @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @SaleCopy = MAX([ItemID]) FROM @Ids;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A copied contract has the prices of its source', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
    FROM  (SELECT T.[ExcursionID], T.[RegionID], T.[Adult], T.[Child], T.[AgeTo]
           FROM   [excursion].[TourSales] AS T WHERE T.[ContractID] = @SaleContract AND T.[Active] = 1
           EXCEPT
           SELECT T.[ExcursionID], T.[RegionID], T.[Adult], T.[Child], T.[AgeTo]
           FROM   [excursion].[TourSales] AS T WHERE T.[ContractID] = @SaleCopy AND T.[Active] = 1) AS X;

    -- Silme alt kayıtları da siler
    INSERT @Ids EXECUTE [excursion].[CrudTourContracts] @ContractID = @CostContract, @UserId = @User,
        @UserTerminal = 'T056', @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Deleting a contract deletes its promotions and prices', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
    FROM  (SELECT C.[ContractID] FROM [excursion].[TourContracts] AS C
           WHERE  C.[Active] = 1 AND @CostContract IN (C.[ContractID], C.[MainID])
           UNION ALL
           SELECT T.[ContractID] FROM [excursion].[TourCosts] AS T
           WHERE  T.[Active] = 1 AND T.[ContractID] IN (@CostContract, @CostPromo)) AS X;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'Saving finished without an error', N'none', ISNULL(LEFT(@Message, 400), N'none'),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- Reddedilen kayıtlar: her biri kendi transaction'ında, ret transaction'ı da geri alır ---------- */
SELECT @Error = 0, @CostContract = 0;
DELETE @Ids;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TourContractEntryOpen';
    EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 1, @CompanyID = @CompanyID,
            @ProviderID = @ProviderID, @CurrencyID = @CurrencyID, @RateBaseID = 14181, @AreaID = @AreaID,
            @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101', @SalesTo = '20901231',
            @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @CostContract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 1, @CompanyID = @CompanyID,
            @ProviderID = @ProviderID, @CurrencyID = @CurrencyID, @RateBaseID = 14181, @AreaID = @AreaID,
            @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101', @SalesTo = '20901231',
            @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Overlapping contract', N'50409', @Error,
                        IIF(@Error = 50409 AND @CostContract > 0, 1, 0));

SELECT @Error = 0, @CostContract = 0;
DELETE @Ids;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TourContractEntryOpen';
    EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 1, @CompanyID = @CompanyID,
            @ProviderID = @ProviderID, @CurrencyID = @CurrencyID, @RateBaseID = 14181, @AreaID = @AreaID,
            @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101', @SalesTo = '20901231',
            @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @CostContract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @MainID = @CostContract, @RateBaseID = 15980,
        @DateFrom = '20900601', @DateTo = '20910101', @SalesFrom = '20900101', @SalesTo = '20900630', @AdultRate = 5,
        @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Promotion outside the contract dates', N'50422', @Error,
                        IIF(@Error = 50422 AND @CostContract > 0, 1, 0));

SELECT @Error = 0, @CostContract = 0;
DELETE @Ids;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TourContractEntryOpen';
    EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 1, @CompanyID = @CompanyID,
            @ProviderID = @ProviderID, @CurrencyID = @CurrencyID, @RateBaseID = 14181, @AreaID = @AreaID,
            @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101', @SalesTo = '20901231',
            @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @CostContract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    EXECUTE [excursion].[CrudTourContracts] @ContractID = @CostContract, @Notes = N'x', @RowVersion = 1,
        @UserId = @User, @UserTerminal = 'T056', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An old RowVersion', N'50409', @Error,
                        IIF(@Error = 50409 AND @CostContract > 0, 1, 0));

SELECT @Error = 0, @CostContract = 0;
DELETE @Ids;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TourContractEntryOpen';
    EXECUTE [excursion].[CrudTourContracts] @ContractID = 0, @Type = 1, @CompanyID = @CompanyID,
            @ProviderID = @ProviderID, @CurrencyID = @CurrencyID, @RateBaseID = 14181, @AreaID = @AreaID,
            @DateFrom = '20900101', @DateTo = '20901231', @SalesFrom = '20900101', @SalesTo = '20901231',
            @UserId = @User, @UserTerminal = 'T056', @Request = 'CREATE';
    SELECT @CostContract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    EXECUTE [excursion].[CrudTourContracts] @ContractID = @CostContract, @DateTo = '20891231',
        @UserId = @User, @UserTerminal = 'T056', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Reversed dates', N'50400', @Error,
                        IIF(@Error = 50400 AND @CostContract > 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The entry is as it was before the test', @WasOpen, ISNULL(MAX(P.[IntValue]), 0),
       IIF(ISNULL(MAX(P.[IntValue]), 0) = @WasOpen, 1, 0)
FROM   [system].[SystemParameters] AS P
WHERE  P.[Code] = 'TourContractEntryOpen';

SELECT R.[TestNo], IIF(R.[Passed] = 1, 'OK', 'FAILED') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T056: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T056: all ', @Total, N' tests passed.');
GO
