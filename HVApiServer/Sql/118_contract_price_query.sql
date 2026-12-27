/* ============================================================================
   HappyVerse - Fiyat sorgusu ekranı (form 10240 Contract Entry; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 112'nin yeni hali çalışmış olmalıdır (@IsDetailed). Tablo açmaz, kayıt değiştirmez.

   Eski PreBooking ekranının karşılığı: bir operatörün bir oteldeki konaklaması hangi kontrattan, kaça satılır;
   satılmıyorsa neden. Hesap [contract].[FillStayOffers] içindedir (Sql\112), yani rezervasyon denetimiyle aynıdır.
   Entegratör aramaları buraya gelmez, bellekten yanıtlanır. Satılamayan odalar da nedeniyle listelenir ([State],
   112'nin başı).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Ekran metinleri (label, 1003). Masaüstünün aynı metinleri tr.json'dadır. Yalnızca İngilizcesi label'larda olmayan
   metin eklenir. */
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
                (1868, N'Price Query', N'Fiyat Sorgusu'),
                (1869, N'Adult Ages', N'Yetişkin Yaşları'),
                (1870, N'Child Ages', N'Çocuk Yaşları'),
                (1871, N'Nights', N'Gece Sayısı'),
                (1872, N'Contract Price', N'Kontrat Fiyatı'),
                (1873, N'Next Contract', N'İkinci Kontrat'),
                (1874, N'Can Be Sold', N'Satılabilir'),
                (1875, N'No Combination', N'Kombinasyon Yok'),
                (1876, N'No Price', N'Fiyat Yok'),
                (1877, N'Closed to Operator', N'Operatöre Kapalı'),
                (1878, N'No Allotment', N'Kontenjan Girilmemiş'),
                (1879, N'Not Enough Rooms', N'Yeterli Oda Yok'),
                (1880, N'Board Not in Contract', N'Pansiyon Kontratta Yok')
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
    AND    [Order] BETWEEN 1868 AND 1880
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* @View: 0 seçim listeleri: satışı süren kontratı olan oteller (Kind SaleHotel) ve onları satabilen operatörler
             (SaleOperator)
          1 teklifler: otelin her odası ve kontratı bir satır, satılabilenler önce
          2 bir teklifin geceleri: alış ve satış fiyatının kontrattaki ve aksiyonlardan sonraki hali
          3 bir teklifin aksiyonları: [IsBuying] tarafı; [StepNo] aynı olanlar birlikte uygulanmıştır
   2 ve 3 için teklif @RoomID, @ContractID ve (iki kontratlıysa) @NextContractID ile seçilir; diğer değerler
   1'dekiyle aynı verilmelidir. @BoardID 0: kontratın pansiyonu. @SoldDate boşsa bugündür. */
CREATE OR ALTER PROCEDURE [contract].[GetPriceQueriesList]
(
    @UserId         int,
    @Language       varchar(3)   = 'EN',
    @View           tinyint      = 0,
    @OperatorID     int          = 0,
    @HotelID        int          = 0,
    @RoomID         int          = 0,
    @BoardID        int          = 0,
    @ContractID     int          = 0,
    @NextContractID int          = 0,
    @SoldDate       date         = NULL,
    @ArrivalDate    date         = NULL,
    @DepartureDate  date         = NULL,
    @Rooms          smallint     = 1,
    @Adult          smallint     = 2,
    @AdultAges      varchar(100) = '',
    @ChildAges      varchar(100) = '',
    @IsHoneymoon    tinyint      = 0,
    @IsCompanyCard  tinyint      = 0,
    @IsExpedient    tinyint      = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    IF ISNULL(@View, 0) > 3
        EXECUTE [system].[RaiseError] 400, 0, N'The view is not valid.';

    IF ISNULL(@View, 0) = 0
    BEGIN
        WITH SaleContracts AS
        (
            SELECT C.[ContractID], C.[HotelID], C.[OperatorID]
            FROM   [contract].[Contracts] AS C
            WHERE  C.[Active] = 1
            AND    C.[IsExporting] = 1
            AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                           WHERE  R.[ContractID] = C.[ContractID]
                           AND    R.[Active] = 1
                           AND    R.[Status] = 1
                           AND    R.[DateTo] >= CONVERT(date, SYSDATETIME()))
        )
        SELECT L.[Kind], L.[ID], L.[Code], L.[Name]
        FROM  (SELECT 'SaleHotel' AS [Kind], H.[HotelID] AS [ID], ISNULL(H.[HotelCode], '') AS [Code],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), H.[HotelCode], N'') AS [Name]
               FROM   [common].[Hotels] AS H
                      OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
               WHERE  H.[HotelID] IN (SELECT X.[HotelID] FROM SaleContracts AS X)
               UNION ALL
               SELECT 'SaleOperator', O.[OperatorID], ISNULL(O.[OperatorCode], ''), ISNULL(O.[OperatorCode], '')
               FROM   [common].[Operators] AS O
               WHERE  O.[OperatorID] IN (SELECT X.[OperatorID] FROM SaleContracts AS X
                                         UNION
                                         SELECT S.[OperatorID]
                                         FROM   [contract].[ContractShares] AS S
                                                INNER JOIN SaleContracts AS X
                                                        ON X.[ContractID] = S.[ContractID]
                                         WHERE  S.[Active] = 1
                                         AND    S.[IsExporting] = 1)) AS L
        ORDER BY L.[Kind], L.[Name], L.[ID];

        RETURN;
    END;

    DECLARE @Nights   int = ISNULL(DATEDIFF(DAY, @ArrivalDate, @DepartureDate), 0);
    DECLARE @Room     int = NULLIF(@RoomID, 0);
    DECLARE @Board    int = NULLIF(@BoardID, 0);
    DECLARE @Detailed bit = IIF(@View > 1, 1, 0);
    DECLARE @OfferID  int;

    SET @AdultAges = REPLACE(ISNULL(@AdultAges, ''), ' ', '');
    SET @ChildAges = REPLACE(ISNULL(@ChildAges, ''), ' ', '');
    SET @SoldDate  = ISNULL(@SoldDate, CONVERT(date, SYSDATETIME()));

    IF ISNULL(@OperatorID, 0) <= 0 OR ISNULL(@HotelID, 0) <= 0
        EXECUTE [system].[RaiseError] 422, 0, N'Choose the operator and the hotel.';

    IF @Nights NOT BETWEEN 1 AND 365 OR ISNULL(@Rooms, 0) NOT BETWEEN 1 AND 99
       OR ISNULL(@Adult, 0) NOT BETWEEN 1 AND 20 OR @SoldDate > @ArrivalDate
        EXECUTE [system].[RaiseError] 422, 0, N'The stay is not valid.';

    IF @AdultAges LIKE '%[^0-9,]%' OR @ChildAges LIKE '%[^0-9,]%'
       OR EXISTS (SELECT 1
                  FROM  (SELECT [value], 120 AS [MaxAge] FROM STRING_SPLIT(@AdultAges, ',') WHERE @AdultAges <> ''
                         UNION ALL
                         SELECT [value], 17 FROM STRING_SPLIT(@ChildAges, ',') WHERE @ChildAges <> '') AS X
                  WHERE  ISNULL(TRY_CONVERT(int, NULLIF(X.[value], '')), 999) > X.[MaxAge])
       OR LEN(@AdultAges) - LEN(REPLACE(@AdultAges, ',', '')) >= @Adult
        EXECUTE [system].[RaiseError] 422, 0, N'The ages are not valid.';

    CREATE TABLE #StayOffers
    (
        [OfferID]          int            NOT NULL PRIMARY KEY,
        [ContractID]       int            NOT NULL,
        [RevisionID]       int            NOT NULL,
        [BuyingContractID] int            NULL,
        [BuyingRevisionID] int            NULL,
        [RoomID]           int            NOT NULL,
        [BoardID]          int            NOT NULL,
        [CurrencyID]       int            NOT NULL,
        [ContractPaxID]    int            NULL,
        [BuyingPaxID]      int            NULL,
        [Adult]            smallint       NOT NULL DEFAULT ((0)),
        [Child]            smallint       NOT NULL DEFAULT ((0)),
        [Infant]           smallint       NOT NULL DEFAULT ((0)),
        [SellingTotal]     numeric(15, 3) NULL,
        [BuyingTotal]      numeric(15, 3) NULL,
        [FreeRooms]        int            NOT NULL DEFAULT ((0)),
        [State]            tinyint        NOT NULL DEFAULT ((0)),
        [NextContractID]       int  NULL,   -- [NextDate] gecesinden sonrasının kontratı
        [NextRevisionID]       int  NULL,
        [NextDate]             date NULL,
        [NextBoardID]          int  NULL,
        [NextPaxID]            int  NULL,
        [NextBuyingContractID] int  NULL,
        [NextBuyingRevisionID] int  NULL,
        [NextBuyingPaxID]      int  NULL
    );

    CREATE TABLE #StayNights
    (
        [StayID]    int            NOT NULL,
        [StayDate]  date           NOT NULL,
        [BaseRate]  numeric(15, 3) NOT NULL,
        [AdultRate] numeric(15, 3) NOT NULL,
        [ChildRate] numeric(15, 3) NOT NULL,
        [FinalRate] numeric(15, 3) NOT NULL,
        PRIMARY KEY ([StayID], [StayDate])
    );

    CREATE TABLE #StayActions
    (
        [StayID]       int            NOT NULL,
        [StepNo]       bigint         NOT NULL,
        [ActionID]     int            NOT NULL,
        [CategoryID]   int            NOT NULL,
        [AmountTypeID] int            NOT NULL,
        [AffectingID]  int            NOT NULL,
        [Calculation]  tinyint        NOT NULL,
        [Amount]       numeric(15, 3) NOT NULL,
        [ChildAmount]  numeric(15, 3) NOT NULL,
        [Nights]       int            NOT NULL,
        [DateFrom]     date           NULL,
        [DateTo]       date           NULL
    );

    EXECUTE [contract].[FillStayOffers] @OperatorID = @OperatorID, @HotelID = @HotelID, @RoomID = @Room,
            @BoardID = @Board, @SoldDate = @SoldDate, @ArrivalDate = @ArrivalDate, @Nights = @Nights,
            @Rooms = @Rooms, @Adult = @Adult, @AdultAges = @AdultAges, @ChildAges = @ChildAges,
            @IsHoneymoon = @IsHoneymoon, @IsCompanyCard = @IsCompanyCard, @IsExpedient = @IsExpedient,
            @IsDetailed = @Detailed;

    IF @View = 1
        SELECT O.[ContractID], O.[RoomID], ISNULL(O.[NextContractID], 0) AS [NextContractID], O.[State],
               ISNULL(X.[ContractCode], '') AS [RoomCode],
               COALESCE(NULLIF(KN.TextUser, N''), KN.TextEN, N'') AS [RoomName],
               ISNULL(B.[CommonCode], '') AS [BoardCode], ISNULL(F.[FinancialCode], '') AS [CurrencyCode],
               ISNULL(G.[GeographicCode], '') AS [MarketCode], R.[RevisionNo], O.[Adult], O.[Child], O.[Infant],
               O.[SellingTotal], O.[BuyingTotal], O.[FreeRooms], ISNULL(O.[BuyingContractID], 0) AS [BuyingContractID],
               O.[NextDate]
        FROM   #StayOffers AS O
               INNER JOIN [contract].[Contracts] AS C
                       ON C.[ContractID] = O.[ContractID]
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON R.[RevisionID] = O.[RevisionID]
               LEFT JOIN [contract].[ContractRooms] AS X
                      ON  X.[RevisionID] = O.[RevisionID]
                      AND X.[RoomID] = O.[RoomID]
                      AND X.[Active] = 1
               LEFT JOIN [common].[Rooms] AS K
                      ON K.[RoomID] = O.[RoomID]
               OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS KN
               LEFT JOIN [system].[Commons] AS B
                      ON B.[CommonID] = O.[BoardID]
               LEFT JOIN [system].[Financials] AS F
                      ON F.[FinancialID] = O.[CurrencyID]
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = C.[MarketID]
        ORDER BY IIF(O.[State] = 0, 0, 1), O.[OfferID];

    SET @OfferID = (SELECT MIN(O.[OfferID]) FROM #StayOffers AS O
                    WHERE  O.[ContractID] = @ContractID
                    AND    ISNULL(O.[NextContractID], 0) = ISNULL(@NextContractID, 0));

    IF @View = 2
        SELECT N.[StayDate], IIF(N.[StayDate] >= O.[NextDate], O.[NextContractID], O.[ContractID]) AS [ContractID],
               MAX(IIF(V.[IsBuying] = 0, N.[BaseRate], NULL)) AS [SellingBase],
               MAX(IIF(V.[IsBuying] = 0, N.[FinalRate], NULL)) AS [SellingFinal],
               MAX(IIF(V.[IsBuying] = 1, N.[BaseRate], NULL)) AS [BuyingBase],
               MAX(IIF(V.[IsBuying] = 1, N.[FinalRate], NULL)) AS [BuyingFinal]
        FROM   #StayOffers AS O
               CROSS JOIN (VALUES (0), (1)) AS V ([IsBuying])
               INNER JOIN #StayNights AS N
                       ON N.[StayID] = O.[OfferID] * 2 - 1 + V.[IsBuying]
        WHERE  O.[OfferID] = @OfferID
        GROUP BY N.[StayDate], IIF(N.[StayDate] >= O.[NextDate], O.[NextContractID], O.[ContractID])
        ORDER BY N.[StayDate];

    IF @View = 3
        SELECT IIF(A.[StayID] = @OfferID * 2, 1, 0) AS [IsBuying], A.[StepNo], A.[ActionID], T.[ContractID],
               A.[CategoryID], A.[AmountTypeID], A.[AffectingID], A.[Calculation], A.[Amount], A.[ChildAmount],
               A.[Nights], A.[DateFrom], A.[DateTo], ISNULL(T.[RelationID], 0) AS [RelationID],
               ISNULL(T.[BoardID], 0) AS [BoardID], ISNULL(T.[OptionID], 0) AS [OptionID], T.[DayAgeMin],
               T.[DayAgeMax], T.[StayPay], T.[Notes]
        FROM   #StayActions AS A
               INNER JOIN [contract].[ContractActions] AS T
                       ON T.[ActionID] = A.[ActionID]
        WHERE  A.[StayID] IN (@OfferID * 2 - 1, @OfferID * 2)
        ORDER BY IIF(A.[StayID] = @OfferID * 2, 1, 0), A.[StepNo], A.[ActionID];
END
GO
