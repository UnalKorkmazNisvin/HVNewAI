/* ============================================================================
   HappyVerse - SQL kabul testi T030: Satış sorgusu (Sql\112)
   Kalıcı değişiklik bırakmaz: her denemede bir oda gününün değeri transaction içinde değiştirilir ve ROLLBACK ile geri
   alınır. Tekrar tekrar çalıştırılabilir. 112'den sonra çalıştırılır:
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T030_contract_stay_offers.sql
   Kapsam (rastgele bir satılabilir konaklama, 3 gece, girişten 10 gün önce satış):
     - Stop sale, minimum konaklama, release, kontenjan ve eksik gün: genel satırda ve operatör satırında
     - Çıkış günü denetlenmez (karar 26.12.2026)
     - Operatöre kapalı oda satılmaz
     - [GetStayOffers] çalışır (ilk sonuç: otelin satılabilen odaları) ve gecesiz konaklamayı reddeder
   Fiyat eşitliği burada değil, K112'de denetlenir.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);

DROP TABLE IF EXISTS #StayOffers;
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
    [State]            tinyint        NOT NULL DEFAULT ((0))
);

/* ---------- Aday konaklamalar: operatöre açık oda, bütün günleri var, sınırları gevşek ---------- */
DECLARE @Seeds TABLE
(
    [No] int IDENTITY(1, 1) PRIMARY KEY, [ContractID] int, [HotelID] int, [OperatorID] int, [RoomID] int,
    [CountryID] int NULL, [ArrivalDate] date
);

INSERT INTO @Seeds ([ContractID], [HotelID], [OperatorID], [RoomID], [CountryID], [ArrivalDate])
SELECT TOP (300) C.[ContractID], C.[HotelID], H.[OperatorID], H.[RoomID], M.[CountryID],
       DATEADD(DAY, ABS(CHECKSUM(NEWID())) % (DATEDIFF(DAY, R.[DateFrom], R.[DateTo]) - 3), R.[DateFrom])
FROM   [contract].[ContractRevisions] AS R
       INNER JOIN [contract].[Contracts] AS C
               ON C.[ContractID] = R.[ContractID]
       CROSS APPLY (SELECT TOP (1) Y.[OperatorID], Y.[RoomID] FROM [contract].[ContractRoomShares] AS Y
                    WHERE  Y.[ContractID] = C.[ContractID] AND Y.[OperatorID] <> C.[OperatorID]
                    AND    Y.[Active] = 1 AND Y.[IsOpen] = 1 AND Y.[IsExporting] = 1
                    ORDER BY NEWID()) AS H
       OUTER APPLY (SELECT TOP (1) Y.[CountryID] FROM [contract].[ContractMarkets] AS Y
                    WHERE  Y.[ContractID] = C.[ContractID] AND Y.[Active] = 1) AS M
WHERE  R.[Active] = 1
AND    R.[Status] = 1
AND    R.[DateTo] >= DATEADD(DAY, 10, R.[DateFrom])
ORDER BY NEWID();

DECLARE @No       int = 1;
DECLARE @State    tinyint;
DECLARE @Contract int, @Hotel int, @Operator int, @Room int, @Country int, @Arrival date, @Sold date, @Free int;

WHILE @No <= 300 AND ISNULL(@State, 99) <> 0
BEGIN
    SELECT @Contract = S.[ContractID], @Hotel = S.[HotelID], @Operator = S.[OperatorID], @Room = S.[RoomID],
           @Country = S.[CountryID], @Arrival = S.[ArrivalDate], @Sold = DATEADD(DAY, -10, S.[ArrivalDate])
    FROM   @Seeds AS S
    WHERE  S.[No] = @No;

    -- Dört gün için de genel satır ve operatör satırı olmayan aday, fiyat hesaplanmadan geçilir.
    IF 8 = (SELECT COUNT(*) FROM [contract].[Allotments] AS A
            WHERE  A.[HotelID] = @Hotel AND A.[OperatorID] IN (0, @Operator) AND A.[ContractID] = @Contract
            AND    A.[RoomID] = @Room AND A.[StayDate] BETWEEN @Arrival AND DATEADD(DAY, 3, @Arrival)
            AND    A.[IsStopped] = 0 AND A.[Allotment] > A.[Sold])
    BEGIN
        TRUNCATE TABLE #StayOffers;
        EXECUTE [contract].[FillStayOffers] @OperatorID = @Operator, @HotelID = @Hotel, @RoomID = @Room,
                @CountryID = @Country, @SoldDate = @Sold, @ArrivalDate = @Arrival, @Nights = 3, @Adult = 2;

        SELECT @State = MAX(O.[State]), @Free = MAX(O.[FreeRooms])
        FROM   #StayOffers AS O
        HAVING COUNT(*) = 1 AND MAX(O.[ContractID]) = @Contract;
    END;

    SET @No += 1;
END;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'A stay that can be sold is found', N'0',
        CONCAT(ISNULL(CONVERT(nvarchar(10), @State), N'none'), N' (contract ', @Contract, N', room ', @Room,
               N', operator ', @Operator, N', ', @Arrival, N')'), IIF(@State = 0, 1, 0));

/* ---------- Denemeler: [Night] 0 giriş günü, 3 çıkış günüdür; [Share] 0 genel satır, 1 operatör satırı ---------- */
DECLARE @Tries TABLE
(
    [No] int IDENTITY(1, 1) PRIMARY KEY, [Test] nvarchar(200), [Field] varchar(20), [Night] int, [Share] bit,
    [Value] int, [Rooms] int, [Expected] tinyint
);

INSERT INTO @Tries ([Test], [Field], [Night], [Share], [Value], [Rooms], [Expected])
VALUES (N'Stop sale of the hotel on the second night',        'Stop',      1, 0, 1,  1, 5),
       (N'Stop sale of the operator on the last night',       'Stop',      2, 1, 1,  1, 5),
       (N'Stop sale on the departure day does not matter',    'Stop',      3, 0, 1,  1, 0),
       (N'Minimum stay of 4 nights on the arrival day',       'MinStay',   0, 0, 4,  1, 6),
       (N'Minimum stay of 3 nights on the arrival day',       'MinStay',   0, 1, 3,  1, 0),
       (N'Minimum stay of 4 nights on the second night',      'MinStay',   1, 0, 4,  1, 0),
       (N'Release of 11 days on the arrival day',             'Release',   0, 1, 11, 1, 7),
       (N'Release of 10 days on the arrival day',             'Release',   0, 0, 10, 1, 0),
       (N'Release of 11 days on the last night',              'Release',   2, 0, 11, 1, 0),
       (N'No room left for the operator on the last night',   'Allotment', 2, 1, 0,  1, 8),
       (N'No room left in the hotel on the arrival day',      'Allotment', 0, 0, 0,  1, 8),
       (N'No room left on the departure day does not matter', 'Allotment', 3, 0, 0,  1, 0),
       (N'One room left, two rooms asked',                    'Allotment', 1, 0, 1,  2, 8),
       (N'A night without allotment',                         'Missing',   1, 0, 0,  1, 4),
       (N'The departure day without allotment',               'Missing',   3, 1, 0,  1, 0),
       (N'The room is closed to the operator',                'Closed',    0, 1, 0,  1, 3);

DECLARE @Field varchar(20), @Night date, @Share int, @Value int, @Rooms int;
SET @No = IIF(@State = 0, 1, 1000);

WHILE EXISTS (SELECT 1 FROM @Tries AS T WHERE T.[No] = @No)
BEGIN
    SELECT @Field = T.[Field], @Night = DATEADD(DAY, T.[Night], @Arrival), @Value = T.[Value], @Rooms = T.[Rooms],
           @Share = IIF(T.[Share] = 1, @Operator, 0)
    FROM   @Tries AS T
    WHERE  T.[No] = @No;

    TRUNCATE TABLE #StayOffers;
    SET @State = NULL;

    BEGIN TRANSACTION;

    UPDATE A
    SET    [IsStopped] = IIF(@Field = 'Stop', @Value, A.[IsStopped]),
           [MinStay] = IIF(@Field = 'MinStay', @Value, A.[MinStay]),
           [ReleaseDays] = IIF(@Field = 'Release', @Value, A.[ReleaseDays]),
           [Allotment] = IIF(@Field = 'Allotment', A.[Sold] + @Value, A.[Allotment])
    FROM   [contract].[Allotments] AS A
    WHERE  A.[HotelID] = @Hotel
    AND    A.[OperatorID] = @Share
    AND    A.[StayDate] = @Night
    AND    A.[ContractID] = @Contract
    AND    A.[RoomID] = @Room
    AND    @Field IN ('Stop', 'MinStay', 'Release', 'Allotment');

    DELETE A
    FROM   [contract].[Allotments] AS A
    WHERE  A.[HotelID] = @Hotel
    AND    A.[OperatorID] = @Share
    AND    A.[StayDate] = @Night
    AND    A.[ContractID] = @Contract
    AND    A.[RoomID] = @Room
    AND    @Field = 'Missing';

    UPDATE H
    SET    [IsOpen] = 0
    FROM   [contract].[ContractRoomShares] AS H
    WHERE  H.[ContractID] = @Contract
    AND    H.[RoomID] = @Room
    AND    H.[OperatorID] = @Operator
    AND    @Field = 'Closed';

    EXECUTE [contract].[FillStayOffers] @OperatorID = @Operator, @HotelID = @Hotel, @RoomID = @Room,
            @CountryID = @Country, @SoldDate = @Sold, @ArrivalDate = @Arrival, @Nights = 3, @Rooms = @Rooms,
            @Adult = 2;

    SELECT @State = O.[State] FROM #StayOffers AS O;

    ROLLBACK TRANSACTION;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT T.[Test], CONCAT(N'State ', T.[Expected]), CONCAT(N'State ', @State), IIF(@State = T.[Expected], 1, 0)
    FROM   @Tries AS T
    WHERE  T.[No] = @No;

    SET @No += 1;
END;

/* ---------- Bütün otel ---------- */
DECLARE @Error int;
DECLARE @Start datetime2(7) = SYSDATETIME();

TRUNCATE TABLE #StayOffers;
EXECUTE [contract].[FillStayOffers] @OperatorID = @Operator, @HotelID = @Hotel, @CountryID = @Country,
        @SoldDate = @Sold, @ArrivalDate = @Arrival, @Nights = 3, @Adult = 2;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Info: all rooms of the hotel', N'-',
        CONCAT((SELECT COUNT(*) FROM #StayOffers), N' offers in ', DATEDIFF(MILLISECOND, @Start, SYSDATETIME()),
               N' ms'), 1);

-- İçinde INSERT EXEC olduğundan sonucu tabloya alınamaz; ekrana yazılır.
EXECUTE [contract].[GetStayOffers] @OperatorID = @Operator, @HotelID = @Hotel, @CountryID = @Country,
        @SoldDate = @Sold, @ArrivalDate = @Arrival, @Nights = 3, @Adult = 2;

BEGIN TRY
    EXECUTE [contract].[GetStayOffers] @OperatorID = @Operator, @HotelID = @Hotel, @ArrivalDate = @Arrival,
            @Nights = 0, @Adult = 2;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH

INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetStayOffers refuses a stay without nights', N'an error', ISNULL(CONVERT(nvarchar(20), @Error), N'none'),
        IIF(@Error IS NULL, 0, 1));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Message nvarchar(400);
DECLARE @Failed  int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total   int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T030: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T030: all ', @Total, N' tests passed.');
GO
