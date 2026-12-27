/* ============================================================================
   HappyVerse - Rezervasyonların eski sistemden aktarımı (27.12.2026)
   Kaynak: HAPPYBOOKS.books (Bookings, Hotels, Dates, Keeps, KeepsExtra, Clients, HotelPaxes, Flights, FlightSeats).
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 094, 126 ve 127 çalışmış,
   kontratlar aktarılmış ve Merkez Bankası kurları inmiş olmalıdır (kurlar sonra inerse aktarım yinelenir, kurlar
   dolar).

   Kullanım : EXECUTE [booking].[ImportOldBookings];              -- deneme: aktarır, sayar ve geri alır
              EXECUTE [booking].[ImportOldBookings] @Apply = 1;   -- aktarır
              Dünden eski okunmamış bülten varsa çalışmaz (422). Kurlar beklenmeden aktarmak için
              @WithoutRates = 1; kuru eksik tutarlar aktarım yinelenince dolar.
   Zaman    : yoğun olmayan saatte çalıştırılır. Deneme de yazıp geri alır; o sürede booking tabloları kilitlidir ve
              eski veritabanının okunması eski ekranları kısa süre bekletebilir. Çalışırken eskide değişen kayıt
              3. sonuçta fark gösterebilir; aktarım yinelenince kaybolur.
   Yön      : tek yön, istendiği kadar yinelenir; yalnızca değişen satır yazılır. Eski sisteme hiçbir şey yazılmaz.
              Aktarımdan sonraki deneme 0 fark gösterir (o arada eskide değişenler dışında).
   Kapsam   : girişi @FirstDate'te ya da sonra olan etkin rezervasyonlar (varsayılan 01.01.2025) ve daha önce
              aktarılmış olanlar.
   Müşteri  : eski Pas Transfer ekranı transfer firmasının CompanyID'sini OperatorID ve AgentID'ye yazar. ServiceID
              100546 olan kayıtta bu numara CompanyID'ye alınır, OperatorID NULL, AgentID 0 olur.
              Firmanın kartı yoksa AgentID'deki firma alınır (Truva'dan gelen 2025 başı 43 kayıt, hepsi 1142).
   Alınmayan: - operatörü, firması ya da oteli bu sistemde olmayan kayıt (2. sonuçta listelenir)
              - değişiklikten kalan iptal kopyası: aynı rezervasyonun etkin bir satırını gösteren iptal oda satırı
              - Truva'ya geçişten (25.03.2025) önce bu sisteme de yazılmış kopya kapak: odası yok, tutarı silinmiş
                odaya bağlı, aynı operatörün aynı voucher'ında odası olan etkin rezervasyon var ve kapağın bütün
                uçuşları onda da duruyor (BookingReplaced);
                'FLXX 0000' yer tutucudur, uçuş sayılmaz. Uçuşu yalnızca kapakta ise kapak da alınır; odasız
                gelen kesin rezervasyonlar tek tek listelenir (RoomMissing)
              - oda satırı artık olmayan tutar: rezervasyonun etkin odası varsa eski oda satırının tutarıdır
                (RoomReplaced), yoksa RoomDeleted; tür 310 - 340 tur satışlarıdır, tur modülünde durur (Excursion)
              - notlar, transfer planı, mail ve teyit durumu, kilitler (sonraki aşamalar)
   Çeviri   : Hotels satırı bir odadır; Rooms > 1 olan satır tek oda olarak gelir ve listelenir. Saatler UTC'ye
              çevrilir. 1900 öncesi ve gelecekteki doğum tarihi boş bırakılır. Sıfırdan küçük kişi sayısı 0, sıfırdan
              küçük yaş boş yazılır; hepsi eski değeriyle 2. sonuçta listelenir (GuestCountInvalid, GuestAgeInvalid).
   Odalar   : kartı olmayan Truva oda numarası (2 milyarın üstü) aynı oteldeki tek etkin kartla eşlenir: önce kartın
              TruvaID'si; o yoksa eskinin RoomCode'u kartın RoomCode'una, RoomExCode'u kartın HotelCode'una eşitse.
              Birden çok kart uyarsa ya da kod boşsa eşlenmez. Eşlenenler RoomCardMatched, kalanlar RoomCardMissing
              satırlarındadır; kalanların RoomID'si NULL'dır, geceleri gelmez.
   Tutarlar : tür 101 alış, 201 satış, 999 operatörün fiyatı, 401 operatörün ödemesi (yalnızca Truva'dan gelenlerde),
              530 transfer, 590 handling. Son ikisi KeepsExtra'dan alınır; orada yoksa Truva'nın Keeps'e yazdığı
              satır alınır, varsa alınmaz (ReplacedByExtra). O satırlarda AccountingID fatura değil Truva numarasıdır.
              3. sonucun tutarları eskinin etkin bütün Keeps ve KeepsExtra satırlarından başlar; alınmayanlar nedeni
              ve toplamıyla 2. sonuçtadır (Amounts: ...).
   Geceler  : her konaklama gecesi yazılır; eskide fiyatı olmayan gecenin tutarı NULL'dır. Otele ödemeli (Direct
              Payment) odada gecelerin fiyatı durur, tutarı 0'dır: eski sistem yalnızca toplamı sıfırlar.
   Kontrat  : 2026 yazından eski kontratlar bu sisteme aktarılmadı (094). O odalarda RevisionID NULL'dır; eski numara
              odada OldRevisionID'de, gecede OldBuyingRevisionID ve OldSellingRevisionID'de durur.
   Döviz    : Truva'dan gelen kayıtların döviz numarası, döviz kartının TruvaID'siyle çevrilir (1132000160 = EUR).
              2025'in bir kısım tutarında döviz 1 ya da 0'dır ve bu numaraların kartı yoktur: 1 EUR sayılır (Ünal'ın
              kararı); 0 ise (VARSAYIM) sırayla odanın öteki tutarlarından, odanın kontratından, operatörün öteki
              tutarlarından bulunur. CurrencyAssumed satırları adedini ve toplamını gösterir. Bulunamayan atlanır
              (CurrencyMissing).
   Kur      : odanın (transferde rezervasyonun) satış tarihinde geçerli bülten (126). Satış tarihinden önceki bütün iş
              günleri okunmadan kur yazılmaz.
   Koruma   : 'BookingEntryOpen' = 1 ise çalışmaz (422); kapsamda hiç rezervasyon yoksa durur.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) gözden geçirilecek kayıtlar
              3) giriş ayına göre eski ve yeni toplamlar (Difference = Old - Skipped - New, 0 olmalıdır)
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [booking].[ImportOldBookings]
(
    @Apply        bit  = 0,
    @FirstDate    date = '20250101',
    @WithoutRates bit  = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID  int         = 2000000001;    -- 127
    DECLARE @ExtraOffset int         = 1000000000;    -- KeepsExtra numaraları Keeps ile çakışmasın
    DECLARE @PasTransfer int         = 100546;        -- ServiceID: OperatorID'de transfer firması durur
    DECLARE @Terminal    varchar(60) = 'IMPORT';
    DECLARE @Zone        varchar(40) = 'Turkey Standard Time';
    DECLARE @Today       date        = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC'
                                                                      AT TIME ZONE 'Turkey Standard Time');
    DECLARE @RatesTo     date;
    DECLARE @Result      int;

    DECLARE @Counts   TABLE ([Table] varchar(40) NOT NULL, [Action] varchar(10) NOT NULL, [Rows] bigint NOT NULL);
    DECLARE @Warnings TABLE ([Kind] varchar(40) NOT NULL, [Rows] int NOT NULL, [Detail] nvarchar(300) NOT NULL);
    DECLARE @Totals   TABLE ([ArrivalMonth] char(7) NOT NULL, [Measure] varchar(40) NOT NULL,
                             [Old] decimal(19, 4) NOT NULL, [Skipped] decimal(19, 4) NOT NULL,
                             [New] decimal(19, 4) NOT NULL);

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Bookings are entered in this system now; the import is closed.';

    IF @WithoutRates = 0
       AND EXISTS (SELECT 1 FROM [system].[MissingExchangeRateDays]() AS M WHERE M.[RateDate] < @Today)
        EXECUTE [system].[RaiseError] 422, 0, N'The central bank rates are not complete yet; import again later.';

    EXECUTE @Result = sys.sp_getapplock @Resource = N'booking.import', @LockMode = 'Exclusive',
                                        @LockOwner = 'Session', @LockTimeout = 0;
    IF @Result < 0
        EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

    -- Truva'dan gelen kayıtlar dövizi Truva numarasıyla tutar (1132000160 = EUR); karşılığı döviz kartındadır.
    CREATE TABLE #OldCurrencies ([OldID] int NOT NULL PRIMARY KEY, [CurrencyID] int NOT NULL);
    INSERT INTO #OldCurrencies ([OldID], [CurrencyID])
    SELECT F.[TruvaID], MIN(F.[FinancialID])
    FROM   [system].[Financials] AS F
    WHERE  F.[FinancialType] = 1132
    AND    F.[TruvaID] > 0
    AND    NOT EXISTS (SELECT 1 FROM [system].[Financials] AS X WHERE X.[FinancialID] = F.[TruvaID])
    GROUP BY F.[TruvaID];

    -- 1'in kartı yok, EUR sayılır (Ünal, 27.12.2026).
    INSERT INTO #OldCurrencies ([OldID], [CurrencyID]) VALUES (1, 30059);

    BEGIN TRY
        /* ==================== Kaynak ==================== */

        /* ---------- Kapsamdaki rezervasyonlar; Skip dolu ise alınmaz ---------- */
        SELECT B.[BookingID], B.[OperatorID], B.[ArrivalDate],
               IIF(B.[ServiceID] = @PasTransfer, ISNULL(P.[CompanyID], G.[CompanyID]), NULL) AS [CompanyID],
               CONVERT(varchar(40), CASE WHEN B.[ServiceID] = @PasTransfer AND P.[CompanyID] IS NULL
                                              AND G.[CompanyID] IS NULL
                                              THEN 'CompanyMissing'
                                         WHEN B.[ServiceID] <> @PasTransfer AND O.[OperatorID] IS NULL
                                              THEN 'OperatorMissing'
                                         WHEN C.[CommonID] IS NULL THEN 'ServiceMissing'
                                         WHEN B.[SoldDate] IS NULL OR B.[DepartureDate] IS NULL
                                              OR B.[ArrivalDate] > B.[DepartureDate] THEN 'BookingDatesInvalid'
                                         WHEN ISNULL(B.[Status], 0) NOT BETWEEN 1 AND 4 THEN 'BookingStatusUnknown'
                                    END) AS [Skip]
        INTO   #Scope
        FROM   [HAPPYBOOKS].[books].[Bookings] AS B
               LEFT JOIN [common].[Operators] AS O
                      ON O.[OperatorID] = B.[OperatorID]
               LEFT JOIN [common].[Company] AS P
                      ON P.[CompanyID] = B.[OperatorID]
               LEFT JOIN [common].[Company] AS G
                      ON G.[CompanyID] = B.[AgentID]
               LEFT JOIN [system].[Commons] AS C
                      ON C.[CommonID] = B.[ServiceID]
        WHERE  B.[IsActive] = 1
        AND    B.[BookingID] < @FirstNewID
        AND    B.[ArrivalDate] IS NOT NULL
        AND   (B.[ArrivalDate] >= @FirstDate
               OR EXISTS (SELECT 1 FROM [booking].[Bookings] AS T WHERE T.[BookingID] = B.[BookingID]));
        CREATE UNIQUE CLUSTERED INDEX [IX_Scope] ON #Scope ([BookingID]);

        /* Kopya kapak: aynı rezervasyon Truva'dan kendi odası ve tutarlarıyla gelmiştir. */
        SELECT S.[BookingID],
               CONVERT(tinyint, IIF(EXISTS (SELECT 1
                       FROM   [HAPPYBOOKS].[books].[Bookings] AS T
                       WHERE  T.[OperatorID] = B.[OperatorID]
                       AND    T.[Voucher] = B.[Voucher]
                       AND    T.[BookingID] <> B.[BookingID]
                       AND    T.[IsActive] = 1
                       AND    EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Hotels] AS H
                                      WHERE H.[BookingID] = T.[BookingID] AND H.[IsActive] = 1)
                       AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Flights] AS F
                                          WHERE  F.[BookingID] = S.[BookingID]
                                          AND    F.[IsActive] = 1
                                          AND    REPLACE(ISNULL(F.[FlightCode], ''), ' ', '') <> 'FLXX0000'
                                          AND    NOT EXISTS
                                                (SELECT 1 FROM [HAPPYBOOKS].[books].[Flights] AS G
                                                 WHERE  G.[BookingID] = T.[BookingID]
                                                 AND    G.[IsActive] = 1
                                                 AND    G.[Direction] = F.[Direction]
                                                 AND    G.[Date] = F.[Date]
                                                 AND    REPLACE(ISNULL(G.[FlightCode], ''), ' ', '')
                                                        = REPLACE(ISNULL(F.[FlightCode], ''), ' ', '')))),
                       0, 1)) AS [HasOwnFlight]
        INTO   #Copies
        FROM   #Scope AS S
               INNER JOIN [HAPPYBOOKS].[books].[Bookings] AS B
                       ON B.[BookingID] = S.[BookingID]
        WHERE  S.[Skip] IS NULL
        AND    B.[Voucher] <> ''
        AND    EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Keeps] AS K
                       WHERE K.[BookingID] = S.[BookingID] AND K.[IsActive] = 1 AND K.[Type] IN (101, 201))
        AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Hotels] AS H
                           WHERE H.[BookingID] = S.[BookingID] AND H.[IsActive] = 1)
        AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[KeepsExtra] AS K
                           WHERE K.[BookingID] = S.[BookingID] AND K.[IsActive] = 1)
        AND    EXISTS (SELECT 1
                       FROM   [HAPPYBOOKS].[books].[Bookings] AS T
                              INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                                      ON  H.[BookingID] = T.[BookingID]
                                      AND H.[IsActive] = 1
                       WHERE  T.[OperatorID] = B.[OperatorID]
                       AND    T.[Voucher] = B.[Voucher]
                       AND    T.[BookingID] <> B.[BookingID]
                       AND    T.[IsActive] = 1);
        CREATE UNIQUE CLUSTERED INDEX [IX_Copies] ON #Copies ([BookingID]);

        UPDATE S
        SET    [Skip] = 'BookingReplaced'
        FROM   #Scope AS S
               INNER JOIN #Copies AS C
                       ON C.[BookingID] = S.[BookingID]
        WHERE  C.[HasOwnFlight] = 0;

        IF NOT EXISTS (SELECT 1 FROM #Scope AS S WHERE S.[Skip] IS NULL)
            EXECUTE [system].[RaiseError] 422, 0, N'The old system has no booking in scope. Nothing was imported.';

        SELECT B.[BookingID], IIF(B.[ServiceID] = @PasTransfer, NULL, B.[OperatorID]) AS [OperatorID],
               S.[CompanyID],
               IIF(B.[ServiceID] = @PasTransfer, 0, B.[AgentID]) AS [AgentID],
               CONVERT(varchar(40), TRIM(ISNULL(B.[Voucher], ''))) COLLATE DATABASE_DEFAULT AS [Voucher],
               B.[SoldDate], B.[ArrivalDate], B.[DepartureDate], M.[GeographicID] AS [MarketID],
               G.[GeographicID] AS [CountryID], B.[ServiceID], ISNULL(K.[CaptionID], 10018) AS [ChannelID],
               B.[Status], IIF(B.[Status] = 3 AND B.[CancelDate] >= '20000101', B.[CancelDate], NULL) AS [CancelledOn],
               B.[UserID] AS [CreatedBy], B.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), B.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt]
        INTO   #Bookings
        FROM   #Scope AS S
               INNER JOIN [HAPPYBOOKS].[books].[Bookings] AS B
                       ON B.[BookingID] = S.[BookingID]
               LEFT JOIN [system].[Geographics] AS M
                      ON M.[GeographicID] = B.[MarketID]
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = B.[CountryID]
               LEFT JOIN [system].[Captions] AS K
                      ON K.[CaptionID] = B.[CreateID]
        WHERE  S.[Skip] IS NULL;
        CREATE UNIQUE CLUSTERED INDEX [IX_Bookings] ON #Bookings ([BookingID]);

        /* ---------- Oda satırları ---------- */
        SELECT H.[HotelsID] AS [BookingRoomID], H.[BookingID], H.[ArrivalDate],
               CONVERT(varchar(40),
                       CASE WHEN S.[Skip] IS NOT NULL THEN 'BookingSkipped'
                            WHEN H.[Status] = 3
                                 AND EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Hotels] AS Q
                                             WHERE  Q.[HotelsID] = H.[ReferenceID]
                                             AND    Q.[BookingID] = H.[BookingID]
                                             AND    Q.[HotelsID] <> H.[HotelsID]
                                             AND    Q.[IsActive] = 1)
                                 AND NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Keeps] AS K
                                                 WHERE  K.[HotelsID] = H.[HotelsID]
                                                 AND    K.[BookingID] = H.[BookingID]
                                                 AND    K.[IsActive] = 1
                                                 AND    K.[AccountingID] > 0) THEN 'ChangeCopy'
                            WHEN X.[HotelID] IS NULL THEN 'HotelMissing'
                            WHEN H.[ArrivalDate] IS NULL OR H.[DepartureDate] IS NULL
                                 OR H.[ArrivalDate] > H.[DepartureDate] THEN 'RoomDatesInvalid'
                            WHEN ISNULL(H.[Status], 0) NOT BETWEEN 1 AND 4 THEN 'RoomStatusUnknown'
                       END) AS [Skip]
        INTO   #RoomScope
        FROM   #Scope AS S
               INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                       ON  H.[BookingID] = S.[BookingID]
                       AND H.[IsActive] = 1
               LEFT JOIN [common].[Hotels] AS X
                      ON X.[HotelID] = H.[HotelID];
        CREATE UNIQUE CLUSTERED INDEX [IX_RoomScope] ON #RoomScope ([BookingRoomID]);

        -- Kartı olmayan Truva oda numarası: aynı oteldeki tek etkin kart, önce Truva numarasıyla, o yoksa kodlarla.
        SELECT S.[BookingRoomID], IIF(T.[Cards] > 0, T.[RoomID], K.[RoomID]) AS [RoomID]
        INTO   #RoomCards
        FROM   #RoomScope AS S
               INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                       ON H.[HotelsID] = S.[BookingRoomID]
               CROSS APPLY (SELECT MIN(C.[RoomID]) AS [RoomID], COUNT(*) AS [Cards]
                            FROM   [common].[Rooms] AS C
                            WHERE  C.[HotelID] = H.[HotelID]
                            AND    C.[TruvaID] = H.[RoomID]
                            AND    C.[Active] = 1) AS T
               CROSS APPLY (SELECT MIN(C.[RoomID]) AS [RoomID], COUNT(*) AS [Cards]
                            FROM   [common].[Rooms] AS C
                            WHERE  C.[HotelID] = H.[HotelID]
                            AND    C.[RoomCode] = H.[RoomCode] COLLATE DATABASE_DEFAULT
                            AND    C.[HotelCode] = H.[RoomExCode] COLLATE DATABASE_DEFAULT
                            AND    C.[RoomCode] > ''
                            AND    C.[HotelCode] > ''
                            AND    C.[Active] = 1) AS K
        WHERE  S.[Skip] IS NULL
        AND    H.[RoomID] > 2000000000
        AND    NOT EXISTS (SELECT 1 FROM [common].[Rooms] AS R WHERE R.[RoomID] = H.[RoomID])
        AND    IIF(T.[Cards] > 0, T.[Cards], K.[Cards]) = 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_RoomCards] ON #RoomCards ([BookingRoomID]);

        SELECT H.[HotelsID] AS [BookingRoomID], H.[BookingID], H.[HotelID],
               ISNULL(R.[RoomID], M.[RoomID]) AS [RoomID], C.[CommonID] AS [BoardID],
               V.[RevisionID], H.[ContractID] AS [OldRevisionID], ISNULL(H.[SoldDate], B.[SoldDate]) AS [SoldDate],
               H.[ArrivalDate], H.[DepartureDate], CONVERT(smallint, IIF(H.[Adult] < 0, 0, H.[Adult])) AS [Adult],
               CONVERT(smallint, IIF(H.[Child] < 0, 0, H.[Child])) AS [Child],
               CONVERT(smallint, IIF(H.[Infant] < 0, 0, H.[Infant])) AS [Infant],
               CONVERT(tinyint, IIF(H.[PriceID] = 1, 1, 0)) AS [IsSpecialPrice],
               CONVERT(tinyint, IIF(H.[OptionID] = 1, 1, 0)) AS [IsDirectPayment],
               IIF(H.[SpecialID] = 15141, 15141, 15140) AS [SpecialID],
               IIF(H.[InvoicingID] IN (15404, 15405, 15406), H.[InvoicingID], NULL) AS [InvoicingID],
               H.[Status], IIF(H.[Status] = 3 AND H.[CancelDate] >= '20000101', H.[CancelDate], NULL) AS [CancelledOn],
               H.[UserID] AS [CreatedBy], H.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), H.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt],
               H.[Rooms] AS [OldRooms]
        INTO   #Rooms
        FROM   #RoomScope AS S
               INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                       ON H.[HotelsID] = S.[BookingRoomID]
               INNER JOIN #Bookings AS B
                       ON B.[BookingID] = H.[BookingID]
               LEFT JOIN [common].[Rooms] AS R
                      ON R.[RoomID] = H.[RoomID]
               LEFT JOIN #RoomCards AS M
                      ON M.[BookingRoomID] = H.[HotelsID]
               LEFT JOIN [system].[Commons] AS C
                      ON C.[CommonID] = H.[BoardID]
               LEFT JOIN [contract].[ContractRevisions] AS V
                      ON V.[RevisionID] = H.[ContractID]
        WHERE  S.[Skip] IS NULL;
        CREATE UNIQUE CLUSTERED INDEX [IX_Rooms] ON #Rooms ([BookingRoomID]);

        /* ---------- Geceler: eskinin fiyatsız ikinci satırları (CurrencyID 0) alınmaz ---------- */
        SELECT X.[HotelsID] AS [BookingRoomID], X.[Date] AS [StayDate],
               MAX(IIF(X.[Type] = 101, X.[ContractID], NULL)) AS [BuyingRevisionID],
               MAX(IIF(X.[Type] = 101, X.[CurrencyID], NULL)) AS [BuyingCurrencyID],
               MAX(IIF(X.[Type] = 101, X.[TotalRate], NULL)) AS [BuyingAmount],
               MAX(IIF(X.[Type] = 201, X.[ContractID], NULL)) AS [SellingRevisionID],
               MAX(IIF(X.[Type] = 201, X.[CurrencyID], NULL)) AS [SellingCurrencyID],
               MAX(IIF(X.[Type] = 201, X.[TotalRate], NULL)) AS [SellingAmount]
        INTO   #Prices
        FROM  (SELECT D.[HotelsID], D.[Date], D.[Type], D.[ContractID], F.[FinancialID] AS [CurrencyID], D.[TotalRate],
                      ROW_NUMBER() OVER (PARTITION BY D.[HotelsID], D.[Date], D.[Type]
                                         ORDER BY D.[DatesID] DESC) AS [RowNo]
               FROM   #Rooms AS R
                      INNER JOIN [HAPPYBOOKS].[books].[Dates] AS D
                              ON  D.[HotelsID] = R.[BookingRoomID]
                              AND D.[BookingID] = R.[BookingID]
                              AND D.[IsActive] = 1
                      LEFT JOIN #OldCurrencies AS M
                             ON M.[OldID] = D.[CurrencyID]
                      INNER JOIN [system].[Financials] AS F
                              ON F.[FinancialID] = ISNULL(M.[CurrencyID], D.[CurrencyID])
               WHERE  D.[Type] IN (101, 201)) AS X
        WHERE  X.[RowNo] = 1
        GROUP BY X.[HotelsID], X.[Date];
        CREATE UNIQUE CLUSTERED INDEX [IX_Prices] ON #Prices ([BookingRoomID], [StayDate]);

        WITH [Digits] AS
        (
            SELECT V.[N] FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS V ([N])
        ),
        [Numbers] AS
        (
            SELECT A.[N] + 10 * B.[N] + 100 * C.[N] AS [N]
            FROM   [Digits] AS A
                   CROSS JOIN [Digits] AS B
                   CROSS JOIN [Digits] AS C
        )
        SELECT R.[BookingRoomID], D.[StayDate], VB.[RevisionID] AS [BuyingRevisionID], P.[BuyingCurrencyID],
               P.[BuyingAmount], VS.[RevisionID] AS [SellingRevisionID], P.[SellingCurrencyID], P.[SellingAmount],
               NULLIF(P.[BuyingRevisionID], 0) AS [OldBuyingRevisionID],
               NULLIF(P.[SellingRevisionID], 0) AS [OldSellingRevisionID]
        INTO   #Nights
        FROM   #Rooms AS R
               INNER JOIN [Numbers] AS N
                       ON N.[N] < DATEDIFF(DAY, R.[ArrivalDate], R.[DepartureDate])
               CROSS APPLY (SELECT DATEADD(DAY, N.[N], R.[ArrivalDate]) AS [StayDate]) AS D
               LEFT JOIN #Prices AS P
                      ON  P.[BookingRoomID] = R.[BookingRoomID]
                      AND P.[StayDate] = D.[StayDate]
               LEFT JOIN [contract].[ContractRevisions] AS VB
                      ON VB.[RevisionID] = P.[BuyingRevisionID]
               LEFT JOIN [contract].[ContractRevisions] AS VS
                      ON VS.[RevisionID] = P.[SellingRevisionID]
        WHERE  R.[RoomID] IS NOT NULL;
        CREATE UNIQUE CLUSTERED INDEX [IX_Nights] ON #Nights ([BookingRoomID], [StayDate]);

        /* ---------- Tutarlar: odanınkiler Keeps, rezervasyonunkiler (transfer, handling) KeepsExtra ---------- */
        SELECT K.[KeepsID] AS [BookingAmountID], K.[BookingID], R.[BookingRoomID], K.[Type] AS [TypeID],
               K.[Order] AS [LineNo], 0 AS [ReferenceID], ISNULL(K.[CurrencyID], 0) AS [CurrencyID],
               ISNULL(K.[CurrencyID], 0) AS [OldCurrencyID], CONVERT(varchar(10), NULL) AS [CurrencySource],
               CONVERT(decimal(17, 4), ISNULL(K.[NetTotal], 0)) AS [NetAmount], ISNULL(K.[VATRate], 0) AS [VATRate],
               CONVERT(decimal(17, 4), ISNULL(K.[VATTotal], 0)) AS [VATAmount],
               ISNULL(K.[ACTRate], 0) AS [StayTaxRate],
               CONVERT(decimal(17, 4), ISNULL(K.[ACTTotal], 0)) AS [StayTaxAmount],
               CONVERT(decimal(17, 4), ISNULL(K.[AmountTotal], 0)) AS [Amount],
               CONVERT(decimal(17, 4), IIF(K.[AccountingID] > 0, K.[KeepsTotal], NULL)) AS [InvoiceAmount],
               CONVERT(decimal(18, 8), IIF(K.[AccountingID] > 0, NULLIF(K.[ExchangeRate], 0), NULL)) AS [InvoiceRate],
               IIF(K.[AccountingID] > 0, K.[ReferenceDate], NULL) AS [InvoiceDate],
               ISNULL(K.[AccountingID], 0) AS [AccountingID], R.[SoldDate], K.[UserID] AS [CreatedBy],
               K.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), K.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt]
        INTO   #AmountSource
        FROM   #Rooms AS R
               INNER JOIN [HAPPYBOOKS].[books].[Keeps] AS K
                       ON  K.[HotelsID] = R.[BookingRoomID]
                       AND K.[BookingID] = R.[BookingID]
                       AND K.[IsActive] = 1
        UNION ALL
        SELECT @ExtraOffset + K.[KeepsExtraID], K.[BookingID], NULL, K.[Type], K.[Order], K.[ServiceID],
               ISNULL(K.[CurrencyID], 0), ISNULL(K.[CurrencyID], 0), NULL,
               CONVERT(decimal(17, 4), ISNULL(K.[NetTotal], 0)), ISNULL(K.[VATRate], 0),
               CONVERT(decimal(17, 4), ISNULL(K.[VATTotal], 0)), CONVERT(decimal(5, 2), ISNULL(K.[ACTRate], 0)),
               CONVERT(decimal(17, 4), ISNULL(K.[ACTTotal], 0)), CONVERT(decimal(17, 4), ISNULL(K.[AmountTotal], 0)),
               CONVERT(decimal(17, 4), IIF(K.[AccountingID] > 0, K.[KeepsTotal], NULL)),
               CONVERT(decimal(18, 8), IIF(K.[AccountingID] > 0, NULLIF(K.[ExchangeRate], 0), NULL)),
               IIF(K.[AccountingID] > 0, K.[ReferenceDate], NULL), ISNULL(K.[AccountingID], 0), B.[SoldDate],
               K.[UserID], K.[UserTerminal] COLLATE DATABASE_DEFAULT,
               CONVERT(datetime2(0), K.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC')
        FROM   #Bookings AS B
               INNER JOIN [HAPPYBOOKS].[books].[KeepsExtra] AS K
                       ON  K.[BookingID] = B.[BookingID]
                       AND K.[IsActive] = 1
        UNION ALL
        -- Truva'nın transfer ve handling tutarı: bu sistem yeniden hesaplamadıysa geçerlidir.
        SELECT K.[KeepsID], K.[BookingID], NULL, K.[Type], K.[Order], 0, ISNULL(K.[CurrencyID], 0),
               ISNULL(K.[CurrencyID], 0), NULL, CONVERT(decimal(17, 4), ISNULL(K.[NetTotal], 0)),
               ISNULL(K.[VATRate], 0), CONVERT(decimal(17, 4), ISNULL(K.[VATTotal], 0)), ISNULL(K.[ACTRate], 0),
               CONVERT(decimal(17, 4), ISNULL(K.[ACTTotal], 0)), CONVERT(decimal(17, 4), ISNULL(K.[AmountTotal], 0)),
               NULL, NULL, NULL, 0, B.[SoldDate], K.[UserID], K.[UserTerminal] COLLATE DATABASE_DEFAULT,
               CONVERT(datetime2(0), K.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC')
        FROM   #Bookings AS B
               INNER JOIN [HAPPYBOOKS].[books].[Keeps] AS K
                       ON  K.[BookingID] = B.[BookingID]
                       AND K.[IsActive] = 1
                       AND K.[Type] IN (530, 590)
        WHERE  NOT EXISTS (SELECT 1 FROM #RoomScope AS R
                           WHERE R.[BookingRoomID] = K.[HotelsID] AND R.[BookingID] = K.[BookingID])
        AND    NOT EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[KeepsExtra] AS E
                           WHERE E.[BookingID] = K.[BookingID] AND E.[Type] = K.[Type] AND E.[IsActive] = 1);
        CREATE UNIQUE CLUSTERED INDEX [IX_AmountSource] ON #AmountSource ([BookingAmountID]);

        UPDATE A
        SET    [CurrencyID] = M.[CurrencyID], [CurrencySource] = IIF(A.[CurrencyID] = 1, 'rule', NULL)
        FROM   #AmountSource AS A
               INNER JOIN #OldCurrencies AS M
                       ON M.[OldID] = A.[CurrencyID];

        /* Dövizi belli olmayan tutar (eskide 0): sırayla odanın öteki tutarları, odanın kontratı, operatörün
           öteki tutarları. İlk ikisinde tek döviz, operatörde tutarların en az %99'u aynı döviz olmalıdır. */
        UPDATE A
        SET    [CurrencyID] = X.[CurrencyID], [CurrencySource] = 'room'
        FROM   #AmountSource AS A
               INNER JOIN (SELECT Q.[BookingRoomID], MIN(Q.[CurrencyID]) AS [CurrencyID]
                           FROM   #AmountSource AS Q
                                  INNER JOIN [system].[Financials] AS F
                                          ON F.[FinancialID] = Q.[CurrencyID]
                           WHERE  Q.[BookingRoomID] IS NOT NULL
                           AND    Q.[Amount] <> 0
                           GROUP BY Q.[BookingRoomID]
                           HAVING MIN(Q.[CurrencyID]) = MAX(Q.[CurrencyID])) AS X
                       ON X.[BookingRoomID] = A.[BookingRoomID]
        WHERE  A.[Amount] <> 0
        AND    NOT EXISTS (SELECT 1 FROM [system].[Financials] AS F WHERE F.[FinancialID] = A.[CurrencyID]);

        UPDATE A
        SET    [CurrencyID] = F.[FinancialID], [CurrencySource] = 'contract'
        FROM   #AmountSource AS A
               INNER JOIN #Rooms AS R
                       ON R.[BookingRoomID] = A.[BookingRoomID]
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS C
                       ON C.[ContractID] = R.[OldRevisionID]
               LEFT JOIN #OldCurrencies AS M
                      ON M.[OldID] = C.[CurrencyID]
               INNER JOIN [system].[Financials] AS F
                       ON F.[FinancialID] = ISNULL(M.[CurrencyID], C.[CurrencyID])
        WHERE  A.[Amount] <> 0
        AND    R.[OldRevisionID] > 0
        AND    NOT EXISTS (SELECT 1 FROM [system].[Financials] AS X WHERE X.[FinancialID] = A.[CurrencyID]);

        WITH [OperatorCurrencies] AS
        (
            SELECT B.[OperatorID], Q.[CurrencyID], COUNT(*) AS [Rows],
                   SUM(COUNT(*)) OVER (PARTITION BY B.[OperatorID]) AS [AllRows]
            FROM   #AmountSource AS Q
                   INNER JOIN #Bookings AS B
                           ON B.[BookingID] = Q.[BookingID]
                   INNER JOIN [system].[Financials] AS F
                           ON F.[FinancialID] = Q.[CurrencyID]
            WHERE  Q.[BookingRoomID] IS NOT NULL
            AND    Q.[Amount] <> 0
            AND    Q.[CurrencySource] IS NULL
            GROUP BY B.[OperatorID], Q.[CurrencyID]
        )
        UPDATE A
        SET    [CurrencyID] = O.[CurrencyID], [CurrencySource] = 'operator'
        FROM   #AmountSource AS A
               INNER JOIN #Bookings AS B
                       ON B.[BookingID] = A.[BookingID]
               INNER JOIN [OperatorCurrencies] AS O
                       ON  O.[OperatorID] = B.[OperatorID]
                       AND O.[Rows] >= 0.99 * O.[AllRows]
        WHERE  A.[BookingRoomID] IS NOT NULL
        AND    A.[Amount] <> 0
        AND    NOT EXISTS (SELECT 1 FROM [system].[Financials] AS X WHERE X.[FinancialID] = A.[CurrencyID]);

        -- Kur, satış tarihinden önceki bütün iş günlerine bakıldıysa kesindir.
        -- Alım kapalıysa eldeki son bülten sınırdır.
        SET @RatesTo = ISNULL([system].[ExchangeRatesReadyTo](),
                              (SELECT DATEADD(DAY, 1, MAX(R.[RateDate])) FROM [system].[ExchangeRates] AS R));

        SELECT D.[SoldDate], D.[CurrencyID], C.[RateDate], C.[Buying] AS [ExchangeRate], E.[Buying] AS [EuroRate]
        INTO   #Rates
        FROM  (SELECT DISTINCT A.[SoldDate], A.[CurrencyID] FROM #AmountSource AS A) AS D
               CROSS APPLY [system].[ExchangeRateOn](D.[SoldDate], 30059) AS E
               CROSS APPLY [system].[ExchangeRateOn](D.[SoldDate], D.[CurrencyID]) AS C
        WHERE  D.[SoldDate] <= @RatesTo;
        CREATE UNIQUE CLUSTERED INDEX [IX_Rates] ON #Rates ([SoldDate], [CurrencyID]);

        SELECT A.[BookingAmountID], A.[BookingID], A.[BookingRoomID], A.[TypeID], A.[LineNo], A.[ReferenceID],
               A.[CurrencyID], A.[NetAmount], A.[VATRate], A.[VATAmount], A.[StayTaxRate], A.[StayTaxAmount],
               A.[Amount], R.[RateDate], R.[ExchangeRate], R.[EuroRate], A.[InvoiceAmount], A.[InvoiceRate],
               A.[InvoiceDate], A.[AccountingID], A.[CreatedBy], A.[CreatedTerminal], A.[CreatedAt]
        INTO   #Amounts
        FROM   #AmountSource AS A
               INNER JOIN [system].[Financials] AS F
                       ON F.[FinancialID] = A.[CurrencyID]
               LEFT JOIN #Rates AS R
                      ON  R.[SoldDate] = A.[SoldDate]
                      AND R.[CurrencyID] = A.[CurrencyID];
        CREATE UNIQUE CLUSTERED INDEX [IX_Amounts] ON #Amounts ([BookingAmountID]);

        /* ---------- Eskinin kapsamdaki bütün etkin tutarları; Skip dolu ise alınmaz ---------- */
        SELECT O.[BookingID], O.[ArrivalDate], O.[TypeID], O.[Amount], F.[FinancialCode] AS [Currency],
               CONVERT(varchar(40), CASE WHEN O.[BookingSkip] IS NOT NULL THEN O.[BookingSkip]
                                         WHEN A.[BookingAmountID] IS NOT NULL
                                              THEN IIF(F.[FinancialID] IS NULL, 'CurrencyMissing', NULL)
                                         WHEN O.[RoomSkip] IS NOT NULL THEN O.[RoomSkip]
                                         WHEN O.[TypeID] IN (530, 590) THEN 'ReplacedByExtra'
                                         WHEN O.[TypeID] BETWEEN 310 AND 340 THEN 'Excursion'
                                         WHEN EXISTS (SELECT 1 FROM #RoomScope AS R
                                                      WHERE R.[BookingID] = O.[BookingID]) THEN 'RoomReplaced'
                                         ELSE 'RoomDeleted' END) AS [Skip]
        INTO   #OldAmounts
        FROM  (SELECT K.[KeepsID] AS [AmountID], S.[BookingID],
                      ISNULL(R.[ArrivalDate], S.[ArrivalDate]) AS [ArrivalDate], K.[Type] AS [TypeID],
                      K.[CurrencyID], S.[Skip] AS [BookingSkip], R.[Skip] AS [RoomSkip],
                      CONVERT(decimal(17, 4), ISNULL(K.[AmountTotal], 0)) AS [Amount]
               FROM   #Scope AS S
                      INNER JOIN [HAPPYBOOKS].[books].[Keeps] AS K
                              ON  K.[BookingID] = S.[BookingID]
                              AND K.[IsActive] = 1
                      LEFT JOIN #RoomScope AS R
                             ON  R.[BookingRoomID] = K.[HotelsID]
                             AND R.[BookingID] = K.[BookingID]
               UNION ALL
               SELECT @ExtraOffset + K.[KeepsExtraID], S.[BookingID], S.[ArrivalDate], K.[Type], K.[CurrencyID],
                      S.[Skip], NULL, CONVERT(decimal(17, 4), ISNULL(K.[AmountTotal], 0))
               FROM   #Scope AS S
                      INNER JOIN [HAPPYBOOKS].[books].[KeepsExtra] AS K
                              ON  K.[BookingID] = S.[BookingID]
                              AND K.[IsActive] = 1) AS O
               LEFT JOIN #AmountSource AS A
                      ON A.[BookingAmountID] = O.[AmountID]
               LEFT JOIN #OldCurrencies AS M
                      ON M.[OldID] = O.[CurrencyID]
               LEFT JOIN [system].[Financials] AS F
                      ON F.[FinancialID] = COALESCE(A.[CurrencyID], M.[CurrencyID], O.[CurrencyID]);

        /* ---------- Misafirler ---------- */
        SELECT C.[ClientID] AS [BookingGuestID], C.[BookingID], C.[ClientOrder] AS [GuestNo], T.[GuestType],
               IIF(C.[ClientTypeID] BETWEEN 13078 AND 13081, C.[ClientTypeID],
                   CHOOSE(T.[GuestType], 13078, 13080, 13081)) AS [TitleID],
               G.[GeographicID] AS [NationalityID], N.[FirstName],
               IIF(N.[FirstName] = N'' AND N.[LastName] = N'', N.[FullName], N.[LastName]) AS [LastName],
               Y.[BirthDate], IIF(Y.[BirthDate] IS NULL AND C.[Age] > 0, C.[Age], NULL) AS [Age],
               ISNULL(C.[Passport], '') COLLATE DATABASE_DEFAULT AS [Passport],
               ISNULL(C.[Email], '') COLLATE DATABASE_DEFAULT AS [Email],
               ISNULL(C.[Phone], '') COLLATE DATABASE_DEFAULT AS [Phone], C.[UserID] AS [CreatedBy],
               C.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), C.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt]
        INTO   #Guests
        FROM   #Bookings AS B
               INNER JOIN [HAPPYBOOKS].[books].[Clients] AS C
                       ON  C.[BookingID] = B.[BookingID]
                       AND C.[IsActive] = 1
               CROSS APPLY (SELECT CONVERT(tinyint, IIF(C.[Infant] > 0, 3, IIF(C.[Child] > 0, 2, 1)))
                                       AS [GuestType]) AS T
               CROSS APPLY (SELECT CONVERT(nvarchar(40), TRIM(ISNULL(C.[FirstName], N''))) COLLATE DATABASE_DEFAULT
                                       AS [FirstName],
                                   CONVERT(nvarchar(120), TRIM(ISNULL(C.[LastName], N''))) COLLATE DATABASE_DEFAULT
                                       AS [LastName],
                                   CONVERT(nvarchar(120), TRIM(ISNULL(C.[FullName], N''))) COLLATE DATABASE_DEFAULT
                                       AS [FullName]) AS N
               CROSS APPLY (SELECT IIF(C.[BirthDate] > '19000101' AND C.[BirthDate] <= @Today,
                                       CONVERT(date, C.[BirthDate]), NULL) AS [BirthDate]) AS Y
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = C.[NationalityID];
        CREATE UNIQUE CLUSTERED INDEX [IX_Guests] ON #Guests ([BookingGuestID]);

        SELECT DISTINCT P.[HotelsID] AS [BookingRoomID], P.[ClientID] AS [BookingGuestID]
        INTO   #RoomGuests
        FROM   #Rooms AS R
               INNER JOIN [HAPPYBOOKS].[books].[HotelPaxes] AS P
                       ON  P.[HotelsID] = R.[BookingRoomID]
                       AND P.[BookingID] = R.[BookingID]
                       AND P.[IsActive] = 1
               INNER JOIN #Guests AS G
                       ON G.[BookingGuestID] = P.[ClientID];
        CREATE UNIQUE CLUSTERED INDEX [IX_RoomGuests] ON #RoomGuests ([BookingRoomID], [BookingGuestID]);

        /* ---------- Uçuşlar ---------- */
        SELECT F.[FlightsID] AS [BookingFlightID], F.[BookingID], F.[Direction],
               IIF(F.[Date] >= '20000101', F.[Date], NULL) AS [FlightDate],
               ISNULL(F.[FlightCode], '') COLLATE DATABASE_DEFAULT AS [FlightCode],
               ISNULL(F.[PortFrom], '') COLLATE DATABASE_DEFAULT AS [PortFrom],
               ISNULL(F.[PortTo], '') COLLATE DATABASE_DEFAULT AS [PortTo],
               TRY_CONVERT(time(0), NULLIF(TRIM(F.[TimeFrom]), '')) AS [TakeOff],
               TRY_CONVERT(time(0), NULLIF(TRIM(F.[TimeTo]), '')) AS [Landing],
               CONVERT(tinyint, IIF(F.[DateOver] > 0, 1, 0)) AS [IsNextDay],
               CONVERT(tinyint, IIF(F.[Status] BETWEEN 1 AND 4, F.[Status], 1)) AS [Status],
               IIF(F.[Status] = 3 AND F.[CancelDate] >= '20000101', F.[CancelDate], NULL) AS [CancelledOn],
               F.[UserID] AS [CreatedBy], F.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), F.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt]
        INTO   #Flights
        FROM   #Bookings AS B
               INNER JOIN [HAPPYBOOKS].[books].[Flights] AS F
                       ON  F.[BookingID] = B.[BookingID]
                       AND F.[IsActive] = 1
        WHERE  F.[Direction] IN (1, 2);
        CREATE UNIQUE CLUSTERED INDEX [IX_Flights] ON #Flights ([BookingFlightID]);

        -- Eskide aynı misafir bir uçuşta iki kez olabilir; koltuklarından biri geçerliyse uçuyordur.
        SELECT P.[FlightsID] AS [BookingFlightID], P.[ClientID] AS [BookingGuestID],
               CONVERT(tinyint, MIN(IIF(P.[Status] = 3, 3, 1))) AS [Status]
        INTO   #FlightGuests
        FROM   #Flights AS F
               INNER JOIN [HAPPYBOOKS].[books].[FlightSeats] AS P
                       ON  P.[FlightsID] = F.[BookingFlightID]
                       AND P.[BookingID] = F.[BookingID]
                       AND P.[IsActive] = 1
               INNER JOIN #Guests AS G
                       ON G.[BookingGuestID] = P.[ClientID]
        GROUP BY P.[FlightsID], P.[ClientID];
        CREATE UNIQUE CLUSTERED INDEX [IX_FlightGuests] ON #FlightGuests ([BookingFlightID], [BookingGuestID]);

        /* ==================== Gözden geçirilecekler ==================== */
        INSERT INTO @Warnings ([Kind], [Rows], [Detail])
        SELECT S.[Skip], COUNT(*),
               CONCAT(IIF(S.[Skip] = 'CompanyMissing', N'Company ', N'Operator '), S.[OperatorID],
                      N' has no card here; its bookings were skipped, e.g. booking ',
                      MAX(S.[BookingID]), N'.')
        FROM   #Scope AS S
        WHERE  S.[Skip] IN ('OperatorMissing', 'CompanyMissing')
        GROUP BY S.[Skip], S.[OperatorID]
        UNION ALL
        SELECT S.[Skip], COUNT(*), CONCAT(N'The bookings were skipped, e.g. booking ', MAX(S.[BookingID]), N'.')
        FROM   #Scope AS S
        WHERE  S.[Skip] NOT IN ('OperatorMissing', 'CompanyMissing')
        GROUP BY S.[Skip]
        UNION ALL
        SELECT 'CompanyFromAgent', COUNT(*),
               CONCAT(N'Company ', S.[OperatorID], N' has no card, the agent ', S.[CompanyID],
                      N' was taken, e.g. booking ', MAX(S.[BookingID]), N'.')
        FROM   #Scope AS S
        WHERE  S.[Skip] IS NULL
        AND    S.[CompanyID] <> S.[OperatorID]
        GROUP BY S.[OperatorID], S.[CompanyID]
        UNION ALL
        SELECT S.[Skip], COUNT(*), CONCAT(N'The rooms were skipped, e.g. booking ', MAX(S.[BookingID]), N'.')
        FROM   #RoomScope AS S
        WHERE  S.[Skip] <> 'BookingSkipped'
        GROUP BY S.[Skip]
        UNION ALL
        SELECT 'MultipleRooms', COUNT(*),
               CONCAT(N'The row stands for more than one room, only one was imported, e.g. booking ',
                      MAX(R.[BookingID]), N'.')
        FROM   #Rooms AS R
        WHERE  R.[OldRooms] > 1
        HAVING COUNT(*) > 0
        UNION ALL
        -- Satır satır: eski değer yalnızca burada görünür.
        SELECT 'GuestCountInvalid', 1,
               CONCAT(N'Booking ', H.[BookingID], N' had ', H.[Adult], N' adults, ', H.[Child], N' children, ',
                      H.[Infant], N' infants; the negative ones were imported as 0.')
        FROM   #Rooms AS R
               INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                       ON H.[HotelsID] = R.[BookingRoomID]
        WHERE  H.[Adult] < 0 OR H.[Child] < 0 OR H.[Infant] < 0
        UNION ALL
        SELECT 'GuestAgeInvalid', COUNT(*),
               CONCAT(N'The age is negative (', MIN(C.[Age]), N' - ', MAX(C.[Age]),
                      N') and was left empty, e.g. booking ', MAX(C.[BookingID]), N'.')
        FROM   #Guests AS G
               INNER JOIN [HAPPYBOOKS].[books].[Clients] AS C
                       ON C.[ClientID] = G.[BookingGuestID]
        WHERE  C.[Age] < 0
        HAVING COUNT(*) > 0
        UNION ALL
        SELECT 'BirthDateInvalid', COUNT(*),
               CONCAT(N'The birth date is in the future and was left empty, e.g. booking ', MAX(C.[BookingID]), N'.')
        FROM   #Guests AS G
               INNER JOIN [HAPPYBOOKS].[books].[Clients] AS C
                       ON C.[ClientID] = G.[BookingGuestID]
        WHERE  C.[BirthDate] > @Today
        HAVING COUNT(*) > 0
        UNION ALL
        SELECT 'FlightTimeInvalid', COUNT(*),
               CONCAT(N'The time is not valid and was left empty, e.g. booking ', MAX(F.[BookingID]), N'.')
        FROM   #Flights AS S
               INNER JOIN [HAPPYBOOKS].[books].[Flights] AS F
                       ON F.[FlightsID] = S.[BookingFlightID]
        WHERE (S.[TakeOff] IS NULL AND TRIM(F.[TimeFrom]) <> '')
        OR    (S.[Landing] IS NULL AND TRIM(F.[TimeTo]) <> '')
        HAVING COUNT(*) > 0
        UNION ALL
        SELECT 'RoomCardMissing', COUNT(*),
               CONCAT(N'The room has no card here, the nights were not written, e.g. booking ',
                      MAX(R.[BookingID]), N'.')
        FROM   #Rooms AS R
               INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                       ON H.[HotelsID] = R.[BookingRoomID]
        WHERE  R.[RoomID] IS NULL
        AND    H.[RoomID] > 0
        HAVING COUNT(*) > 0
        UNION ALL
        -- Bilgi: eski numara başına bir satır, bulunan kart gözle denetlenebilsin diye.
        SELECT 'RoomCardMatched', COUNT(*),
               CONCAT(N'The old room ', H.[RoomID], N' is the card ', R.[RoomID], N' (', C.[RoomCode], N', ',
                      C.[HotelCode], N') of the same hotel, e.g. booking ', MAX(R.[BookingID]), N'.')
        FROM   #Rooms AS R
               INNER JOIN #RoomCards AS M
                       ON M.[BookingRoomID] = R.[BookingRoomID]
               INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                       ON H.[HotelsID] = R.[BookingRoomID]
               INNER JOIN [common].[Rooms] AS C
                       ON C.[RoomID] = R.[RoomID]
        GROUP BY H.[RoomID], R.[RoomID], C.[RoomCode], C.[HotelCode]
        UNION ALL
        SELECT 'ContractMissing', COUNT(*),
               CONCAT(N'The contract is not in this system, amounts are as in the old one, e.g. booking ',
                      MAX(R.[BookingID]), N'.')
        FROM   #Rooms AS R
        WHERE  R.[RevisionID] IS NULL
        AND    R.[OldRevisionID] > 0
        HAVING COUNT(*) > 0
        UNION ALL
        SELECT 'CurrencyMissing', COUNT(*),
               CONCAT(N'Type ', A.[TypeID], N' amounts have no currency and were skipped, total ', SUM(A.[Amount]),
                      N', e.g. booking ', MAX(A.[BookingID]), N'.')
        FROM   #AmountSource AS A
        WHERE  A.[Amount] <> 0
        AND    NOT EXISTS (SELECT 1 FROM [system].[Financials] AS F WHERE F.[FinancialID] = A.[CurrencyID])
        GROUP BY A.[TypeID]
        UNION ALL
        SELECT 'CurrencyAssumed', COUNT(*),
               CONCAT(N'Old currency ', A.[OldCurrencyID], N' was imported as ', F.[FinancialCode],
                      N', found from the ', A.[CurrencySource], N'; buying ',
                      SUM(IIF(A.[TypeID] = 101, A.[Amount], 0)), N', selling ',
                      SUM(IIF(A.[TypeID] = 201, A.[Amount], 0)), N', e.g. booking ', MAX(A.[BookingID]), N'.')
        FROM   #AmountSource AS A
               INNER JOIN [system].[Financials] AS F
                       ON F.[FinancialID] = A.[CurrencyID]
        WHERE  A.[CurrencySource] IS NOT NULL
        GROUP BY A.[OldCurrencyID], F.[FinancialCode], A.[CurrencySource]
        UNION ALL
        SELECT 'RateMissing', COUNT(*),
               CONCAT(N'No central bank rate yet for the sold date, e.g. ', CONVERT(char(10), MIN(S.[SoldDate]), 104),
                      N'. Import again when the rates are complete.')
        FROM   #Amounts AS A
               INNER JOIN #AmountSource AS S
                       ON S.[BookingAmountID] = A.[BookingAmountID]
        WHERE  A.[ExchangeRate] IS NULL
        HAVING COUNT(*) > 0
        UNION ALL
        SELECT 'AmountTypeUnknown', COUNT(*),
               CONCAT(N'Type ', A.[TypeID], N' was imported as it is, e.g. booking ', MAX(A.[BookingID]), N'.')
        FROM   #Amounts AS A
        WHERE  A.[TypeID] NOT IN (101, 201, 401, 999, 530, 590)
        GROUP BY A.[TypeID]
        UNION ALL
        SELECT CONCAT('Amounts: ', O.[Skip]), COUNT(*),
               CONCAT(N'Type ', O.[TypeID], N' amounts were not imported, total ', SUM(O.[Amount]), N' ',
                      ISNULL(O.[Currency], N'?'), N' in ', COUNT(DISTINCT O.[BookingID]), N' bookings, e.g. booking ',
                      MAX(O.[BookingID]), N'.')
        FROM   #OldAmounts AS O
        WHERE  O.[Skip] IS NOT NULL
        AND    O.[Amount] <> 0
        GROUP BY O.[Skip], O.[TypeID], O.[Currency]
        UNION ALL
        SELECT 'AmountsFromTruva', COUNT(*),
               CONCAT(N'Type ', A.[TypeID], N' amounts of Truva were taken, there is no newer one, total ',
                      SUM(A.[Amount]), N', e.g. booking ', MAX(A.[BookingID]), N'.')
        FROM   #Amounts AS A
        WHERE  A.[BookingRoomID] IS NULL
        AND    A.[BookingAmountID] < @ExtraOffset
        AND    A.[Amount] <> 0
        GROUP BY A.[TypeID]
        UNION ALL
        -- Rezervasyon numarasıyla: bu odaların fiyatı eskide elle girilmelidir. Otele ödemelide 0 doğrudur.
        SELECT 'RoomPriceMissing', 1,
               CONCAT(N'Booking ', R.[BookingID], N' has a room without a buying or selling amount; the amount of a ',
                      N'deleted room row was not imported.')
        FROM   #Rooms AS R
        WHERE  R.[Status] <> 3
        AND    R.[IsDirectPayment] = 0
        AND    NOT EXISTS (SELECT 1 FROM #AmountSource AS A
                           WHERE  A.[BookingRoomID] = R.[BookingRoomID]
                           AND    A.[TypeID] IN (101, 201)
                           AND    A.[Amount] <> 0)
        AND    EXISTS (SELECT 1 FROM #OldAmounts AS O
                       WHERE  O.[BookingID] = R.[BookingID]
                       AND    O.[Skip] = 'RoomReplaced'
                       AND    O.[TypeID] IN (101, 201)
                       AND    O.[Amount] <> 0)
        UNION ALL
        SELECT 'RoomMissing', 1,
               CONCAT(N'Booking ', B.[BookingID], N' came without a room and amounts; its deleted room had selling ',
                      O.[Selling], N'.',
                      CASE WHEN C.[BookingID] IS NOT NULL
                                THEN N' It is a copy, the booking with the room does not have its flights.'
                           WHEN X.[BookingID] IS NOT NULL
                                THEN CONCAT(N' Booking ', X.[BookingID], N' of operator ', X.[OperatorID],
                                            N' has the same voucher.') END)
        FROM   #Bookings AS B
               INNER JOIN (SELECT A.[BookingID], SUM(IIF(A.[TypeID] = 201, A.[Amount], 0)) AS [Selling]
                           FROM   #OldAmounts AS A
                           WHERE  A.[Skip] = 'RoomDeleted'
                           AND    A.[TypeID] IN (101, 201)
                           AND    A.[Amount] <> 0
                           GROUP BY A.[BookingID]) AS O
                       ON O.[BookingID] = B.[BookingID]
               INNER JOIN [HAPPYBOOKS].[books].[Bookings] AS K
                       ON K.[BookingID] = B.[BookingID]
               LEFT JOIN #Copies AS C
                      ON C.[BookingID] = B.[BookingID]
               OUTER APPLY (SELECT TOP (1) T.[BookingID], T.[OperatorID]
                            FROM   [HAPPYBOOKS].[books].[Bookings] AS T
                            WHERE  T.[Voucher] = K.[Voucher]
                            AND    K.[Voucher] <> ''
                            AND    T.[OperatorID] <> K.[OperatorID]
                            AND    T.[IsActive] = 1
                            AND    EXISTS (SELECT 1 FROM [HAPPYBOOKS].[books].[Hotels] AS H
                                           WHERE H.[BookingID] = T.[BookingID] AND H.[IsActive] = 1)
                            ORDER BY T.[BookingID]) AS X
        WHERE  B.[Status] <> 3;

        /* ==================== Yazma: denemede de yapılır, sonunda geri alınır ==================== */
        BEGIN TRANSACTION;

        /* Bookings */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[Bookings] AS T
        WHERE  T.[BookingID] < @FirstNewID
        AND    T.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Bookings AS S WHERE S.[BookingID] = T.[BookingID]);
        INSERT INTO @Counts VALUES ('Bookings', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [OperatorID] = S.[OperatorID], [CompanyID] = S.[CompanyID], [AgentID] = S.[AgentID],
               [Voucher] = S.[Voucher], [SoldDate] = S.[SoldDate], [ArrivalDate] = S.[ArrivalDate],
               [DepartureDate] = S.[DepartureDate], [MarketID] = S.[MarketID], [CountryID] = S.[CountryID],
               [ServiceID] = S.[ServiceID], [ChannelID] = S.[ChannelID], [Status] = S.[Status],
               [CancelledOn] = S.[CancelledOn], [CreatedBy] = S.[CreatedBy], [CreatedTerminal] = S.[CreatedTerminal],
               [CreatedAt] = S.[CreatedAt], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[Bookings] AS T
               INNER JOIN #Bookings AS S
                       ON S.[BookingID] = T.[BookingID]
        WHERE  NOT EXISTS (SELECT T.[OperatorID], T.[CompanyID], T.[AgentID], T.[Voucher], T.[SoldDate],
                                  T.[ArrivalDate], T.[DepartureDate], T.[MarketID], T.[CountryID], T.[ServiceID],
                                  T.[ChannelID], T.[Status], T.[CancelledOn], T.[CreatedBy], T.[CreatedTerminal],
                                  T.[CreatedAt], T.[Active]
                           INTERSECT
                           SELECT S.[OperatorID], S.[CompanyID], S.[AgentID], S.[Voucher], S.[SoldDate],
                                  S.[ArrivalDate], S.[DepartureDate], S.[MarketID], S.[CountryID], S.[ServiceID],
                                  S.[ChannelID], S.[Status], S.[CancelledOn], S.[CreatedBy], S.[CreatedTerminal],
                                  S.[CreatedAt], 1);
        INSERT INTO @Counts VALUES ('Bookings', 'Updated', @@ROWCOUNT);

        INSERT INTO [booking].[Bookings]
               ([BookingID], [OperatorID], [CompanyID], [AgentID], [Voucher], [SoldDate], [ArrivalDate],
                [DepartureDate], [MarketID], [CountryID], [ServiceID], [ChannelID], [Status], [CancelledOn],
                [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
        SELECT S.[BookingID], S.[OperatorID], S.[CompanyID], S.[AgentID], S.[Voucher], S.[SoldDate], S.[ArrivalDate],
               S.[DepartureDate], S.[MarketID], S.[CountryID], S.[ServiceID], S.[ChannelID], S.[Status],
               S.[CancelledOn], S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], @Terminal
        FROM   #Bookings AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[Bookings] AS T
                           WHERE T.[BookingID] = S.[BookingID]);
        INSERT INTO @Counts VALUES ('Bookings', 'Inserted', @@ROWCOUNT);

        /* BookingRooms */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingRooms] AS T
        WHERE  T.[BookingRoomID] < @FirstNewID
        AND    T.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Rooms AS S WHERE S.[BookingRoomID] = T.[BookingRoomID]);
        INSERT INTO @Counts VALUES ('BookingRooms', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [BookingID] = S.[BookingID], [HotelID] = S.[HotelID], [RoomID] = S.[RoomID], [BoardID] = S.[BoardID],
               [RevisionID] = S.[RevisionID], [OldRevisionID] = S.[OldRevisionID], [SoldDate] = S.[SoldDate],
               [ArrivalDate] = S.[ArrivalDate], [DepartureDate] = S.[DepartureDate], [Adult] = S.[Adult],
               [Child] = S.[Child], [Infant] = S.[Infant], [IsSpecialPrice] = S.[IsSpecialPrice],
               [IsDirectPayment] = S.[IsDirectPayment], [SpecialID] = S.[SpecialID], [InvoicingID] = S.[InvoicingID],
               [Status] = S.[Status], [CancelledOn] = S.[CancelledOn], [CreatedBy] = S.[CreatedBy],
               [CreatedTerminal] = S.[CreatedTerminal], [CreatedAt] = S.[CreatedAt], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingRooms] AS T
               INNER JOIN #Rooms AS S
                       ON S.[BookingRoomID] = T.[BookingRoomID]
        WHERE  NOT EXISTS (SELECT T.[BookingID], T.[HotelID], T.[RoomID], T.[BoardID], T.[RevisionID],
                                  T.[OldRevisionID], T.[SoldDate], T.[ArrivalDate], T.[DepartureDate], T.[Adult],
                                  T.[Child], T.[Infant], T.[IsSpecialPrice], T.[IsDirectPayment], T.[SpecialID],
                                  T.[InvoicingID], T.[Status], T.[CancelledOn], T.[CreatedBy], T.[CreatedTerminal],
                                  T.[CreatedAt], T.[Active]
                           INTERSECT
                           SELECT S.[BookingID], S.[HotelID], S.[RoomID], S.[BoardID], S.[RevisionID],
                                  S.[OldRevisionID], S.[SoldDate], S.[ArrivalDate], S.[DepartureDate], S.[Adult],
                                  S.[Child], S.[Infant], S.[IsSpecialPrice], S.[IsDirectPayment], S.[SpecialID],
                                  S.[InvoicingID], S.[Status], S.[CancelledOn], S.[CreatedBy], S.[CreatedTerminal],
                                  S.[CreatedAt], 1);
        INSERT INTO @Counts VALUES ('BookingRooms', 'Updated', @@ROWCOUNT);

        INSERT INTO [booking].[BookingRooms]
               ([BookingRoomID], [BookingID], [HotelID], [RoomID], [BoardID], [RevisionID], [OldRevisionID],
                [SoldDate], [ArrivalDate], [DepartureDate], [Adult], [Child], [Infant], [IsSpecialPrice],
                [IsDirectPayment], [SpecialID], [InvoicingID], [Status], [CancelledOn], [CreatedBy],
                [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
        SELECT S.[BookingRoomID], S.[BookingID], S.[HotelID], S.[RoomID], S.[BoardID], S.[RevisionID],
               S.[OldRevisionID], S.[SoldDate], S.[ArrivalDate], S.[DepartureDate], S.[Adult], S.[Child], S.[Infant],
               S.[IsSpecialPrice], S.[IsDirectPayment], S.[SpecialID], S.[InvoicingID], S.[Status], S.[CancelledOn],
               S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], @Terminal
        FROM   #Rooms AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS T
                           WHERE T.[BookingRoomID] = S.[BookingRoomID]);
        INSERT INTO @Counts VALUES ('BookingRooms', 'Inserted', @@ROWCOUNT);

        /* BookingRoomNights: satırlar silinir, geçmişi temporal tablodadır */
        DELETE T
        FROM   [booking].[BookingRoomNights] AS T
        WHERE  T.[BookingRoomID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Nights AS S
                           WHERE S.[BookingRoomID] = T.[BookingRoomID] AND S.[StayDate] = T.[StayDate]);
        INSERT INTO @Counts VALUES ('BookingRoomNights', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [BuyingRevisionID] = S.[BuyingRevisionID], [BuyingCurrencyID] = S.[BuyingCurrencyID],
               [BuyingAmount] = S.[BuyingAmount], [SellingRevisionID] = S.[SellingRevisionID],
               [SellingCurrencyID] = S.[SellingCurrencyID], [SellingAmount] = S.[SellingAmount],
               [OldBuyingRevisionID] = S.[OldBuyingRevisionID], [OldSellingRevisionID] = S.[OldSellingRevisionID]
        FROM   [booking].[BookingRoomNights] AS T
               INNER JOIN #Nights AS S
                       ON  S.[BookingRoomID] = T.[BookingRoomID]
                       AND S.[StayDate] = T.[StayDate]
        WHERE  NOT EXISTS (SELECT T.[BuyingRevisionID], T.[BuyingCurrencyID], T.[BuyingAmount], T.[SellingRevisionID],
                                  T.[SellingCurrencyID], T.[SellingAmount], T.[OldBuyingRevisionID],
                                  T.[OldSellingRevisionID]
                           INTERSECT
                           SELECT S.[BuyingRevisionID], S.[BuyingCurrencyID], S.[BuyingAmount], S.[SellingRevisionID],
                                  S.[SellingCurrencyID], S.[SellingAmount], S.[OldBuyingRevisionID],
                                  S.[OldSellingRevisionID]);
        INSERT INTO @Counts VALUES ('BookingRoomNights', 'Updated', @@ROWCOUNT);

        INSERT INTO [booking].[BookingRoomNights]
               ([BookingRoomID], [StayDate], [BuyingRevisionID], [BuyingCurrencyID], [BuyingAmount],
                [SellingRevisionID], [SellingCurrencyID], [SellingAmount], [OldBuyingRevisionID],
                [OldSellingRevisionID])
        SELECT S.[BookingRoomID], S.[StayDate], S.[BuyingRevisionID], S.[BuyingCurrencyID], S.[BuyingAmount],
               S.[SellingRevisionID], S.[SellingCurrencyID], S.[SellingAmount], S.[OldBuyingRevisionID],
               S.[OldSellingRevisionID]
        FROM   #Nights AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingRoomNights] AS T
                           WHERE S.[BookingRoomID] = T.[BookingRoomID] AND S.[StayDate] = T.[StayDate]);
        INSERT INTO @Counts VALUES ('BookingRoomNights', 'Inserted', @@ROWCOUNT);

        /* BookingAmounts */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingAmounts] AS T
        WHERE  T.[BookingAmountID] < @FirstNewID
        AND    T.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Amounts AS S WHERE S.[BookingAmountID] = T.[BookingAmountID]);
        INSERT INTO @Counts VALUES ('BookingAmounts', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [BookingID] = S.[BookingID], [BookingRoomID] = S.[BookingRoomID], [TypeID] = S.[TypeID],
               [LineNo] = S.[LineNo], [ReferenceID] = S.[ReferenceID], [CurrencyID] = S.[CurrencyID],
               [NetAmount] = S.[NetAmount], [VATRate] = S.[VATRate], [VATAmount] = S.[VATAmount],
               [StayTaxRate] = S.[StayTaxRate], [StayTaxAmount] = S.[StayTaxAmount], [Amount] = S.[Amount],
               [RateDate] = S.[RateDate], [ExchangeRate] = S.[ExchangeRate], [EuroRate] = S.[EuroRate],
               [InvoiceAmount] = S.[InvoiceAmount], [InvoiceRate] = S.[InvoiceRate], [InvoiceDate] = S.[InvoiceDate],
               [AccountingID] = S.[AccountingID], [CreatedBy] = S.[CreatedBy],
               [CreatedTerminal] = S.[CreatedTerminal], [CreatedAt] = S.[CreatedAt], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingAmounts] AS T
               INNER JOIN #Amounts AS S
                       ON S.[BookingAmountID] = T.[BookingAmountID]
        WHERE  NOT EXISTS (SELECT T.[BookingID], T.[BookingRoomID], T.[TypeID], T.[LineNo], T.[ReferenceID],
                                  T.[CurrencyID], T.[NetAmount], T.[VATRate], T.[VATAmount], T.[StayTaxRate],
                                  T.[StayTaxAmount], T.[Amount], T.[RateDate], T.[ExchangeRate], T.[EuroRate],
                                  T.[InvoiceAmount], T.[InvoiceRate], T.[InvoiceDate], T.[AccountingID],
                                  T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[Active]
                           INTERSECT
                           SELECT S.[BookingID], S.[BookingRoomID], S.[TypeID], S.[LineNo], S.[ReferenceID],
                                  S.[CurrencyID], S.[NetAmount], S.[VATRate], S.[VATAmount], S.[StayTaxRate],
                                  S.[StayTaxAmount], S.[Amount], S.[RateDate], S.[ExchangeRate], S.[EuroRate],
                                  S.[InvoiceAmount], S.[InvoiceRate], S.[InvoiceDate], S.[AccountingID],
                                  S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], 1);
        INSERT INTO @Counts VALUES ('BookingAmounts', 'Updated', @@ROWCOUNT);

        INSERT INTO [booking].[BookingAmounts]
               ([BookingAmountID], [BookingID], [BookingRoomID], [TypeID], [LineNo], [ReferenceID], [CurrencyID],
                [NetAmount], [VATRate], [VATAmount], [StayTaxRate], [StayTaxAmount], [Amount], [RateDate],
                [ExchangeRate], [EuroRate], [InvoiceAmount], [InvoiceRate], [InvoiceDate], [AccountingID],
                [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
        SELECT S.[BookingAmountID], S.[BookingID], S.[BookingRoomID], S.[TypeID], S.[LineNo], S.[ReferenceID],
               S.[CurrencyID], S.[NetAmount], S.[VATRate], S.[VATAmount], S.[StayTaxRate], S.[StayTaxAmount],
               S.[Amount], S.[RateDate], S.[ExchangeRate], S.[EuroRate], S.[InvoiceAmount], S.[InvoiceRate],
               S.[InvoiceDate], S.[AccountingID], S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], @Terminal
        FROM   #Amounts AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingAmounts] AS T
                           WHERE T.[BookingAmountID] = S.[BookingAmountID]);
        INSERT INTO @Counts VALUES ('BookingAmounts', 'Inserted', @@ROWCOUNT);

        /* BookingGuests */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingGuests] AS T
        WHERE  T.[BookingGuestID] < @FirstNewID
        AND    T.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Guests AS S WHERE S.[BookingGuestID] = T.[BookingGuestID]);
        INSERT INTO @Counts VALUES ('BookingGuests', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [BookingID] = S.[BookingID], [GuestNo] = S.[GuestNo], [GuestType] = S.[GuestType],
               [TitleID] = S.[TitleID], [NationalityID] = S.[NationalityID], [FirstName] = S.[FirstName],
               [LastName] = S.[LastName], [BirthDate] = S.[BirthDate], [Age] = S.[Age], [Passport] = S.[Passport],
               [Email] = S.[Email], [Phone] = S.[Phone], [CreatedBy] = S.[CreatedBy],
               [CreatedTerminal] = S.[CreatedTerminal], [CreatedAt] = S.[CreatedAt], [Active] = 1, [UpdatedBy] = 0,
               [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingGuests] AS T
               INNER JOIN #Guests AS S
                       ON S.[BookingGuestID] = T.[BookingGuestID]
        WHERE  NOT EXISTS (SELECT T.[BookingID], T.[GuestNo], T.[GuestType], T.[TitleID], T.[NationalityID],
                                  T.[FirstName], T.[LastName], T.[BirthDate], T.[Age], T.[Passport], T.[Email],
                                  T.[Phone], T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[Active]
                           INTERSECT
                           SELECT S.[BookingID], S.[GuestNo], S.[GuestType], S.[TitleID], S.[NationalityID],
                                  S.[FirstName], S.[LastName], S.[BirthDate], S.[Age], S.[Passport], S.[Email],
                                  S.[Phone], S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], 1);
        INSERT INTO @Counts VALUES ('BookingGuests', 'Updated', @@ROWCOUNT);

        INSERT INTO [booking].[BookingGuests]
               ([BookingGuestID], [BookingID], [GuestNo], [GuestType], [TitleID], [NationalityID], [FirstName],
                [LastName], [BirthDate], [Age], [Passport], [Email], [Phone], [CreatedBy], [CreatedTerminal],
                [CreatedAt], [UpdatedTerminal])
        SELECT S.[BookingGuestID], S.[BookingID], S.[GuestNo], S.[GuestType], S.[TitleID], S.[NationalityID],
               S.[FirstName], S.[LastName], S.[BirthDate], S.[Age], S.[Passport], S.[Email], S.[Phone], S.[CreatedBy],
               S.[CreatedTerminal], S.[CreatedAt], @Terminal
        FROM   #Guests AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingGuests] AS T
                           WHERE T.[BookingGuestID] = S.[BookingGuestID]);
        INSERT INTO @Counts VALUES ('BookingGuests', 'Inserted', @@ROWCOUNT);

        /* BookingRoomGuests: satırlar silinir, geçmişi temporal tablodadır */
        DELETE T
        FROM   [booking].[BookingRoomGuests] AS T
        WHERE  T.[BookingRoomID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #RoomGuests AS S
                           WHERE S.[BookingRoomID] = T.[BookingRoomID] AND S.[BookingGuestID] = T.[BookingGuestID]);
        INSERT INTO @Counts VALUES ('BookingRoomGuests', 'Deleted', @@ROWCOUNT);

        INSERT INTO [booking].[BookingRoomGuests]
               ([BookingRoomID], [BookingGuestID])
        SELECT S.[BookingRoomID], S.[BookingGuestID]
        FROM   #RoomGuests AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingRoomGuests] AS T
                           WHERE S.[BookingRoomID] = T.[BookingRoomID] AND S.[BookingGuestID] = T.[BookingGuestID]);
        INSERT INTO @Counts VALUES ('BookingRoomGuests', 'Inserted', @@ROWCOUNT);

        /* BookingFlights */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingFlights] AS T
        WHERE  T.[BookingFlightID] < @FirstNewID
        AND    T.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM #Flights AS S WHERE S.[BookingFlightID] = T.[BookingFlightID]);
        INSERT INTO @Counts VALUES ('BookingFlights', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [BookingID] = S.[BookingID], [Direction] = S.[Direction], [FlightDate] = S.[FlightDate],
               [FlightCode] = S.[FlightCode], [PortFrom] = S.[PortFrom], [PortTo] = S.[PortTo],
               [TakeOff] = S.[TakeOff], [Landing] = S.[Landing], [IsNextDay] = S.[IsNextDay], [Status] = S.[Status],
               [CancelledOn] = S.[CancelledOn], [CreatedBy] = S.[CreatedBy], [CreatedTerminal] = S.[CreatedTerminal],
               [CreatedAt] = S.[CreatedAt], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
               [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingFlights] AS T
               INNER JOIN #Flights AS S
                       ON S.[BookingFlightID] = T.[BookingFlightID]
        WHERE  NOT EXISTS (SELECT T.[BookingID], T.[Direction], T.[FlightDate], T.[FlightCode], T.[PortFrom],
                                  T.[PortTo], T.[TakeOff], T.[Landing], T.[IsNextDay], T.[Status], T.[CancelledOn],
                                  T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[Active]
                           INTERSECT
                           SELECT S.[BookingID], S.[Direction], S.[FlightDate], S.[FlightCode], S.[PortFrom],
                                  S.[PortTo], S.[TakeOff], S.[Landing], S.[IsNextDay], S.[Status], S.[CancelledOn],
                                  S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], 1);
        INSERT INTO @Counts VALUES ('BookingFlights', 'Updated', @@ROWCOUNT);

        INSERT INTO [booking].[BookingFlights]
               ([BookingFlightID], [BookingID], [Direction], [FlightDate], [FlightCode], [PortFrom], [PortTo],
                [TakeOff], [Landing], [IsNextDay], [Status], [CancelledOn], [CreatedBy], [CreatedTerminal],
                [CreatedAt], [UpdatedTerminal])
        SELECT S.[BookingFlightID], S.[BookingID], S.[Direction], S.[FlightDate], S.[FlightCode], S.[PortFrom],
               S.[PortTo], S.[TakeOff], S.[Landing], S.[IsNextDay], S.[Status], S.[CancelledOn], S.[CreatedBy],
               S.[CreatedTerminal], S.[CreatedAt], @Terminal
        FROM   #Flights AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingFlights] AS T
                           WHERE T.[BookingFlightID] = S.[BookingFlightID]);
        INSERT INTO @Counts VALUES ('BookingFlights', 'Inserted', @@ROWCOUNT);

        /* BookingFlightGuests: satırlar silinir, geçmişi temporal tablodadır */
        DELETE T
        FROM   [booking].[BookingFlightGuests] AS T
        WHERE  T.[BookingFlightID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #FlightGuests AS S
                           WHERE S.[BookingFlightID] = T.[BookingFlightID] AND S.[BookingGuestID] = T.[BookingGuestID]);
        INSERT INTO @Counts VALUES ('BookingFlightGuests', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Status] = S.[Status]
        FROM   [booking].[BookingFlightGuests] AS T
               INNER JOIN #FlightGuests AS S
                       ON  S.[BookingFlightID] = T.[BookingFlightID]
                       AND S.[BookingGuestID] = T.[BookingGuestID]
        WHERE  NOT EXISTS (SELECT T.[Status]
                           INTERSECT
                           SELECT S.[Status]);
        INSERT INTO @Counts VALUES ('BookingFlightGuests', 'Updated', @@ROWCOUNT);

        INSERT INTO [booking].[BookingFlightGuests]
               ([BookingFlightID], [BookingGuestID], [Status])
        SELECT S.[BookingFlightID], S.[BookingGuestID], S.[Status]
        FROM   #FlightGuests AS S
        WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingFlightGuests] AS T
                           WHERE S.[BookingFlightID] = T.[BookingFlightID] AND S.[BookingGuestID] = T.[BookingGuestID]);
        INSERT INTO @Counts VALUES ('BookingFlightGuests', 'Inserted', @@ROWCOUNT);
        /* ==================== Toplamlar ==================== */
        INSERT INTO @Totals ([ArrivalMonth], [Measure], [Old], [Skipped], [New])
        SELECT X.[ArrivalMonth], X.[Measure], SUM(X.[Old]), SUM(X.[Skipped]), SUM(X.[New])
        FROM  (SELECT CONVERT(char(7), B.[ArrivalDate], 126) AS [ArrivalMonth],
                      CONCAT('Bookings, status ', B.[Status]) AS [Measure], 1 AS [Old],
                      IIF(S.[Skip] IS NULL, 0, 1) AS [Skipped], 0 AS [New]
               FROM   #Scope AS S
                      INNER JOIN [HAPPYBOOKS].[books].[Bookings] AS B
                              ON B.[BookingID] = S.[BookingID]
               UNION ALL
               SELECT CONVERT(char(7), T.[ArrivalDate], 126), CONCAT('Bookings, status ', T.[Status]), 0, 0, 1
               FROM   [booking].[Bookings] AS T
               WHERE  T.[Active] = 1 AND T.[BookingID] < @FirstNewID
               UNION ALL
               SELECT CONVERT(char(7), H.[ArrivalDate], 126), CONCAT('Rooms, status ', H.[Status]), 1,
                      IIF(S.[Skip] IS NULL, 0, 1), 0
               FROM   #RoomScope AS S
                      INNER JOIN [HAPPYBOOKS].[books].[Hotels] AS H
                              ON H.[HotelsID] = S.[BookingRoomID]
               UNION ALL
               SELECT CONVERT(char(7), T.[ArrivalDate], 126), CONCAT('Rooms, status ', T.[Status]), 0, 0, 1
               FROM   [booking].[BookingRooms] AS T
               WHERE  T.[Active] = 1 AND T.[BookingRoomID] < @FirstNewID
               UNION ALL
               SELECT CONVERT(char(7), S.[ArrivalDate], 126), 'Guests', 1, IIF(S.[Skip] IS NULL, 0, 1), 0
               FROM   #Scope AS S
                      INNER JOIN [HAPPYBOOKS].[books].[Clients] AS C
                              ON  C.[BookingID] = S.[BookingID]
                              AND C.[IsActive] = 1
               UNION ALL
               SELECT CONVERT(char(7), B.[ArrivalDate], 126), 'Guests', 0, 0, 1
               FROM   [booking].[BookingGuests] AS T
                      INNER JOIN [booking].[Bookings] AS B
                              ON B.[BookingID] = T.[BookingID]
               WHERE  T.[Active] = 1 AND T.[BookingGuestID] < @FirstNewID
               UNION ALL
               SELECT CONVERT(char(7), S.[ArrivalDate], 126), 'Flights', 1, IIF(S.[Skip] IS NULL, 0, 1), 0
               FROM   #Scope AS S
                      INNER JOIN [HAPPYBOOKS].[books].[Flights] AS F
                              ON  F.[BookingID] = S.[BookingID]
                              AND F.[IsActive] = 1
               UNION ALL
               SELECT CONVERT(char(7), B.[ArrivalDate], 126), 'Flights', 0, 0, 1
               FROM   [booking].[BookingFlights] AS T
                      INNER JOIN [booking].[Bookings] AS B
                              ON B.[BookingID] = T.[BookingID]
               WHERE  T.[Active] = 1 AND T.[BookingFlightID] < @FirstNewID
               UNION ALL
               SELECT CONVERT(char(7), O.[ArrivalDate], 126),
                      CONCAT(CASE O.[TypeID] WHEN 101 THEN 'Buying' WHEN 201 THEN 'Selling'
                                           ELSE CONCAT('Type ', O.[TypeID]) END, ' ', ISNULL(O.[Currency], N'?')),
                      O.[Amount], IIF(O.[Skip] IS NULL, 0, O.[Amount]), 0
               FROM   #OldAmounts AS O
               UNION ALL
               SELECT CONVERT(char(7), ISNULL(R.[ArrivalDate], B.[ArrivalDate]), 126),
                      CONCAT(CASE A.[TypeID] WHEN 101 THEN 'Buying' WHEN 201 THEN 'Selling'
                                             ELSE CONCAT('Type ', A.[TypeID]) END, ' ', F.[FinancialCode]),
                      0, 0, A.[Amount]
               FROM   [booking].[BookingAmounts] AS A
                      INNER JOIN [booking].[Bookings] AS B
                              ON B.[BookingID] = A.[BookingID]
                      LEFT JOIN [booking].[BookingRooms] AS R
                             ON R.[BookingRoomID] = A.[BookingRoomID]
                      INNER JOIN [system].[Financials] AS F
                              ON F.[FinancialID] = A.[CurrencyID]
               WHERE  A.[Active] = 1
               AND    A.[BookingAmountID] < @FirstNewID) AS X
        GROUP BY X.[ArrivalMonth], X.[Measure];

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        EXECUTE sys.sp_releaseapplock @Resource = N'booking.import', @LockOwner = 'Session';

        SELECT IIF(@Apply = 1, 'Applied', 'Trial') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT W.[Kind], W.[Rows], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[Rows] DESC;

        SELECT T.[ArrivalMonth], T.[Measure], T.[Old], T.[Skipped], T.[New],
               T.[Old] - T.[Skipped] - T.[New] AS [Difference]
        FROM   @Totals AS T
        ORDER BY IIF(T.[Old] - T.[Skipped] - T.[New] = 0, 1, 0), T.[Measure], T.[ArrivalMonth];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF APPLOCK_MODE('public', N'booking.import', 'Session') <> 'NoLock'
            EXECUTE sys.sp_releaseapplock @Resource = N'booking.import', @LockOwner = 'Session';
        THROW;
    END CATCH
END
GO
