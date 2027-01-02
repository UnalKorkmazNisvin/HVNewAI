/* ============================================================================
   HappyVerse - Tur satışlarının eski sistemden aktarımı (HAPPYBOOKS.excursion -> [excursion]; 30.12.2026)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 152 çalışmış olmalıdır.

   Kullanım : EXECUTE [excursion].[ImportOldTicketSales];               -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [excursion].[ImportOldTicketSales] @Apply = 1;    -- aktarır
              Eski veritabanı aynı sunucudadır; çalıştıran kullanıcının HAPPYBOOKS'ta okuma yetkisi olmalıdır.
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca değişen satır yazılır; eskide silinen kayıt burada da
              Active = 9 olur. Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : bütün koçanlar, biletler, satışlar (Ekim 2025'ten beri), yolcular, tutarlar ve tur günü kilitleri.
   Tutar    : yeniden hesaplanmaz, eskideki haliyle taşınır; hesaplaşma numarası ve tarihi de.
   Koruma   : 'TicketEntryOpen' = 1 ise çalışmaz (422); kaynakta satış hiç yoksa durur. Yalnızca eski numaralı
              kayıtlara (< 1.000.001) dokunur.
   Taşınmayan: pasaport ve adres (eski satış ekranı da göstermezdi; sayısı uyarılardadır), transfer planı alanları
              (PlanID, DistID ...: planlama aşamasının işidir) ve eskide hep boş olan alanlar.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) aktarılmayan kayıtlar, nedeniyle
              3) gözden geçirilecek kayıtlar (aktarılmıştır).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [excursion].[ImportOldTicketSales]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID int         = 1000001;   -- yeni numaraların başlangıcı (152, sequence'ler)
    DECLARE @Terminal   varchar(60) = 'IMPORT';
    DECLARE @Result     int;

    -- Tablo değişkenleri ROLLBACK'ten etkilenmez: denemede de sayılar raporlanır.
    DECLARE @Counts   TABLE ([No] int IDENTITY(1, 1), [Table] varchar(40), [Action] varchar(12), [Rows] int);
    DECLARE @Skipped  TABLE ([Table] varchar(40), [OldID] int, [TicketSaleID] int, [Reason] varchar(40));
    DECLARE @Warnings TABLE ([Kind] varchar(40), [TicketSaleID] int, [Detail] nvarchar(200));

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'TicketEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Tour tickets are sold in this system now; the import is closed.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'excursion.tickets', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        /* ---------- Kaynak ---------- */
        SELECT O.[TicketsID] AS [BookletID], O.[GuideID], O.[DateFrom] AS [IssuedOn],
               O.[Serial] COLLATE DATABASE_DEFAULT AS [Serial], O.[FirstNo], O.[LastNo],
               CONVERT(nvarchar(300), O.[Notes]) COLLATE DATABASE_DEFAULT AS [Notes],
               CONVERT(tinyint, IIF(O.[Active] = 1, 1, 9)) AS [Active],
               CASE WHEN O.[TicketsID] >= @FirstNewID THEN 'NumberTooBig'
                    WHEN O.[FirstNo] < 1 OR O.[FirstNo] > O.[LastNo] THEN 'ValueOutOfRange' END AS [Reason]
        INTO   #Booklets
        FROM   [HAPPYBOOKS].[excursion].[Tickets] AS O
        WHERE  O.[Type] = 101
        AND   (O.[Active] = 1
               -- Silinmiş koçanın kalan biletleri de koçanıyla gelir; koçan burada da silinmiş durur.
               OR EXISTS (SELECT 1 FROM [HAPPYBOOKS].[excursion].[Tickets] AS T
                          WHERE T.[MainID] = O.[TicketsID] AND T.[Type] = 103 AND T.[Active] = 1));
        CREATE UNIQUE CLUSTERED INDEX [IX_Booklets] ON #Booklets ([BookletID]);

        SELECT O.[TicketsID] AS [TicketID], O.[MainID] AS [BookletID], O.[GuideID], O.[TicketNo],
               O.[TicketCode] COLLATE DATABASE_DEFAULT AS [TicketCode], O.[Status],
               CASE WHEN O.[TicketsID] >= @FirstNewID THEN 'NumberTooBig'
                    WHEN B.[BookletID] IS NULL OR B.[Reason] IS NOT NULL THEN 'BookletNotImported'
                    WHEN O.[Status] NOT IN (0, 1, 3) THEN 'ValueOutOfRange' END AS [Reason]
        INTO   #Tickets
        FROM   [HAPPYBOOKS].[excursion].[Tickets] AS O
               LEFT JOIN #Booklets AS B
                      ON B.[BookletID] = O.[MainID]
        WHERE  O.[Type] = 103
        AND    O.[Active] = 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_Tickets] ON #Tickets ([TicketID]);

        SELECT O.[ExcursionsID] AS [TicketSaleID], T.[TicketID], O.[GuideID], O.[ExcursionID], O.[HotelID],
               P.[OperatorID], NULLIF(O.[BookingID], 0) AS [BookingID],
               CONVERT(varchar(40), LTRIM(RTRIM(ISNULL(O.[Codes], '')))) COLLATE DATABASE_DEFAULT AS [Voucher],
               O.[RoomNumber] COLLATE DATABASE_DEFAULT AS [RoomNumber],
               TRY_CONVERT(time(0), NULLIF(LTRIM(RTRIM(O.[PickupTime])), '')) AS [PickupTime], O.[SoldDate],
               O.[Date] AS [TourDate], O.[SellingID],
               IIF(O.[SellingID] = 14185, ISNULL(O.[SellingAmount], 0), 0) AS [SellingAmount],
               IIF(O.[SellingID] = 14185, F.[FinancialID], NULL) AS [CurrencyID],
               IIF(O.[PaymentID] IN (16418, 16419), O.[PaymentID], 16418) AS [PaymentID],
               O.[Provision] COLLATE DATABASE_DEFAULT AS [Provision], O.[Adult], O.[Child], O.[Infant],
               CONVERT(nvarchar(1000), IIF(J.[Json] IS NULL, ISNULL(O.[Notes], N''),
                                           ISNULL(JSON_VALUE(J.[Json], '$.General'), N'')))
                   COLLATE DATABASE_DEFAULT AS [Notes],
               CONVERT(nvarchar(400), IIF(O.[Status] = 3, ISNULL(JSON_VALUE(J.[Json], '$.Modification'), N''), N''))
                   COLLATE DATABASE_DEFAULT AS [CancelNote],
               IIF(O.[Status] = 3, O.[CancelDate], NULL) AS [CancelledOn], IIF(O.[Status] = 3, 3, 1) AS [Status],
               O.[TicketID] AS [OldTicketID], O.[OperatorID] AS [OldOperatorID], O.[Status] AS [OldStatus],
               O.[PaymentID] AS [OldPaymentID],
               LEN(ISNULL(O.[Codes], '')) AS [VoucherLength], LEN(ISNULL(O.[Notes], N'')) AS [NotesLength],
               CASE WHEN O.[ExcursionsID] >= @FirstNewID THEN 'NumberTooBig'
                    WHEN E.[ExcursionID] IS NULL THEN 'TourMissing'
                    WHEN H.[HotelID] IS NULL THEN 'HotelMissing'
                    WHEN O.[Date] IS NULL OR O.[SoldDate] IS NULL THEN 'DateMissing'
                    WHEN O.[SellingID] NOT IN (14184, 14185, 14186, 14187) OR O.[Adult] < 0 OR O.[Child] < 0
                         OR O.[Infant] < 0 THEN 'ValueOutOfRange'
                    -- Bir biletin tek geçerli satışı olur; en yenisi kalır.
                    WHEN T.[TicketID] IS NOT NULL
                         AND ROW_NUMBER() OVER (PARTITION BY T.[TicketID] ORDER BY O.[ExcursionsID] DESC) > 1
                         THEN 'TicketRepeated' END AS [Reason]
        INTO   #Sales
        FROM   [HAPPYBOOKS].[excursion].[Excursions] AS O
               LEFT JOIN #Tickets AS T
                      ON  T.[TicketID] = O.[TicketID]
                      AND T.[Reason] IS NULL
               LEFT JOIN [common].[Excursions] AS E
                      ON E.[ExcursionID] = O.[ExcursionID]
               LEFT JOIN [common].[Hotels] AS H
                      ON H.[HotelID] = O.[HotelID]
               LEFT JOIN [common].[Operators] AS P
                      ON P.[OperatorID] = O.[OperatorID]
               LEFT JOIN [system].[Financials] AS F
                      ON  F.[FinancialID] = O.[CurrencySelling]
                      AND F.[FinancialType] = 1132
               CROSS APPLY (SELECT IIF(ISJSON(O.[Notes]) = 1, O.[Notes], NULL) AS [Json]) AS J
        WHERE  O.[Active] = 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_Sales] ON #Sales ([TicketSaleID]);

        IF NOT EXISTS (SELECT 1 FROM #Sales)
            EXECUTE [system].[RaiseError] 422, 0, N'The old system has no tour ticket. Nothing was imported.';

        -- Biletin durumu satıştan gelir: satışı olmayan satılmış bilet eskideki durumunu korur.
        UPDATE T
        SET    [Status] = S.[Status]
        FROM   #Tickets AS T
               INNER JOIN #Sales AS S
                       ON  S.[TicketID] = T.[TicketID]
                       AND S.[Reason] IS NULL
        WHERE  T.[Status] <> S.[Status];

        SELECT O.[PaxesID] AS [TicketPaxID], O.[ExcursionsID] AS [TicketSaleID],
               CONVERT(smallint, ROW_NUMBER() OVER (PARTITION BY O.[ExcursionsID]
                                                    ORDER BY O.[ClientOrder], O.[PaxesID])) AS [PaxNo],
               NULLIF(O.[ClientID], 0) AS [BookingGuestID],
               IIF(O.[TypeID] BETWEEN 13078 AND 13081, O.[TypeID], 13078) AS [TitleID],
               CONVERT(nvarchar(180), LTRIM(RTRIM(COALESCE(NULLIF(O.[FullName], ''),
                                                           CONCAT(O.[LastName], ' ', O.[FirstName])))))
                   COLLATE DATABASE_DEFAULT AS [FullName],
               IIF(O.[BirthDate] < '19010101' OR O.[BirthDate] > S.[TourDate], NULL, O.[BirthDate]) AS [BirthDate],
               IIF(O.[Age] BETWEEN 0 AND 120, O.[Age], 0) AS [Age], L.[GeographicID] AS [LanguageID],
               N.[GeographicID] AS [NationalityID],
               CONVERT(varchar(40), ISNULL(O.[Codes], '')) COLLATE DATABASE_DEFAULT AS [Voucher],
               ISNULL(O.[Phone], '') COLLATE DATABASE_DEFAULT AS [Phone],
               ISNULL(O.[Email], '') COLLATE DATABASE_DEFAULT AS [Email],
               CONVERT(bit, IIF(O.[PickedUp] = 0, 1, 0)) AS [IsNoShow],
               CONVERT(nvarchar(180), IIF(O.[PickedUp] = 0, ISNULL(O.[Notes], ''), ''))
                   COLLATE DATABASE_DEFAULT AS [NoShowNote],
               IIF(ISNULL(O.[Passport], '') <> '' OR ISNULL(O.[Address], '') <> '', 1, 0) AS [Dropped],
               CASE WHEN O.[PaxesID] >= @FirstNewID THEN 'NumberTooBig' END AS [Reason]
        INTO   #Paxes
        FROM   [HAPPYBOOKS].[excursion].[Paxes] AS O
               INNER JOIN #Sales AS S
                       ON  S.[TicketSaleID] = O.[ExcursionsID]
                       AND S.[Reason] IS NULL
               LEFT JOIN [system].[Geographics] AS L
                      ON  L.[GeographicID] = O.[LanguageID]
                      AND L.[GeographicType] = 1118
               LEFT JOIN [system].[Geographics] AS N
                      ON  N.[GeographicID] = O.[NationalityID]
                      AND N.[GeographicType] = 1112
        WHERE  O.[Active] = 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_Paxes] ON #Paxes ([TicketPaxID]);

        -- 310 rehber, 330 operatör tarafı. Kopya satırlardan hesaplaşmışı, sonra geçerlisi, sonra yenisi kalır.
        SELECT O.[KeepsSalesID] AS [TicketAmountID], O.[ExcursionsID] AS [TicketSaleID],
               CONVERT(tinyint, IIF(O.[Type] = 310, 1, 2)) AS [Side], O.[Order] AS [LineNo],
               F.[FinancialID] AS [CurrencyID], ISNULL(O.[SalesAmount], 0) AS [Amount], ISNULL(O.[VATRate], 0) AS [Vat],
               ISNULL(O.[TransAmount], 0) AS [SettledAmount], NULLIF(O.[SettlementsID], 0) AS [SettlementID],
               IIF(O.[SettlementsID] > 0, O.[SettlementsDate], NULL) AS [SettledOn],
               CASE WHEN O.[KeepsSalesID] >= @FirstNewID THEN 'NumberTooBig'
                    WHEN ROW_NUMBER() OVER (PARTITION BY O.[ExcursionsID], O.[Type], O.[Order]
                                            ORDER BY IIF(O.[SettlementsID] > 0, 0, 1), IIF(O.[Status] = 0, 1, 0),
                                                     O.[KeepsSalesID] DESC) > 1 THEN 'Repeated' END AS [Reason]
        INTO   #Amounts
        FROM   [HAPPYBOOKS].[excursion].[KeepsSales] AS O
               INNER JOIN #Sales AS S
                       ON  S.[TicketSaleID] = O.[ExcursionsID]
                       AND S.[Reason] IS NULL
               LEFT JOIN [system].[Financials] AS F
                      ON  F.[FinancialID] = O.[CurrencyID]
                      AND F.[FinancialType] = 1132
        WHERE  O.[Active] = 1
        AND    O.[Type] IN (310, 330);
        CREATE UNIQUE CLUSTERED INDEX [IX_Amounts] ON #Amounts ([TicketAmountID]);

        SELECT O.[LockID] AS [TourDayLockID], O.[ExcursionID], O.[Date] AS [TourDate],
               CONVERT(bit, IIF(O.[Locked] = 1, 1, 0)) AS [IsLocked],
               CASE WHEN O.[LockID] >= @FirstNewID THEN 'NumberTooBig'
                    WHEN E.[ExcursionID] IS NULL THEN 'TourMissing'
                    WHEN ROW_NUMBER() OVER (PARTITION BY O.[ExcursionID], O.[Date] ORDER BY O.[LockID] DESC) > 1
                         THEN 'Repeated' END AS [Reason]
        INTO   #Locks
        FROM   [HAPPYBOOKS].[excursion].[ExcursionLocks] AS O
               LEFT JOIN [common].[Excursions] AS E
                      ON E.[ExcursionID] = O.[ExcursionID];

        INSERT INTO @Skipped ([Table], [OldID], [TicketSaleID], [Reason])
        SELECT 'TicketBooklets', X.[BookletID], 0, X.[Reason] FROM #Booklets AS X WHERE X.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'Tickets', X.[TicketID], 0, X.[Reason] FROM #Tickets AS X WHERE X.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'TicketSales', X.[TicketSaleID], X.[TicketSaleID], X.[Reason]
        FROM   #Sales AS X WHERE X.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'TicketPaxes', X.[TicketPaxID], X.[TicketSaleID], X.[Reason]
        FROM   #Paxes AS X WHERE X.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'TicketAmounts', X.[TicketAmountID], X.[TicketSaleID], X.[Reason]
        FROM   #Amounts AS X
        WHERE  X.[Reason] IS NOT NULL
        UNION ALL
        SELECT 'TourDayLocks', X.[TourDayLockID], 0, X.[Reason] FROM #Locks AS X WHERE X.[Reason] IS NOT NULL;

        DELETE FROM #Booklets WHERE [Reason] IS NOT NULL;
        DELETE FROM #Tickets WHERE [Reason] IS NOT NULL;
        DELETE FROM #Sales WHERE [Reason] IS NOT NULL;
        DELETE FROM #Paxes WHERE [Reason] IS NOT NULL;
        DELETE FROM #Amounts WHERE [Reason] IS NOT NULL;
        DELETE FROM #Locks WHERE [Reason] IS NOT NULL;

        /* ---------- Silinenler (önce alt kayıtlar; benzersiz index'ler yeni satıra yer açar) ---------- */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketAmounts] AS T
        WHERE  T.[Active] = 1
        AND    T.[TicketAmountID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Amounts AS S WHERE S.[TicketAmountID] = T.[TicketAmountID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketAmounts', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketPaxes] AS T
        WHERE  T.[Active] = 1
        AND    T.[TicketPaxID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Paxes AS S WHERE S.[TicketPaxID] = T.[TicketPaxID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketPaxes', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketSales] AS T
        WHERE  T.[Active] = 1
        AND    T.[TicketSaleID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Sales AS S WHERE S.[TicketSaleID] = T.[TicketSaleID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketSales', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[Tickets] AS T
        WHERE  T.[Active] = 1
        AND    T.[TicketID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Tickets AS S WHERE S.[TicketID] = T.[TicketID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('Tickets', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketBooklets] AS T
        WHERE  T.[Active] = 1
        AND    T.[BookletID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Booklets AS S WHERE S.[BookletID] = T.[BookletID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketBooklets', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourDayLocks] AS T
        WHERE  T.[Active] = 1
        AND    T.[TourDayLockID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Locks AS S WHERE S.[TourDayLockID] = T.[TourDayLockID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourDayLocks', 'Deleted', @@ROWCOUNT);


        /* ---------- Değişenler ve yeniler ---------- */
        UPDATE T
        SET    [GuideID] = S.[GuideID], [IssuedOn] = S.[IssuedOn], [Serial] = S.[Serial], [FirstNo] = S.[FirstNo],
               [LastNo] = S.[LastNo], [Notes] = S.[Notes], [Active] = S.[Active], [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketBooklets] AS T
               INNER JOIN #Booklets AS S
                       ON S.[BookletID] = T.[BookletID]
        WHERE  NOT EXISTS (SELECT T.[GuideID], T.[IssuedOn], T.[Serial], T.[FirstNo], T.[LastNo], T.[Notes],
                                  T.[Active]
                           INTERSECT
                           SELECT S.[GuideID], S.[IssuedOn], S.[Serial], S.[FirstNo], S.[LastNo], S.[Notes],
                                  S.[Active]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketBooklets', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TicketBooklets]
               ([BookletID], [GuideID], [IssuedOn], [Serial], [FirstNo], [LastNo], [Notes], [Active],
                [CreatedTerminal])
        SELECT S.[BookletID], S.[GuideID], S.[IssuedOn], S.[Serial], S.[FirstNo], S.[LastNo], S.[Notes], S.[Active],
               @Terminal
        FROM   #Booklets AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TicketBooklets] AS T
                           WHERE T.[BookletID] = S.[BookletID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketBooklets', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [BookletID] = S.[BookletID], [GuideID] = S.[GuideID], [TicketNo] = S.[TicketNo],
               [TicketCode] = S.[TicketCode], [Status] = S.[Status], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[Tickets] AS T
               INNER JOIN #Tickets AS S
                       ON S.[TicketID] = T.[TicketID]
        WHERE  NOT EXISTS (SELECT T.[BookletID], T.[GuideID], T.[TicketNo], T.[TicketCode], T.[Status], T.[Active]
                           INTERSECT
                           SELECT S.[BookletID], S.[GuideID], S.[TicketNo], S.[TicketCode], S.[Status], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('Tickets', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[Tickets]
               ([TicketID], [BookletID], [GuideID], [TicketNo], [TicketCode], [Status], [CreatedTerminal])
        SELECT S.[TicketID], S.[BookletID], S.[GuideID], S.[TicketNo], S.[TicketCode], S.[Status], @Terminal
        FROM   #Tickets AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[Tickets] AS T
                           WHERE T.[TicketID] = S.[TicketID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('Tickets', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [TicketID] = S.[TicketID], [GuideID] = S.[GuideID], [ExcursionID] = S.[ExcursionID],
               [HotelID] = S.[HotelID], [OperatorID] = S.[OperatorID], [BookingID] = S.[BookingID],
               [Voucher] = S.[Voucher], [RoomNumber] = S.[RoomNumber], [PickupTime] = S.[PickupTime],
               [SoldDate] = S.[SoldDate], [TourDate] = S.[TourDate], [SellingID] = S.[SellingID],
               [SellingAmount] = S.[SellingAmount], [CurrencyID] = S.[CurrencyID], [PaymentID] = S.[PaymentID],
               [Provision] = S.[Provision], [Adult] = S.[Adult], [Child] = S.[Child], [Infant] = S.[Infant],
               [Notes] = S.[Notes], [CancelNote] = S.[CancelNote], [CancelledOn] = S.[CancelledOn],
               [Status] = S.[Status], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketSales] AS T
               INNER JOIN #Sales AS S
                       ON S.[TicketSaleID] = T.[TicketSaleID]
        WHERE  NOT EXISTS (SELECT T.[TicketID], T.[GuideID], T.[ExcursionID], T.[HotelID], T.[OperatorID],
                                  T.[BookingID], T.[Voucher], T.[RoomNumber], T.[PickupTime], T.[SoldDate],
                                  T.[TourDate], T.[SellingID], T.[SellingAmount], T.[CurrencyID], T.[PaymentID],
                                  T.[Provision], T.[Adult], T.[Child], T.[Infant], T.[Notes], T.[CancelNote],
                                  T.[CancelledOn], T.[Status], T.[Active]
                           INTERSECT
                           SELECT S.[TicketID], S.[GuideID], S.[ExcursionID], S.[HotelID], S.[OperatorID],
                                  S.[BookingID], S.[Voucher], S.[RoomNumber], S.[PickupTime], S.[SoldDate],
                                  S.[TourDate], S.[SellingID], S.[SellingAmount], S.[CurrencyID], S.[PaymentID],
                                  S.[Provision], S.[Adult], S.[Child], S.[Infant], S.[Notes], S.[CancelNote],
                                  S.[CancelledOn], S.[Status], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketSales', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TicketSales]
               ([TicketSaleID], [TicketID], [GuideID], [ExcursionID], [HotelID], [OperatorID], [BookingID],
                [Voucher], [RoomNumber], [PickupTime], [SoldDate], [TourDate], [SellingID], [SellingAmount],
                [CurrencyID], [PaymentID], [Provision], [Adult], [Child], [Infant], [Notes], [CancelNote],
                [CancelledOn], [Status], [CreatedTerminal])
        SELECT S.[TicketSaleID], S.[TicketID], S.[GuideID], S.[ExcursionID], S.[HotelID], S.[OperatorID],
               S.[BookingID], S.[Voucher], S.[RoomNumber], S.[PickupTime], S.[SoldDate], S.[TourDate], S.[SellingID],
               S.[SellingAmount], S.[CurrencyID], S.[PaymentID], S.[Provision], S.[Adult], S.[Child], S.[Infant],
               S.[Notes], S.[CancelNote], S.[CancelledOn], S.[Status], @Terminal
        FROM   #Sales AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TicketSales] AS T
                           WHERE T.[TicketSaleID] = S.[TicketSaleID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketSales', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [TicketSaleID] = S.[TicketSaleID], [PaxNo] = S.[PaxNo], [BookingGuestID] = S.[BookingGuestID],
               [TitleID] = S.[TitleID], [FullName] = S.[FullName], [BirthDate] = S.[BirthDate], [Age] = S.[Age],
               [LanguageID] = S.[LanguageID], [NationalityID] = S.[NationalityID], [Voucher] = S.[Voucher],
               [Phone] = S.[Phone], [Email] = S.[Email], [IsNoShow] = S.[IsNoShow], [NoShowNote] = S.[NoShowNote],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketPaxes] AS T
               INNER JOIN #Paxes AS S
                       ON S.[TicketPaxID] = T.[TicketPaxID]
        WHERE  NOT EXISTS (SELECT T.[TicketSaleID], T.[PaxNo], T.[BookingGuestID], T.[TitleID], T.[FullName],
                                  T.[BirthDate], T.[Age], T.[LanguageID], T.[NationalityID], T.[Voucher], T.[Phone],
                                  T.[Email], T.[IsNoShow], T.[NoShowNote], T.[Active]
                           INTERSECT
                           SELECT S.[TicketSaleID], S.[PaxNo], S.[BookingGuestID], S.[TitleID], S.[FullName],
                                  S.[BirthDate], S.[Age], S.[LanguageID], S.[NationalityID], S.[Voucher], S.[Phone],
                                  S.[Email], S.[IsNoShow], S.[NoShowNote], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketPaxes', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TicketPaxes]
               ([TicketPaxID], [TicketSaleID], [PaxNo], [BookingGuestID], [TitleID], [FullName], [BirthDate], [Age],
                [LanguageID], [NationalityID], [Voucher], [Phone], [Email], [IsNoShow], [NoShowNote],
                [CreatedTerminal])
        SELECT S.[TicketPaxID], S.[TicketSaleID], S.[PaxNo], S.[BookingGuestID], S.[TitleID], S.[FullName],
               S.[BirthDate], S.[Age], S.[LanguageID], S.[NationalityID], S.[Voucher], S.[Phone], S.[Email],
               S.[IsNoShow], S.[NoShowNote], @Terminal
        FROM   #Paxes AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TicketPaxes] AS T
                           WHERE T.[TicketPaxID] = S.[TicketPaxID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketPaxes', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [TicketSaleID] = S.[TicketSaleID], [Side] = S.[Side], [LineNo] = S.[LineNo],
               [CurrencyID] = S.[CurrencyID], [Amount] = S.[Amount], [Vat] = S.[Vat],
               [SettledAmount] = S.[SettledAmount], [SettlementID] = S.[SettlementID], [SettledOn] = S.[SettledOn],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TicketAmounts] AS T
               INNER JOIN #Amounts AS S
                       ON S.[TicketAmountID] = T.[TicketAmountID]
        WHERE  NOT EXISTS (SELECT T.[TicketSaleID], T.[Side], T.[LineNo], T.[CurrencyID], T.[Amount], T.[Vat],
                                  T.[SettledAmount], T.[SettlementID], T.[SettledOn], T.[Active]
                           INTERSECT
                           SELECT S.[TicketSaleID], S.[Side], S.[LineNo], S.[CurrencyID], S.[Amount], S.[Vat],
                                  S.[SettledAmount], S.[SettlementID], S.[SettledOn], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketAmounts', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TicketAmounts]
               ([TicketAmountID], [TicketSaleID], [Side], [LineNo], [CurrencyID], [Amount], [Vat], [SettledAmount],
                [SettlementID], [SettledOn], [CreatedTerminal])
        SELECT S.[TicketAmountID], S.[TicketSaleID], S.[Side], S.[LineNo], S.[CurrencyID], S.[Amount], S.[Vat],
               S.[SettledAmount], S.[SettlementID], S.[SettledOn], @Terminal
        FROM   #Amounts AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TicketAmounts] AS T
                           WHERE T.[TicketAmountID] = S.[TicketAmountID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TicketAmounts', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ExcursionID] = S.[ExcursionID], [TourDate] = S.[TourDate], [IsLocked] = S.[IsLocked], [Active] = 1,
               [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [excursion].[TourDayLocks] AS T
               INNER JOIN #Locks AS S
                       ON S.[TourDayLockID] = T.[TourDayLockID]
        WHERE  NOT EXISTS (SELECT T.[ExcursionID], T.[TourDate], T.[IsLocked], T.[Active]
                           INTERSECT
                           SELECT S.[ExcursionID], S.[TourDate], S.[IsLocked], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourDayLocks', 'Updated', @@ROWCOUNT);

        INSERT INTO [excursion].[TourDayLocks]
               ([TourDayLockID], [ExcursionID], [TourDate], [IsLocked], [CreatedTerminal])
        SELECT S.[TourDayLockID], S.[ExcursionID], S.[TourDate], S.[IsLocked], @Terminal
        FROM   #Locks AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [excursion].[TourDayLocks] AS T
                           WHERE T.[TourDayLockID] = S.[TourDayLockID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('TourDayLocks', 'Inserted', @@ROWCOUNT);


        /* ---------- Gözden geçirilecekler ---------- */
        INSERT INTO @Warnings ([Kind], [TicketSaleID], [Detail])
        SELECT 'TicketNotFound', S.[TicketSaleID], CONCAT(N'The old ticket ', S.[OldTicketID], N' does not exist.')
        FROM   #Sales AS S
        WHERE  S.[TicketID] IS NULL
        UNION ALL
        SELECT 'OperatorMissing', S.[TicketSaleID], CONCAT(N'Operator ', S.[OldOperatorID], N' does not exist.')
        FROM   #Sales AS S
        WHERE  S.[OperatorID] IS NULL
        UNION ALL
        SELECT 'GuideMissing', S.[TicketSaleID], CONCAT(N'Guide ', S.[GuideID], N' does not exist.')
        FROM   #Sales AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [operation].[Persons] AS P WHERE P.[PersonID] = S.[GuideID])
        UNION ALL
        SELECT 'StatusChanged', S.[TicketSaleID], CONCAT(N'Old status ', S.[OldStatus], N' was imported as active.')
        FROM   #Sales AS S
        WHERE  S.[OldStatus] NOT IN (1, 3)
        UNION ALL
        SELECT 'PaymentChanged', S.[TicketSaleID],
               CONCAT(N'Old payment type ', S.[OldPaymentID], N' was imported as cash.')
        FROM   #Sales AS S
        WHERE  S.[OldPaymentID] NOT IN (16418, 16419)
        UNION ALL
        SELECT 'TextShortened', S.[TicketSaleID], N'The voucher is longer than 40 characters.'
        FROM   #Sales AS S
        WHERE  S.[VoucherLength] > 40
        UNION ALL
        SELECT 'PassengerCount', S.[TicketSaleID],
               CONCAT(N'The ticket has ', S.[Adult] + S.[Child] + S.[Infant], N' passengers, the list has ',
                      ISNULL(P.[Rows], 0), N'.')
        FROM   #Sales AS S
               LEFT JOIN (SELECT X.[TicketSaleID], COUNT(*) AS [Rows] FROM #Paxes AS X GROUP BY X.[TicketSaleID]) AS P
                      ON P.[TicketSaleID] = S.[TicketSaleID]
        WHERE  S.[Adult] + S.[Child] + S.[Infant] <> ISNULL(P.[Rows], 0)
        UNION ALL
        SELECT 'SidesDiffer', S.[TicketSaleID],
               CONCAT(N'Guide amount ', ISNULL(A.[Guide], 0), N', operator amount ', ISNULL(A.[Operator], 0), N'.')
        FROM   #Sales AS S
               INNER JOIN (SELECT X.[TicketSaleID], SUM(IIF(X.[Side] = 1, X.[Amount], 0)) AS [Guide],
                                  SUM(IIF(X.[Side] = 2, X.[Amount], 0)) AS [Operator]
                           FROM #Amounts AS X GROUP BY X.[TicketSaleID]) AS A
                       ON A.[TicketSaleID] = S.[TicketSaleID]
        WHERE  A.[Guide] <> A.[Operator]
        UNION ALL
        SELECT V.[Kind], 0, CONCAT(V.[Rows], N' ', V.[Text])
        FROM  (SELECT 'NoAmount' AS [Kind], COUNT(*) AS [Rows],
                      N'active ticket(s) that are not free have no amount in the old system.' AS [Text]
               FROM   #Sales AS S
               WHERE  S.[Status] = 1
               AND    S.[SellingID] <> 14186
               AND    NOT EXISTS (SELECT 1 FROM #Amounts AS A WHERE A.[TicketSaleID] = S.[TicketSaleID])
               UNION ALL
               SELECT 'CurrencyMissing', COUNT(*), N'amount(s) have no currency in the old system.'
               FROM   #Amounts AS A
               WHERE  A.[CurrencyID] IS NULL
               UNION ALL
               SELECT 'PassportNotImported', COUNT(*), N'passenger(s) have a passport or address; it is not imported.'
               FROM   #Paxes AS X
               WHERE  X.[Dropped] = 1
               UNION ALL
               SELECT 'BookingNotFound', COUNT(*), N'ticket(s) belong to a booking that is not in this system.'
               FROM   #Sales AS S
               WHERE  S.[BookingID] IS NOT NULL
               AND    NOT EXISTS (SELECT 1 FROM [booking].[Bookings] AS B WHERE B.[BookingID] = S.[BookingID])
               UNION ALL
               SELECT 'PassengersOfDeletedTicket', COUNT(*),
                      N'passenger(s) not imported: their ticket is deleted in the old system.'
               FROM   [HAPPYBOOKS].[excursion].[Paxes] AS X
               WHERE  X.[Active] = 1
               AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[excursion].[Excursions] AS E
                                  WHERE E.[ExcursionsID] = X.[ExcursionsID] AND E.[Active] = 1)) AS V
        WHERE  V.[Rows] > 0;

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT S.[Table], S.[OldID], S.[TicketSaleID], S.[Reason]
        FROM   @Skipped AS S
        ORDER BY S.[Table], S.[Reason], S.[TicketSaleID], S.[OldID];

        SELECT W.[Kind], W.[TicketSaleID], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[TicketSaleID];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
