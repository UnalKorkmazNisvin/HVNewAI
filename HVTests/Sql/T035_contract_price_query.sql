/* ============================================================================
   HappyVerse - SQL kabul testi T035: Fiyat sorgusu ekranı (Sql\112 @IsDetailed ve Sql\118)
   Yalnızca okur, hiçbir şeyi değiştirmez. Yarım dakikayı bulabilir.
   Son sonuçtan önceki üç tablo ekranın gerçek yanıtıdır.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T035_contract_price_query.sql
   Kapsam:
     - Metinler  : ekranın yeni metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Yetki     : bilinmeyen kullanıcı 403, bilinmeyen görünüm 400, geçersiz konaklama ve yaş 422 alır
     - Seçimler  : satışı süren oteller tablolardan sayılanla aynıdır
     - Ayrıntı   : 40 rastgele konaklamada gecelerin toplamı teklifin alış ve satış tutarına eşittir; aksiyonlar
                   uygulanınca kontrat fiyatından ayrılan her teklifin en az bir aksiyonu vardır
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

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES (N'Price Query'), (N'Adult Ages'), (N'Child Ages'), (N'Nights'),
              (N'Contract Price'), (N'Next Contract'), (N'Can Be Sold'), (N'No Combination'),
              (N'No Price'), (N'Closed to Operator'), (N'No Allotment'), (N'Not Enough Rooms'),
              (N'Board Not in Contract')) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Yetki ---------- */
DECLARE @User  int = (SELECT MIN(U.[UsersID])
                      FROM   [system].[Users] AS U
                      WHERE  EXISTS (SELECT 1 FROM [system].[UserGrantRows](U.[UsersID]) AS G
                                     WHERE G.[Form] = 10240 AND G.[Grants] BETWEEN 10439 AND 10444));
DECLARE @Today date = CONVERT(date, SYSDATETIME());
DECLARE @Error int;

INSERT @Results VALUES (N'A user can read contracts', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetPriceQueriesList] @UserId = -1, @View = 0;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot query prices', N'50403', @Error, IIF(@Error = 50403, 1, 0));

DECLARE @Tomorrow date = DATEADD(DAY, 1, @Today);
DECLARE @NextWeek date = DATEADD(DAY, 8, @Today);

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetPriceQueriesList] @UserId = @User, @View = 9;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown view is refused', N'50400', @Error, IIF(@Error = 50400, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetPriceQueriesList] @UserId = @User, @View = 1, @OperatorID = 1, @HotelID = 1,
            @ArrivalDate = @Tomorrow, @DepartureDate = @Tomorrow;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A stay without nights is refused', N'50422', @Error, IIF(@Error = 50422, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[GetPriceQueriesList] @UserId = @User, @View = 1, @OperatorID = 1, @HotelID = 1,
            @ArrivalDate = @Tomorrow, @DepartureDate = @NextWeek, @ChildAges = '5, 18';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A child of 18 is refused', N'50422', @Error, IIF(@Error = 50422, 1, 0));

/* ---------- Seçimler ---------- */
DECLARE @Choices TABLE ([Kind] varchar(20), [ID] int, [Code] nvarchar(100), [Name] nvarchar(400));
DECLARE @Expected int, @Actual int;

INSERT @Choices
EXECUTE [contract].[GetPriceQueriesList] @UserId = @User, @View = 0;
SELECT @Expected = COUNT(DISTINCT C.[HotelID])
FROM   [contract].[Contracts] AS C
       INNER JOIN [contract].[ContractRevisions] AS R
               ON  R.[ContractID] = C.[ContractID]
               AND R.[Active] = 1
               AND R.[Status] = 1
               AND R.[DateTo] >= @Today
WHERE  C.[Active] = 1
AND    C.[IsExporting] = 1;
SET @Actual = (SELECT COUNT(*) FROM @Choices AS X WHERE X.[Kind] = 'SaleHotel');
INSERT @Results VALUES (N'Hotels that are on sale', @Expected, @Actual, IIF(@Actual = @Expected AND @Actual > 0, 1, 0));

/* ---------- Ayrıntı ---------- */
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

DECLARE @Seeds TABLE
(
    [No] int IDENTITY(1, 1) PRIMARY KEY, [ContractID] int, [HotelID] int, [OperatorID] int, [RoomID] int,
    [ArrivalDate] date
);

INSERT INTO @Seeds ([ContractID], [HotelID], [OperatorID], [RoomID], [ArrivalDate])
SELECT TOP (40) C.[ContractID], C.[HotelID], C.[OperatorID], K.[RoomID],
       DATEADD(DAY, ABS(CHECKSUM(NEWID())) % (DATEDIFF(DAY, R.[DateFrom], R.[DateTo]) - 7), R.[DateFrom])
FROM   [contract].[ContractRevisions] AS R
       INNER JOIN [contract].[Contracts] AS C
               ON  C.[ContractID] = R.[ContractID]
               AND C.[Active] = 1
               AND C.[IsExporting] = 1
       CROSS APPLY (SELECT TOP (1) Y.[RoomID] FROM [contract].[ContractRooms] AS Y
                    WHERE Y.[RevisionID] = R.[RevisionID] AND Y.[Active] = 1 ORDER BY NEWID()) AS K
WHERE  R.[Active] = 1
AND    R.[Status] = 1
AND    R.[SalesFrom] <= @Today
AND    R.[SalesTo] >= @Today
AND    R.[DateFrom] > @Today
AND    R.[DateTo] >= DATEADD(DAY, 14, R.[DateFrom])
ORDER BY NEWID();

DECLARE @No       int = 1;
DECLARE @Priced   int = 0;
DECLARE @Acted    int = 0;
DECLARE @Wrong    int = 0;
DECLARE @NoAction int = 0;
DECLARE @Contract int, @Hotel int, @Operator int, @Room int, @Arrival date, @Departure date;
DECLARE @GoodContract int, @GoodHotel int, @GoodOperator int, @GoodRoom int, @GoodArrival date;

BEGIN TRY
    WHILE @No <= 40
    BEGIN
        SELECT @Contract = S.[ContractID], @Hotel = S.[HotelID], @Operator = S.[OperatorID], @Room = S.[RoomID],
               @Arrival = S.[ArrivalDate]
        FROM   @Seeds AS S
        WHERE  S.[No] = @No;

        TRUNCATE TABLE #StayOffers;
        TRUNCATE TABLE #StayNights;
        TRUNCATE TABLE #StayActions;

        EXECUTE [contract].[FillStayOffers] @OperatorID = @Operator, @HotelID = @Hotel, @RoomID = @Room,
                @SoldDate = @Today, @ArrivalDate = @Arrival, @Nights = 7, @Adult = 2, @ChildAges = '6',
                @IsDetailed = 1;

        WITH Sides AS
        (
            SELECT O.[OfferID] * 2 - 1 + V.[IsBuying] AS [StayID], O.[ContractID], V.[Total]
            FROM   #StayOffers AS O
                   CROSS APPLY (VALUES (0, O.[SellingTotal]), (1, O.[BuyingTotal])) AS V ([IsBuying], [Total])
            WHERE  V.[Total] IS NOT NULL
        ),
        Checks AS
        (
            SELECT S.[StayID], S.[Total], N.[Base], N.[Final], N.[Nights], A.[Actions]
            FROM   Sides AS S
                   CROSS APPLY (SELECT COUNT(*) AS [Nights], SUM(X.[BaseRate]) AS [Base], SUM(X.[FinalRate]) AS [Final]
                                FROM #StayNights AS X WHERE X.[StayID] = S.[StayID]) AS N
                   CROSS APPLY (SELECT COUNT(*) AS [Actions]
                                FROM #StayActions AS X WHERE X.[StayID] = S.[StayID]) AS A
        )
        SELECT @Priced   += COUNT(*),
               @Acted    += COUNT(IIF(C.[Actions] > 0, 1, NULL)),
               @Wrong    += COUNT(IIF(C.[Nights] = 7 AND C.[Final] = C.[Total], NULL, 1)),
               @NoAction += COUNT(IIF(C.[Base] <> C.[Final] AND C.[Actions] = 0, 1, NULL))
        FROM   Checks AS C;

        IF EXISTS (SELECT 1 FROM #StayOffers AS O WHERE O.[ContractID] = @Contract AND O.[SellingTotal] > 0)
           AND (@GoodContract IS NULL OR EXISTS (SELECT 1 FROM #StayActions))
            SELECT @GoodContract = @Contract, @GoodHotel = @Hotel, @GoodOperator = @Operator, @GoodRoom = @Room,
                   @GoodArrival = @Arrival;

        SET @No += 1;
    END;

    SET @Departure = DATEADD(DAY, 7, @GoodArrival);
    EXECUTE [contract].[GetPriceQueriesList] @UserId = @User, @View = 1, @OperatorID = @GoodOperator,
            @HotelID = @GoodHotel, @ArrivalDate = @GoodArrival, @DepartureDate = @Departure, @ChildAges = '6';

    EXECUTE [contract].[GetPriceQueriesList] @UserId = @User, @View = 2, @OperatorID = @GoodOperator,
            @HotelID = @GoodHotel, @RoomID = @GoodRoom, @ContractID = @GoodContract, @ArrivalDate = @GoodArrival,
            @DepartureDate = @Departure, @ChildAges = '6';

    EXECUTE [contract].[GetPriceQueriesList] @UserId = @User, @View = 3, @OperatorID = @GoodOperator,
            @HotelID = @GoodHotel, @RoomID = @GoodRoom, @ContractID = @GoodContract, @ArrivalDate = @GoodArrival,
            @DepartureDate = @Departure, @ChildAges = '6';
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

INSERT @Results VALUES (N'Prices were found', N'1 or more', @Priced, IIF(@Priced > 0, 1, 0));
INSERT @Results VALUES (N'Info: prices with actions', N'-', @Acted, 1);
INSERT @Results VALUES (N'The nights add up to the total', N'0 differences', CONCAT(@Wrong, N' differences'),
                        IIF(@Wrong = 0, 1, 0));
INSERT @Results VALUES (N'A changed price has its actions', N'0 without', CONCAT(@NoAction, N' without'),
                        IIF(@NoAction = 0, 1, 0));
INSERT @Results VALUES (N'The queries run without an error', N'', ISNULL(@Message, N''),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T035: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T035: all ', @Total, N' tests passed.');
GO
