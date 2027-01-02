/* ============================================================================
   HappyVerse - Tur kontratları ve fiyatları (Kontratlar > Turlar: Costs 10254, Selling Rates 10257; 30.12.2026)
   Tekrar çalıştırılabilir. Önce 000-149 çalışmış olmalıdır; ardından R001 ve R002 yeniden çalışır.

   Tablolar: [excursion].[TourContracts] kontrat ve promosyon başlığı
             [excursion].[TourCosts]     tur hizmetlerinin (müze, restoran, araç ...) alış fiyatları
             [excursion].[TourSales]     turların bölge başına satış fiyatları
             [excursion].[TourShares]    satış kontratını kullanabilen diğer operatörler
   CategoryID: 14601 alış kontratı, 14606 alış promosyonu (ProviderID dolu)
               14604 satış kontratı, 14605 satış promosyonu (OperatorID dolu)
             Promosyon [MainID] ile kontratına bağlanır; şirket, taraf, döviz ve bölgeyi ondan alır.
   RateBaseID: kontratta 14181 kişi başı, 14182 kişi sayısına göre; promosyonda 15980 yüzde indirim, 15981 tutar
             indirimi, 15982 yeni fiyat. AdultRate / ChildRate promosyonda indirim, kontratta ChildRate çocuk
             fiyatının yetişkine oranıdır (%).
   Numaralar: eski sistemden gelen kayıt numarasını korur; yeni kayıtlar 1.000.001'den başlar.
   Kurallar: - Aynı taraf, şirket, döviz ve bölgede iki kontratın tur ve satış tarihleri birlikte çakışamaz (409);
               aynı kontratın aynı türdeki iki promosyonu da.
             - Promosyonun tarihleri kontratının tarihleri içindedir.
             - Yeni kontrat, tarafın bütün hizmetleriyle (satışta aktif turların kartındaki bölgelerle) sıfır fiyatlı
               başlar ya da @SourceID kontratının fiyatlarını alır. Promosyona satır kontratın fiyatından hesaplanır.
             - Yalnızca yetişkin fiyatı yazılırsa Single ve Extra aynı, çocuk ChildRate oranında olur; satışta turun
               öteki bölgelerindeki sıfır fiyatlar da dolar. Kontrat silinince fiyatları, paylaşımları ve
               promosyonları da silinir.
   Kayıt   : 'TourContractEntryOpen' = 0 iken Crud yordamları 422 döner (giriş eski sistemde, aktarım 151); 1 olunca
             aktarım çalışmaz.
   Komisyon: Commisions (10256) eski sistemde boş bir sekmeydi; tablosu ve verisi yoktur, burada da yoktur.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TourContractID]'))
    CREATE SEQUENCE [excursion].[TourContractID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TourCostID]'))
    CREATE SEQUENCE [excursion].[TourCostID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TourSaleID]'))
    CREATE SEQUENCE [excursion].[TourSaleID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[excursion].[TourShareID]'))
    CREATE SEQUENCE [excursion].[TourShareID] AS int START WITH 1000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[excursion].[TourContracts]', N'U') IS NULL
    CREATE TABLE [excursion].[TourContracts]
    (
        [ContractID]       int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TourContractID]),
        [CategoryID]       int            NOT NULL,
        [MainID]           int            NULL,
        [CompanyID]        int            NOT NULL,
        [ProviderID]       int            NULL,
        [OperatorID]       int            NULL,
        [CurrencyID]       int            NOT NULL,
        [RateBaseID]       int            NOT NULL,
        [AreaID]           int            NOT NULL,
        [DateFrom]         date           NOT NULL,
        [DateTo]           date           NOT NULL,
        [SalesFrom]        date           NOT NULL,
        [SalesTo]          date           NOT NULL,
        [Signed]           date           NULL,
        [AdultRate]        decimal(15, 2) NOT NULL DEFAULT ((0)),
        [ChildRate]        decimal(15, 2) NOT NULL DEFAULT ((0)),
        [AgeFrom]          decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [AgeTo]            decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [Notes]            nvarchar(180)  NOT NULL DEFAULT (N''),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_excursion_TourContracts] PRIMARY KEY CLUSTERED ([ContractID]),
        CONSTRAINT [FK_excursion_TourContracts_Main] FOREIGN KEY ([MainID])
            REFERENCES [excursion].[TourContracts] ([ContractID]),
        CONSTRAINT [FK_excursion_TourContracts_Company] FOREIGN KEY ([CompanyID])
            REFERENCES [common].[Company] ([CompanyID]),
        CONSTRAINT [FK_excursion_TourContracts_Provider] FOREIGN KEY ([ProviderID])
            REFERENCES [common].[Company] ([CompanyID]),
        CONSTRAINT [FK_excursion_TourContracts_Operator] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [FK_excursion_TourContracts_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [FK_excursion_TourContracts_Area] FOREIGN KEY ([AreaID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [CK_excursion_TourContracts_Kind]
            CHECK (([CategoryID] = 14601 AND [MainID] IS NULL AND [ProviderID] IS NOT NULL AND [OperatorID] IS NULL
                    AND [RateBaseID] IN (14181, 14182))
                   OR ([CategoryID] = 14604 AND [MainID] IS NULL AND [OperatorID] IS NOT NULL AND [ProviderID] IS NULL
                       AND [RateBaseID] IN (14181, 14182))
                   OR ([CategoryID] = 14606 AND [MainID] IS NOT NULL AND [ProviderID] IS NOT NULL
                       AND [OperatorID] IS NULL AND [RateBaseID] IN (15980, 15981, 15982))
                   OR ([CategoryID] = 14605 AND [MainID] IS NOT NULL AND [OperatorID] IS NOT NULL
                       AND [ProviderID] IS NULL AND [RateBaseID] IN (15980, 15981, 15982))),
        CONSTRAINT [CK_excursion_TourContracts_Dates] CHECK ([DateFrom] <= [DateTo] AND [SalesFrom] <= [SalesTo]),
        CONSTRAINT [CK_excursion_TourContracts_Numbers]
            CHECK ([AdultRate] >= 0 AND [ChildRate] >= 0 AND [AgeFrom] >= 0 AND [AgeFrom] <= [AgeTo]),
        INDEX [IX_excursion_TourContracts_Main] ([MainID]) WHERE [MainID] IS NOT NULL,
        INDEX [IX_excursion_TourContracts_Category] ([CategoryID], [Active])
            INCLUDE ([ProviderID], [OperatorID], [AreaID], [DateFrom], [DateTo], [SalesFrom], [SalesTo]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TourContractsHistory]));
GO

IF OBJECT_ID(N'[excursion].[TourCosts]', N'U') IS NULL
    CREATE TABLE [excursion].[TourCosts]
    (
        [CostID]           int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TourCostID]),
        [ContractID]       int            NOT NULL,
        [ProductID]        int            NOT NULL,
        [Adult]            decimal(15, 2) NOT NULL DEFAULT ((0)),
        [Single]           decimal(15, 2) NOT NULL DEFAULT ((0)),
        [Extra]            decimal(15, 2) NOT NULL DEFAULT ((0)),
        [Child]            decimal(15, 2) NOT NULL DEFAULT ((0)),
        [ChildEx]          decimal(15, 2) NOT NULL DEFAULT ((0)),
        [AgeFrom]          decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [AgeTo]            decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [Vat]              decimal(5, 2)  NOT NULL DEFAULT ((0)),   -- 0: ürün türünün oranı (TaxRates)
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_excursion_TourCosts] PRIMARY KEY CLUSTERED ([CostID]),
        CONSTRAINT [FK_excursion_TourCosts_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [excursion].[TourContracts] ([ContractID]),
        CONSTRAINT [FK_excursion_TourCosts_Products] FOREIGN KEY ([ProductID])
            REFERENCES [common].[Excursions] ([ExcursionID]),
        CONSTRAINT [CK_excursion_TourCosts_Values]
            CHECK ([Adult] >= 0 AND [Single] >= 0 AND [Extra] >= 0 AND [Child] >= 0 AND [ChildEx] >= 0
                   AND [AgeFrom] >= 0 AND [AgeFrom] <= [AgeTo] AND [Vat] BETWEEN 0 AND 100),
        INDEX [UX_excursion_TourCosts_Row] UNIQUE ([ContractID], [ProductID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TourCostsHistory]));
GO

IF OBJECT_ID(N'[excursion].[TourSales]', N'U') IS NULL
    CREATE TABLE [excursion].[TourSales]
    (
        [SaleID]           int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TourSaleID]),
        [ContractID]       int            NOT NULL,
        [ExcursionID]      int            NOT NULL,
        [RegionID]         int            NOT NULL,
        [Adult]            decimal(15, 2) NOT NULL DEFAULT ((0)),
        [Single]           decimal(15, 2) NOT NULL DEFAULT ((0)),
        [Extra]            decimal(15, 2) NOT NULL DEFAULT ((0)),
        [Child]            decimal(15, 2) NOT NULL DEFAULT ((0)),
        [ChildEx]          decimal(15, 2) NOT NULL DEFAULT ((0)),
        [AgeFrom]          decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [AgeTo]            decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_excursion_TourSales] PRIMARY KEY CLUSTERED ([SaleID]),
        CONSTRAINT [FK_excursion_TourSales_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [excursion].[TourContracts] ([ContractID]),
        CONSTRAINT [FK_excursion_TourSales_Tours] FOREIGN KEY ([ExcursionID])
            REFERENCES [common].[Excursions] ([ExcursionID]),
        CONSTRAINT [FK_excursion_TourSales_Regions] FOREIGN KEY ([RegionID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [CK_excursion_TourSales_Values]
            CHECK ([Adult] >= 0 AND [Single] >= 0 AND [Extra] >= 0 AND [Child] >= 0 AND [ChildEx] >= 0
                   AND [AgeFrom] >= 0 AND [AgeFrom] <= [AgeTo]),
        INDEX [UX_excursion_TourSales_Row] UNIQUE ([ContractID], [ExcursionID], [RegionID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TourSalesHistory]));
GO

-- Tarihler yalnızca kontratınkinden farklıysa doludur (094 ile aynı). Eski fiyat hesabı bu tarihlere bakmaz.
IF OBJECT_ID(N'[excursion].[TourShares]', N'U') IS NULL
    CREATE TABLE [excursion].[TourShares]
    (
        [ShareID]          int            NOT NULL DEFAULT (NEXT VALUE FOR [excursion].[TourShareID]),
        [ContractID]       int            NOT NULL,
        [OperatorID]       int            NOT NULL,
        [DateFrom]         date           NULL,
        [DateTo]           date           NULL,
        [SalesFrom]        date           NULL,
        [SalesTo]          date           NULL,
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_excursion_TourShares] PRIMARY KEY CLUSTERED ([ShareID]),
        CONSTRAINT [FK_excursion_TourShares_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [excursion].[TourContracts] ([ContractID]),
        CONSTRAINT [FK_excursion_TourShares_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [CK_excursion_TourShares_Dates] CHECK ([DateFrom] <= [DateTo] AND [SalesFrom] <= [SalesTo]),
        INDEX [UX_excursion_TourShares_Operator] UNIQUE ([ContractID], [OperatorID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [excursion].[TourSharesHistory]));
GO

-- Eksikse eklenir; var olan değer korunur (giriş açıldıktan sonra script yeniden çalışırsa kapanmaz).
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'TourContractEntryOpen', 0,
       N'0: tour contracts are entered in the old system and imported; 1: tour contracts are entered here'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'TourContractEntryOpen');
GO

/* Fiyatlama seçenekleri: değer ve CaptionID aynıdır. */
CREATE OR ALTER FUNCTION [excursion].[TourContractOptions] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[Kind], V.[ID]
    FROM  (VALUES ('RateBase', 14181), ('RateBase', 14182),
                  ('Discount', 15980), ('Discount', 15981), ('Discount', 15982)) AS V ([Kind], [ID]);
GO

/* Kontrat fiyatından promosyon fiyatı. Fiyatı olmayan satır 0 kalır, sonuç eksiye düşmez. */
CREATE OR ALTER FUNCTION [excursion].[TourPromotionPrice]
(
    @MethodID int,
    @Price    decimal(15, 2),
    @Rate     decimal(15, 2)
)
RETURNS TABLE
AS
RETURN
    SELECT CONVERT(decimal(15, 2), IIF(@Price <= 0 OR X.[Price] < 0, 0, X.[Price])) AS [Price]
    FROM  (SELECT CASE @MethodID WHEN 15980 THEN ROUND(@Price - @Price * @Rate / 100, 2)
                                 WHEN 15981 THEN @Price - @Rate
                                 ELSE @Price END AS [Price]) AS X;
GO

/* Kontratın yetkisi: alış tarafı (14601, 14606) Costs (10254), satış tarafı (14604, 14605) Selling Rates (10257). */
CREATE OR ALTER PROCEDURE [excursion].[RequireTourContractGrant]
(
    @UserId     int,
    @CategoryID int,
    @Level      int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('TourContracts', IIF(@CategoryID IN (14604, 14605), 2, 1));
    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;
END
GO

/* Yazan yordamların ortak başlangıcı (çağıranın transaction'ı içinde): giriş açık mı ve yazanlar sırada mı.
   Kontrat sayısı az olduğu için tek kilit yeter; çakışma denetimi iki kullanıcı arasında da doğru kalır. */
CREATE OR ALTER PROCEDURE [excursion].[BeginTourContractWrite]
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Result int;

    IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'TourContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Tour contracts are still entered in the old system.';

    EXECUTE @Result = sys.sp_getapplock @Resource = N'excursion.tourcontracts', @LockMode = 'Exclusive',
                                        @LockOwner = 'Transaction', @LockTimeout = 15000;
    IF @Result < 0
        EXECUTE [system].[RaiseError] 409, 0, N'Another user is saving a tour contract. Please try again.';
END
GO

/* Kontrata eksik fiyat satırlarını ekler; var olan satıra dokunmaz. Çağıranın transaction'ında çalışır.
   @SourceID   : satırlar bu kontrattan fiyatlarıyla kopyalanır.
   Kontrat     : tarafın hizmetleri ya da turun bölgeleri, sıfır fiyatla.
   Promosyon   : kontratın fiyatı olan satırları, indirim uygulanmış fiyatla.
   @ProductID  : yalnızca bu hizmet (alış) ya da tur (satış); @RegionID: yalnızca bu bölge (satış). */
CREATE OR ALTER PROCEDURE [excursion].[AddTourPrices]
(
    @ContractID   int,
    @SourceID     int = NULL,
    @ProductID    int = NULL,
    @RegionID     int = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Added        int = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CategoryID int;

    SELECT @CategoryID = C.[CategoryID]
    FROM   [excursion].[TourContracts] AS C
    WHERE  C.[ContractID] = @ContractID;

    IF @CategoryID IN (14601, 14606)
    BEGIN
        WITH [Rows] AS
        (
            SELECT T.[ProductID], T.[Adult], T.[Single], T.[Extra], T.[Child], T.[ChildEx], T.[AgeFrom], T.[AgeTo],
                   T.[Vat]
            FROM   [excursion].[TourCosts] AS T
            WHERE  @SourceID IS NOT NULL
            AND    T.[ContractID] = @SourceID
            AND    T.[Active] = 1
            UNION ALL
            SELECT E.[ExcursionID], 0, 0, 0, 0, 0, C.[AgeFrom], C.[AgeTo], 0
            FROM   [excursion].[TourContracts] AS C
                   INNER JOIN [common].[Excursions] AS E
                           ON  E.[InvoicingID] = C.[ProviderID]
                           AND E.[CategoryID] IN (10403, 10404, 10409)
                           AND E.[Active] = 1
            WHERE  @SourceID IS NULL
            AND    @CategoryID = 14601
            AND    C.[ContractID] = @ContractID
            UNION ALL
            SELECT T.[ProductID], PA.[Price], PS.[Price], PE.[Price], PC.[Price], PX.[Price], T.[AgeFrom], T.[AgeTo],
                   T.[Vat]
            FROM   [excursion].[TourContracts] AS C
                   INNER JOIN [excursion].[TourCosts] AS T
                           ON  T.[ContractID] = C.[MainID]
                           AND T.[Active] = 1
                           AND T.[Adult] + T.[Single] + T.[Extra] + T.[Child] > 0
                   CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Adult], C.[AdultRate]) AS PA
                   CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Single], C.[AdultRate]) AS PS
                   CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Extra], C.[AdultRate]) AS PE
                   CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Child], C.[ChildRate]) AS PC
                   CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[ChildEx], C.[ChildRate]) AS PX
            WHERE  @SourceID IS NULL
            AND    @CategoryID = 14606
            AND    C.[ContractID] = @ContractID
        )
        INSERT INTO [excursion].[TourCosts]
               ([ContractID], [ProductID], [Adult], [Single], [Extra], [Child], [ChildEx], [AgeFrom], [AgeTo], [Vat],
                [CreatedBy], [CreatedTerminal])
        SELECT @ContractID, R.[ProductID], R.[Adult], R.[Single], R.[Extra], R.[Child], R.[ChildEx], R.[AgeFrom],
               R.[AgeTo], R.[Vat], @UserId, @UserTerminal
        FROM   [Rows] AS R
        WHERE  (@ProductID IS NULL OR R.[ProductID] = @ProductID)
        AND    NOT EXISTS (SELECT 1 FROM [excursion].[TourCosts] AS X
                           WHERE X.[ContractID] = @ContractID AND X.[ProductID] = R.[ProductID] AND X.[Active] = 1);
        SET @Added = @@ROWCOUNT;

        RETURN;
    END;

    WITH [Rows] AS
    (
        SELECT T.[ExcursionID], T.[RegionID], T.[Adult], T.[Single], T.[Extra], T.[Child], T.[ChildEx], T.[AgeFrom],
               T.[AgeTo]
        FROM   [excursion].[TourSales] AS T
        WHERE  @SourceID IS NOT NULL
        AND    T.[ContractID] = @SourceID
        AND    T.[Active] = 1
        UNION ALL
        -- Bölge verilmişse tur kartındaki listeye bakılmaz.
        SELECT E.[ExcursionID], G.[GeographicID], 0, 0, 0, 0, 0, C.[AgeFrom], C.[AgeTo]
        FROM   [excursion].[TourContracts] AS C
               INNER JOIN [common].[Excursions] AS E
                       ON  E.[CategoryID] = 10402
                       AND E.[Active] = 1
                       AND (E.[Status] = 1 OR E.[ExcursionID] = @ProductID)
               INNER JOIN [system].[Geographics] AS G
                       ON  G.[GeographicType] = 1114
                       AND G.[Active] = 1
                       AND (G.[GeographicID] = @RegionID
                            OR EXISTS (SELECT 1
                                       FROM   OPENJSON(IIF(ISJSON(E.[Details]) = 1, E.[Details], N'{}'),
                                                       N'$.Regions') AS J
                                       WHERE  J.[value] COLLATE DATABASE_DEFAULT = G.[GeographicCode]))
        WHERE  @SourceID IS NULL
        AND    @CategoryID = 14604
        AND    C.[ContractID] = @ContractID
        UNION ALL
        SELECT T.[ExcursionID], T.[RegionID], PA.[Price], PS.[Price], PE.[Price], PC.[Price], PX.[Price],
               T.[AgeFrom], T.[AgeTo]
        FROM   [excursion].[TourContracts] AS C
               INNER JOIN [excursion].[TourSales] AS T
                       ON  T.[ContractID] = C.[MainID]
                       AND T.[Active] = 1
                       AND T.[Adult] + T.[Single] + T.[Extra] + T.[Child] > 0
               CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Adult], C.[AdultRate]) AS PA
               CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Single], C.[AdultRate]) AS PS
               CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Extra], C.[AdultRate]) AS PE
               CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[Child], C.[ChildRate]) AS PC
               CROSS APPLY [excursion].[TourPromotionPrice](C.[RateBaseID], T.[ChildEx], C.[ChildRate]) AS PX
        WHERE  @SourceID IS NULL
        AND    @CategoryID = 14605
        AND    C.[ContractID] = @ContractID
    )
    INSERT INTO [excursion].[TourSales]
           ([ContractID], [ExcursionID], [RegionID], [Adult], [Single], [Extra], [Child], [ChildEx], [AgeFrom], [AgeTo],
            [CreatedBy], [CreatedTerminal])
    SELECT @ContractID, R.[ExcursionID], R.[RegionID], R.[Adult], R.[Single], R.[Extra], R.[Child], R.[ChildEx],
           R.[AgeFrom], R.[AgeTo], @UserId, @UserTerminal
    FROM   [Rows] AS R
    WHERE  (@ProductID IS NULL OR R.[ExcursionID] = @ProductID)
    AND    (@RegionID IS NULL OR R.[RegionID] = @RegionID)
    AND    NOT EXISTS (SELECT 1 FROM [excursion].[TourSales] AS X
                       WHERE  X.[ContractID] = @ContractID AND X.[ExcursionID] = R.[ExcursionID]
                       AND    X.[RegionID] = R.[RegionID] AND X.[Active] = 1);
    SET @Added = @@ROWCOUNT;
END
GO

/* Kontratlar. @Type: 1 alış (Costs), 2 satış (Selling Rates).
   @View = 0: kontratlar, geçerli olanlar (tur bitişi bugün ya da sonrası) önce
   @View = 1: @MainID kontratının promosyonları
   @View = 2: ekranın seçim listeleri (Kind, ID, Name): Company, Party (tedarikçi ya da operatör), Currency, Area,
              RateBase, Discount; EntryOpen satırının ID'si 1 ise kontratlar bu sistemde girilir. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourContractsList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @Type     int        = 1,
    @View     tinyint    = 0,
    @MainID   int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CategoryID int = IIF(@Type = 2, 14604, 14601);
    EXECUTE [excursion].[RequireTourContractGrant] @UserId, @CategoryID, 10444;

    IF @View = 2
    BEGIN
        SELECT L.[Kind], L.[ID], L.[Name]
        FROM  (SELECT 'Company' AS [Kind], Y.[CompanyID] AS [ID], Y.[CompanyName] AS [Name], 0 AS [Order]
               FROM   [common].[Company] AS Y
               WHERE  Y.[Active] = 1
               AND   (Y.[CategoryID] = 10392
                      OR EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                                 WHERE C.[CompanyID] = Y.[CompanyID] AND C.[Active] = 1))
               UNION ALL
               SELECT 'Party', Y.[CompanyID], Y.[CompanyName], 0
               FROM   [common].[Company] AS Y
               WHERE  @CategoryID = 14601
               AND    Y.[Active] = 1
               AND   (Y.[Category] = 7
                      OR EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                                 WHERE C.[ProviderID] = Y.[CompanyID] AND C.[Active] = 1))
               UNION ALL
               SELECT 'Party', O.[OperatorID],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), O.[OperatorCode], N''), 0
               FROM   [common].[Operators] AS O
                      CROSS APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
               WHERE  @CategoryID = 14604
               AND    O.[Active] = 1
               AND    O.[Status] = 1
               UNION ALL
               SELECT 'Currency', F.[FinancialID], ISNULL(F.[FinancialCode], N''), F.[Order]
               FROM   [system].[Financials] AS F
               WHERE  F.[FinancialType] = 1132
               AND    F.[Active] = 1
               AND    F.[Status] = 1
               UNION ALL
               SELECT 'Area', G.[GeographicID],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), G.[GeographicCode], N''), 0
               FROM   [system].[Geographics] AS G
                      CROSS APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N
               WHERE  G.[GeographicType] = 1119
               AND    G.[Active] = 1
               UNION ALL
               SELECT P.[Kind], P.[ID], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')), P.[ID]
               FROM   [excursion].[TourContractOptions]() AS P
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = P.[ID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               UNION ALL
               SELECT 'EntryOpen', ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                           WHERE  P.[Code] = 'TourContractEntryOpen'), 0), N'', 0) AS L
        ORDER BY L.[Kind], L.[Order], L.[Name], L.[ID];

        RETURN;
    END;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    SELECT C.[ContractID], C.[CategoryID], ISNULL(C.[MainID], 0) AS [MainID], C.[CompanyID], Y.[CompanyName],
           ISNULL(C.[ProviderID], 0) AS [ProviderID], ISNULL(C.[OperatorID], 0) AS [OperatorID], N.[PartyName],
           C.[CurrencyID], ISNULL(F.[FinancialCode], N'') AS [CurrencyCode], C.[RateBaseID],
           ISNULL(NULLIF(RN.TextUser, N''), ISNULL(RN.TextEN, N'')) AS [RateBaseName], C.[AreaID],
           ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [AreaName],
           CONVERT(varchar(10), C.[DateFrom], 23) AS [DateFrom], CONVERT(varchar(10), C.[DateTo], 23) AS [DateTo],
           CONVERT(varchar(10), C.[SalesFrom], 23) AS [SalesFrom], CONVERT(varchar(10), C.[SalesTo], 23) AS [SalesTo],
           ISNULL(CONVERT(varchar(10), C.[Signed], 23), '') AS [Signed], C.[AdultRate], C.[ChildRate], C.[AgeFrom],
           C.[AgeTo], C.[Notes], IIF(C.[DateTo] >= @Today, 1, 0) AS [IsCurrent],
           CONVERT(bigint, C.[Version]) AS [RowVersion]
    FROM   [excursion].[TourContracts] AS C
           INNER JOIN [common].[Company] AS Y
                   ON Y.[CompanyID] = C.[CompanyID]
           LEFT JOIN [common].[Company] AS V
                  ON V.[CompanyID] = C.[ProviderID]
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = C.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS ONM
           CROSS APPLY (SELECT COALESCE(V.[CompanyName], NULLIF(ONM.TextUser, N''), NULLIF(ONM.TextEN, N''),
                                        O.[OperatorCode], N'') AS [PartyName]) AS N
           INNER JOIN [system].[Financials] AS F
                   ON F.[FinancialID] = C.[CurrencyID]
           INNER JOIN [system].[Geographics] AS G
                   ON G.[GeographicID] = C.[AreaID]
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
           LEFT JOIN [system].[Captions] AS R
                  ON R.[CaptionID] = C.[RateBaseID]
           OUTER APPLY [system].[CaptionTexts](R.[CaptionName], @Language) AS RN
    WHERE  C.[Active] = 1
    AND   ((ISNULL(@View, 0) = 0 AND C.[CategoryID] = @CategoryID)
           OR (@View = 1 AND C.[CategoryID] = IIF(@CategoryID = 14604, 14605, 14606) AND C.[MainID] = @MainID))
    ORDER BY IIF(C.[DateTo] >= @Today, 0, 1), IIF(@View = 1, N'', N.[PartyName]), C.[DateFrom] DESC, C.[ContractID] DESC
    OPTION (RECOMPILE);
END
GO

/* Tek kontrat ya da promosyon. Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourContractsItem]
(
    @ContractID int,
    @UserId     int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CategoryID int = (SELECT C.[CategoryID] FROM [excursion].[TourContracts] AS C
                               WHERE C.[ContractID] = @ContractID);
    EXECUTE [excursion].[RequireTourContractGrant] @UserId, @CategoryID, 10444;

    SELECT C.[ContractID], C.[CategoryID], C.[MainID], C.[CompanyID], C.[ProviderID], C.[OperatorID], C.[CurrencyID],
           C.[RateBaseID], C.[AreaID], CONVERT(varchar(10), C.[DateFrom], 23) AS [DateFrom],
           CONVERT(varchar(10), C.[DateTo], 23) AS [DateTo], CONVERT(varchar(10), C.[SalesFrom], 23) AS [SalesFrom],
           CONVERT(varchar(10), C.[SalesTo], 23) AS [SalesTo], CONVERT(varchar(10), C.[Signed], 23) AS [Signed],
           C.[AdultRate], C.[ChildRate], C.[AgeFrom], C.[AgeTo], C.[Notes],
           CONVERT(bigint, C.[Version]) AS [RowVersion]
    FROM   [excursion].[TourContracts] AS C
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Gönderilmeyen (NULL) alan UPDATE'te korunur.
   CREATE: @MainID verilirse o kontratın promosyonu, yoksa @Type (1 alış, 2 satış) kontratı. Fiyat satırları için
           [excursion].[AddTourPrices]; @SourceID promosyonda aynı kontratın promosyonu, kontratta aynı türden
           kontrattır (alışta aynı tedarikçinin). Kopyasız promosyon satırsız başlar.
   UPDATE: tür ve ana kontrat değişmez. Tedarikçi değişirse yeni tedarikçinin hizmetleri eklenir. Satış kontratının
           yaşları değişirse eski yaşları taşıyan fiyat satırları da değişir. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTourContracts]
(
    @ContractID   int,
    @Type         int            = NULL,
    @MainID       int            = NULL,
    @SourceID     int            = NULL,
    @CompanyID    int            = NULL,
    @ProviderID   int            = NULL,
    @OperatorID   int            = NULL,
    @CurrencyID   int            = NULL,
    @RateBaseID   int            = NULL,
    @AreaID       int            = NULL,
    @DateFrom     date           = NULL,
    @DateTo       date           = NULL,
    @SalesFrom    date           = NULL,
    @SalesTo      date           = NULL,
    @Signed       date           = NULL,
    @AdultRate    decimal(15, 2) = NULL,
    @ChildRate    decimal(15, 2) = NULL,
    @AgeFrom      decimal(5, 2)  = NULL,
    @AgeTo        decimal(5, 2)  = NULL,
    @Notes        nvarchar(180)  = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel  int;
    DECLARE @CategoryID  int;
    DECLARE @OldProvider int;
    DECLARE @OldAgeFrom  decimal(5, 2);
    DECLARE @OldAgeTo    decimal(5, 2);
    DECLARE @RowVer      bigint;
    DECLARE @Text        nvarchar(200);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    SET @MainID   = NULLIF(@MainID, 0);
    SET @SourceID = NULLIF(@SourceID, 0);

    IF @Request = 'CREATE' AND @MainID IS NULL
        SET @CategoryID = CASE @Type WHEN 1 THEN 14601 WHEN 2 THEN 14604 END;
    ELSE
        SELECT @CategoryID = CASE WHEN @Request <> 'CREATE' THEN C.[CategoryID]
                                  WHEN C.[CategoryID] = 14601 THEN 14606
                                  WHEN C.[CategoryID] = 14604 THEN 14605 END
        FROM   [excursion].[TourContracts] AS C
        WHERE  C.[ContractID] = IIF(@Request = 'CREATE', @MainID, @ContractID)
        AND    C.[Active] = 1;

    IF @CategoryID IS NULL AND @Request = 'CREATE' AND @MainID IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The contract type is not valid.';
    IF @CategoryID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, @CategoryID, @GrantLevel;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTourContractWrite];

        IF @Request <> 'CREATE'
        BEGIN
            -- Gönderilmeyen alanlar kayıttan tamamlanır; denetimler son hali görür.
            SELECT @RowVer      = CONVERT(bigint, C.[Version]),
                   @MainID      = C.[MainID],
                   @OldProvider = C.[ProviderID],
                   @OldAgeFrom  = C.[AgeFrom],
                   @OldAgeTo    = C.[AgeTo],
                   @CompanyID   = ISNULL(NULLIF(@CompanyID, 0), C.[CompanyID]),
                   @ProviderID  = ISNULL(NULLIF(@ProviderID, 0), C.[ProviderID]),
                   @OperatorID  = ISNULL(NULLIF(@OperatorID, 0), C.[OperatorID]),
                   @CurrencyID  = ISNULL(NULLIF(@CurrencyID, 0), C.[CurrencyID]),
                   @RateBaseID  = ISNULL(NULLIF(@RateBaseID, 0), C.[RateBaseID]),
                   @AreaID      = ISNULL(NULLIF(@AreaID, 0), C.[AreaID]),
                   @DateFrom    = ISNULL(@DateFrom, C.[DateFrom]),
                   @DateTo      = ISNULL(@DateTo, C.[DateTo]),
                   @SalesFrom   = ISNULL(@SalesFrom, C.[SalesFrom]),
                   @SalesTo     = ISNULL(@SalesTo, C.[SalesTo]),
                   @Signed      = ISNULL(@Signed, C.[Signed]),
                   @AdultRate   = ISNULL(@AdultRate, C.[AdultRate]),
                   @ChildRate   = ISNULL(@ChildRate, C.[ChildRate]),
                   @AgeFrom     = ISNULL(@AgeFrom, C.[AgeFrom]),
                   @AgeTo       = ISNULL(@AgeTo, C.[AgeTo]),
                   @Notes       = ISNULL(@Notes, C.[Notes])
            FROM   [excursion].[TourContracts] AS C WITH (UPDLOCK, HOLDLOCK)
            WHERE  C.[ContractID] = @ContractID
            AND    C.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request <> 'DELETE'
        BEGIN
            IF @MainID IS NOT NULL
                SELECT @CompanyID  = M.[CompanyID],
                       @ProviderID = M.[ProviderID],
                       @OperatorID = M.[OperatorID],
                       @CurrencyID = M.[CurrencyID],
                       @AreaID     = M.[AreaID]
                FROM   [excursion].[TourContracts] AS M
                WHERE  M.[ContractID] = @MainID
                AND    M.[Active] = 1;

            IF @DateFrom IS NULL OR @DateTo IS NULL OR @SalesFrom IS NULL OR @SalesTo IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The tour dates and the sales dates are required.';
            IF @DateFrom > @DateTo OR @SalesFrom > @SalesTo
                EXECUTE [system].[RaiseError] 400, 0, N'The begin date cannot be later than the end date.';
            IF @AdultRate < 0 OR @ChildRate < 0 OR @AgeFrom < 0 OR ISNULL(@AgeFrom, 0) > ISNULL(@AgeTo, 0)
                EXECUTE [system].[RaiseError] 400, 0, N'The rates or the child ages are not valid.';
            IF @MainID IS NULL AND @Signed > IIF(@DateFrom < @SalesFrom, @DateFrom, @SalesFrom)
                EXECUTE [system].[RaiseError] 400, 0,
                    N'The signed date cannot be later than the begin of the tour or sales dates.';
            IF NOT EXISTS (SELECT 1 FROM [common].[Company] AS Y
                           WHERE Y.[CompanyID] = @CompanyID AND Y.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The operation company is not valid.';
            IF @CategoryID = 14601
               AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS Y
                               WHERE Y.[CompanyID] = @ProviderID AND Y.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The supplier is not valid.';
            IF @CategoryID = 14604
               AND NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O
                               WHERE O.[OperatorID] = @OperatorID AND O.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [system].[Financials] AS F
                           WHERE F.[FinancialID] = @CurrencyID AND F.[FinancialType] = 1132 AND F.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The currency is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                           WHERE G.[GeographicID] = @AreaID AND G.[GeographicType] = 1119 AND G.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The operation region is not valid.';
            IF NOT EXISTS (SELECT 1 FROM [excursion].[TourContractOptions]() AS P
                           WHERE P.[ID] = @RateBaseID AND P.[Kind] = IIF(@MainID IS NULL, 'RateBase', 'Discount'))
                EXECUTE [system].[RaiseError] 400, 0, N'The calculation method is not valid.';
            IF @RateBaseID = 15980 AND (@AdultRate > 100 OR @ChildRate > 100)
                EXECUTE [system].[RaiseError] 400, 0, N'The discount cannot be more than 100 percent.';

            IF @MainID IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS M
                               WHERE  M.[ContractID] = @MainID
                               AND    @DateFrom >= M.[DateFrom] AND @DateTo <= M.[DateTo]
                               AND    @SalesFrom >= M.[SalesFrom] AND @SalesTo <= M.[SalesTo])
                EXECUTE [system].[RaiseError] 422, 0, N'The promotion dates must be within the contract dates.';

            IF EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS P
                       WHERE  P.[MainID] = @ContractID AND P.[Active] = 1 AND @Request = 'UPDATE'
                       AND   (P.[DateFrom] < @DateFrom OR P.[DateTo] > @DateTo
                              OR P.[SalesFrom] < @SalesFrom OR P.[SalesTo] > @SalesTo))
                EXECUTE [system].[RaiseError] 422, 0,
                    N'The contract has a promotion outside these dates. Change the promotion first.';

            -- Var olan bir çakışma, onu etkilemeyen bir değişikliği (ör. not) engellemez.
            IF @Request = 'CREATE'
               OR EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                          WHERE  C.[ContractID] = @ContractID
                          AND NOT EXISTS (SELECT C.[CompanyID], C.[ProviderID], C.[OperatorID], C.[CurrencyID],
                                                 C.[AreaID], C.[RateBaseID], C.[DateFrom], C.[DateTo], C.[SalesFrom],
                                                 C.[SalesTo]
                                          INTERSECT
                                          SELECT @CompanyID, @ProviderID, @OperatorID, @CurrencyID, @AreaID,
                                                 @RateBaseID, @DateFrom, @DateTo, @SalesFrom, @SalesTo))
            BEGIN
                SELECT TOP (1) @Text = CONCAT(N'The dates overlap with record ', C.[ContractID], N'.')
                FROM   [excursion].[TourContracts] AS C
                WHERE  C.[Active] = 1
                AND    C.[CategoryID] = @CategoryID
                AND   (@Request = 'CREATE' OR C.[ContractID] <> @ContractID)
                AND    C.[CompanyID] = @CompanyID
                AND    ISNULL(C.[ProviderID], 0) = ISNULL(@ProviderID, 0)
                AND    ISNULL(C.[OperatorID], 0) = ISNULL(@OperatorID, 0)
                AND    C.[CurrencyID] = @CurrencyID
                AND    C.[AreaID] = @AreaID
                AND   (@MainID IS NULL OR (C.[MainID] = @MainID AND C.[RateBaseID] = @RateBaseID))
                AND    C.[DateFrom] <= @DateTo AND C.[DateTo] >= @DateFrom
                AND    C.[SalesFrom] <= @SalesTo AND C.[SalesTo] >= @SalesFrom
                ORDER BY C.[ContractID] DESC;

                IF @Text IS NOT NULL
                    EXECUTE [system].[RaiseError] 409, 0, @Text;
            END;
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF @SourceID IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                               WHERE  C.[ContractID] = @SourceID AND C.[Active] = 1 AND C.[CategoryID] = @CategoryID
                               AND   (@MainID IS NULL OR C.[MainID] = @MainID)
                               AND   (@CategoryID <> 14601 OR C.[ProviderID] = @ProviderID))
                EXECUTE [system].[RaiseError] 400, 0, N'The prices cannot be copied from this record.';

            SET @ContractID = NEXT VALUE FOR [excursion].[TourContractID];

            INSERT INTO [excursion].[TourContracts]
                   ([ContractID], [CategoryID], [MainID], [CompanyID], [ProviderID], [OperatorID], [CurrencyID],
                    [RateBaseID], [AreaID], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed], [AdultRate],
                    [ChildRate], [AgeFrom], [AgeTo], [Notes], [CreatedBy], [CreatedTerminal])
            VALUES (@ContractID, @CategoryID, @MainID, @CompanyID,
                    IIF(@CategoryID IN (14601, 14606), @ProviderID, NULL),
                    IIF(@CategoryID IN (14604, 14605), @OperatorID, NULL), @CurrencyID, @RateBaseID, @AreaID,
                    @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed, ISNULL(@AdultRate, 0), ISNULL(@ChildRate, 0),
                    ISNULL(@AgeFrom, 0), ISNULL(@AgeTo, 0), ISNULL(@Notes, N''), @UserId, @UserTerminal);

            IF @SourceID IS NOT NULL
                EXECUTE [excursion].[AddTourPrices] @ContractID = @ContractID, @SourceID = @SourceID,
                                                    @UserId = @UserId, @UserTerminal = @UserTerminal;
            IF @MainID IS NULL
                EXECUTE [excursion].[AddTourPrices] @ContractID = @ContractID, @UserId = @UserId,
                                                    @UserTerminal = @UserTerminal;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            -- Promosyonlar tarafı, dövizi ve bölgeyi kontrattan alır.
            UPDATE [excursion].[TourContracts]
            SET    [CompanyID] = @CompanyID, [CurrencyID] = @CurrencyID, [AreaID] = @AreaID,
                   [ProviderID] = IIF([ProviderID] IS NULL, NULL, @ProviderID),
                   [OperatorID] = IIF([OperatorID] IS NULL, NULL, @OperatorID),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [MainID] = @ContractID
            AND    [Active] = 1
            AND    NOT EXISTS (SELECT [CompanyID], [CurrencyID], [AreaID], ISNULL([ProviderID], [OperatorID])
                               INTERSECT
                               SELECT @CompanyID, @CurrencyID, @AreaID,
                                      IIF(@CategoryID = 14601, @ProviderID, @OperatorID));

            UPDATE [excursion].[TourContracts]
            SET    [CompanyID] = @CompanyID,
                   [ProviderID] = IIF([ProviderID] IS NULL, NULL, @ProviderID),
                   [OperatorID] = IIF([OperatorID] IS NULL, NULL, @OperatorID),
                   [CurrencyID] = @CurrencyID, [RateBaseID] = @RateBaseID, [AreaID] = @AreaID,
                   [DateFrom] = @DateFrom, [DateTo] = @DateTo, [SalesFrom] = @SalesFrom, [SalesTo] = @SalesTo,
                   [Signed] = @Signed, [AdultRate] = @AdultRate, [ChildRate] = @ChildRate, [AgeFrom] = @AgeFrom,
                   [AgeTo] = @AgeTo, [Notes] = @Notes,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ContractID] = @ContractID;

            IF @CategoryID = 14604 AND (@AgeFrom <> @OldAgeFrom OR @AgeTo <> @OldAgeTo)
                UPDATE [excursion].[TourSales]
                SET    [AgeFrom] = @AgeFrom, [AgeTo] = @AgeTo,
                       [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID
                AND    [Active] = 1
                AND    [AgeFrom] = @OldAgeFrom
                AND    [AgeTo] = @OldAgeTo;

            IF @CategoryID = 14601 AND @ProviderID <> @OldProvider
                EXECUTE [excursion].[AddTourPrices] @ContractID = @ContractID, @UserId = @UserId,
                                                    @UserTerminal = @UserTerminal;
        END
        ELSE
        BEGIN
            DECLARE @Deleted TABLE ([ContractID] int NOT NULL PRIMARY KEY);
            INSERT INTO @Deleted ([ContractID])
            SELECT C.[ContractID]
            FROM   [excursion].[TourContracts] AS C
            WHERE  C.[Active] = 1
            AND    @ContractID IN (C.[ContractID], C.[MainID]);

            UPDATE T
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [excursion].[TourCosts] AS T
                   INNER JOIN @Deleted AS D
                           ON D.[ContractID] = T.[ContractID]
            WHERE  T.[Active] = 1;

            UPDATE T
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [excursion].[TourSales] AS T
                   INNER JOIN @Deleted AS D
                           ON D.[ContractID] = T.[ContractID]
            WHERE  T.[Active] = 1;

            UPDATE T
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [excursion].[TourShares] AS T
                   INNER JOIN @Deleted AS D
                           ON D.[ContractID] = T.[ContractID]
            WHERE  T.[Active] = 1;

            UPDATE T
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [excursion].[TourContracts] AS T
                   INNER JOIN @Deleted AS D
                           ON D.[ContractID] = T.[ContractID]
            WHERE  T.[Active] = 1;

        END;

        COMMIT TRANSACTION;

        SELECT @ContractID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* Kontratın ya da promosyonun alış fiyatları.
   @View = 0: fiyat satırları
   @View = 1: eklenebilecek hizmetler (kontratta tedarikçinin, promosyonda kontratın fiyatı olan hizmetleri) */
CREATE OR ALTER PROCEDURE [excursion].[GetTourCostsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @ContractID  int        = 0,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CategoryID int;
    DECLARE @MainID     int;
    DECLARE @ProviderID int;

    SELECT @CategoryID = C.[CategoryID], @MainID = C.[MainID], @ProviderID = C.[ProviderID]
    FROM   [excursion].[TourContracts] AS C
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1
    AND    C.[CategoryID] IN (14601, 14606);

    SET @CategoryID = ISNULL(@CategoryID, 14601);
    EXECUTE [excursion].[RequireTourContractGrant] @UserId, @CategoryID, 10444;

    IF @View = 1
    BEGIN
        SELECT E.[ExcursionID] AS [ID], ISNULL(E.[ExcursionCode], N'') AS [Code],
               ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [Name]
        FROM   [common].[Excursions] AS E
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
        WHERE  E.[Active] = 1
        AND   ((@MainID IS NULL AND E.[InvoicingID] = @ProviderID AND E.[CategoryID] IN (10403, 10404, 10409))
               OR EXISTS (SELECT 1 FROM [excursion].[TourCosts] AS M
                          WHERE  M.[ContractID] = @MainID AND M.[ProductID] = E.[ExcursionID] AND M.[Active] = 1
                          AND    M.[Adult] + M.[Single] + M.[Extra] + M.[Child] > 0))
        AND    NOT EXISTS (SELECT 1 FROM [excursion].[TourCosts] AS X
                           WHERE X.[ContractID] = @ContractID AND X.[ProductID] = E.[ExcursionID] AND X.[Active] = 1)
        ORDER BY [Name], [ID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT T.[CostID], T.[ContractID], T.[ProductID],
           ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ProductName], T.[Adult], T.[Single], T.[Extra],
           T.[AgeFrom], T.[AgeTo], T.[Child], T.[Vat], CONVERT(bigint, T.[Version]) AS [RowVersion]
    FROM   [excursion].[TourCosts] AS T
           INNER JOIN [common].[Excursions] AS E
                   ON E.[ExcursionID] = T.[ProductID]
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
    WHERE  T.[ContractID] = @ContractID
    AND    T.[Active] = 1
    ORDER BY [ProductName], T.[CostID];
END
GO

/* Tek fiyat satırı. Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourCostsItem]
(
    @CostID int,
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, 14601, 10444;

    SELECT T.[CostID], T.[ContractID], T.[ProductID], T.[Adult], T.[Single], T.[Extra], T.[AgeFrom],
           T.[AgeTo], T.[Child], T.[Vat], CONVERT(bigint, T.[Version]) AS [RowVersion]
    FROM   [excursion].[TourCosts] AS T
    WHERE  T.[CostID] = @CostID
    AND    T.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE.
   CREATE: @ContractID kontratına @ProductID hizmetini ekler; verilmezse bütün eksikleri. ItemID:
           eklenen ilk satır. Eklenecek satır yoksa 422.
   UPDATE: gönderilmeyen alan korunur. Yalnızca @Adult gönderilirse Single ve Extra aynı, Child kontratın çocuk oranında
           olur. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTourCosts]
(
    @CostID       int,
    @ContractID   int            = NULL,
    @ProductID    int            = NULL,
    @Adult        decimal(15, 2) = NULL,
    @Single       decimal(15, 2) = NULL,
    @Extra        decimal(15, 2) = NULL,
    @Child        decimal(15, 2) = NULL,
    @AgeFrom      decimal(5, 2)  = NULL,
    @AgeTo        decimal(5, 2)  = NULL,
    @Vat          decimal(5, 2)  = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @Added      int;
    DECLARE @RowVer     bigint;
    DECLARE @LastID     int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, 14601, @GrantLevel;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTourContractWrite];

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                           WHERE  C.[ContractID] = @ContractID AND C.[Active] = 1
                           AND    C.[CategoryID] IN (14601, 14606))
                EXECUTE [system].[RaiseError] 404, 0, N'The contract was not found.';

            SET @ProductID = NULLIF(@ProductID, 0);
            SET @LastID = ISNULL((SELECT MAX(T.[CostID]) FROM [excursion].[TourCosts] AS T), 0);

            EXECUTE [excursion].[AddTourPrices] @ContractID = @ContractID, @ProductID = @ProductID,
                                                @UserId = @UserId, @UserTerminal = @UserTerminal,
                                                @Added = @Added OUTPUT;
            IF @Added = 0
                EXECUTE [system].[RaiseError] 422, 0, N'There is no price row to add.';

            SELECT @CostID = MIN(T.[CostID])
            FROM   [excursion].[TourCosts] AS T
            WHERE  T.[ContractID] = @ContractID
            AND    T.[Active] = 1
            AND    T.[CostID] > @LastID;
        END
        ELSE
        BEGIN
            SELECT @RowVer = CONVERT(bigint, T.[Version])
            FROM   [excursion].[TourCosts] AS T WITH (UPDLOCK, HOLDLOCK)
            WHERE  T.[CostID] = @CostID
            AND    T.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'UPDATE'
        BEGIN
            IF @Adult < 0 OR @Single < 0 OR @Extra < 0 OR @Child < 0 OR @Vat NOT BETWEEN 0 AND 100
                EXECUTE [system].[RaiseError] 400, 0, N'The prices are not valid.';
            IF EXISTS (SELECT 1 FROM [excursion].[TourCosts] AS T
                       WHERE  T.[CostID] = @CostID
                       AND   (ISNULL(@AgeFrom, T.[AgeFrom]) < 0
                              OR ISNULL(@AgeFrom, T.[AgeFrom]) > ISNULL(@AgeTo, T.[AgeTo])))
                EXECUTE [system].[RaiseError] 400, 0, N'The child ages are not valid.';

            IF @Adult IS NOT NULL AND @Single IS NULL AND @Extra IS NULL AND @Child IS NULL
                SELECT @Single = @Adult,
                       @Extra  = @Adult,
                       @Child  = ROUND(@Adult * ISNULL(M.[ChildRate], C.[ChildRate]) / 100, 2)
                FROM   [excursion].[TourCosts] AS T
                       INNER JOIN [excursion].[TourContracts] AS C
                               ON C.[ContractID] = T.[ContractID]
                       LEFT JOIN [excursion].[TourContracts] AS M
                              ON M.[ContractID] = C.[MainID]
                WHERE  T.[CostID] = @CostID;

            UPDATE T
            SET    [Adult] = ISNULL(@Adult, T.[Adult]), [Single] = ISNULL(@Single, T.[Single]),
                   [Extra] = ISNULL(@Extra, T.[Extra]), [Child] = ISNULL(@Child, T.[Child]),
                   [AgeFrom] = ISNULL(@AgeFrom, T.[AgeFrom]), [AgeTo] = ISNULL(@AgeTo, T.[AgeTo]),
                   [Vat] = ISNULL(@Vat, T.[Vat]),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            FROM   [excursion].[TourCosts] AS T
            WHERE  T.[CostID] = @CostID;
        END
        ELSE IF @Request = 'DELETE'
            UPDATE [excursion].[TourCosts]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [CostID] = @CostID;

        COMMIT TRANSACTION;

        SELECT @CostID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* Kontratın ya da promosyonun satış fiyatları.
   @View = 0: fiyat satırları (tur x bölge)
   @View = 1: eklenebilecek turlar; kontratta aktif turlar, promosyonda kontratın fiyatı olan turlar
   @View = 2: @ExcursionID turuna eklenebilecek bölgeler */
CREATE OR ALTER PROCEDURE [excursion].[GetTourSalesList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @ContractID  int        = 0,
    @ExcursionID int        = 0,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CategoryID int;
    DECLARE @MainID     int;
    DECLARE @ProviderID int;

    SELECT @CategoryID = C.[CategoryID], @MainID = C.[MainID], @ProviderID = C.[ProviderID]
    FROM   [excursion].[TourContracts] AS C
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1
    AND    C.[CategoryID] IN (14604, 14605);

    SET @CategoryID = ISNULL(@CategoryID, 14604);
    EXECUTE [excursion].[RequireTourContractGrant] @UserId, @CategoryID, 10444;

    IF @View = 1
    BEGIN
        SELECT E.[ExcursionID] AS [ID], ISNULL(E.[ExcursionCode], N'') AS [Code],
               ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [Name]
        FROM   [common].[Excursions] AS E
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
        WHERE  E.[Active] = 1
        AND    E.[CategoryID] = 10402
        AND    @ProviderID IS NULL
        AND   ((@MainID IS NULL AND E.[Status] = 1)
               OR EXISTS (SELECT 1 FROM [excursion].[TourSales] AS M
                          WHERE  M.[ContractID] = @MainID AND M.[ExcursionID] = E.[ExcursionID] AND M.[Active] = 1
                          AND    M.[Adult] + M.[Single] + M.[Extra] + M.[Child] > 0))
        AND    NOT EXISTS (SELECT 1 FROM [excursion].[TourSales] AS X
                           WHERE  X.[ContractID] = @ContractID AND X.[ExcursionID] = E.[ExcursionID]
                           AND    X.[Active] = 1)
        ORDER BY [Name], [ID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 2
    BEGIN
        SELECT G.[GeographicID] AS [ID], ISNULL(G.[GeographicCode], N'') AS [Code],
               ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [Name]
        FROM   [system].[Geographics] AS G
               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
        WHERE  G.[GeographicType] = 1114
        AND    G.[Active] = 1
        AND   (@MainID IS NULL
               OR EXISTS (SELECT 1 FROM [excursion].[TourSales] AS M
                          WHERE  M.[ContractID] = @MainID AND M.[ExcursionID] = @ExcursionID
                          AND    M.[RegionID] = G.[GeographicID] AND M.[Active] = 1
                          AND    M.[Adult] + M.[Single] + M.[Extra] + M.[Child] > 0))
        AND    NOT EXISTS (SELECT 1 FROM [excursion].[TourSales] AS X
                           WHERE  X.[ContractID] = @ContractID AND X.[ExcursionID] = @ExcursionID
                           AND    X.[RegionID] = G.[GeographicID] AND X.[Active] = 1)
        ORDER BY [Name], [ID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT T.[SaleID], T.[ContractID], T.[ExcursionID],
           ISNULL(NULLIF(EN.TextUser, N''), ISNULL(EN.TextEN, N'')) AS [ExcursionName], T.[RegionID],
           ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [RegionName], T.[Adult], T.[Single], T.[Extra],
           T.[AgeFrom], T.[AgeTo], T.[Child], CONVERT(bigint, T.[Version]) AS [RowVersion]
    FROM   [excursion].[TourSales] AS T
           INNER JOIN [common].[Excursions] AS E
                   ON E.[ExcursionID] = T.[ExcursionID]
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS EN
           INNER JOIN [system].[Geographics] AS G
                   ON G.[GeographicID] = T.[RegionID]
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
    WHERE  T.[ContractID] = @ContractID
    AND    T.[Active] = 1
    ORDER BY [ExcursionName], T.[ExcursionID], [RegionName], T.[SaleID];
END
GO

/* Tek fiyat satırı. Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourSalesItem]
(
    @SaleID int,
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, 14604, 10444;

    SELECT T.[SaleID], T.[ContractID], T.[ExcursionID], T.[RegionID], T.[Adult], T.[Single], T.[Extra], T.[AgeFrom],
           T.[AgeTo], T.[Child], CONVERT(bigint, T.[Version]) AS [RowVersion]
    FROM   [excursion].[TourSales] AS T
    WHERE  T.[SaleID] = @SaleID
    AND    T.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE.
   CREATE: @ContractID kontratına @ExcursionID turunu (@RegionID verilirse yalnızca o bölgeyi) ekler; verilmezse bütün
           eksikleri. ItemID: eklenen ilk satır. Eklenecek satır yoksa 422.
   UPDATE: gönderilmeyen alan korunur. Yalnızca @Adult gönderilirse Single ve Extra aynı, Child kontratın çocuk oranında
           olur; turun bu kontrattaki yetişkin fiyatı 0 olan öteki bölgeleri de aynı fiyatı alır. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTourSales]
(
    @SaleID       int,
    @ContractID   int            = NULL,
    @ExcursionID  int            = NULL,
    @RegionID     int            = NULL,
    @Adult        decimal(15, 2) = NULL,
    @Single       decimal(15, 2) = NULL,
    @Extra        decimal(15, 2) = NULL,
    @Child        decimal(15, 2) = NULL,
    @AgeFrom      decimal(5, 2)  = NULL,
    @AgeTo        decimal(5, 2)  = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @Added      int;
    DECLARE @RowVer     bigint;
    DECLARE @LastID     int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, 14604, @GrantLevel;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTourContractWrite];

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                           WHERE  C.[ContractID] = @ContractID AND C.[Active] = 1
                           AND    C.[CategoryID] IN (14604, 14605))
                EXECUTE [system].[RaiseError] 404, 0, N'The contract was not found.';

            SET @ExcursionID = NULLIF(@ExcursionID, 0);
            SET @RegionID    = NULLIF(@RegionID, 0);
            SET @LastID = ISNULL((SELECT MAX(T.[SaleID]) FROM [excursion].[TourSales] AS T), 0);

            EXECUTE [excursion].[AddTourPrices] @ContractID = @ContractID, @ProductID = @ExcursionID,
                                                @RegionID = @RegionID,
                                                @UserId = @UserId, @UserTerminal = @UserTerminal,
                                                @Added = @Added OUTPUT;
            IF @Added = 0
                EXECUTE [system].[RaiseError] 422, 0,
                    N'There is no price row to add. Check the regions on the tour card.';

            SELECT @SaleID = MIN(T.[SaleID])
            FROM   [excursion].[TourSales] AS T
            WHERE  T.[ContractID] = @ContractID
            AND    T.[Active] = 1
            AND    T.[SaleID] > @LastID;
        END
        ELSE
        BEGIN
            SELECT @RowVer = CONVERT(bigint, T.[Version])
            FROM   [excursion].[TourSales] AS T WITH (UPDLOCK, HOLDLOCK)
            WHERE  T.[SaleID] = @SaleID
            AND    T.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'UPDATE'
        BEGIN
            IF @Adult < 0 OR @Single < 0 OR @Extra < 0 OR @Child < 0
                EXECUTE [system].[RaiseError] 400, 0, N'The prices are not valid.';
            IF EXISTS (SELECT 1 FROM [excursion].[TourSales] AS T
                       WHERE  T.[SaleID] = @SaleID
                       AND   (ISNULL(@AgeFrom, T.[AgeFrom]) < 0
                              OR ISNULL(@AgeFrom, T.[AgeFrom]) > ISNULL(@AgeTo, T.[AgeTo])))
                EXECUTE [system].[RaiseError] 400, 0, N'The child ages are not valid.';

            IF @Adult IS NOT NULL AND @Single IS NULL AND @Extra IS NULL AND @Child IS NULL
                SELECT @Single = @Adult,
                       @Extra  = @Adult,
                       @Child  = ROUND(@Adult * ISNULL(M.[ChildRate], C.[ChildRate]) / 100, 2)
                FROM   [excursion].[TourSales] AS T
                       INNER JOIN [excursion].[TourContracts] AS C
                               ON C.[ContractID] = T.[ContractID]
                       LEFT JOIN [excursion].[TourContracts] AS M
                              ON M.[ContractID] = C.[MainID]
                WHERE  T.[SaleID] = @SaleID;

            UPDATE T
            SET    [Adult] = ISNULL(@Adult, T.[Adult]), [Single] = ISNULL(@Single, T.[Single]),
                   [Extra] = ISNULL(@Extra, T.[Extra]), [Child] = ISNULL(@Child, T.[Child]),
                   [AgeFrom] = ISNULL(@AgeFrom, T.[AgeFrom]), [AgeTo] = ISNULL(@AgeTo, T.[AgeTo]),
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            FROM   [excursion].[TourSales] AS T
            WHERE  T.[SaleID] = @SaleID;

            IF @Adult > 0
                UPDATE X
                SET    [Adult] = T.[Adult], [Single] = T.[Single], [Extra] = T.[Extra], [Child] = T.[Child],
                       [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
                FROM   [excursion].[TourSales] AS T
                       INNER JOIN [excursion].[TourSales] AS X
                               ON  X.[ContractID] = T.[ContractID]
                               AND X.[ExcursionID] = T.[ExcursionID]
                               AND X.[SaleID] <> T.[SaleID]
                               AND X.[Adult] = 0
                               AND X.[Active] = 1
                WHERE  T.[SaleID] = @SaleID;
        END
        ELSE IF @Request = 'DELETE'
            UPDATE [excursion].[TourSales]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [SaleID] = @SaleID;

        COMMIT TRANSACTION;

        SELECT @SaleID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* Satış kontratını ya da promosyonunu kullanabilen diğer operatörler.
   @View = 0: paylaşımlar; tarih boşsa kontratın tarihi gösterilir. @View = 1: eklenebilecek operatörler. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourSharesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @View       tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, 14604, 10444;

    IF @View = 1
    BEGIN
        SELECT O.[OperatorID] AS [ID], ISNULL(O.[OperatorCode], N'') AS [Code],
               ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [Name]
        FROM   [common].[Operators] AS O
               OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
        WHERE  O.[Active] = 1
        AND    O.[Status] = 1
        AND    NOT EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                           WHERE C.[ContractID] = @ContractID AND C.[OperatorID] = O.[OperatorID])
        AND    NOT EXISTS (SELECT 1 FROM [excursion].[TourShares] AS S
                           WHERE  S.[ContractID] = @ContractID AND S.[OperatorID] = O.[OperatorID] AND S.[Active] = 1)
        ORDER BY [Name], [ID];

        RETURN;
    END;

    SELECT S.[ShareID], S.[ContractID], S.[OperatorID], ISNULL(O.[OperatorCode], N'') AS [OperatorCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [OperatorName],
           CONVERT(varchar(10), ISNULL(S.[DateFrom], C.[DateFrom]), 23) AS [DateFrom],
           CONVERT(varchar(10), ISNULL(S.[DateTo], C.[DateTo]), 23) AS [DateTo],
           CONVERT(varchar(10), ISNULL(S.[SalesFrom], C.[SalesFrom]), 23) AS [SalesFrom],
           CONVERT(varchar(10), ISNULL(S.[SalesTo], C.[SalesTo]), 23) AS [SalesTo]
    FROM   [excursion].[TourShares] AS S
           INNER JOIN [excursion].[TourContracts] AS C
                   ON C.[ContractID] = S.[ContractID]
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = S.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
    WHERE  S.[ContractID] = @ContractID
    AND    S.[Active] = 1
    ORDER BY [OperatorName], S.[ShareID];
END
GO

/* Tek paylaşım; tarih boşsa kontratın tarihidir. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourSharesItem]
(
    @ShareID int,
    @UserId  int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, 14604, 10444;

    SELECT S.[ShareID], S.[ContractID], S.[OperatorID], CONVERT(varchar(10), S.[DateFrom], 23) AS [DateFrom],
           CONVERT(varchar(10), S.[DateTo], 23) AS [DateTo], CONVERT(varchar(10), S.[SalesFrom], 23) AS [SalesFrom],
           CONVERT(varchar(10), S.[SalesTo], 23) AS [SalesTo]
    FROM   [excursion].[TourShares] AS S
    WHERE  S.[ShareID] = @ShareID
    AND    S.[Active] = 1;
END
GO

/* @Request: CREATE (kontrat + operatör) | UPDATE (paylaşımın tarihleri; boş tarih kontratın tarihidir) | DELETE. */
CREATE OR ALTER PROCEDURE [excursion].[CrudTourShares]
(
    @ShareID      int,
    @ContractID   int         = NULL,
    @OperatorID   int         = NULL,
    @DateFrom     date        = NULL,
    @DateTo       date        = NULL,
    @SalesFrom    date        = NULL,
    @SalesTo      date        = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [excursion].[RequireTourContractGrant] @UserId, 14604, @GrantLevel;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [excursion].[BeginTourContractWrite];

        IF @Request <> 'CREATE'
        BEGIN
            SET @ContractID = NULL;
            SELECT @ContractID = S.[ContractID]
            FROM   [excursion].[TourShares] AS S WITH (UPDLOCK, HOLDLOCK)
            WHERE  S.[ShareID] = @ShareID
            AND    S.[Active] = 1;
        END;

        IF NOT EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                       WHERE C.[ContractID] = @ContractID AND C.[Active] = 1 AND C.[CategoryID] IN (14604, 14605))
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request <> 'DELETE'
           AND EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                       WHERE  C.[ContractID] = @ContractID
                       AND   (ISNULL(@DateFrom, C.[DateFrom]) > ISNULL(@DateTo, C.[DateTo])
                              OR ISNULL(@SalesFrom, C.[SalesFrom]) > ISNULL(@SalesTo, C.[SalesTo])
                              OR @DateFrom < C.[DateFrom] OR @DateTo > C.[DateTo]
                              OR @SalesFrom < C.[SalesFrom] OR @SalesTo > C.[SalesTo]))
            EXECUTE [system].[RaiseError] 400, 22421, N'The sharing dates must be within the contract dates.';

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O
                           WHERE O.[OperatorID] = @OperatorID AND O.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';
            IF EXISTS (SELECT 1 FROM [excursion].[TourContracts] AS C
                       WHERE C.[ContractID] = @ContractID AND C.[OperatorID] = @OperatorID)
               OR EXISTS (SELECT 1 FROM [excursion].[TourShares] AS S
                          WHERE S.[ContractID] = @ContractID AND S.[OperatorID] = @OperatorID AND S.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The operator already uses this contract.';

            SET @ShareID = NEXT VALUE FOR [excursion].[TourShareID];

            INSERT INTO [excursion].[TourShares]
                   ([ShareID], [ContractID], [OperatorID], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [CreatedBy],
                    [CreatedTerminal])
            VALUES (@ShareID, @ContractID, @OperatorID, @DateFrom, @DateTo, @SalesFrom, @SalesTo, @UserId,
                    @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [excursion].[TourShares]
            SET    [DateFrom] = @DateFrom, [DateTo] = @DateTo, [SalesFrom] = @SalesFrom, [SalesTo] = @SalesTo,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ShareID] = @ShareID;
        ELSE
            UPDATE [excursion].[TourShares]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ShareID] = @ShareID;

        COMMIT TRANSACTION;

        SELECT @ShareID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO

/* Ekran metinleri (label, 1003). Web metinleri İngilizcesiyle eşler; numara koda yazılmaz. Masaüstünün aynı
   metinleri tr.json'dadır. Yalnızca İngilizcesi label'larda olmayan metin eklenir. */
IF EXISTS (SELECT 1
           FROM   [system].[Captions] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CaptionID]')
           WHERE  C.[CaptionID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CaptionID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Captions were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    INSERT INTO [system].[Captions]
        ([CaptionID], [CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level],
         [IconID])
    SELECT NEXT VALUE FOR [system].[CaptionID] OVER (ORDER BY V.[Order]),
           1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1901, N'Promotion Prices', N'Promosyon Fiyatları'),
                (1902, N'Promotion Operators', N'Promosyon Operatörleri'),
                (1903, N'Add Tour', N'Tur Ekle'),
                (1904, N'Add Service', N'Hizmet Ekle'),
                (1905, N'Add Operator', N'Operatör Ekle'),
                (1906, N'Child %', N'Çocuk %'),
                (1907, N'Adult Discount', N'Yetişkin İndirimi'),
                (1908, N'Child Discount', N'Çocuk İndirimi'),
                (1909, N'Copy Prices From', N'Fiyatları Kopyala'),
                (1910, N'Tour Contract', N'Tur Kontratı'),
                (1911, N'Promotion', N'Promosyon'),
                (1912, N'Tour contracts are still entered in the old system. This screen is view only.',
                 N'Tur kontratları hâlâ eski sistemde giriliyor. Bu ekran yalnızca görüntüler.'),
                (1913, N'Edit', N'Düzenle')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                              CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                       WHERE  C.[CaptionType] = 1003
                       AND    C.[Active] = 1
                       AND    T.TextEN = V.[NameEN]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1901 AND 1913
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: iki form da tur kontratı ekranını açar; tür tarafı seçer (1 alış, 2 satış). */
UPDATE S
SET    [Details]         = CONCAT(N'{"screen":{"source":"cores","entity":"tourcontracts","type":',
                                  V.[EntityType], N'}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 150',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10254, 1), (10257, 2)) AS V ([FormID], [EntityType])
               ON V.[FormID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'tourcontracts'
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[EntityType]);
GO

/* Kontrol: iki menü kaydı ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10254, 10257)
ORDER BY S.[SystemID];
GO
