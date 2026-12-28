/* ============================================================================
   HappyVerse - SQL kabul testi T046: rezervasyon kayıt motoru (Sql\129, Sql\130)
   Kalıcı değişiklik bırakmaz: her deneme transaction içinde yapılır ve ROLLBACK ile geri alınır. Giriş
   ('BookingEntryOpen') yalnızca o transaction içinde açılır, dışarıdan görünmez. Kontratı test kendisi kurar (2035,
   etkin bir otelin iki odası); gerçek kontrata ve kontenjana dokunmaz. Yalnızca kullanılan sıra numaraları ilerler.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T046_booking_engine.sql
   Kapsam:
     - Kayıt    : fiyat = 112, gece, vergi, kur, misafir, uçuş, geçmiş; aynı voucher ve aynı istek
                  numarası ikinci kez açılmaz; 0 alanı boşaltır
     - Kontenjan: genel, operatör ve havuz satırı birlikte düşer; çıkış günü düşmez; son oda bir kez satılır
     - Genel satır: paylaşılan operatörün satışını engellemez, Sold orada da artar; kontratın sahibinde aranır
     - Serbest satış: işaretli kontratta sayı aranmaz, stop sale aranır; işaretsiz 0 kontenjan İstek olur
     - Yaş      : fiyatta yaş geçerlidir; tipi uymayan misafir işaretlenir
     - Aşım     : elle kayıt 422, gerekçeyle geçer; API kaydı İstek olur ve kontenjandan düşmez
     - Değişiklik: neden zorunlu, eski gece bırakılır, fiyatı değişmeyen kayıt aynı fiyatta kalır, eski sürüm 409
     - İptal    : kademeler, elle ceza, kısmi iptal, geri açma; no-show; süresi dolan opsiyon
     - Yetki    : giriş kapalıyken 422, yetkisiz kullanıcı 403, API anahtarı başka operatöre erişemez ve alışı görmez
     - Denetim  : bütün bu işlemlerden sonra Sold ile rezervasyonlar arasında fark yoktur
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 10000;
GO

DROP TABLE IF EXISTS #Ctx, #Diffs;
DROP PROCEDURE IF EXISTS #Setup, #Save, #Check, #Sold, #Shift, #Near;
GO
EXECUTE sys.sp_set_session_context N'T046', 0;
CREATE TABLE #Ctx ([HotelID] int, [RoomA] int, [RoomB] int, [OperatorID] int, [OtherID] int, [PoolID] int,
        [BoardID] int,
                   [CountryID] int, [ServiceID] int, [UserId] int, [BuyID] int, [SellID] int, [BuyRev] int,
                   [SellRev] int, [ApiKeyID] int, [OtherKeyID] int);
GO
CREATE PROCEDURE #Check (@Test nvarchar(200), @Expected nvarchar(400), @Actual nvarchar(400))
AS
BEGIN
    -- Sonuçlar oturum bağlamında durur: ROLLBACK tabloyu silerdi.
    DECLARE @No int = ISNULL(TRY_CONVERT(int, SESSION_CONTEXT(N'T046')), 0) + 1;
    DECLARE @Key sysname = CONCAT(N'T046.', @No);
    DECLARE @Value nvarchar(1200) = (SELECT @Test AS [Test], ISNULL(@Expected, N'') AS [Expected],
                                            ISNULL(@Actual, N'(null)') AS [Actual] FOR JSON PATH,
                                            WITHOUT_ARRAY_WRAPPER);
    EXECUTE sys.sp_set_session_context @Key, @Value;
    EXECUTE sys.sp_set_session_context N'T046', @No;
END
GO
/* Kontrat: 2035, alış 100 / satış 120 EUR (2 yetişkin), 1. oda (A) kontenjan 2, 2. oda (B) kontenjan 1.
   İptal: girişe 10 gün kala 2 gece, 5 günden az kala 4 gece. Operatör ile @PoolID aynı havuzdadır. */
CREATE PROCEDURE #Setup
AS
BEGIN
    DECLARE @HotelID int, @RoomA int, @RoomB int, @OperatorID int, @OtherID int, @PoolID int, @BuyID int, @SellID int;
    DECLARE @BuyRev int, @SellRev int, @Today date = SYSDATETIME();

    DELETE FROM #Ctx;
    SELECT TOP (1) @HotelID = R.[HotelID], @RoomA = MIN(R.[RoomID]), @RoomB = MAX(R.[RoomID])
    FROM   [common].[Rooms] AS R INNER JOIN [common].[Hotels] AS H ON H.[HotelID] = R.[HotelID] AND H.[Active] = 1
    WHERE  R.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS C
                              INNER JOIN [contract].[ContractRevisions] AS V ON V.[ContractID] = C.[ContractID]
                       WHERE C.[HotelID] = R.[HotelID] AND V.[DateTo] >= '20350101')
    GROUP BY R.[HotelID] HAVING COUNT(*) >= 2 ORDER BY R.[HotelID];
    SELECT @OperatorID = MAX(IIF(O.[No] = 1, O.[OperatorID], NULL)), @OtherID = MAX(IIF(O.[No] = 2, O.[OperatorID],
        NULL)),
           @PoolID = MAX(IIF(O.[No] = 3, O.[OperatorID], NULL))
    FROM  (SELECT X.[OperatorID], ROW_NUMBER() OVER (ORDER BY X.[OperatorID]) AS [No] FROM [common].[Operators] AS X
           WHERE X.[Active] = 1 AND X.[CategoryID] <> 21926) AS O;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'BookingEntryOpen';

    SELECT @BuyID = NEXT VALUE FOR [contract].[ContractID], @BuyRev = NEXT VALUE FOR [contract].[RevisionID];
    SELECT @SellID = NEXT VALUE FOR [contract].[ContractID], @SellRev = NEXT VALUE FOR [contract].[RevisionID];

    INSERT INTO [contract].[Contracts] ([ContractID], [CompanyID], [HotelID], [OperatorID], [SeasonID], [BoardID],
                                        [CurrencyID], [UsageID], [MarketID], [BuyingContractID], [InfantAge])
    SELECT V.[ContractID], (SELECT MIN([CompanyID]) FROM [common].[Company]), @HotelID, @OperatorID, 100541, 100500,
           30059, V.[UsageID], (SELECT MIN([GeographicID]) FROM [system].[Geographics]), V.[BuyingID], 2
    FROM  (VALUES (@BuyID, 13806, NULL), (@SellID, 13807, @BuyID)) AS V ([ContractID], [UsageID], [BuyingID])
    ORDER BY V.[UsageID];

    INSERT INTO [contract].[ContractRevisions] ([RevisionID], [ContractID], [RevisionNo], [DateFrom], [DateTo],
                                                [SalesFrom], [SalesTo], [Status])
    VALUES (@BuyRev, @BuyID, 0, '20350501', '20350731', '20200101', '20351231', 1),
           (@SellRev, @SellID, 0, '20350501', '20350731', '20200101', '20351231', 1);
    INSERT INTO [contract].[ContractMarkets] ([ContractID], [CountryID])
    SELECT V.[ID], (SELECT MIN([GeographicID]) FROM [system].[Geographics]) FROM (VALUES (@BuyID),
        (@SellID)) AS V ([ID]);

    -- Her gece ayrı fiyatlı üç dönem: gece ve toplam karışırsa görünsün.
    INSERT INTO [contract].[ContractPeriods] ([RevisionID], [DateFrom], [DateTo])
    SELECT V.[ID], D.[DateFrom], D.[DateTo]
    FROM  (VALUES (@BuyRev), (@SellRev)) AS V ([ID])
           CROSS JOIN (VALUES ('20350501', '20350531'), ('20350601', '20350630'), ('20350701', '20350731'))
               AS D ([DateFrom], [DateTo]);
    INSERT INTO [contract].[ContractRooms] ([RevisionID], [RoomID], [Allotment], [AdultMin], [AdultMax], [ChildMax],
                                            [InfantMax], [MaxPax])
    SELECT V.[ID], R.[RoomID], R.[Allotment], 1, 3, 1, 1, 4
    FROM  (VALUES (@BuyRev), (@SellRev)) AS V ([ID])
           CROSS JOIN (VALUES (@RoomA, 2), (@RoomB, 1)) AS R ([RoomID], [Allotment]);
    INSERT INTO [contract].[ContractRoomPaxes] ([ContractRoomID], [PaxOrder], [Adult], [Child], [AdultMultiply],
                                                [ChildMultiply], [Child1From], [Child1To])
    SELECT K.[ContractRoomID], P.[No], P.[Adult], P.[Child], P.[Adult], P.[Multiply], IIF(P.[Child] = 1, 2, 0),
           IIF(P.[Child] = 1, 11.99, 0)
    FROM   [contract].[ContractRooms] AS K
           CROSS JOIN (VALUES (1, 1, 0, 0), (2, 2, 0, 0), (3, 2, 1, 0.5), (4, 3, 0, 0)) AS P ([No], [Adult], [Child],
                                                                                            [Multiply])
    WHERE  K.[RevisionID] IN (@BuyRev, @SellRev);
    INSERT INTO [contract].[ContractRates] ([ContractRoomID], [PeriodID], [BaseRate], [UnitRate])
    SELECT K.[ContractRoomID], P.[PeriodID], X.[Rate], X.[Rate]
    FROM   [contract].[ContractRooms] AS K
           INNER JOIN [contract].[ContractPeriods] AS P ON P.[RevisionID] = K.[RevisionID]
           CROSS APPLY (SELECT IIF(K.[RevisionID] = @BuyRev, 50, 60) + 10 * (MONTH(P.[DateFrom]) - 5) AS [Rate]) AS X
    WHERE  K.[RevisionID] IN (@BuyRev, @SellRev);

    -- Satan operatör kontratın sahibi değil, paylaşılan operatördür; havuzun başı @PoolID'dir.
    INSERT INTO [contract].[ContractShares] ([ContractID], [OperatorID])
    SELECT C.[ID], O.[ID] FROM (VALUES (@BuyID), (@SellID)) AS C ([ID]) CROSS JOIN (VALUES (@OtherID),
        (@PoolID)) AS O ([ID]);
    INSERT INTO [contract].[ContractRoomShares] ([ContractID], [RoomID], [OperatorID], [PoolOperatorID],
                                                [Allotment])
    SELECT C.[ID], R.[ID], O.[ID], O.[Pool], R.[Allotment]
    FROM  (VALUES (@BuyID), (@SellID)) AS C ([ID])
           CROSS JOIN (VALUES (@RoomA, 2), (@RoomB, 1)) AS R ([ID], [Allotment])
           CROSS JOIN (VALUES (@OtherID, @PoolID), (@PoolID, NULL)) AS O ([ID], [Pool]);
    INSERT INTO [contract].[ContractCancellations] ([ContractID], [LineNo], [DaysBefore], [Nights])
    SELECT C.[ID], V.[LineNo], V.[DaysBefore], V.[Nights] + IIF(C.[ID] = @BuyID, 1, 0)
    FROM  (VALUES (@BuyID), (@SellID)) AS C ([ID])
           CROSS JOIN (VALUES (1, 10, 2), (2, 5, 4)) AS V ([LineNo], [DaysBefore], [Nights]);

    EXECUTE [contract].[FitContractAllotments] @BuyID;
    EXECUTE [contract].[FitContractAllotments] @SellID;

    INSERT INTO [auth].[ApiKey] ([OperatorID], [KeyName], [KeyHint], [KeyHash], [PerMinute], [CreatedBy])
    VALUES (@OtherID, N'T046-A', 'T046', REPLICATE('A', 60) + 'T46A', 1, N'T046'),
           (@OperatorID, N'T046-B', 'T046', REPLICATE('B', 60) + 'T46B', 1, N'T046');

    INSERT INTO #Ctx
    SELECT @HotelID, @RoomA, @RoomB, @OtherID, @OperatorID, @PoolID, 100500,
           (SELECT MIN([GeographicID]) FROM [system].[Geographics]), 100541,
           (SELECT TOP (1) U.[UsersID] FROM [system].[Users] AS U WHERE [system].[IsSuperUser](U.[UsersID]) = 1
            ORDER BY U.[UsersID]),
           @BuyID, @SellID, @BuyRev, @SellRev,
           (SELECT K.[ApiKeyID] FROM [auth].[ApiKey] AS K WHERE K.[KeyName] = N'T046-A' AND K.[KeyHint] = 'T046'),
           (SELECT K.[ApiKeyID] FROM [auth].[ApiKey] AS K WHERE K.[KeyName] = N'T046-B' AND K.[KeyHint] = 'T046');
END
GO
/* Belgeyi kaydeder; {x} yer tutucuları #Ctx'ten doldurulur. Hata numarası ve metni @Error'a yazılır. */
CREATE PROCEDURE #Save (@Document nvarchar(max), @BookingID int = NULL OUTPUT, @RowVersion bigint = NULL, @Api bit = 0,
                        @Error nvarchar(400) = NULL OUTPUT, @UserId int = NULL)
AS
BEGIN
    DECLARE @Key int;
    SET @Error = N'';
    SELECT @Document = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@Document, N'{op}', C.[OperatorID]), N'{A}',
                       CONCAT(N'"hotelID":', C.[HotelID], N',"roomID":', C.[RoomA])), N'{B}',
                       CONCAT(N'"hotelID":', C.[HotelID], N',"roomID":', C.[RoomB])), N'{other}', C.[OtherID]),
                       N'{head}', CONCAT(N'"operatorID":', C.[OperatorID], N',"serviceID":', C.[ServiceID])), N'{sell}',
                       C.[SellID]),
           @UserId = IIF(@Api = 1, NULL, ISNULL(@UserId, C.[UserId])), @Key = IIF(@Api = 1, C.[ApiKeyID], NULL)
    FROM   #Ctx AS C;
    BEGIN TRY
        EXECUTE [booking].[SaveBooking] @BookingID = @BookingID OUTPUT, @RowVersion = @RowVersion,
                @Document = @Document, @UserId = @UserId, @UserTerminal = 'T046', @ApiKeyID = @Key, @IsQuiet = 1;
    END TRY
    BEGIN CATCH
        SET @Error = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
    IF @@TRANCOUNT = 0 BEGIN TRANSACTION;   -- hata her şeyi geri aldı; sayaç çağıranınkiyle aynı kalsın
END
GO
/* Kontenjan satırları: genel/operatör/havuzdaki operatör */
CREATE PROCEDURE #Sold (@Test nvarchar(200), @Room char(1), @StayDate date, @Expected nvarchar(40))
AS
BEGIN
    DECLARE @Actual nvarchar(40);
    SELECT @Actual = CONCAT(MAX(IIF(A.[OperatorID] = 0, A.[Sold], 0)), N'/',
                            MAX(IIF(A.[OperatorID] = C.[OperatorID], A.[Sold], 0)), N'/',
                            MAX(IIF(A.[OperatorID] = C.[PoolID], A.[Sold], 0)))
    FROM   #Ctx AS C
           INNER JOIN [contract].[Allotments] AS A
                   ON  A.[HotelID] = C.[HotelID] AND A.[ContractID] = C.[SellID] AND A.[StayDate] = @StayDate
                   AND A.[OperatorID] IN (0, C.[OperatorID], C.[PoolID]) AND A.[RoomID] = IIF(@Room = 'A', C.[RoomA],
                   C.[RoomB]);
    EXECUTE #Check @Test, @Expected, @Actual;
END
GO
/* Kaydın odalarını, girişi bugünden @Days gün sonra olacak şekilde kaydırır: ceza ve no-show bugüne bakar. */
CREATE PROCEDURE #Shift (@BookingID int, @Days int)
AS
BEGIN
    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Move int = (SELECT DATEDIFF(DAY, MIN([ArrivalDate]), DATEADD(DAY, @Days, @Today))
                         FROM [booking].[BookingRooms] WHERE [BookingID] = @BookingID);
    UPDATE N SET [StayDate] = DATEADD(DAY, @Move, N.[StayDate]), [AllotmentContractID] = NULL
    FROM   [booking].[BookingRoomNights] AS N
           INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingRoomID] = N.[BookingRoomID]
               AND R.[BookingID] = @BookingID;
    UPDATE [booking].[BookingRooms] SET [ArrivalDate] = DATEADD(DAY, @Move, [ArrivalDate]),
           [DepartureDate] = DATEADD(DAY, @Move, [DepartureDate]) WHERE [BookingID] = @BookingID;
END
GO

/* İsteği bugünden 5 gün sonraya alır ve o günlere release'i 10 gün olan kontenjan açar: release bugüne göre bakılır. */
CREATE PROCEDURE #Near (@BookingID int)
AS
BEGIN
    EXECUTE #Shift @BookingID, 5;
    INSERT INTO [contract].[Allotments] ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Allotment],
                                         [ReleaseDays])
    SELECT R.[HotelID], O.[ID], N.[StayDate], C.[SellID], R.[RoomID], 5, IIF(O.[ID] = 0, 0, 10)
    FROM   [booking].[BookingRooms] AS R
           INNER JOIN [booking].[BookingRoomNights] AS N ON N.[BookingRoomID] = R.[BookingRoomID]
           CROSS JOIN #Ctx AS C
           CROSS APPLY (VALUES (0), (C.[OperatorID])) AS O ([ID])
    WHERE  R.[BookingID] = @BookingID;
END
GO

/* ---------- 0) İstek numarası ve 0 ile boşaltma ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @Doc nvarchar(max), @E nvarchar(400), @A nvarchar(400), @V bigint;
-- Voucher'sız kaydın tekrarı: istek numarası aynıysa ilk kayıt döner, sonradan bozulan içerik bile yeni kayıt açmaz
DECLARE @R1 int, @R2 int, @R3 int, @Request nvarchar(100) = N'"requestID":"7b0e6a52-0f3f-4e0e-9a53-6a1f5d3c0461"';
DECLARE @Plain nvarchar(400) = N',"rooms":[{{B},"arrivalDate":"2035-06-10","departureDate":"2035-06-12","adult":2}]}';
SET @Doc = CONCAT(N'{{head},', @Request, @Plain);
EXECUTE #Save @Doc, @R1 OUTPUT, @Error = @E OUTPUT;
SET @A = CONCAT(@E, IIF(@R1 > 0, N'saved', N'none'));
EXECUTE #Save @Doc, @R2 OUTPUT, @Error = @E OUTPUT;
SET @A = CONCAT(@A, N' ', @E, IIF(@R2 = @R1, N'same', N'other'));
SET @Doc = CONCAT(N'{', @Request, N',"status":5}');
EXECUTE #Save @Doc, @R3 OUTPUT, @Error = @E OUTPUT;
SET @A = CONCAT(@A, N' ', @E, IIF(@R3 = @R1, N'same', N'other'));
EXECUTE #Check N'A repeated request without a voucher returns the first booking', N'saved same same', @A;
EXECUTE #Sold N'The repeated request takes no room', 'B', '20350610', N'1/1/1';
SELECT @A = CONCAT(COUNT(*), N' ', COUNT(B.[RequestID])) FROM [booking].[Bookings] AS B WHERE B.[BookingID] >= @R1;
EXECUTE #Check N'One booking keeps the request number', N'1 1', @A;

-- 0 alanı boşaltır, verilmeyen alan değişmez
DECLARE @Clear nvarchar(20) = (SELECT CONVERT(nvarchar(20), MAX([BookingRoomID])) FROM [booking].[BookingRooms]
        WHERE [BookingID] = @R1);
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @R1;
SELECT @Doc = CONCAT(N'{"marketID":', C.[CountryID], N',"countryID":', C.[CountryID],
                     N',"rooms":[{"bookingRoomID":', @Clear, N',"specialID":15141,"invoicingID":15404}]}')
FROM   #Ctx AS C;
EXECUTE #Save @Doc, @R1, @V, @Error = @E OUTPUT;
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @R1;
SET @Doc = CONCAT(N'{"marketID":0,"rooms":[{"bookingRoomID":', @Clear, N',"invoicingID":0}]}');
SET @A = @E;
EXECUTE #Save @Doc, @R1, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@A, @E, ISNULL(B.[MarketID], 0), N' ', IIF(B.[CountryID] > 0, N'kept', N'lost'), N' ',
                   R.[SpecialID], N' ', ISNULL(R.[InvoicingID], 0))
FROM   [booking].[Bookings] AS B INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingID] = B.[BookingID]
WHERE  B.[BookingID] = @R1;
EXECUTE #Check N'Zero clears the market and the invoicing, the other fields stay', N'0 kept 15141 0', @A;
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @R1;
SET @Doc = CONCAT(N'{"countryID":0,"rooms":[{"bookingRoomID":', @Clear, N',"specialID":0}]}');
EXECUTE #Save @Doc, @R1, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, ISNULL(B.[CountryID], 0), N' ', R.[SpecialID])
FROM   [booking].[Bookings] AS B INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingID] = B.[BookingID]
WHERE  B.[BookingID] = @R1;
EXECUTE #Check N'Zero clears the country and sets the room back to normal', N'0 15140', @A;
ROLLBACK TRANSACTION;
GO

/* ---------- 1) Kayıt: tutar, gece, kontenjan, tekrar ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @B int, @B2 int, @E nvarchar(400), @A nvarchar(400), @V bigint, @Rates bit;
DECLARE @Two nvarchar(400) = N'"guests":[{"firstName":"T","lastName":"T","age":40},
    {"firstName":"T","lastName":"T","age":38}]';
DECLARE @Doc nvarchar(max) = CONCAT(N'{{head},"voucher":"T046-1",', @Two, N',"rooms":[{{A},"arrivalDate":"2035-05-30",
    "departureDate":"2035-06-02","operatorAmount":380,"operatorCurrencyID":30059}],"flights":[{"direction":1,
    "flightDate":"2035-05-29","flightCode":"xq141","portFrom":"DUS","portTo":"AYT"}]}');
EXECUTE #Save @Doc, @B OUTPUT, @Error = @E OUTPUT;
EXECUTE #Check N'A manual booking is saved', N'', @E;

SELECT @A = STRING_AGG(CONCAT(N.[BuyingAmount], N'-', N.[SellingAmount]), N' ') WITHIN GROUP (ORDER BY N.[StayDate])
FROM   [booking].[BookingRoomNights] AS N
       INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingRoomID] = N.[BookingRoomID] AND R.[BookingID] = @B;
EXECUTE #Check N'Every night has its own period price', N'100.00-120.00 100.00-120.00 120.00-140.00', @A;

SELECT @A = STRING_AGG(CONCAT(A.[TypeID], N'=', CONVERT(decimal(9, 2), A.[Amount]), N':', CONVERT(decimal(9, 2),
        A.[NetAmount]),
                              N'+', CONVERT(decimal(9, 2), A.[VATAmount]), N'+', CONVERT(decimal(9, 2),
                              A.[StayTaxAmount])), N' ')
            WITHIN GROUP (ORDER BY A.[TypeID])
FROM   [booking].[BookingAmounts] AS A WHERE A.[BookingID] = @B AND A.[Active] = 1;
EXECUTE #Check N'Amounts and taxes',
        N'101=320.00:285.71+28.57+5.71 201=380.00:339.29+33.93+6.79 999=380.00:339.29+33.93+6.79', @A;

SELECT @A = CONCAT(COUNT(DISTINCT G.[BookingGuestID]), N'/', COUNT(DISTINCT RG.[BookingGuestID]), N'/',
                   COUNT(DISTINCT FG.[BookingGuestID]), N'/', MAX(F.[FlightCode]), N'/', MAX(B.[ArrivalDate]))
FROM   [booking].[Bookings] AS B
       INNER JOIN [booking].[BookingGuests] AS G ON G.[BookingID] = B.[BookingID]
       LEFT JOIN [booking].[BookingRoomGuests] AS RG ON RG.[BookingGuestID] = G.[BookingGuestID]
       LEFT JOIN [booking].[BookingFlightGuests] AS FG ON FG.[BookingGuestID] = G.[BookingGuestID]
       LEFT JOIN [booking].[BookingFlights] AS F ON F.[BookingFlightID] = FG.[BookingFlightID]
WHERE  B.[BookingID] = @B;
EXECUTE #Check N'Guests are linked to the room and the flight; the booking starts with the flight',
        N'2/2/2/XQ141/2035-05-29', @A;

SELECT @A = CONCAT(COUNT(*), N' ', SUM(IIF(C.[Details] LIKE N'%lastName%', 1, 0)))
FROM   [booking].[BookingChanges] AS C WHERE C.[BookingID] = @B;
EXECUTE #Check N'The change log has the booking and the room, without guest data', N'2 0', @A;

EXECUTE #Sold N'The first night is taken from the hotel, the operator and its pool', 'A', '20350530', N'1/1/1';
EXECUTE #Sold N'The last night is taken', 'A', '20350601', N'1/1/1';
EXECUTE #Sold N'The departure day is not taken', 'A', '20350602', N'0/0/0';

-- Kur: satış günü (bugün) için bültenler tamamsa dolu, değilse boş
SELECT @A = CONCAT(COUNT(*), N'/', COUNT(A.[EuroRate])) FROM [booking].[BookingAmounts] AS A WHERE A.[BookingID] = @B;
DECLARE @Ready nvarchar(10) = IIF([system].[ExchangeRatesReadyTo]() >= CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC'
                                      AT TIME ZONE 'Turkey Standard Time'), N'3/3', N'3/0');
EXECUTE #Check N'Rates are written only when the bulletins of the sales date are ready', @Ready, @A;

EXECUTE #Save @Doc, @B2 OUTPUT, @Error = @E OUTPUT;
SET @A = CONCAT(@E, IIF(@B2 = @B, N'same', N'other'));
EXECUTE #Check N'The same voucher returns the first booking', N'same', @A;
EXECUTE #Sold N'The repeated voucher takes no room', 'A', '20350530', N'1/1/1';

/* ---------- 2) Değişiklik ---------- */
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
UPDATE T SET [BaseRate] = 99, [UnitRate] = 99
FROM   [contract].[ContractRates] AS T INNER JOIN [contract].[ContractRooms] AS K
        ON K.[ContractRoomID] = T.[ContractRoomID]
       INNER JOIN #Ctx AS C ON C.[SellRev] = K.[RevisionID];
EXECUTE #Save N'{"agentID":7,"guests":[{"firstName":"X","lastName":"T","age":40},
    {"firstName":"T","lastName":"T","age":38}]}',
        @B, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, SUM(A.[Amount])) FROM [booking].[BookingAmounts] AS A
WHERE  A.[BookingID] = @B AND A.[TypeID] = 201 AND A.[Active] = 1;
EXECUTE #Check N'A new contract price does not touch a booking whose stay is the same', N'380.0000', @A;

DECLARE @Room nvarchar(20) = (SELECT CONVERT(nvarchar(20), MAX([BookingRoomID])) FROM [booking].[BookingRooms]
        WHERE [BookingID] = @B);
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
SET @Doc = CONCAT(N'{"reasonID":14954,"rooms":[{"bookingRoomID":', @Room,
                  N',"arrivalDate":"2035-05-31","departureDate":"2035-06-03"}]}');
EXECUTE #Save @Doc, @B, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, SUM(A.[Amount])) FROM [booking].[BookingAmounts] AS A
WHERE  A.[BookingID] = @B AND A.[TypeID] = 201 AND A.[Active] = 1;
EXECUTE #Check N'New dates are priced again', N'594.0000', @A;
EXECUTE #Sold N'The left night is released', 'A', '20350530', N'0/0/0';
EXECUTE #Sold N'The new night is taken', 'A', '20350602', N'1/1/1';
SELECT @A = CONCAT(C.[ReasonID], N' ', JSON_VALUE(C.[Details], '$.old.arrivalDate'), N' ', JSON_VALUE(C.[Details],
        '$.new.arrivalDate'))
FROM   [booking].[BookingChanges] AS C WHERE C.[BookingID] = @B AND C.[ChangeType] = 'RoomChanged';
EXECUTE #Check N'The change log keeps the reason, the old and the new dates', N'14954 2035-05-30 2035-05-31', @A;

SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
SET @Doc = CONCAT(N'{"rooms":[{"bookingRoomID":', @Room, N',"sellingAmount":100,"sellingCurrencyID":30059}]}');
EXECUTE #Save @Doc, @B, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, STRING_AGG(N.[SellingAmount], N' ') WITHIN GROUP (ORDER BY N.[StayDate]))
FROM   [booking].[BookingRoomNights] AS N WHERE N.[BookingRoomID] = @Room;
EXECUTE #Check N'A manual price is spread over the nights to the cent', N'33.33 33.33 33.34', @A;

/* ---------- 3) Kısmi iptal, geri açma ---------- */
DECLARE @U int = (SELECT [UserId] FROM #Ctx);
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Save N'{"rooms":[{{B},"arrivalDate":"2035-06-10","departureDate":"2035-06-12","adult":2,"childAges":"7"}]}',
        @B, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, MAX(A.[Amount]), N' ', MAX(R.[Adult]), N'+', MAX(R.[Child]))
FROM   [booking].[BookingRooms] AS R
       INNER JOIN [booking].[BookingAmounts] AS A ON A.[BookingRoomID] = R.[BookingRoomID] AND A.[TypeID] = 101
WHERE  R.[BookingID] = @B AND R.[BookingRoomID] <> @Room;
EXECUTE #Check N'A room with a child is added without guest names', N'300.0000 2+1', @A;
EXECUTE #Sold N'The added room is taken', 'B', '20350610', N'1/1/1';

DECLARE @Added varchar(20) = (SELECT MAX([BookingRoomID]) FROM [booking].[BookingRooms] WHERE [BookingID] = @B);
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE [booking].[CancelBooking] @BookingID = @B, @RowVersion = @V, @BookingRoomIDs = @Added, @ReasonID = 14954,
        @UserId = @U, @UserTerminal = 'T046', @IsQuiet = 1;
EXECUTE #Sold N'The cancelled room is released', 'B', '20350610', N'0/0/0';
SELECT @A = CONCAT(B.[Status], N' ', (SELECT COUNT(*) FROM [booking].[BookingPenalties] AS P WHERE P.[BookingID] = @B))
FROM   [booking].[Bookings] AS B WHERE B.[BookingID] = @B;
EXECUTE #Check N'The booking stays confirmed; no penalty years before the arrival', N'1 0', @A;

SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE [booking].[CancelBooking] @BookingID = @B, @RowVersion = @V, @ReasonID = 14954, @Notes = N'agreed',
        @PenaltyNights = 1, @UserId = @U, @UserTerminal = 'T046', @IsQuiet = 1;
SELECT @A = CONCAT(MAX(B.[Status]), N' ', MAX(F.[Status]), N' ', MAX(R.[Status]))
FROM   [booking].[Bookings] AS B INNER JOIN [booking].[BookingFlights] AS F ON F.[BookingID] = B.[BookingID]
       INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingID] = B.[BookingID] WHERE B.[BookingID] = @B;
EXECUTE #Check N'The last room cancels the booking and its flights', N'3 3 3', @A;
SELECT @A = STRING_AGG(CONCAT(P.[TypeID], N'=', P.[Amount], N'/', P.[Nights], N'/', P.[IsManual]), N' ') WITHIN
        GROUP (ORDER BY P.[TypeID])
FROM   [booking].[BookingPenalties] AS P WHERE P.[BookingID] = @B AND P.[Active] = 1;
EXECUTE #Check N'A manual penalty of one night', N'101=100.0000/1/1 201=33.3300/1/1', @A;
EXECUTE #Sold N'The cancelled booking is released', 'A', '20350531', N'0/0/0';

-- Voucher boşa çıktı: yeni kayıt açılır
SET @B2 = NULL;
EXECUTE #Save N'{{head},"voucher":"T046-1",
    "rooms":[{{B},"arrivalDate":"2035-07-10","departureDate":"2035-07-12","adult":2}]}',
        @B2 OUTPUT, @Error = @E OUTPUT;
SET @A = CONCAT(@E, IIF(@B2 <> @B, N'new', N'old'));
EXECUTE #Check N'The voucher of a cancelled booking can be used again', N'new', @A;
UPDATE [booking].[Bookings] SET [Voucher] = 'T046-2' WHERE [BookingID] = @B2;

SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE [booking].[ReopenBooking] @BookingID = @B, @RowVersion = @V, @BookingRoomIDs = @Room, @ReasonID = 14954,
        @UserId = @U, @UserTerminal = 'T046', @IsQuiet = 1;
SELECT @A = CONCAT(MAX(B.[Status]), N' ', MAX(F.[Status]), N' ', MIN(R.[Status]), N' ', MAX(R.[Status]), N' ',
                   (SELECT COUNT(*) FROM [booking].[BookingPenalties] AS P WHERE P.[BookingID] = @B AND P.[Active] = 1))
FROM   [booking].[Bookings] AS B INNER JOIN [booking].[BookingFlights] AS F ON F.[BookingID] = B.[BookingID]
       INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingID] = B.[BookingID] WHERE B.[BookingID] = @B;
EXECUTE #Check N'One reopened room opens the booking and the flights, and lifts the penalty', N'1 1 1 3 0', @A;
EXECUTE #Sold N'The reopened room is taken again', 'A', '20350531', N'1/1/1';

/* ---------- 4) Kademeler, no-show ---------- */
DECLARE @P nvarchar(400) = N'';
SELECT @P = STRING_AGG(CONCAT(D.[Days], N':', X.[Buying], N'/', X.[Selling]), N' ') WITHIN GROUP (ORDER BY D.[No])
FROM  (VALUES (1, 11), (2, 10), (3, 5), (4, 4), (5, -1)) AS D ([No], [Days])
       CROSS APPLY (SELECT ISNULL(MAX(IIF(P.[TypeID] = 101, P.[Nights], NULL)), 0) AS [Buying],
                           ISNULL(MAX(IIF(P.[TypeID] = 201, P.[Nights], NULL)), 0) AS [Selling]
                    FROM   [booking].[RoomPenalties](@Room, DATEADD(DAY, -D.[Days], '20350531'), NULL) AS P) AS X;
-- Alışın kademesi satıştan bir gece fazladır; konaklama 3 gecedir.
EXECUTE #Check N'Penalty nights 11, 10, 5, 4 and -1 days before the arrival (buying/selling)',
        N'11:0/0 10:3/2 5:3/2 4:3/3 -1:3/3', @P;
UPDATE [contract].[ContractCancellations] SET [Active] = 0 WHERE [ContractID] IN (SELECT [SellID] FROM #Ctx);
SELECT @P = STRING_AGG(CONCAT(D.[Days], N':', ISNULL(X.[Nights], 0)), N' ') WITHIN GROUP (ORDER BY D.[Days] DESC)
FROM  (VALUES (3), (2), (1), (0)) AS D ([Days])
       OUTER APPLY (SELECT P.[Nights] FROM [booking].[RoomPenalties](@Room, DATEADD(DAY, -D.[Days], '20350531'),
           NULL) AS P
                    WHERE P.[TypeID] = 201) AS X;
EXECUTE #Check N'A contract without rules: 3 nights on the arrival day, 1 night in the last 2 days',
        N'3:0 2:1 1:1 0:3', @P;

EXECUTE #Shift @B, 0;
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE [booking].[SetNoShow] @BookingID = @B, @RowVersion = @V, @BookingRoomID = @Room, @BuyingNights = 1,
        @SellingNights = 3, @UserId = @U, @UserTerminal = 'T046', @IsQuiet = 1;
SELECT @A = CONCAT(MAX(R.[Status]), N' ', STRING_AGG(CONCAT(P.[TypeID], N'=', P.[Amount]), N' ') WITHIN
        GROUP (ORDER BY P.[TypeID]))
FROM   [booking].[BookingPenalties] AS P INNER JOIN [booking].[BookingRooms] AS R
        ON R.[BookingRoomID] = P.[BookingRoomID]
WHERE  P.[BookingID] = @B AND P.[KindID] = 2 AND P.[Active] = 1;
EXECUTE #Check N'No-show: one buying night, three selling nights, the room stays confirmed',
        N'1 101=100.0000 201=100.0000', @A;
ROLLBACK TRANSACTION;
GO

/* ---------- 5) Son oda, istek, aşım, opsiyon, API ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @B int, @B2 int, @B3 int, @E nvarchar(400), @A nvarchar(400), @V bigint, @U int = (SELECT [UserId] FROM #Ctx);
DECLARE @Stay nvarchar(200) = N'"rooms":[{{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":2}]}';
DECLARE @Key int = (SELECT [ApiKeyID] FROM #Ctx);
DECLARE @Doc nvarchar(max) = CONCAT(N'{{head},"voucher":"T046-O","status":5,"optionUntil":"2035-01-01T10:00:00",',
        @Stay);
EXECUTE #Save @Doc, @B OUTPUT, @Error = @E OUTPUT;
EXECUTE #Sold N'An option takes the last room', 'B', '20350510', N'1/1/1';

SET @Doc = CONCAT(N'{{head},"voucher":"T046-R",', @Stay);
EXECUTE #Save @Doc, @B2 OUTPUT, @Api = 1, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, B.[Status], N' ', R.[Status], N' ', B.[ChannelID], N' ', COUNT(N.[AllotmentContractID]), N' ',
                   SUM(N.[SellingAmount]))
FROM   [booking].[Bookings] AS B INNER JOIN [booking].[BookingRooms] AS R ON R.[BookingID] = B.[BookingID]
       INNER JOIN [booking].[BookingRoomNights] AS N ON N.[BookingRoomID] = R.[BookingRoomID]
WHERE  B.[BookingID] = @B2 GROUP BY B.[Status], R.[Status], B.[ChannelID];
EXECUTE #Check N'An API booking without a free room becomes a priced request', N'2 2 10020 0 240.00', @A;
EXECUTE #Sold N'The request takes no room', 'B', '20350510', N'1/1/1';

UPDATE [booking].[Bookings] SET [OptionUntil] = '20200101' WHERE [BookingID] = @B;
DECLARE @Expired TABLE ([Expired] int, [Skipped] int);
INSERT INTO @Expired EXECUTE [booking].[ExpireOptions];
SELECT @A = CONCAT([Status], N' ', (SELECT IIF([Expired] >= 1, N'yes', N'no') FROM @Expired))
        FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Check N'An expired option is cancelled', N'3 yes', @A;
EXECUTE #Sold N'The expired option gives the room back', 'B', '20350510', N'0/0/0';

SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B2;
EXECUTE #Save N'{"status":1}', @B2, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, [Status]) FROM [booking].[Bookings] WHERE [BookingID] = @B2;
EXECUTE #Check N'The request is confirmed when there is a room', N'1', @A;
EXECUTE #Sold N'The confirmed request takes the room', 'B', '20350510', N'1/1/1';

-- Kesine dönen istekte ve geri açılan odada release / minimum konaklama; gerekçeyle aşılır
DECLARE @Limit int;
EXECUTE #Save N'{{head},"voucher":"T046-L","status":2,
    "rooms":[{{A},"arrivalDate":"2035-07-20","departureDate":"2035-07-22","adult":2}]}',
        @Limit OUTPUT, @Error = @E OUTPUT;
EXECUTE #Near @Limit;
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @Limit;
EXECUTE #Save N'{"status":1,"overrideReason":"late"}', @Limit, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, B.[Status], N' ', C.[Notes], N' ', JSON_VALUE(C.[Details], '$.state'))
FROM   [booking].[Bookings] AS B
       INNER JOIN [booking].[BookingChanges] AS C ON C.[BookingID] = B.[BookingID] AND C.[ChangeType] = 'Overbooked'
WHERE  B.[BookingID] = @Limit;
EXECUTE #Check N'A request inside the release days is confirmed only with a reason', N'1 late 7', @A;
DECLARE @Near date = (SELECT MIN([ArrivalDate]) FROM [booking].[BookingRooms] WHERE [BookingID] = @Limit);
EXECUTE #Sold N'It takes the room', 'A', @Near, N'1/1/0';
UPDATE A SET [ReleaseDays] = 0, [MinStay] = IIF(A.[OperatorID] = 0, 0, 3) FROM [contract].[Allotments] AS A
       INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID] AND C.[RoomA] = A.[RoomID]
WHERE  A.[StayDate] = @Near;
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @Limit;
EXECUTE [booking].[CancelBooking] @BookingID = @Limit, @RowVersion = @V, @ReasonID = 14954, @UserId = @U,
        @UserTerminal = 'T046', @IsQuiet = 1;
SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @Limit;
EXECUTE [booking].[ReopenBooking] @BookingID = @Limit, @RowVersion = @V, @ReasonID = 14954, @OverrideReason = N'short',
        @UserId = @U, @UserTerminal = 'T046', @IsQuiet = 1;
SELECT @A = COUNT(*) FROM [booking].[BookingChanges] WHERE [BookingID] = @Limit AND [ChangeType] = 'Overbooked'
        AND [Notes] = N'short';
EXECUTE #Check N'A room below the minimum stay is reopened only with a reason', N'1', @A;

-- Kuru alınmayan döviz: satış durmaz, tutarın kuru boş kalır ve sayılır
UPDATE [system].[SystemParameters]   -- yarından başlayınca eksik bülten yoktur
SET [IntValue] = CONVERT(int, CONVERT(char(8), DATEADD(DAY, 1, SYSDATETIME()), 112)) WHERE [Code] = 'ExchangeRatesFrom';
DECLARE @NoRate int, @Currency int = (SELECT MIN(F.[FinancialID]) FROM [system].[Financials] AS F
        WHERE F.[FinancialType] = 1132 AND F.[FinancialID] NOT IN (30154, 30059));
DELETE FROM [system].[ExchangeRates] WHERE [CurrencyID] = @Currency;
SET @Doc = CONCAT(N'{{head},"rooms":[{{A},"arrivalDate":"2035-07-25","departureDate":"2035-07-26","adult":2,
    "sellingAmount":10,"sellingCurrencyID":', @Currency, N'}]}');
EXECUTE #Save @Doc, @NoRate OUTPUT, @Error = @E OUTPUT;
DECLARE @Rates TABLE ([Filled] int, [Missing] int);
INSERT INTO @Rates EXECUTE [booking].[FillBookingRates];
SELECT @A = CONCAT(@E, COUNT(*), N'/', COUNT(A.[ExchangeRate]), N' ', (SELECT IIF([Missing] >= 1, N'yes', N'no')
        FROM @Rates))
FROM   [booking].[BookingAmounts] AS A WHERE A.[BookingID] = @NoRate AND A.[TypeID] = 201;
EXECUTE #Check N'A currency without rates does not stop the sale and is reported', N'1/0 yes', @A;

SET @A = IIF(OBJECT_DEFINITION(OBJECT_ID(N'[contract].[ImportOldAllotments]')) LIKE N'%BookingEntryOpen%', N'1', N'0');
EXECUTE #Check N'The allotment import (108) is closed while bookings are entered here', N'1', @A;

-- İki oda isteyen API kaydı: ilkine yer var, ikincisine yok; hiçbiri düşmez
EXECUTE #Save N'{{head},"voucher":"T046-2R",
    "rooms":[{{A},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":2},
    {{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":2}]}',
        @B3 OUTPUT, @Api = 1, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, MIN([Status]), N' ', MAX([Status])) FROM [booking].[BookingRooms] WHERE [BookingID] = @B3;
EXECUTE #Check N'One missing room makes the whole API booking a request', N'2 2', @A;
EXECUTE #Sold N'The free room of that request is not taken', 'A', '20350510', N'0/0/0';

SET @B3 = NULL;
SET @Doc = CONCAT(N'{{head},"overrideReason":"hotel agreed",', @Stay);
EXECUTE #Save @Doc, @B3 OUTPUT, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, B.[Status], N' ', C.[Notes]) FROM [booking].[Bookings] AS B
       INNER JOIN [booking].[BookingChanges] AS C ON C.[BookingID] = B.[BookingID] AND C.[ChangeType] = 'Overbooked'
WHERE  B.[BookingID] = @B3;
EXECUTE #Check N'A supervisor passes the allotment with a reason', N'1 hotel agreed', @A;
EXECUTE #Sold N'The overbooking is visible in the allotment', 'B', '20350510', N'2/2/2';

SET @B3 = NULL;
EXECUTE #Save N'{{head},"rooms":[{{A},"arrivalDate":"2035-05-20","departureDate":"2035-05-22","adult":2},
    {{A},"arrivalDate":"2035-05-21","departureDate":"2035-05-23","adult":2}]}', @B3 OUTPUT, @Error = @E OUTPUT;
EXECUTE #Sold N'Two rooms of one booking share the night between them', 'A', '20350521', N'2/2/2';

SET @B3 = NULL;
DECLARE @Company int = (SELECT MIN([CompanyID]) FROM [common].[Company]);
SET @Doc = CONCAT(N'{"companyID":', @Company,
        N',"serviceID":100546,"flights":[{"direction":1,"flightDate":"2035-05-10"}]}');
EXECUTE #Save @Doc, @B3 OUTPUT, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, IIF([CompanyID] = @Company, N'company', N'none'), N' ', ISNULL([OperatorID], 0))
FROM   [booking].[Bookings] WHERE [BookingID] = @B3;
EXECUTE #Check N'A transfer booking has a company instead of an operator', N'company 0', @A;

-- Asıl denetim UPDATE'in içindedir: fiyat hesabı yer var dese de dolu gece düşülmez (aynı anda gelen kayıtlar)
CREATE TABLE #AllotmentNights ([HotelID] int, [OperatorID] int, [StayDate] date, [ContractID] int, [RoomID] int,
                               [Rooms] int);
DECLARE @IsDone bit;
INSERT INTO #AllotmentNights
SELECT C.[HotelID], C.[OperatorID], '20350510', C.[SellID], C.[RoomB], 1 FROM #Ctx AS C;
SAVE TRANSACTION [T046];
EXECUTE [booking].[MoveAllotments] @Direction = 1, @IsDone = @IsDone OUTPUT;
ROLLBACK TRANSACTION [T046];
SET @A = @IsDone;
EXECUTE #Check N'A full night is refused by the update itself', N'0', @A;

/* ---------- 6) Denetim ---------- */
CREATE TABLE #Diffs ([HotelID] int, [OperatorID] int, [StayDate] date, [ContractID] int, [RoomID] int,
        [Allotment] smallint,
                     [Sold] smallint, [Booked] smallint, [IsFixed] bit);
DECLARE @Hotel int = ISNULL((SELECT [HotelID] FROM #Ctx), -1);   -- NULL bütün otelleri denetlerdi
INSERT INTO #Diffs EXECUTE [booking].[CompareAllotments] @HotelID = @Hotel, @From = '20350101';
SELECT @A = COUNT(*) FROM #Diffs;
EXECUTE #Check N'After all of these the allotments equal the bookings', N'0', @A;
UPDATE A SET [Sold] = 5 FROM [contract].[Allotments] AS A
       INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID] AND C.[RoomA] = A.[RoomID]
WHERE  A.[OperatorID] = 0 AND A.[StayDate] = '20350521';
INSERT INTO #Diffs EXECUTE [booking].[CompareAllotments] @HotelID = @Hotel, @From = '20350101', @Apply = 1;
SELECT @A = CONCAT(COUNT(*), N' ', MAX([Sold]), N' ', MAX([Booked])) FROM #Diffs;
EXECUTE #Check N'The nightly check finds a wrong count', N'1 5 2', @A;
EXECUTE #Sold N'The nightly check corrects it', 'A', '20350521', N'2/2/2';
ROLLBACK TRANSACTION;
GO

/* ---------- 7) Genel satır, serbest satış ve yaş (kararlar 28.12.2026) ---------- */
BEGIN TRANSACTION;
EXECUTE #Setup;
DECLARE @B int, @E nvarchar(400), @A nvarchar(400);
DECLARE @Room nvarchar(200) = N'"rooms":[{{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":2}]}';
DECLARE @Shared nvarchar(400) = CONCAT(N'{{head},', @Room);
DECLARE @Owner nvarchar(400) = CONCAT(N'{"operatorID":{other},"serviceID":100541,"channelID":10020,', @Room);

UPDATE A SET [Allotment] = 0, [IsStopped] = 1, [MinStay] = 9, [ReleaseDays] = 200
FROM   [contract].[Allotments] AS A
       INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID] AND C.[RoomB] = A.[RoomID]
WHERE  A.[OperatorID] = 0;
EXECUTE #Save @Shared, @B OUTPUT, @Api = 1, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, [Status]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Check N'The whole contract row does not stop a shared operator', N'1', @A;
EXECUTE #Sold N'The whole contract row counts the room and goes over', 'B', '20350510', N'1/1/1';

UPDATE A SET [IsStopped] = 0, [MinStay] = 0, [ReleaseDays] = 0
FROM   [contract].[Allotments] AS A
       INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID] AND C.[RoomB] = A.[RoomID];
SET @B = NULL;
EXECUTE #Save @Owner, @B OUTPUT, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, [Status]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Check N'The owner of the contract needs the whole contract row', N'2', @A;

UPDATE A SET [Allotment] = 2 FROM [contract].[Allotments] AS A
       INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID] AND C.[RoomB] = A.[RoomID]
WHERE  A.[OperatorID] = 0;
SET @B = NULL;
EXECUTE #Save @Owner, @B OUTPUT, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, [Status]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Check N'The owner sells when both rows have a room', N'1', @A;

UPDATE A SET [Allotment] = 0 FROM [contract].[Allotments] AS A
       INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID] AND C.[RoomB] = A.[RoomID];
SET @Shared = REPLACE(REPLACE(@Shared, N'05-10', N'05-20'), N'05-12', N'05-22');
SET @B = NULL;
EXECUTE #Save @Shared, @B OUTPUT, @Api = 1, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, [Status]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Check N'No allotment is not a free sale: the API booking is a request', N'2', @A;

UPDATE C SET [IsFreeSale] = 1 FROM [contract].[Contracts] AS C INNER JOIN #Ctx AS X ON X.[SellID] = C.[ContractID];
SET @B = NULL;
EXECUTE #Save @Shared, @B OUTPUT, @Api = 1, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, [Status]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Check N'A free sale contract is sold without allotment', N'1', @A;
EXECUTE #Sold N'The free sale is counted', 'B', '20350520', N'1/1/1';

UPDATE A SET [IsStopped] = 1 FROM [contract].[Allotments] AS A
       INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID] AND C.[RoomB] = A.[RoomID]
WHERE  A.[OperatorID] = C.[OperatorID];
SET @B = NULL;
EXECUTE #Save @Shared, @B OUTPUT, @Api = 1, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, [Status]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
EXECUTE #Check N'A stop sale closes the free sale too', N'2', @A;

-- 8 yaşındaki "yetişkin" çocuk, 20 yaşındaki "çocuk" yetişkin fiyatı alır; tip olduğu gibi kalır.
SET @B = NULL;
EXECUTE #Save N'{{head},"guests":[{"guestType":1,"age":40},{"guestType":2,"age":20},{"guestType":1,"age":8}],
    "rooms":[{{A},"arrivalDate":"2035-05-10","departureDate":"2035-05-11"}]}', @B OUTPUT, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, R.[Adult], N'+', R.[Child], N' ',
                   (SELECT SUM(N.[SellingAmount]) FROM [booking].[BookingRoomNights] AS N
                    WHERE N.[BookingRoomID] = R.[BookingRoomID]), N' ',
                   (SELECT STRING_AGG(CONCAT(T.[GuestType], T.[PricedType], T.[IsDifferent]), ' ')
                               WITHIN GROUP (ORDER BY T.[GuestNo])
                    FROM   [booking].[RoomGuestTypes](R.[BookingRoomID]) AS T))
FROM   [booking].[BookingRooms] AS R WHERE R.[BookingID] = @B;
EXECUTE #Check N'The age decides the price and the wrong types are marked', N'2+1 150.00 110 211 121', @A;

DECLARE @V bigint = (SELECT CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B);
EXECUTE #Save N'{"guests":[{"guestNo":1,"guestType":1,"age":40},{"guestNo":2,"guestType":1,"age":20},
    {"guestNo":3,"guestType":2,"age":8}]}', @B, @V, @Error = @E OUTPUT;
SELECT @A = CONCAT(@E, COUNT(*), N' ', SUM(CONVERT(int, T.[IsDifferent])))
FROM   [booking].[BookingRooms] AS R CROSS APPLY [booking].[RoomGuestTypes](R.[BookingRoomID]) AS T
WHERE  R.[BookingID] = @B;
EXECUTE #Check N'Correcting the types needs no reason and no new price', N'3 0', @A;
ROLLBACK TRANSACTION;
GO

/* ---------- 8) Reddedilenler: hata her şeyi geri aldığı için her biri kendi transaction'ındadır ---------- */
DECLARE @Refused TABLE ([No] int IDENTITY(1, 1) PRIMARY KEY, [Test] nvarchar(200), [Document] nvarchar(1000),
        [Kind] int,
                        [Expected] nvarchar(200));
DECLARE @R nvarchar(200) = N'"rooms":[{{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":2';
INSERT INTO @Refused ([Test], [Document], [Kind], [Expected])
-- [Kind]: 0 yeni, 1 değişiklik, 2 API, 3 giriş kapalı, 4 yetkisiz, 5 ikinci kayıt, 6 başka anahtar, 7 eski sürüm,
-- 8 muhasebeleşmiş, 9 release içinde kalan isteği kesinleştirme, 10 kısa konaklamayı geri açma,
-- 11 başka operatörün istek numarası
VALUES (N'Entry is closed', N'{{head},' + @R + N'}]}', 3, N'50422'),
       (N'A user without a grant', N'{{head},' + @R + N'}]}', 4, N'50403'),
       (N'The last room is sold twice by hand', N'{{head},' + @R + N'}]}', 5, N'50422'),
       (N'No override without a reason from an API key', N'{{head},"overrideReason":"x",' + @R + N'}]}', 2, N'50400'),
       (N'An API key cannot give a price', N'{{head},' + @R + N',"sellingAmount":1,"sellingCurrencyID":30059}]}', 2,
           N'50400'),
       (N'An API key cannot book for another operator', N'{"operatorID":{other},"serviceID":100541,' + @R + N'}]}', 2,
           N'50403'),
       (N'An API key cannot open the booking of another operator', N'{"agentID":1}', 6, N'50404'),
       (N'An old version is refused', N'{"agentID":1}', 7, N'50409'),
       (N'A request inside the release days cannot be confirmed', N'{"status":1}', 9, N'50422'),
       (N'A room below the minimum stay cannot be reopened', N'', 10, N'50422'),
       (N'New dates need a reason', N'{"rooms":[{"bookingRoomID":{room},"departureDate":"2035-05-13"}]}', 1, N'50400'),
       (N'A room in accounting cannot change',
           N'{"reasonID":14954,"rooms":[{"bookingRoomID":{room},"departureDate":"2035-05-13"}]}',
        8, N'50422'),
       (N'Four adults do not fit the room',
           N'{{head},"rooms":[{{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":4}]}',
        0, N'50422'),
       (N'A company needs the transfer service', N'{{head},"companyID":10,' + @R + N'}]}', 0, N'50400'),
       (N'A transfer booking needs a company',
           N'{"serviceID":100546,"flights":[{"direction":1,"flightDate":"2035-05-10"}]}', 0, N'50400'),
       (N'An option needs an expiry time', N'{{head},"status":5,' + @R + N'}]}', 0, N'50400'),
       (N'A new booking cannot be cancelled', N'{{head},"status":3,' + @R + N'}]}', 0, N'50400'),
       (N'A guest number that does not exist',
           N'{{head},"rooms":[{{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","guestNos":[4]}]}',
        0, N'50400'),
       (N'A booking without a room or a flight', N'{{head}}', 0, N'50400'),
       (N'A broken document', N'{"operatorID":', 0, N'50400'),
       (N'A request number that is not a GUID', N'{{head},"requestID":"x","rooms":[{{B},"arrivalDate":"2035-05-10",
    "departureDate":"2035-05-12","adult":2}]}', 0, N'50400'),
       (N'The request number of another operator', N'{"requestID":"7b0e6a52-0f3f-4e0e-9a53-6a1f5d3c0462",
    "rooms":[{{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":2}]}', 11, N'50409');
DECLARE @No int = 1, @Test nvarchar(200), @Doc nvarchar(1000), @Kind int, @Expected nvarchar(200), @E nvarchar(400);
DECLARE @B int, @N int, @V bigint, @User int, @IsApi bit;
WHILE @No <= (SELECT MAX([No]) FROM @Refused)
BEGIN
    SELECT @Test = [Test], @Doc = [Document], @Kind = [Kind], @Expected = [Expected], @B = NULL, @N = NULL, @V = NULL,
           @E = N'', @User = NULL
    FROM   @Refused WHERE [No] = @No;
    BEGIN TRANSACTION;
    EXECUTE #Setup;
    IF @Kind IN (1, 5, 6, 7, 8, 9, 10, 11)
    BEGIN
        EXECUTE #Save N'{{head},"voucher":"T046-X",
    "rooms":[{{B},"arrivalDate":"2035-05-10","departureDate":"2035-05-12","adult":2}]}',
                @B OUTPUT, @Error = @E OUTPUT;
        SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
        SET @Doc = REPLACE(@Doc, N'{room}', ISNULL((SELECT MAX([BookingRoomID]) FROM [booking].[BookingRooms]
                WHERE [BookingID] = @B), 0));
    END;
    IF @Kind = 3 UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'BookingEntryOpen';
    IF @Kind = 4 SET @User = -1;
    IF @Kind = 11 UPDATE [booking].[Bookings] SET [RequestID] = '7b0e6a52-0f3f-4e0e-9a53-6a1f5d3c0462'
                  WHERE [BookingID] = @B;
    IF @Kind IN (6, 11) UPDATE #Ctx SET [ApiKeyID] = [OtherKeyID];
    IF @Kind = 7 SET @V = @V - 1;
    IF @Kind = 8 UPDATE [booking].[BookingAmounts] SET [AccountingID] = 1 WHERE [BookingID] = @B;
    IF @Kind = 9
    BEGIN
        EXECUTE #Save N'{"status":2}', @B, @V, @Error = @E OUTPUT;
        EXECUTE #Near @B;
    END;
    IF @Kind = 10
    BEGIN
        SET @User = (SELECT [UserId] FROM #Ctx);
        EXECUTE [booking].[CancelBooking] @BookingID = @B, @RowVersion = @V, @ReasonID = 14954, @UserId = @User,
                @UserTerminal = 'T046', @IsQuiet = 1;
        UPDATE A SET [MinStay] = 3 FROM [contract].[Allotments] AS A
               INNER JOIN #Ctx AS C ON C.[HotelID] = A.[HotelID] AND C.[SellID] = A.[ContractID];
    END;
    IF @Kind IN (9, 10) SELECT @V = CONVERT(bigint, [Version]) FROM [booking].[Bookings] WHERE [BookingID] = @B;
    SET @N = IIF(@Kind IN (5, 11), NULL, @B);
    SET @IsApi = IIF(@Kind IN (2, 6, 11), 1, 0);
    IF @Kind = 10
    BEGIN
        BEGIN TRY
            EXECUTE [booking].[ReopenBooking] @BookingID = @B, @RowVersion = @V, @ReasonID = 14954, @UserId = @User,
                    @UserTerminal = 'T046', @IsQuiet = 1;
        END TRY
        BEGIN CATCH
            SET @E = CONCAT(ERROR_NUMBER(), N'');
        END CATCH;
    END
    ELSE
        EXECUTE #Save @Doc, @N, @V, @IsApi, @E OUTPUT, @User;
    SET @E = LEFT(@E, 5);
    EXECUTE #Check @Test, @Expected, @E;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @No += 1;
END;
GO

DECLARE @Results TABLE ([TestNo] int, [Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400));
DECLARE @Count int = CONVERT(int, SESSION_CONTEXT(N'T046'));
DECLARE @Failed int;

INSERT INTO @Results ([TestNo], [Test], [Expected], [Actual])
SELECT N.[No], J.[Test], J.[Expected], J.[Actual]
FROM  (SELECT TOP (@Count) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No] FROM sys.all_columns) AS N
       CROSS APPLY OPENJSON(CONVERT(nvarchar(4000), SESSION_CONTEXT(CONCAT(N'T046.', N.[No]))))
                   WITH ([Test] nvarchar(200), [Expected] nvarchar(400), [Actual] nvarchar(400)) AS J;

SELECT IIF([Expected] = [Actual], N'OK', N'FAILED') AS [Result], [Test], [Expected], [Actual]
FROM   @Results
ORDER BY [TestNo];

SET @Failed = (SELECT COUNT(*) FROM @Results WHERE [Expected] <> [Actual]);
IF @Failed > 0 OR @Count <> 89
    RAISERROR(N'T046: %d of %d tests failed.', 16, 1, @Failed, @Count);
ELSE
    PRINT CONCAT(N'T046: all ', @Count, N' tests passed.');
GO
