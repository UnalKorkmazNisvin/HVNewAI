/* ============================================================================
   HappyVerse - Otel kontratlarının eski sistemden aktarımı (HAPPYCONTRACTS.tscontract -> [contract]; 25.12.2026)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 093 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldContracts];               -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [contract].[ImportOldContracts] @Apply = 1;    -- aktarır
              Eski veritabanı aynı sunucudadır; çalıştıran kullanıcının HAPPYCONTRACTS'ta okuma yetkisi olmalıdır.
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca değişen satır yazılır; eskide silinen kontrat, revizyon ve
              paylaşım burada da Active = 9 olur. Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : yaz 2026 ve sonrası (aşağıdaki sezon eşlemesi). Kontrat = eski MainID, revizyon = eski ContractID.
   @CompanyID: bütün kontratların şirketi; eski tabloda şirket bilgisi yoktur. Verilmezse 'ContractCompanyID' (093).
   Koruma   : [system].[SystemParameters] 'ContractEntryOpen' = 1 ise çalışmaz (422); kaynakta kapsamdaki kontrat hiç
              yoksa durur, böylece boş bir kaynak bütün kontratları silmez. Yalnızca eski numaralı kayıtlara
              (< 1.000.001) dokunur.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) aktarılmayan kontrat ve revizyonlar, nedeniyle
              3) gözden geçirilecek kayıtlar (aktarılmıştır).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldContracts]
(
    @CompanyID int = NULL,
    @Apply     bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID int         = 1000001;   -- yeni numaraların başlangıcı (093, sequence'ler)
    DECLARE @Terminal   varchar(60) = 'IMPORT';
    DECLARE @Result     int;

    -- Tablo değişkenleri ROLLBACK'ten etkilenmez: denemede de sayılar raporlanır.
    DECLARE @Counts   TABLE ([No] int IDENTITY(1, 1), [Table] varchar(40), [Action] varchar(12), [Rows] int);
    DECLARE @Skipped  TABLE ([OldContractID] int, [MainID] int, [Reason] varchar(40), [Detail] nvarchar(200));
    DECLARE @Warnings TABLE ([Kind] varchar(40), [ContractID] int, [Detail] nvarchar(200));

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are entered in this system now; the import is closed.';

    IF @CompanyID IS NULL
        SELECT @CompanyID = P.[IntValue] FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'ContractCompanyID';

    IF NOT EXISTS (SELECT 1 FROM [common].[Company] AS Y WHERE Y.[CompanyID] = @CompanyID AND Y.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The company is not valid; give @CompanyID or set ContractCompanyID.';

    -- Eski sezon -> [system].[Commons] (1197). Eşleme kontrat tarihlerinden çıkarılmıştır.
    CREATE TABLE #Seasons ([OldID] int NOT NULL PRIMARY KEY, [SeasonID] int NOT NULL);
    INSERT INTO #Seasons ([OldID], [SeasonID])
    VALUES (254684, 131685),     -- S2026
           (254685, 131686),     -- W2026
           (472344, 131688),     -- S2027
           (3684009, 131701),    -- W2027
           (3684132, 131702);    -- S2028

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        /* ---------- Kaynak ---------- */
        SELECT O.[ContractID], O.[MainID], O.[HotelID], O.[OperatorID], M.[SeasonID], O.[BoardID], O.[CurrencyID],
               O.[UsageID], O.[MarketID], O.[BuyingID], O.[ApplicationID], O.[PricingID], O.[DurationID],
               O.[ChildrenID], O.[PaymentID], O.[PaymentDayID], O.[PaymentDay],
               CONVERT(decimal(5, 2), ISNULL(O.[InfantAge], 0)) AS [InfantAge], O.[MinRooms],
               O.[MinStays] AS [MinStay], O.[IsDirectPayment], O.[IsExporting], O.[IsShareable], O.[IsSharing],
               O.[SignedBy], O.[HotelSignedBy], O.[HotelSignedByEx], O.[TruvaID], O.[ReferenceID],
               IIF(O.[ContractID] = O.[MainID], 0, O.[SpareCount]) AS [RevisionNo], O.[DateFrom], O.[DateTo],
               O.[SalesFrom], O.[SalesTo], IIF(O.[Signed] < '19010101', NULL, O.[Signed]) AS [Signed], O.[Status],
               O.[SpareStatus] AS [HotelStatus], O.[Notes], O.[Remarks], O.[MarketCodes], O.[Details],
               IIF(O.[OperationByID] <> O.[OperatorID] OR O.[PaymentByID] <> O.[OperatorID]
                   OR O.[AccountingID] <> O.[OperatorID], 1, 0) AS [OperatorDiffers],
               IIF(O.[Confirmed] <> O.[Signed] OR O.[Released] <> O.[Signed] OR O.[Prepared] <> O.[Signed],
                   1, 0) AS [SignedDiffers],
               CONVERT(varchar(40), NULL) AS [Reason]
        INTO   #Source
        FROM   [HAPPYCONTRACTS].[tscontract].[Contracts] AS O
               INNER JOIN #Seasons AS M
                       ON M.[OldID] = O.[SeasonID]
        WHERE  O.[IsActive] = 1;

        CREATE UNIQUE CLUSTERED INDEX [IX_Source] ON #Source ([ContractID]);

        IF NOT EXISTS (SELECT 1 FROM #Source AS S WHERE S.[ContractID] = S.[MainID])
            EXECUTE [system].[RaiseError] 422, 0, N'The old system has no contract in scope. Nothing was imported.';

        UPDATE S
        SET    [Reason] = CASE
                   WHEN S.[ContractID] >= @FirstNewID THEN 'NumberTooBig'
                   WHEN H.[HotelID] IS NULL           THEN 'HotelMissing'
                   WHEN O.[OperatorID] IS NULL        THEN 'OperatorMissing'
                   WHEN T.[CommonID] IS NULL          THEN 'SeasonMissing'
                   WHEN B.[CommonID] IS NULL          THEN 'BoardMissing'
                   WHEN F.[FinancialID] IS NULL       THEN 'CurrencyMissing'
                   WHEN G.[GeographicID] IS NULL      THEN 'MarketMissing'
                   WHEN S.[DateFrom] > S.[DateTo] OR S.[SalesFrom] > S.[SalesTo] THEN 'DatesReversed'
                   WHEN S.[PaymentDay] < 0 OR S.[MinRooms] < 0 OR S.[MinStay] < 0 OR S.[RevisionNo] < 0
                        OR S.[InfantAge] NOT BETWEEN 0 AND 18 OR S.[IsDirectPayment] > 1 OR S.[IsExporting] > 1
                        OR S.[IsShareable] > 1 OR S.[IsSharing] > 1 THEN 'ValueOutOfRange'
                   WHEN EXISTS (SELECT 1
                                FROM  (VALUES ('Usage', S.[UsageID]), ('Application', S.[ApplicationID]),
                                              ('Pricing', S.[PricingID]), ('Duration', S.[DurationID]),
                                              ('Children', S.[ChildrenID]), ('Payment', S.[PaymentID]),
                                              ('PaymentDay', S.[PaymentDayID]), ('Status', S.[Status]),
                                              ('HotelStatus', S.[HotelStatus])) AS V ([Kind], [ID])
                                WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractOptions]() AS P
                                                   WHERE P.[Kind] = V.[Kind] AND P.[ID] = V.[ID]))
                        THEN 'OptionUnknown'
               END
        FROM   #Source AS S
               LEFT JOIN [common].[Hotels] AS H ON H.[HotelID] = S.[HotelID]
               LEFT JOIN [common].[Operators] AS O ON O.[OperatorID] = S.[OperatorID]
               LEFT JOIN [system].[Commons] AS T ON T.[CommonID] = S.[SeasonID] AND T.[CommonType] = 1197
               LEFT JOIN [system].[Commons] AS B ON B.[CommonID] = S.[BoardID] AND B.[CommonType] = 1151
               LEFT JOIN [system].[Financials] AS F ON F.[FinancialID] = S.[CurrencyID] AND F.[FinancialType] = 1132
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = S.[MarketID] AND G.[GeographicType] IN (1112, 1123);

        -- Revizyon yalnızca aktarılan bir kontrata bağlanır; numarası kontrat içinde tek olmalıdır.
        UPDATE S
        SET    [Reason] = CASE WHEN M.[ContractID] IS NULL THEN 'MainNotInScope'
                               WHEN M.[Reason] IS NOT NULL THEN 'MainNotImported'
                               WHEN S.[RevisionNo] = 0 OR D.[Rows] > 1 THEN 'RevisionNoRepeated' END
        FROM   #Source AS S
               LEFT JOIN #Source AS M
                      ON  M.[ContractID] = S.[MainID]
                      AND M.[ContractID] = M.[MainID]
               OUTER APPLY (SELECT COUNT(*) AS [Rows] FROM #Source AS X
                            WHERE X.[MainID] = S.[MainID] AND X.[RevisionNo] = S.[RevisionNo]) AS D
        WHERE  S.[ContractID] <> S.[MainID]
        AND    S.[Reason] IS NULL;

        INSERT INTO @Skipped ([OldContractID], [MainID], [Reason], [Detail])
        SELECT S.[ContractID], S.[MainID], S.[Reason],
               CONCAT(N'Hotel ', S.[HotelID], N', operator ', S.[OperatorID], N', market ', S.[MarketID])
        FROM   #Source AS S
        WHERE  S.[Reason] IS NOT NULL;

        SELECT S.[ContractID], @CompanyID AS [CompanyID], S.[HotelID], S.[OperatorID], S.[SeasonID], S.[BoardID],
               S.[CurrencyID], S.[UsageID], S.[MarketID], B.[ContractID] AS [BuyingContractID], S.[ApplicationID],
               S.[PricingID], S.[DurationID], S.[ChildrenID], S.[PaymentID], S.[PaymentDayID], S.[PaymentDay],
               S.[InfantAge], S.[MinRooms], S.[MinStay], S.[IsDirectPayment], S.[IsExporting], S.[IsShareable],
               S.[IsSharing], S.[SignedBy], S.[HotelSignedBy], S.[HotelSignedByEx], S.[TruvaID], S.[ReferenceID]
        INTO   #Contracts
        FROM   #Source AS S
               LEFT JOIN #Source AS B
                      ON  B.[ContractID] = S.[BuyingID]
                      AND B.[ContractID] = B.[MainID]
                      AND B.[ContractID] <> S.[ContractID]
                      AND B.[UsageID] = 13806
                      AND B.[Reason] IS NULL
                      AND S.[UsageID] = 13807
        WHERE  S.[ContractID] = S.[MainID]
        AND    S.[Reason] IS NULL;

        CREATE UNIQUE CLUSTERED INDEX [IX_Contracts] ON #Contracts ([ContractID]);

        -- Paylaşım: yalnızca açık olanlar. Kontratın kendi operatörü ayrıca yazılmaz; kontratın tarihiyle aynı olan
        -- tarih NULL olur.
        SELECT X.[ShareID], X.[ContractID], X.[OperatorID], X.[SharingID],
               IIF(X.[Exporting] = 1, 1, 0) AS [IsExporting],
               NULLIF(X.[DateFrom], S.[DateFrom]) AS [DateFrom], NULLIF(X.[DateTo], S.[DateTo]) AS [DateTo],
               NULLIF(X.[SalesFrom], S.[SalesFrom]) AS [SalesFrom], NULLIF(X.[SalesTo], S.[SalesTo]) AS [SalesTo],
               X.[Remarks],
               CASE WHEN O.[OperatorID] IS NULL THEN 'ShareOperatorMissing'
                    WHEN X.[ShareID] >= @FirstNewID OR X.[SharingID] NOT IN (14319, 14321)
                         OR X.[DateFrom] > X.[DateTo] OR X.[SalesFrom] > X.[SalesTo] THEN 'ShareInvalid'
                    WHEN ROW_NUMBER() OVER (PARTITION BY X.[ContractID], X.[OperatorID]
                                            ORDER BY X.[ShareID] DESC) > 1 THEN 'ShareRepeated'
               END AS [Reason]
        INTO   #Shares
        FROM   [HAPPYCONTRACTS].[tscontract].[ContractShares] AS X
               INNER JOIN #Source AS S
                       ON S.[ContractID] = X.[ContractID]
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = X.[ContractID]
               LEFT JOIN [common].[Operators] AS O
                      ON O.[OperatorID] = X.[OperatorID]
        WHERE  X.[IsActive] = 1
        AND    X.[Status] = 1
        AND    X.[OperatorID] <> C.[OperatorID];

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT S.[Reason], S.[ContractID], CONCAT(N'Not imported: share ', S.[ShareID], N', operator ', S.[OperatorID])
        FROM   #Shares AS S
        WHERE  S.[Reason] IS NOT NULL;

        DELETE FROM #Shares WHERE [Reason] IS NOT NULL;
        CREATE UNIQUE CLUSTERED INDEX [IX_Shares] ON #Shares ([ShareID]);

        SELECT DISTINCT S.[ContractID], G.[GeographicID] AS [CountryID],
               CONVERT(nvarchar(20), J.[value]) COLLATE DATABASE_DEFAULT AS [Code]
        INTO   #Markets
        FROM   #Source AS S
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = S.[ContractID]
               CROSS APPLY OPENJSON(IIF(ISJSON(S.[MarketCodes]) = 1, S.[MarketCodes], N'[]')) AS J
               LEFT JOIN [system].[Geographics] AS G
                      ON  G.[GeographicType] = 1112
                      AND G.[GeographicCode] = CONVERT(nvarchar(20), J.[value]) COLLATE DATABASE_DEFAULT
                      AND G.[Active] = 1;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'CountryUnknown', M.[ContractID], CONCAT(N'Not imported: country code ', M.[Code])
        FROM   #Markets AS M
        WHERE  M.[CountryID] IS NULL;

        DELETE FROM #Markets WHERE [CountryID] IS NULL;

        SELECT S.[ContractID], V.[LineNo], V.[DaysBefore], V.[Nights]
        INTO   #Cancellations
        FROM   #Source AS S
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = S.[ContractID]
               CROSS APPLY OPENJSON(IIF(ISJSON(S.[Details]) = 1, S.[Details], '{}'))
                           WITH ([Day1] smallint, [Day2] smallint, [Day3] smallint, [Day4] smallint, [Day5] smallint,
                                 [NoShow1] smallint, [NoShow2] smallint, [NoShow3] smallint, [NoShow4] smallint,
                                 [NoShow5] smallint) AS D
               CROSS APPLY (VALUES (1, D.[Day1], D.[NoShow1]), (2, D.[Day2], D.[NoShow2]), (3, D.[Day3], D.[NoShow3]),
                                   (4, D.[Day4], D.[NoShow4]), (5, D.[Day5], D.[NoShow5]))
                           AS V ([LineNo], [DaysBefore], [Nights])
        WHERE  V.[DaysBefore] >= 0
        AND    V.[Nights] >= 0
        AND    V.[DaysBefore] + V.[Nights] > 0;

        /* ---------- Eskide silinenler ----------
           Aktarılamayan (@Skipped) kontratın buradaki eski hali silinmez; yalnızca kaynakta artık olmayan silinir. */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRevisions] AS T
        WHERE  T.[Active] = 1
        AND    T.[RevisionID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Source AS S WHERE S.[ContractID] = T.[RevisionID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRevisions', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractShares] AS T
        WHERE  T.[Active] = 1
        AND    T.[ShareID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Shares AS S WHERE S.[ShareID] = T.[ShareID])
        AND    NOT EXISTS (SELECT 1 FROM #Source AS S
                           WHERE S.[ContractID] = T.[ContractID] AND S.[Reason] IS NOT NULL);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractShares', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractMarkets] AS T
        WHERE  T.[Active] = 1
        AND    T.[ContractID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Markets AS S
                           WHERE S.[ContractID] = T.[ContractID] AND S.[CountryID] = T.[CountryID])
        AND    NOT EXISTS (SELECT 1 FROM #Source AS S
                           WHERE S.[ContractID] = T.[ContractID] AND S.[Reason] IS NOT NULL);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractMarkets', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractCancellations] AS T
        WHERE  T.[Active] = 1
        AND    T.[ContractID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Cancellations AS S
                           WHERE S.[ContractID] = T.[ContractID] AND S.[LineNo] = T.[LineNo])
        AND    NOT EXISTS (SELECT 1 FROM #Source AS S
                           WHERE S.[ContractID] = T.[ContractID] AND S.[Reason] IS NOT NULL);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractCancellations', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[Contracts] AS T
        WHERE  T.[Active] = 1
        AND    T.[ContractID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Source AS S
                           WHERE S.[ContractID] = T.[ContractID] AND S.[ContractID] = S.[MainID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('Contracts', 'Deleted', @@ROWCOUNT);

        /* ---------- Kontratlar ----------
           Önce yeniler: satış kontratı aynı INSERT'teki alış kontratına bağlanabilir. */
        INSERT INTO [contract].[Contracts]
               ([ContractID], [CompanyID], [HotelID], [OperatorID], [SeasonID], [BoardID], [CurrencyID], [UsageID],
                [MarketID], [BuyingContractID], [ApplicationID], [PricingID], [DurationID], [ChildrenID], [PaymentID],
                [PaymentDayID], [PaymentDay], [InfantAge], [MinRooms], [MinStay], [IsDirectPayment], [IsExporting],
                [IsShareable], [IsSharing], [SignedBy], [HotelSignedBy], [HotelSignedByEx], [TruvaID], [ReferenceID],
                [CreatedTerminal])
        SELECT S.[ContractID], S.[CompanyID], S.[HotelID], S.[OperatorID], S.[SeasonID], S.[BoardID], S.[CurrencyID],
               S.[UsageID], S.[MarketID], S.[BuyingContractID], S.[ApplicationID], S.[PricingID], S.[DurationID],
               S.[ChildrenID], S.[PaymentID], S.[PaymentDayID], S.[PaymentDay], S.[InfantAge], S.[MinRooms],
               S.[MinStay], S.[IsDirectPayment], S.[IsExporting], S.[IsShareable], S.[IsSharing], S.[SignedBy],
               S.[HotelSignedBy], S.[HotelSignedByEx], S.[TruvaID], S.[ReferenceID], @Terminal
        FROM   #Contracts AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS T WHERE T.[ContractID] = S.[ContractID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('Contracts', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [CompanyID] = S.[CompanyID], [HotelID] = S.[HotelID], [OperatorID] = S.[OperatorID],
               [SeasonID] = S.[SeasonID], [BoardID] = S.[BoardID], [CurrencyID] = S.[CurrencyID],
               [UsageID] = S.[UsageID], [MarketID] = S.[MarketID], [BuyingContractID] = S.[BuyingContractID],
               [ApplicationID] = S.[ApplicationID], [PricingID] = S.[PricingID], [DurationID] = S.[DurationID],
               [ChildrenID] = S.[ChildrenID], [PaymentID] = S.[PaymentID], [PaymentDayID] = S.[PaymentDayID],
               [PaymentDay] = S.[PaymentDay], [InfantAge] = S.[InfantAge], [MinRooms] = S.[MinRooms],
               [MinStay] = S.[MinStay], [IsDirectPayment] = S.[IsDirectPayment], [IsExporting] = S.[IsExporting],
               [IsShareable] = S.[IsShareable], [IsSharing] = S.[IsSharing], [SignedBy] = S.[SignedBy],
               [HotelSignedBy] = S.[HotelSignedBy], [HotelSignedByEx] = S.[HotelSignedByEx], [TruvaID] = S.[TruvaID],
               [ReferenceID] = S.[ReferenceID], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[Contracts] AS T
               INNER JOIN #Contracts AS S
                       ON S.[ContractID] = T.[ContractID]
        WHERE  NOT EXISTS (SELECT T.[CompanyID], T.[HotelID], T.[OperatorID], T.[SeasonID], T.[BoardID], T.[CurrencyID],
                                  T.[UsageID], T.[MarketID], T.[BuyingContractID], T.[ApplicationID], T.[PricingID],
                                  T.[DurationID], T.[ChildrenID], T.[PaymentID], T.[PaymentDayID], T.[PaymentDay],
                                  T.[InfantAge], T.[MinRooms], T.[MinStay], T.[IsDirectPayment], T.[IsExporting],
                                  T.[IsShareable], T.[IsSharing], T.[SignedBy] COLLATE Latin1_General_BIN2,
                                  T.[HotelSignedBy] COLLATE Latin1_General_BIN2,
                                  T.[HotelSignedByEx] COLLATE Latin1_General_BIN2, T.[TruvaID], T.[ReferenceID],
                                  T.[Active]
                           INTERSECT
                           SELECT S.[CompanyID], S.[HotelID], S.[OperatorID], S.[SeasonID], S.[BoardID], S.[CurrencyID],
                                  S.[UsageID], S.[MarketID], S.[BuyingContractID], S.[ApplicationID], S.[PricingID],
                                  S.[DurationID], S.[ChildrenID], S.[PaymentID], S.[PaymentDayID], S.[PaymentDay],
                                  S.[InfantAge], S.[MinRooms], S.[MinStay], S.[IsDirectPayment], S.[IsExporting],
                                  S.[IsShareable], S.[IsSharing], S.[SignedBy] COLLATE Latin1_General_BIN2,
                                  S.[HotelSignedBy] COLLATE Latin1_General_BIN2,
                                  S.[HotelSignedByEx] COLLATE Latin1_General_BIN2, S.[TruvaID], S.[ReferenceID], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('Contracts', 'Updated', @@ROWCOUNT);

        /* ---------- Revizyonlar ---------- */
        UPDATE T
        SET    [ContractID] = S.[MainID], [RevisionNo] = S.[RevisionNo], [DateFrom] = S.[DateFrom],
               [DateTo] = S.[DateTo], [SalesFrom] = S.[SalesFrom], [SalesTo] = S.[SalesTo], [Signed] = S.[Signed],
               [Status] = S.[Status], [HotelStatus] = S.[HotelStatus], [Notes] = S.[Notes], [Remarks] = S.[Remarks],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRevisions] AS T
               INNER JOIN #Source AS S
                       ON  S.[ContractID] = T.[RevisionID]
                       AND S.[Reason] IS NULL
        WHERE  NOT EXISTS (SELECT T.[ContractID], T.[RevisionNo], T.[DateFrom], T.[DateTo], T.[SalesFrom], T.[SalesTo],
                                  T.[Signed], T.[Status], T.[HotelStatus], T.[Notes] COLLATE Latin1_General_BIN2,
                                  T.[Remarks] COLLATE Latin1_General_BIN2, T.[Active]
                           INTERSECT
                           SELECT S.[MainID], S.[RevisionNo], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo],
                                  S.[Signed], S.[Status], S.[HotelStatus], S.[Notes] COLLATE Latin1_General_BIN2,
                                  S.[Remarks] COLLATE Latin1_General_BIN2, 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRevisions', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractRevisions]
               ([RevisionID], [ContractID], [RevisionNo], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed],
                [Status], [HotelStatus], [Notes], [Remarks], [CreatedTerminal])
        SELECT S.[ContractID], S.[MainID], S.[RevisionNo], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo],
               S.[Signed], S.[Status], S.[HotelStatus], S.[Notes], S.[Remarks], @Terminal
        FROM   #Source AS S
        WHERE  S.[Reason] IS NULL
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS T WHERE T.[RevisionID] = S.[ContractID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRevisions', 'Inserted', @@ROWCOUNT);

        /* ---------- Paylaşımlar ---------- */
        UPDATE T
        SET    [ContractID] = S.[ContractID], [OperatorID] = S.[OperatorID], [SharingID] = S.[SharingID],
               [IsExporting] = S.[IsExporting], [DateFrom] = S.[DateFrom], [DateTo] = S.[DateTo],
               [SalesFrom] = S.[SalesFrom], [SalesTo] = S.[SalesTo], [Remarks] = S.[Remarks], [Active] = 1,
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractShares] AS T
               INNER JOIN #Shares AS S
                       ON S.[ShareID] = T.[ShareID]
        WHERE  NOT EXISTS (SELECT T.[ContractID], T.[OperatorID], T.[SharingID], T.[IsExporting], T.[DateFrom],
                                  T.[DateTo], T.[SalesFrom], T.[SalesTo], T.[Remarks] COLLATE Latin1_General_BIN2,
                                  T.[Active]
                           INTERSECT
                           SELECT S.[ContractID], S.[OperatorID], S.[SharingID], S.[IsExporting], S.[DateFrom],
                                  S.[DateTo], S.[SalesFrom], S.[SalesTo], S.[Remarks] COLLATE Latin1_General_BIN2, 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractShares', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractShares]
               ([ShareID], [ContractID], [OperatorID], [SharingID], [IsExporting], [DateFrom], [DateTo], [SalesFrom],
                [SalesTo], [Remarks], [CreatedTerminal])
        SELECT S.[ShareID], S.[ContractID], S.[OperatorID], S.[SharingID], S.[IsExporting], S.[DateFrom], S.[DateTo],
               S.[SalesFrom], S.[SalesTo], S.[Remarks], @Terminal
        FROM   #Shares AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractShares] AS T WHERE T.[ShareID] = S.[ShareID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractShares', 'Inserted', @@ROWCOUNT);

        /* ---------- Ülkeler ve iptal koşulları ---------- */
        INSERT INTO [contract].[ContractMarkets] ([ContractID], [CountryID], [CreatedTerminal])
        SELECT S.[ContractID], S.[CountryID], @Terminal
        FROM   #Markets AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractMarkets] AS T
                           WHERE T.[ContractID] = S.[ContractID] AND T.[CountryID] = S.[CountryID] AND T.[Active] = 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractMarkets', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [DaysBefore] = S.[DaysBefore], [Nights] = S.[Nights], [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractCancellations] AS T
               INNER JOIN #Cancellations AS S
                       ON  S.[ContractID] = T.[ContractID]
                       AND S.[LineNo] = T.[LineNo]
        WHERE  T.[Active] = 1
        AND    (T.[DaysBefore] <> S.[DaysBefore] OR T.[Nights] <> S.[Nights]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractCancellations', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractCancellations]
               ([ContractID], [LineNo], [DaysBefore], [Nights], [CreatedTerminal])
        SELECT S.[ContractID], S.[LineNo], S.[DaysBefore], S.[Nights], @Terminal
        FROM   #Cancellations AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractCancellations] AS T
                           WHERE T.[ContractID] = S.[ContractID] AND T.[LineNo] = S.[LineNo] AND T.[Active] = 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractCancellations', 'Inserted', @@ROWCOUNT);

        /* ---------- Gözden geçirilecekler ---------- */
        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'SellingWithoutBuying', C.[ContractID], N'The selling contract is not linked to a buying contract.'
        FROM   #Contracts AS C
        WHERE  C.[UsageID] = 13807
        AND    C.[BuyingContractID] IS NULL
        UNION ALL
        SELECT 'NoCountry', C.[ContractID], N'The contract is not valid for any country.'
        FROM   #Contracts AS C
        WHERE  NOT EXISTS (SELECT 1 FROM #Markets AS M WHERE M.[ContractID] = C.[ContractID])
        UNION ALL
        SELECT 'RevisionPayment', S.[MainID],
               CONCAT(N'Revision ', S.[RevisionNo], N' (', S.[ContractID],
                      N') has different payment terms; those of the first price are used.')
        FROM   #Source AS S
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = S.[MainID]
        WHERE  S.[Reason] IS NULL
        AND    (S.[PaymentID] <> C.[PaymentID] OR S.[PaymentDayID] <> C.[PaymentDayID]
                OR S.[PaymentDay] <> C.[PaymentDay])
        UNION ALL
        SELECT 'RevisionOutsideStay', S.[MainID],
               CONCAT(N'Revision ', S.[RevisionNo], N' (', S.[ContractID], N') is outside the contract dates.')
        FROM   #Source AS S
               INNER JOIN #Source AS M
                       ON M.[ContractID] = S.[MainID]
        WHERE  S.[Reason] IS NULL
        AND    S.[ContractID] <> S.[MainID]
        AND    (S.[DateFrom] < M.[DateFrom] OR S.[DateTo] > M.[DateTo])
        UNION ALL
        SELECT 'ShareOutsideStay', X.[ContractID],
               CONCAT(N'Share ', X.[ShareID], N' (operator ', X.[OperatorID], N') is outside the contract dates.')
        FROM   #Shares AS X
               INNER JOIN #Source AS M
                       ON M.[ContractID] = X.[ContractID]
        WHERE  X.[DateFrom] < M.[DateFrom]
        OR     X.[DateTo] > M.[DateTo]
        UNION ALL
        -- Taşınmayan alanlar: kontratın operatörünü / imza tarihini tekrar etmeyen kayıtlar.
        SELECT V.[Kind], S.[MainID], CONCAT(N'Old contract ', S.[ContractID], N': ', V.[Detail])
        FROM   #Source AS S
               CROSS APPLY (VALUES
                   (S.[OperatorDiffers], 'OperatorFieldsDropped',
                    N'OperationByID, PaymentByID or AccountingID is not the operator.'),
                   (S.[SignedDiffers], 'DateFieldsDropped',
                    N'Confirmed, Released or Prepared is not the signature date.'))
                   AS V ([Differs], [Kind], [Detail])
        WHERE  S.[Reason] IS NULL
        AND    V.[Differs] = 1;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'Overlap', O.[ContractID], CONCAT(N'Overlaps with published contract ', O.[OtherContractID], N'.')
        FROM   [contract].[OverlappingContracts](NULL) AS O
        WHERE  O.[ContractID] < O.[OtherContractID];

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT S.[OldContractID], S.[MainID], S.[Reason], S.[Detail]
        FROM   @Skipped AS S
        ORDER BY S.[Reason], S.[MainID], S.[OldContractID];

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
