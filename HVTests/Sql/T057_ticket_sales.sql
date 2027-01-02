/* ============================================================================
   HappyVerse - SQL kabul testi T057: Tur satışları, yolcular ve bilet koçanları (Sql\152)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Bilet girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T057_ticket_sales.sql
   Kapsam:
     - Yetki      : üç menü doğru forma bağlıdır; bilinmeyen kullanıcı 403; giriş kapalıyken kayıt 422
     - Tutarlılık : biletin durumu satışıyla aynıdır; bir biletin tek aktif satışı vardır; silinmiş satışın aktif
                    yolcusu ve tutarı yoktur
     - Koçan      : her numaraya bilet; aralık değişince biletler; çakışma 409; satılmış biletli koçan 422
     - Satış      : fiyat, KDV, iki taraf, alış saati, yolcu sayısı, promosyon, elle ve ücretsiz satış
     - Durum      : iptal, geri alma, silme; hesaplaşmış ve kilitli satış 422; gelmeyen yolcu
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
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'TicketEntryOpen'), 0);
DECLARE @User    int;

SELECT TOP (1) @User = U.[UsersID]
FROM   [system].[Users] AS U
WHERE  U.[Active] = 1
AND    U.[Status] = 1
AND   ([system].[IsSuperUser](U.[UsersID]) = 1
       OR (SELECT COUNT(DISTINCT G.[Form]) FROM [system].[UserGrantRows](U.[UsersID]) AS G
           WHERE G.[Form] IN (10318, 10320) AND G.[Grants] BETWEEN 10439 AND 10441) = 2)
ORDER BY U.[UsersID];
INSERT @Results VALUES (N'A user who may delete tickets exists', N'user', @User, IIF(@User IS NULL, 0, 1));

/* ---------- Eşleme, metinler, tutarlılık ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(', V.[Entity], N', ', V.[Type], N')'), V.[FormID],
       [system].[EntityFormID](V.[Entity], V.[Type]),
       IIF([system].[EntityFormID](V.[Entity], V.[Type]) = V.[FormID], 1, 0)
FROM  (VALUES ('TicketSales', 0, 10318), ('TicketSales', 1, 10317), ('TicketBooklets', 0, 10320))
      AS V ([Entity], [Type], [FormID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Options without a caption', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM   [excursion].[TicketSaleOptions]() AS P
WHERE  NOT EXISTS (SELECT 1 FROM [system].[Captions] AS T WHERE T.[CaptionID] = P.[ID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES (N'Passengers'), (N'Ticket Booklets'), (N'Set as Free'), (N'Guests in House')) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Tickets whose status differs from their sale', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM   [excursion].[TicketSales] AS S
       INNER JOIN [excursion].[Tickets] AS T
               ON T.[TicketID] = S.[TicketID]
WHERE  S.[Active] = 1
AND    T.[Status] <> S.[Status];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Active rows of a deleted ticket sale', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
FROM  (SELECT X.[TicketSaleID] FROM [excursion].[TicketPaxes] AS X WHERE X.[Active] = 1
       UNION ALL
       SELECT A.[TicketSaleID] FROM [excursion].[TicketAmounts] AS A WHERE A.[Active] = 1) AS R
       INNER JOIN [excursion].[TicketSales] AS S
               ON S.[TicketSaleID] = R.[TicketSaleID]
WHERE  S.[Active] <> 1;

/* ---------- Yetki ve giriş anahtarı ---------- */
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTicketSalesList] @UserId = -1, @View = 1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the tickets', N'50403', @Error,
                        IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTicketPaxesList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the passengers', N'50403', @Error,
                        IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTicketBookletsList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the booklets', N'50403', @Error,
                        IIF(@Error = 50403, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[GetTicketSalesList] @UserId = @User;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'A list without a date or a ticket number', N'50400', @Error,
                        IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @UserId = -1, @UserTerminal = 'T057', @Request = 'XX';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Invalid Request', N'50400', @Error,
                        IIF(@Error = 50400, 1, 0));
SET @Error = 0;
BEGIN TRY
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @UserId = @User, @UserTerminal = 'T057',
                                             @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Saving is refused while the entry is closed', IIF(@WasOpen = 1, 50400, 50422), @Error,
                        IIF(@Error = IIF(@WasOpen = 1, 50400, 50422), 1, 0));

/* ---------- Deneme kayıtlarının dayanağı ---------- */
DECLARE @Ids TABLE ([ItemID] int, [RequestResult] int);
DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
DECLARE @TourDate date = DATEADD(DAY, 700, @Today);
DECLARE @GuideID int, @Tour int, @HotelID int, @RegionID int, @AreaID int, @OperatorID int, @CompanyID int, @Cur int;
DECLARE @Booklet int, @T1 int, @T2 int, @T3 int, @Contract int, @Promo int, @Sale int, @Sale2 int, @Pax int,
    @Old bigint;
DECLARE @Pickup time(0);

SELECT @GuideID = MIN(P.[PersonID]) FROM [operation].[Persons] AS P WHERE P.[TypeID] = 10346 AND P.[Active] = 1;
SELECT @Tour = MIN(E.[ExcursionID]) FROM [common].[Excursions] AS E
WHERE  E.[CategoryID] = 10402 AND E.[Active] = 1 AND E.[Status] = 1;
SELECT TOP (1) @HotelID = H.[HotelID], @RegionID = R.[GeographicID], @AreaID = R.[ReferID]
FROM   [common].[Hotels] AS H
       INNER JOIN [system].[Geographics] AS S
               ON S.[GeographicID] = H.[SubRegionID] AND S.[GeographicType] = 1115
       INNER JOIN [system].[Geographics] AS R
               ON R.[GeographicID] = S.[UpperID] AND R.[GeographicType] = 1114
       INNER JOIN [system].[Geographics] AS A
               ON A.[GeographicID] = R.[ReferID] AND A.[GeographicType] = 1119
WHERE  H.[Active] = 1 AND H.[Status] = 1
ORDER BY H.[HotelID];
SELECT @OperatorID = MIN(O.[OperatorID]) FROM [common].[Operators] AS O WHERE O.[Active] = 1 AND O.[Status] = 1;
SELECT @CompanyID = MIN(Y.[CompanyID]) FROM [common].[Company] AS Y WHERE Y.[CategoryID] = 10392 AND Y.[Active] = 1;
SELECT @Cur = MIN(F.[FinancialID]) FROM [system].[Financials] AS F
WHERE  F.[FinancialType] = 1132 AND F.[Active] = 1 AND F.[Status] = 1;
SELECT @Pickup = T.[PickupTime] FROM [excursion].[TicketPickupTime](@Tour, @HotelID) AS T;

BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [MainID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom],
               [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14605, @Contract, @CompanyID, @OperatorID, @Cur, 15982, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Promo = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Promo, @Tour, @RegionID, 30, 10, 5, 12);

    -- Koçan
    INSERT @Ids EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX([ItemID]) FROM @Ids; DELETE @Ids;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A booklet opens one ticket for each number', N'5: ZT57-101 - ZT57-105',
           CONCAT(COUNT(*), N': ', MIN(T.[TicketCode]), N' - ', MAX(T.[TicketCode])),
           IIF(COUNT(*) = 5 AND MIN(T.[TicketCode]) = 'ZT57-101' AND MAX(T.[Status]) = 0, 1, 0)
    FROM   [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet AND T.[Active] = 1;
    INSERT @Ids EXECUTE [excursion].[CrudTicketBooklets] @BookletID = @Booklet, @FirstNo = 103, @LastNo = 108,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A new number range changes the tickets', N'6: 103 - 108',
           CONCAT(COUNT(*), N': ', MIN(T.[TicketNo]), N' - ', MAX(T.[TicketNo])),
           IIF(COUNT(*) = 6 AND MIN(T.[TicketNo]) = 103 AND MAX(T.[TicketNo]) = 108, 1, 0)
    FROM   [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet AND T.[Active] = 1;
    SELECT @T1 = MIN(T.[TicketID]), @T3 = MAX(T.[TicketID]) FROM [excursion].[Tickets] AS T
    WHERE  T.[BookletID] = @Booklet AND T.[Active] = 1;
    SELECT @T2 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T
    WHERE  T.[BookletID] = @Booklet AND T.[Active] = 1 AND T.[TicketID] > @T1;

    -- Satış: 2 yetişkin, 1 çocuk (7 yaş), 1 bebek (1 yaş)
    DELETE @Ids;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @Adult = 2, @Child = 1, @Infant = 1, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX([ItemID]) FROM @Ids; DELETE @Ids;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The price of 2 adults, 1 child and 1 infant, for both sides', N'2: 100.00 100.00',
           CONCAT(COUNT(*), N': ', MIN(A.[Amount]), N' ', MAX(A.[Amount])),
           IIF(COUNT(*) = 2 AND MIN(A.[Amount]) = 100 AND MAX(A.[Amount]) = 100 AND MIN(A.[Vat]) > 0, 1, 0)
    FROM   [excursion].[TicketAmounts] AS A WHERE A.[TicketSaleID] = @Sale AND A.[Active] = 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The ticket is sold with its pick up time and passengers', N'1 2 1 1',
           CONCAT_WS(N' ', T.[Status], S.[Adult], S.[Child], S.[Infant]),
           IIF(T.[Status] = 1 AND S.[Adult] = 2 AND S.[Child] = 1 AND S.[Infant] = 1
               AND ISNULL(S.[PickupTime], '00:00') = ISNULL(@Pickup, '00:00'), 1, 0)
    FROM   [excursion].[TicketSales] AS S
           INNER JOIN [excursion].[Tickets] AS T
                   ON T.[TicketID] = S.[TicketID]
    WHERE  S.[TicketSaleID] = @Sale;
    SELECT @Pax = MIN(X.[TicketPaxID]) FROM [excursion].[TicketPaxes] AS X
    WHERE  X.[TicketSaleID] = @Sale AND X.[Active] = 1 AND X.[TitleID] = 13080;
    INSERT @Ids EXECUTE [excursion].[CrudTicketPaxes] @TicketPaxID = @Pax, @Age = 13, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A child older than the child age is an adult', N'3 0 120.00',
           CONCAT_WS(N' ', S.[Adult], S.[Child], A.[Amount]),
           IIF(S.[Adult] = 3 AND S.[Child] = 0 AND A.[Amount] = 120, 1, 0)
    FROM   [excursion].[TicketSales] AS S
           INNER JOIN [excursion].[TicketAmounts] AS A
                   ON A.[TicketSaleID] = S.[TicketSaleID] AND A.[Active] = 1 AND A.[Side] = 1
    WHERE  S.[TicketSaleID] = @Sale;
    UPDATE [excursion].[TicketPaxes] SET [BirthDate] = '20000101', [Age] = 60 WHERE [TicketPaxID] = @Pax;
    INSERT @Ids EXECUTE [excursion].[CrudTicketPaxes] @TicketPaxID = @Pax, @Age = 13, @BirthDate = '20000101',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A changed age replaces the old birth date', N'13 -',
           CONCAT_WS(N' ', X.[Age], ISNULL(CONVERT(varchar(10), X.[BirthDate], 23), '-')),
           IIF(X.[Age] = 13 AND X.[BirthDate] IS NULL, 1, 0)
    FROM   [excursion].[TicketPaxes] AS X WHERE X.[TicketPaxID] = @Pax;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @SellingID = 14187, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The promotion price', N'90.00',
           MIN(A.[Amount]),
           IIF(MIN(A.[Amount]) = 90 AND MAX(A.[Amount]) = 90 AND COUNT(*) = 2, 1, 0)
    FROM   [excursion].[TicketAmounts] AS A WHERE A.[TicketSaleID] = @Sale AND A.[Active] = 1;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @SellingID = 14185, @SellingAmount = 77.5,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The price entered by hand, in the currency of the contract', N'77.50',
           MIN(A.[Amount]),
           IIF(MIN(A.[Amount]) = 77.5 AND MIN(A.[CurrencyID]) = @Cur AND COUNT(*) = 2, 1, 0)
    FROM   [excursion].[TicketAmounts] AS A WHERE A.[TicketSaleID] = @Sale AND A.[Active] = 1;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @SellingID = 14186, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A free ticket has no amount', N'0',
           COUNT(*),
           IIF(COUNT(*) = 0, 1, 0)
    FROM   [excursion].[TicketAmounts] AS A WHERE A.[TicketSaleID] = @Sale AND A.[Active] = 1;

    -- Fiyatı etkilemeyen değişiklik tutarı değiştirmez, kontratın fiyatı sonradan değişmiş olsa da.
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @SellingID = 14184, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    UPDATE [excursion].[TourSales] SET [Adult] = 50 WHERE [ContractID] = @Contract;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @Notes = N'x', @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A note does not change the amount', N'120.00',
           MIN(A.[Amount]),
           IIF(MIN(A.[Amount]) = 120 AND MAX(A.[Amount]) = 120, 1, 0)
    FROM   [excursion].[TicketAmounts] AS A WHERE A.[TicketSaleID] = @Sale AND A.[Active] = 1;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @Recalculate = 1, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Recalculate takes the new price', N'150.00',
           MIN(A.[Amount]),
           IIF(MIN(A.[Amount]) = 150 AND MAX(A.[Amount]) = 150, 1, 0)
    FROM   [excursion].[TicketAmounts] AS A WHERE A.[TicketSaleID] = @Sale AND A.[Active] = 1;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @Infant = 0, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A lower number removes the passenger without a name', N'3 0 0',
           CONCAT_WS(N' ', S.[Adult], S.[Child], S.[Infant]),
           IIF(S.[Adult] = 3 AND S.[Infant] = 0
               AND (SELECT COUNT(*) FROM [excursion].[TicketPaxes] AS X
                    WHERE X.[TicketSaleID] = @Sale AND X.[Active] = 1) = 3, 1, 0)
    FROM   [excursion].[TicketSales] AS S WHERE S.[TicketSaleID] = @Sale;

    -- Aynı misafirlere ikinci tur
    DELETE @Ids;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @SourceID = @Sale, @TicketID = @T2,
        @GuideID = @GuideID, @ExcursionID = @Tour, @TourDate = @TourDate, @UserId = @User, @UserTerminal = 'T057',
            @Request = 'CREATE';
    SELECT @Sale2 = MAX([ItemID]) FROM @Ids; DELETE @Ids;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A second ticket for the same clients copies the passengers', N'3: TEST Client',
           CONCAT(COUNT(*), N': ', MAX(X.[FullName])),
           IIF(COUNT(*) = 3 AND MAX(X.[FullName]) = N'TEST Client', 1, 0)
    FROM   [excursion].[TicketPaxes] AS X WHERE X.[TicketSaleID] = @Sale2 AND X.[Active] = 1;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale2, @TicketID = @T3, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Changing the ticket frees the old one', N'0 1',
           CONCAT_WS(N' ', MAX(IIF(T.[TicketID] = @T2, T.[Status], NULL)), MAX(IIF(T.[TicketID] = @T3, T.[Status],
               NULL))),
           IIF(MAX(IIF(T.[TicketID] = @T2, T.[Status], NULL)) = 0 AND MAX(IIF(T.[TicketID] = @T3, T.[Status],
               NULL)) = 1, 1, 0)
    FROM   [excursion].[Tickets] AS T WHERE T.[TicketID] IN (@T2, @T3);

    -- İptal, geri alma, silme
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale2, @Status = 3, @CancelNote = N'ill',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A cancelled sale cancels its ticket', N'3 3 ill',
           CONCAT_WS(N' ', S.[Status], T.[Status], S.[CancelNote]),
           IIF(S.[Status] = 3 AND T.[Status] = 3 AND S.[CancelledOn] = @Today, 1, 0)
    FROM   [excursion].[TicketSales] AS S
           INNER JOIN [excursion].[Tickets] AS T
                   ON T.[TicketID] = S.[TicketID]
    WHERE  S.[TicketSaleID] = @Sale2;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale2, @Status = 1, @UserId = @User,
        @UserTerminal = 'T057',
        @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A cancelled sale can be set active', N'1 1',
           CONCAT_WS(N' ', S.[Status], T.[Status]),
           IIF(S.[Status] = 1 AND T.[Status] = 1 AND S.[CancelledOn] IS NULL, 1, 0)
    FROM   [excursion].[TicketSales] AS S
           INNER JOIN [excursion].[Tickets] AS T
                   ON T.[TicketID] = S.[TicketID]
    WHERE  S.[TicketSaleID] = @Sale2;
    INSERT @Ids EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale2, @UserId = @User,
        @UserTerminal = 'T057', @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Deleting a sale frees its ticket', N'9 0',
           CONCAT_WS(N' ', S.[Active], T.[Status]),
           IIF(S.[Active] = 9 AND T.[Status] = 0
               AND NOT EXISTS (SELECT 1 FROM [excursion].[TicketPaxes] AS X
                               WHERE X.[TicketSaleID] = @Sale2 AND X.[Active] = 1), 1, 0)
    FROM   [excursion].[TicketSales] AS S
           INNER JOIN [excursion].[Tickets] AS T
                   ON T.[TicketID] = S.[TicketID]
    WHERE  S.[TicketSaleID] = @Sale2;

    -- Hesaplaşmış satışta gelmeyen yolcu yine işaretlenir
    UPDATE [excursion].[TicketAmounts] SET [SettlementID] = 1 WHERE [TicketSaleID] = @Sale AND [Side] = 1;
    INSERT @Ids EXECUTE [excursion].[CrudTicketPaxes] @TicketPaxID = @Pax, @IsNoShow = 1, @NoShowNote = N'late',
        @AllPaxes = 1, @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'No show of the whole settled ticket', N'3',
           COUNT(*),
           IIF(COUNT(*) = 3, 1, 0)
    FROM   [excursion].[TicketPaxes] AS X
    WHERE  X.[TicketSaleID] = @Sale AND X.[Active] = 1 AND X.[IsNoShow] = 1 AND X.[NoShowNote] = N'late';
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'Saving finished without an error', N'none', ISNULL(LEFT(@Message, 400), N'none'),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- Reddedilen kayıtlar: her biri kendi transaction'ında, ret transaction'ı da geri alır ---------- */
SELECT @Error = 0, @Booklet = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Overlapping booklet', N'50409', @Error, IIF(@Error = 50409 AND @Booklet > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = @Booklet, @LastNo = 110,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Changing a booklet with a sold ticket', N'50422', @Error, IIF(@Error = 50422 AND @Sale > 0,
    1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Selling a used ticket', N'50409', @Error, IIF(@Error = 50409 AND @Sale > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @PaymentID = 16419,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Credit card without a provision number', N'50400', @Error,
    IIF(@Error = 50400 AND @Sale > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @SoldDate = @TourDate,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A sales date after today', N'50400', @Error, IIF(@Error = 50400 AND @Sale > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @Status = 3,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Cancelling without a reason', N'50400', @Error, IIF(@Error = 50400 AND @Sale > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @SellingID = 14187,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Promotion without a promotion price', N'50422', @Error, IIF(@Error = 50422 AND @Sale > 0,
    1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    SELECT @Pax = MIN(X.[TicketPaxID]) FROM [excursion].[TicketPaxes] AS X WHERE X.[TicketSaleID] = @Sale;
    EXECUTE [excursion].[CrudTicketPaxes] @TicketPaxID = @Pax, @UserId = @User, @UserTerminal = 'T057',
        @Request = 'DELETE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Deleting the only adult', N'50422', @Error, IIF(@Error = 50422 AND @Sale > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @Notes = N'x', @RowVersion = 1,
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An old RowVersion', N'50409', @Error, IIF(@Error = 50409 AND @Sale > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    UPDATE [excursion].[TicketAmounts] SET [SettlementID] = 1 WHERE [TicketSaleID] = @Sale AND [Side] = 2;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @Notes = N'x',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Changing a settled ticket', N'50422', @Error, IIF(@Error = 50422 AND @Sale > 0, 1, 0));

SELECT @Error = 0, @Sale = 0;
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'TicketEntryOpen';
    INSERT INTO [excursion].[TourContracts]
           ([CategoryID], [CompanyID], [OperatorID], [CurrencyID], [RateBaseID], [AreaID], [DateFrom], [DateTo],
            [SalesFrom], [SalesTo])
    VALUES (14604, @CompanyID, @OperatorID, @Cur, 14181, @AreaID, @TourDate, @TourDate, @Today, @Today);
    SELECT @Contract = MAX(C.[ContractID]) FROM [excursion].[TourContracts] AS C;
    INSERT INTO [excursion].[TourSales] ([ContractID], [ExcursionID], [RegionID], [Adult], [Child], [AgeFrom], [AgeTo])
    VALUES (@Contract, @Tour, @RegionID, 40, 20, 5, 12);
    EXECUTE [excursion].[CrudTicketBooklets] @BookletID = 0, @GuideID = @GuideID, @Serial = 'ZT57',
        @FirstNo = 101, @LastNo = 105, @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Booklet = MAX(B.[BookletID]) FROM [excursion].[TicketBooklets] AS B;
    SELECT @T1 = MIN(T.[TicketID]) FROM [excursion].[Tickets] AS T WHERE T.[BookletID] = @Booklet;
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = 0, @TicketID = @T1, @GuideID = @GuideID,
        @ExcursionID = @Tour, @HotelID = @HotelID,
        @OperatorID = @OperatorID, @TourDate = @TourDate, @ClientName = N'TEST Client',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'CREATE';
    SELECT @Sale = MAX(S.[TicketSaleID]) FROM [excursion].[TicketSales] AS S;
    INSERT INTO [excursion].[TourDayLocks] ([ExcursionID], [TourDate]) VALUES (@Tour, @TourDate);
    EXECUTE [excursion].[CrudTicketSales] @TicketSaleID = @Sale, @Notes = N'x',
        @UserId = @User, @UserTerminal = 'T057', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Changing a ticket on a locked day', N'50422', @Error, IIF(@Error = 50422 AND @Sale > 0, 1,
    0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], IIF(R.[Passed] = 1, 'PASS', 'FAIL') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

SELECT COUNT(*) AS [Tests], SUM(IIF(R.[Passed] = 1, 1, 0)) AS [Passed], SUM(IIF(R.[Passed] = 0, 1, 0)) AS [Failed]
FROM   @Results AS R;

IF EXISTS (SELECT 1 FROM @Results AS R WHERE R.[Passed] = 0)
    THROW 50001, N'T057 failed.', 1;
GO
