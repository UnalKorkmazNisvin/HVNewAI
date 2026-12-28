/* ============================================================================
   HappyVerse - Rezervasyon, 2. aşama: kontenjan, kayıt, iptal, no-show (form 10294 Reservation Entry; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 107, 112, 114, 126, 127 ve 129 çalışmış olmalıdır. Veri taşımaz ve değiştirmez.
   Kayıt yordamları 'BookingEntryOpen' = 0 iken 422 döner; bu script parametreyi değiştirmez.

   [booking].[SaveBooking]        yeni kayıt ve değişiklik; bütün kanallar bunu çağırır
   [booking].[CancelBooking]      rezervasyonun ya da seçilen odaların iptali, cezasıyla
   [booking].[ReopenBooking]      iptal edilen odaları geri açar, kontenjanı yeniden düşer
   [booking].[SetNoShow]          no-show: alış ve satış için ayrı gece sayısı
   [booking].[GetCancelPreview]   bugün iptal edilse kesilecek ceza; kayıt değiştirmez
   [booking].[ExpireOptions]      süresi dolan opsiyonları bırakır (servis görevi; birkaç dakikada bir)
   [booking].[FillBookingRates]   kuru boş kalmış tutarları doldurur (servis görevi; bültenler okunduktan sonra)
   [booking].[CompareAllotments]  Sold ile rezervasyonları karşılaştırır (gece denetimi); @Apply = 1 düzeltir
   İç yordam ve fonksiyonlar: RequireBookingAccess, LockBookingHotels, MoveAllotments, PriceBookingRooms, ArrivalLimits,
                             RoomPenalties, StayAge, RoomGuestTypes

   Yetki    : @UserId ile 10294 formunda Create / Update; kontenjan aşımı Supervisor ister. @ApiKeyID doluysa (operatör
              anahtarı, 114) form yetkisi aranmaz; anahtar yalnızca kendi operatörünün kaydına erişir.
   Müşteri  : companyID yalnızca ServiceID 100546'da (Pas Transfer) ve zorunludur; diğerlerinde operatorID zorunludur.
   Fiyat    : [contract].[FillStayOffers] (112), yani arama ve fiyat sorgusuyla aynı hesap. Oda, pansiyon, tarih, kişi
              ya da satış tarihi değişmedikçe fiyat yeniden hesaplanmaz.
   Yaş      : misafirin yaşı biliniyorsa fiyatta yaşı geçerlidir, yazılan tip (guestType) değil; yetişkin ile çocuğu
              kontratın yaş sınırı ayırır. Tip olduğu gibi saklanır; uyuşmuyorsa odada GuestTypeDiffers uyarısı döner
              (karar 28.12.2026). Yaşı bilinmeyen misafirde tip geçerlidir.
   Kontenjan: Kesin ve opsiyon düşer; istek, test ve iptal düşmez. Sold, denetimle aynı UPDATE'te artar:
              operatörün satırı izin vermelidir. Kontratın genel satırı ve aynı havuzdaki operatörlerin satırları (107)
              da artar, ama satışı engellemez: genel satırda Sold kontenjanı aşabilir. Satan operatör kontratın
              sahibiyse genel satır da izin vermelidir. Serbest satış kontratında (Contracts.IsFreeSale) sayı
              aranmaz, stop sale aranır; işaretsiz kontratta 0 kontenjan "yer yok" demektir (karar 28.12.2026).
              Yalnızca konaklanan geceler sayılır.
              Yetmezse: başka kanaldan gelen yeni kayıt İstek olur; elle kayıt ve her değişiklik 422 ile reddedilir.
              Elle kayıtta overrideReason yazan yetkili aşabilir (BookingChanges: Overbooked). İstekten kesine dönen ve
              geri açılan odada giriş gününün release ve minimum konaklama kuralı da aranır.
   Kilit    : rezervasyon satırı, sonra otel ([LockBookingHotels]), en son kontenjan satırları.
   Kur      : satış gününün kuru, o güne kadarki bültenlerin hepsi okunmuşsa yazılır (ExchangeRatesReadyTo); yoksa boş
              kalır ve [FillBookingRates] doldurur. Bültenler tamken de boş kalabilir: tutarın dövizi kur listesinde
              değilse (126 RateCurrencies: etkin ve operasyonel dövizler) ya da son 15 günde bülteni yoksa. Satış
              durdurulmaz; odada NoExchangeRate uyarısı döner, tutar EUR toplamına girmez, [FillBookingRates] onu
              Missing olarak sayar. Döviz etkinleştirilince eski bültenler okunur ve kur kendiliğinden dolar.
   Tekrar   : aynı operatörün aynı voucher'ı ikinci kez gelirse kayıt açılmaz, ilk kaydın sonucu döner (IsExisting = 1).
              İptal edilmiş kaydın voucher'ı yeniden kullanılabilir. Yeni kayıtta requestID verilirse aynı numarayla
              yinelenen istek de kayıt açmaz (IsExisting = 1, IsRepeated = 1): yanıtı alamayan istemci, voucher boş
              olsa da güvenle yineler. İçerik karşılaştırılmaz, ilk kayıt olduğu gibi kalır.
   Muhasebe : AccountingID > 0 olan tutarın odası değiştirilemez, iptal edilemez.
   Otel teyidi: kayıt, iptal ve geri açma, otele bildirilecek farkı aynı transaction'da sıraya koyar
              ([RequestConfirmations], 134). 134 kurulmadan giriş açılmamalıdır.
   Elle kilit: LockedBy dolu oda değiştirilemez, iptal edilemez, geri açılamaz, no-show yapılamaz; kilidi koyan dahil
              herkes önce kaldırmalıdır (131). Misafir adı, uçuş ve not değişebilir. Süresi dolan opsiyon kilitli
              olsa da bırakılır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Giriş günündeki yaş: doğum tarihi varsa ondan, yoksa bildirilen yaş. */
CREATE OR ALTER FUNCTION [booking].[StayAge]
(
    @BirthDate   date,
    @Age         smallint,
    @ArrivalDate date
)
RETURNS TABLE
AS
RETURN
    SELECT IIF(@BirthDate IS NULL OR @BirthDate > @ArrivalDate, @Age,
               DATEDIFF(YEAR, @BirthDate, @ArrivalDate)
               - IIF(DATEADD(YEAR, DATEDIFF(YEAR, @BirthDate, @ArrivalDate), @BirthDate) > @ArrivalDate, 1, 0))
               AS [Age];
GO

/* Odanın misafirleri: yazılan tip ve fiyattaki yeri ([PricedType] 1 yetişkin, 2 çocuk, 3 bebek). Yetişkin, çocuk ve
   bebek sayısını kontratın yaş sınırları belirlemiştir (112); en büyükler yetişkin, en küçükler bebektir. Yaşları
   bilinmeyen (eskiden gelen) ya da misafirleri eksik oda satır döndürmez. İç fonksiyon. */
CREATE OR ALTER FUNCTION [booking].[RoomGuestTypes]
(
    @BookingRoomID int
)
RETURNS TABLE
AS
RETURN
    SELECT X.[GuestNo], X.[GuestType], X.[Age], P.[PricedType],
           CONVERT(bit, IIF(X.[GuestType] = 1 AND P.[PricedType] <> 1
                            OR X.[GuestType] <> 1 AND P.[PricedType] = 1
                            OR X.[GuestType] = 3 AND P.[PricedType] = 2 AND X.[Age] >= 2, 1, 0)) AS [IsDifferent]
    FROM  (SELECT G.[GuestNo], G.[GuestType], A.[Age], R.[Adult], R.[Child], R.[Infant],
                  -- Yaşı bilinmeyen misafir ancak yetişkin olabilir.
                  ROW_NUMBER() OVER (ORDER BY IIF(A.[Age] IS NULL, 0, 1), A.[Age] DESC, G.[GuestNo]) AS [No],
                  COUNT(*) OVER () AS [Guests]
           FROM   [booking].[BookingRooms] AS R
                  INNER JOIN [booking].[BookingRoomGuests] AS L
                          ON L.[BookingRoomID] = R.[BookingRoomID]
                  INNER JOIN [booking].[BookingGuests] AS G
                          ON  G.[BookingGuestID] = L.[BookingGuestID]
                          AND G.[Active] = 1
                  CROSS APPLY [booking].[StayAge](G.[BirthDate], G.[Age], R.[ArrivalDate]) AS A
           WHERE  R.[BookingRoomID] = @BookingRoomID
           AND    R.[ChildAges] IS NOT NULL) AS X
           CROSS APPLY (SELECT CASE WHEN X.[No] <= X.[Adult] THEN 1 WHEN X.[No] <= X.[Adult] + X.[Child] THEN 2
                                    ELSE 3 END AS [PricedType]) AS P
    WHERE  X.[Guests] = X.[Adult] + X.[Child] + X.[Infant];
GO

/* Odanın iptal cezası. Kademeler gecenin kontratındandır (ContractCancellations): ilk satır girişe DaysBefore gün ya da
   daha az kalınca, sonrakiler DaysBefore'dan az gün kalınca uygulanır; uyanlardan en yakını geçerlidir. Kontratta
   kademe yoksa giriş gününde 3, son 2 günde 1 gece (eski CancelRules). Ceza, konaklamanın ilk gecelerinin fiyatıdır.
   Satış (201) satış kontratının, alış (101) alış kontratının kademesiyle hesaplanır. @Nights doluysa kademeye
   bakılmaz. */
CREATE OR ALTER FUNCTION [booking].[RoomPenalties]
(
    @BookingRoomID int,
    @CancelledOn   date,
    @Nights        smallint
)
RETURNS TABLE
AS
RETURN
    SELECT T.[TypeID], N.[DaysBefore], R.[ArrivalDate] AS [DateFrom], P.[CurrencyID],
           CONVERT(smallint, COUNT(*)) AS [Nights], CONVERT(decimal(17, 4), SUM(P.[Amount])) AS [Amount]
    FROM   [booking].[BookingRooms] AS R
           CROSS JOIN (VALUES (101), (201)) AS T ([TypeID])
           CROSS APPLY (SELECT DATEDIFF(DAY, @CancelledOn, R.[ArrivalDate]) AS [DaysBefore]) AS N
           OUTER APPLY (SELECT TOP (1) V.[ContractID]
                        FROM   [booking].[BookingRoomNights] AS X
                               INNER JOIN [contract].[ContractRevisions] AS V
                                       ON V.[RevisionID] = IIF(T.[TypeID] = 101, X.[BuyingRevisionID],
                                                               X.[SellingRevisionID])
                        WHERE  X.[BookingRoomID] = R.[BookingRoomID]
                        ORDER BY X.[StayDate]) AS C
           OUTER APPLY (SELECT TOP (1) L.[Nights]
                        FROM  (SELECT K.[LineNo], K.[DaysBefore], K.[Nights]
                               FROM   [contract].[ContractCancellations] AS K
                               WHERE  K.[ContractID] = C.[ContractID]
                               AND    K.[Active] = 1
                               UNION ALL
                               SELECT V.[LineNo], V.[DaysBefore], V.[Nights]
                               FROM  (VALUES (1, 0, 3), (2, 3, 1)) AS V ([LineNo], [DaysBefore], [Nights])
                               WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractCancellations] AS Z
                                                  WHERE  Z.[ContractID] = C.[ContractID]
                                                  AND    Z.[Active] = 1)) AS L
                        WHERE  N.[DaysBefore] <= L.[DaysBefore] - IIF(L.[LineNo] = 1 OR L.[DaysBefore] = 0, 0, 1)
                        ORDER BY L.[DaysBefore], L.[LineNo]) AS G
           INNER JOIN [booking].[BookingRoomNights] AS B
                   ON  B.[BookingRoomID] = R.[BookingRoomID]
                   AND B.[StayDate] < DATEADD(DAY, COALESCE(@Nights, G.[Nights], 0), R.[ArrivalDate])
           CROSS APPLY (SELECT IIF(T.[TypeID] = 101, B.[BuyingAmount], B.[SellingAmount]) AS [Amount],
                               IIF(T.[TypeID] = 101, B.[BuyingCurrencyID], B.[SellingCurrencyID])
                                   AS [CurrencyID]) AS P
    WHERE  R.[BookingRoomID] = @BookingRoomID
    AND    R.[IsDirectPayment] = 0
    AND    P.[Amount] IS NOT NULL
    GROUP BY T.[TypeID], N.[DaysBefore], R.[ArrivalDate], P.[CurrencyID];
GO

/* Giriş kapalıysa 422. Kullanıcıda form yetkisi, API anahtarında anahtarın geçerliliği denetlenir; anahtarın operatörü
   @OperatorID'ye yazılır ve verilen rezervasyon o operatörün değilse 404 döner. */
CREATE OR ALTER PROCEDURE [booking].[RequireBookingAccess]
(
    @UserId     int,
    @ApiKeyID   int,
    @Level      int,
    @BookingID  int = NULL,
    @OperatorID int = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @OperatorID = NULL;

    IF @ApiKeyID IS NULL
        EXECUTE [system].[RequireGrant] @UserId, 10294, @Level;
    ELSE
    BEGIN
        SELECT @OperatorID = K.[OperatorID]
        FROM   [auth].[ApiKey] AS K
        WHERE  K.[ApiKeyID] = @ApiKeyID
        AND    K.[RevokedAt] IS NULL
        AND    (K.[ExpiresAt] IS NULL OR K.[ExpiresAt] > SYSUTCDATETIME());

        IF @OperatorID IS NULL
            EXECUTE [system].[RaiseError] 403, 0, N'The API key is not valid.';
    END;

    IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Bookings are still entered in the old system.';

    IF @BookingID IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM [booking].[Bookings] AS B
                       WHERE  B.[BookingID] = @BookingID
                       AND    B.[Active] = 1
                       AND   (@OperatorID IS NULL OR B.[OperatorID] = @OperatorID))
        EXECUTE [system].[RaiseError] 404, 0, N'The booking was not found.';
END
GO

/* Kontenjanı düşer (@Direction 1) ya da bırakır (-1). İç yordam; transaction içinde çağrılır.
   Çağıran şunu oluşturur ve doldurur:
     #AllotmentNights ([HotelID] int, [OperatorID] int, [StayDate] date, [ContractID] int, [RoomID] int, [Rooms] int)
   @IsDone 0: en az bir gece yer yok, stop sale var ya da satırı eksik; çağıran savepoint'ine dönmelidir.
   @Force 1: denetim yapılmaz, var olan satırlar artar (yetkili aşımı).
   Denetim UPDATE'in kendisindedir: satır önceki işlemin bitmesini bekler ve kesinleşmiş son değerle denetlenir.
   Satırlar her oturumda aynı sırayla (tablonun anahtarı) kilitlenir. */
CREATE OR ALTER PROCEDURE [booking].[MoveAllotments]
(
    @Direction smallint,
    @Force     bit = 0,
    @IsDone    bit = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Moved TABLE ([IsRequired] bit NOT NULL);

    CREATE TABLE #AllotmentCells
    (
        [HotelID]    int      NOT NULL,
        [OperatorID] int      NOT NULL,
        [StayDate]   date     NOT NULL,
        [ContractID] int      NOT NULL,
        [RoomID]     int      NOT NULL,
        [Rooms]      smallint NOT NULL,
        [IsRequired] bit      NOT NULL,   -- satan operatörün satırı; kontratın sahibiyse genel satır da
        [IsFreeSale] bit      NOT NULL,   -- kontenjan sayısı aranmaz
        PRIMARY KEY CLUSTERED ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID])
    );

    -- Satan operatörle aynı havuzdaki operatörler (107)
    SELECT DISTINCT N.[ContractID], N.[RoomID], N.[OperatorID], P.[OperatorID] AS [PoolMemberID]
    INTO   #AllotmentPools
    FROM  (SELECT DISTINCT X.[ContractID], X.[RoomID], X.[OperatorID] FROM #AllotmentNights AS X) AS N
           CROSS APPLY [contract].[AllotmentOperators](N.[ContractID]) AS S
           CROSS APPLY [contract].[AllotmentOperators](N.[ContractID]) AS P
    WHERE  S.[RoomID] = N.[RoomID]
    AND    S.[OperatorID] = N.[OperatorID]
    AND    P.[RoomID] = N.[RoomID]
    AND    P.[PoolOperatorID] = S.[PoolOperatorID]
    AND    P.[OperatorID] <> N.[OperatorID];

    INSERT INTO #AllotmentCells ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Rooms], [IsRequired],
                                 [IsFreeSale])
    SELECT N.[HotelID], O.[OperatorID], N.[StayDate], N.[ContractID], N.[RoomID], SUM(N.[Rooms]), MAX(O.[IsRequired]),
           MAX(C.[IsFreeSale])
    FROM   #AllotmentNights AS N
           INNER JOIN [contract].[Contracts] AS C
                   ON C.[ContractID] = N.[ContractID]
           CROSS APPLY (SELECT 0 AS [OperatorID], IIF(C.[OperatorID] = N.[OperatorID], 1, 0) AS [IsRequired]
                        UNION ALL
                        SELECT N.[OperatorID], 1
                        UNION ALL
                        SELECT P.[PoolMemberID], 0
                        FROM   #AllotmentPools AS P
                        WHERE  P.[ContractID] = N.[ContractID]
                        AND    P.[RoomID] = N.[RoomID]
                        AND    P.[OperatorID] = N.[OperatorID]) AS O
    GROUP BY N.[HotelID], O.[OperatorID], N.[StayDate], N.[ContractID], N.[RoomID];

    UPDATE A
    SET    [Sold] = IIF(@Direction > 0, A.[Sold] + C.[Rooms], IIF(A.[Sold] > C.[Rooms], A.[Sold] - C.[Rooms], 0))
    OUTPUT C.[IsRequired] INTO @Moved ([IsRequired])
    FROM   #AllotmentCells AS C
           INNER LOOP JOIN [contract].[Allotments] AS A
                   ON  A.[HotelID] = C.[HotelID]
                   AND A.[OperatorID] = C.[OperatorID]
                   AND A.[StayDate] = C.[StayDate]
                   AND A.[ContractID] = C.[ContractID]
                   AND A.[RoomID] = C.[RoomID]
    WHERE  @Direction < 0
    OR     @Force = 1
    OR     C.[IsRequired] = 0
    OR     (A.[IsStopped] = 0 AND (C.[IsFreeSale] = 1 OR A.[Sold] + C.[Rooms] <= A.[Allotment]))
    OPTION (FORCE ORDER, MAXDOP 1);

    SET @IsDone = IIF(@Direction < 0 OR @Force = 1
                      OR (SELECT COUNT(*) FROM @Moved AS M WHERE M.[IsRequired] = 1)
                         = (SELECT COUNT(*) FROM #AllotmentCells AS C WHERE C.[IsRequired] = 1), 1, 0);
END
GO

/* Gece denetimi ve geçişteki kontenjan sayımı. @From'dan (boşsa bugün) sonraki günlerde satırların Sold'u ile kesin ve
   opsiyon odaların sayısını karşılaştırır; farklı satırlar döner. Odanın kontratı gecede yazılı kontrattır.
   Oteli tek tek, satış kilidini alarak denetler; giriş açıkken de çalıştırılabilir. 15 saniye kilitlenemeyen otel
   atlanır ve sonda 409 döner; diğerleri işlenmiştir.
   ZAMAN AŞIMI: otel kilidi oturumundur. İstemci zaman aşımıyla keserse CATCH çalışmaz ve o otelde satış, bağlantı
   gerçekten kapanana ya da havuzda sıfırlanana kadar durur. Servis görevi uzun bir komut süresi (en az 1 saat) ve
   havuza dönmeyen kendi bağlantısını kullanmalı, hatada bağlantıyı kapatmalıdır. Ekrandan tek otel için çağrılır.
   @Apply 1: Sold'u rezervasyonlara eşitler ve gecelere düştükleri kontratı yazar. Geçişte son aktarımdan sonra, giriş
   açılmadan ÖNCE bir kez çalıştırılmalıdır; çalıştırılmazsa eskiden gelen odanın iptali kontenjanı bırakmaz. */
CREATE OR ALTER PROCEDURE [booking].[CompareAllotments]
(
    @HotelID int  = NULL,
    @From    date = NULL,
    @Apply   bit  = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @LastHotelID int = 0, @Resource nvarchar(255), @Result int, @No int, @LastNo int, @Rows int;
    DECLARE @Owner varchar(32) = IIF(@@TRANCOUNT = 0, 'Session', 'Transaction');
    DECLARE @IsLocked bit = 0, @Busy int = 0, @Message nvarchar(400);

    SET @From = ISNULL(@From, CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC'
                                             AT TIME ZONE 'Turkey Standard Time'));

    CREATE TABLE #AllotmentDiffs
    (
        [No] int IDENTITY(1, 1) NOT NULL PRIMARY KEY CLUSTERED,
        [HotelID] int NOT NULL, [OperatorID] int NOT NULL, [StayDate] date NOT NULL, [ContractID] int NOT NULL,
        [RoomID] int NOT NULL, [Allotment] smallint NULL, [Sold] smallint NULL, [Booked] smallint NOT NULL
    );
    CREATE TABLE #BookedNights
    (
        [BookingRoomID] int NOT NULL, [StayDate] date NOT NULL, [OperatorID] int NOT NULL, [RoomID] int NOT NULL,
        [ContractID] int NOT NULL, [IsKnown] bit NOT NULL, PRIMARY KEY CLUSTERED ([BookingRoomID], [StayDate])
    );
    CREATE TABLE #BookedPools
    (
        [ContractID] int NOT NULL, [RoomID] int NOT NULL, [OperatorID] int NOT NULL, [PoolMemberID] int NOT NULL,
        PRIMARY KEY CLUSTERED ([ContractID], [RoomID], [OperatorID], [PoolMemberID])
    );
    CREATE TABLE #Booked
    (
        [OperatorID] int NOT NULL, [StayDate] date NOT NULL, [ContractID] int NOT NULL, [RoomID] int NOT NULL,
        [Booked] int NOT NULL, PRIMARY KEY CLUSTERED ([OperatorID], [StayDate], [ContractID], [RoomID])
    );

    SELECT H.[HotelID]
    INTO   #Hotels
    FROM  (SELECT C.[HotelID] FROM [contract].[Contracts] AS C
           UNION
           SELECT R.[HotelID] FROM [booking].[BookingRooms] AS R WHERE R.[DepartureDate] > @From) AS H
    WHERE  H.[HotelID] = ISNULL(@HotelID, H.[HotelID]);
    CREATE UNIQUE CLUSTERED INDEX [IX_Hotels] ON #Hotels ([HotelID]);

    BEGIN TRY
        SET @LastHotelID = (SELECT MIN(H.[HotelID]) FROM #Hotels AS H);

        -- Otel sayısı kadar: her otel kendi kısa transaction'ında, satışları kısa süre durdurularak denetlenir.
        WHILE @LastHotelID IS NOT NULL
        BEGIN
            -- Kilit transaction'dan önce alınır: beklerken değişen kayıt, transaction'dan yeni sayılmasın (13535).
            SET @Resource = CONCAT(N'contract.hotel.', @LastHotelID);
            EXECUTE @Result = sys.sp_getapplock @Resource = @Resource, @LockMode = 'Exclusive', @LockOwner = @Owner,
                                                @LockTimeout = 15000;
            IF @Result < 0
                SET @Busy += 1;
            ELSE
            BEGIN
                SET @IsLocked = 1;
                SET @LastNo = ISNULL((SELECT MAX(D.[No]) FROM #AllotmentDiffs AS D), 0);
                TRUNCATE TABLE #BookedNights;
                TRUNCATE TABLE #BookedPools;
                TRUNCATE TABLE #Booked;

                BEGIN TRANSACTION;

                INSERT INTO #BookedNights ([BookingRoomID], [StayDate], [OperatorID], [RoomID], [ContractID],
                                           [IsKnown])
                SELECT N.[BookingRoomID], N.[StayDate], B.[OperatorID], R.[RoomID],
                       ISNULL(N.[AllotmentContractID], V.[ContractID]), IIF(N.[AllotmentContractID] IS NULL, 0, 1)
                FROM   [booking].[BookingRooms] AS R
                       INNER JOIN [booking].[Bookings] AS B
                               ON  B.[BookingID] = R.[BookingID]
                               AND B.[Active] = 1
                               AND B.[OperatorID] IS NOT NULL
                       INNER JOIN [booking].[BookingRoomNights] AS N
                               ON  N.[BookingRoomID] = R.[BookingRoomID]
                               AND N.[StayDate] >= @From
                       LEFT JOIN [contract].[ContractRevisions] AS V
                              ON V.[RevisionID] = N.[SellingRevisionID]
                WHERE  R.[HotelID] = @LastHotelID
                AND    R.[DepartureDate] > @From
                AND    R.[Active] = 1
                AND    R.[Status] IN (1, 5)
                AND    R.[RoomID] IS NOT NULL
                AND    ISNULL(N.[AllotmentContractID], V.[ContractID]) IS NOT NULL;

                INSERT INTO #BookedPools ([ContractID], [RoomID], [OperatorID], [PoolMemberID])
                SELECT DISTINCT C.[ContractID], S.[RoomID], S.[OperatorID], P.[OperatorID]
                FROM  (SELECT DISTINCT X.[ContractID] FROM #BookedNights AS X) AS C
                       CROSS APPLY [contract].[AllotmentOperators](C.[ContractID]) AS S
                       INNER JOIN [contract].[ContractRoomShares] AS P
                               ON  P.[ContractID] = C.[ContractID]
                               AND P.[RoomID] = S.[RoomID]
                               AND ISNULL(P.[PoolOperatorID], P.[OperatorID]) = S.[PoolOperatorID]
                               AND P.[OperatorID] <> S.[OperatorID]
                               AND P.[Active] = 1;

                INSERT INTO #Booked ([OperatorID], [StayDate], [ContractID], [RoomID], [Booked])
                SELECT O.[OperatorID], N.[StayDate], N.[ContractID], N.[RoomID], COUNT(*)
                FROM   #BookedNights AS N
                       CROSS APPLY (SELECT 0 AS [OperatorID]
                                    UNION ALL
                                    SELECT N.[OperatorID]
                                    UNION ALL
                                    SELECT P.[PoolMemberID]
                                    FROM   #BookedPools AS P
                                    WHERE  P.[ContractID] = N.[ContractID]
                                    AND    P.[RoomID] = N.[RoomID]
                                    AND    P.[OperatorID] = N.[OperatorID]) AS O
                GROUP BY O.[OperatorID], N.[StayDate], N.[ContractID], N.[RoomID];

                INSERT INTO #AllotmentDiffs ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID],
                                             [Allotment], [Sold], [Booked])
                SELECT @LastHotelID, ISNULL(A.[OperatorID], B.[OperatorID]), ISNULL(A.[StayDate], B.[StayDate]),
                       ISNULL(A.[ContractID], B.[ContractID]), ISNULL(A.[RoomID], B.[RoomID]), A.[Allotment],
                       A.[Sold], ISNULL(B.[Booked], 0)
                FROM  (SELECT X.[OperatorID], X.[StayDate], X.[ContractID], X.[RoomID], X.[Allotment], X.[Sold]
                       FROM   [contract].[Allotments] AS X
                       WHERE  X.[HotelID] = @LastHotelID
                       AND    X.[StayDate] >= @From) AS A
                       FULL JOIN #Booked AS B
                               ON  B.[OperatorID] = A.[OperatorID]
                               AND B.[StayDate] = A.[StayDate]
                               AND B.[ContractID] = A.[ContractID]
                               AND B.[RoomID] = A.[RoomID]
                WHERE  ISNULL(A.[Sold], -1) <> ISNULL(B.[Booked], 0);
                SET @No = ISNULL((SELECT MAX(D.[No]) FROM #AllotmentDiffs AS D), 0);

                -- 2.000 satırda bir: tek UPDATE'te 5.000 kilit tablo kilidine yükselir.
                WHILE @Apply = 1 AND @LastNo < @No
                BEGIN
                    UPDATE A
                    SET    [Sold] = D.[Booked]
                    FROM   #AllotmentDiffs AS D
                           INNER LOOP JOIN [contract].[Allotments] AS A
                                   ON  A.[HotelID] = D.[HotelID]
                                   AND A.[OperatorID] = D.[OperatorID]
                                   AND A.[StayDate] = D.[StayDate]
                                   AND A.[ContractID] = D.[ContractID]
                                   AND A.[RoomID] = D.[RoomID]
                    WHERE  D.[No] > @LastNo
                    AND    D.[No] <= @LastNo + 2000
                    OPTION (FORCE ORDER, MAXDOP 1);
                    SET @LastNo += 2000;
                END;

                -- Eskiden gelen gecelerin kontratı yazılır; yine 2.000 satırda bir.
                SET @Rows = IIF(@Apply = 1, 2000, 0);
                WHILE @Rows = 2000
                BEGIN
                    UPDATE TOP (2000) N
                    SET    [AllotmentContractID] = S.[ContractID]
                    FROM   #BookedNights AS S
                           INNER LOOP JOIN [booking].[BookingRoomNights] AS N
                                   ON  N.[BookingRoomID] = S.[BookingRoomID]
                                   AND N.[StayDate] = S.[StayDate]
                    WHERE  S.[IsKnown] = 0
                    AND    N.[AllotmentContractID] IS NULL
                    OPTION (FORCE ORDER, MAXDOP 1);
                    SET @Rows = @@ROWCOUNT;
                END;

                COMMIT TRANSACTION;

                IF @Owner = 'Session'
                    EXECUTE sys.sp_releaseapplock @Resource = @Resource, @LockOwner = 'Session';
                SET @IsLocked = 0;
            END;

            SET @LastHotelID = (SELECT MIN(H.[HotelID]) FROM #Hotels AS H WHERE H.[HotelID] > @LastHotelID);
        END;

        -- Allotment NULL: rezervasyon var, kontenjan satırı yok.
        SELECT D.[HotelID], D.[OperatorID], D.[StayDate], D.[ContractID], D.[RoomID], D.[Allotment], D.[Sold],
               D.[Booked], CONVERT(bit, @Apply) AS [IsFixed]
        FROM   #AllotmentDiffs AS D
        ORDER BY D.[HotelID], D.[StayDate], D.[ContractID], D.[RoomID], D.[OperatorID];

        IF @Busy > 0
        BEGIN
            SET @Message = CONCAT(@Busy, N' hotels were busy and could not be checked. Please run it again.');
            EXECUTE [system].[RaiseError] 409, 0, @Message;
        END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF @IsLocked = 1 AND @Owner = 'Session'
            EXECUTE sys.sp_releaseapplock @Resource = @Resource, @LockOwner = 'Session';
        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
            EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* Otellerin satış kilidi: #LockHotels ([HotelID] int) içindeki oteller, numara sırasıyla. Satışlar birbirini beklemez
   (Shared); aynı otelin kontratını kaydeden (093 LockContractHotel) ve [CompareAllotments] tek başına çalışır.
   Kontenjana dokunan her yordam bunu gecelerini okumadan ÖNCE çağırır: önce rezervasyon satırı, sonra otel kilidi, en
   son kontenjan satırları. İç yordam. */
CREATE OR ALTER PROCEDURE [booking].[LockBookingHotels]
(
    @LockTimeout int = 15000   -- otel başına, milisaniye
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HotelID int = (SELECT MIN(H.[HotelID]) FROM #LockHotels AS H), @Resource nvarchar(255), @Result int;

    WHILE @HotelID IS NOT NULL   -- kayıttaki otel sayısı kadar (çoğunlukla 1)
    BEGIN
        SET @Resource = CONCAT(N'contract.hotel.', @HotelID);
        EXECUTE @Result = sys.sp_getapplock @Resource = @Resource, @LockMode = 'Shared', @LockOwner = 'Transaction',
                                            @LockTimeout = @LockTimeout;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'A contract of the hotel is being saved. Please try again.';
        SET @HotelID = (SELECT MIN(H.[HotelID]) FROM #LockHotels AS H WHERE H.[HotelID] > @HotelID);
    END;
END
GO

/* Giriş gününün kuralları: operatörün satırı; kontratın sahibiyse genel satırla büyük olanı (112 ile aynı). Kesine
   dönen ve geri açılan odada kullanılır; release bugüne göre bakılır, çünkü oda otelden bugün istenir. İç fonksiyon. */
CREATE OR ALTER FUNCTION [booking].[ArrivalLimits]
(
    @HotelID     int,
    @OperatorID  int,
    @ContractID  int,
    @RoomID      int,
    @ArrivalDate date
)
RETURNS TABLE
AS
RETURN
    SELECT ISNULL(MAX(A.[MinStay]), 0) AS [MinStay], ISNULL(MAX(A.[ReleaseDays]), 0) AS [ReleaseDays]
    FROM   [contract].[Allotments] AS A
    WHERE  A.[HotelID] = @HotelID
    AND   (A.[OperatorID] = @OperatorID
           OR A.[OperatorID] = 0
              AND EXISTS (SELECT 1 FROM [contract].[Contracts] AS C
                          WHERE  C.[ContractID] = @ContractID
                          AND    C.[OperatorID] = @OperatorID))
    AND    A.[StayDate] = @ArrivalDate
    AND    A.[ContractID] = @ContractID
    AND    A.[RoomID] = @RoomID;
GO

/* #SaveRooms'un [NeedsPrice] = 1 satırlarını fiyatlar. İç yordam; [SaveBooking] transaction içinde çağırır.
   #SaveNights ve #SaveActions'ı doldurur, #SaveRooms'un [State], [HasPrice], [RevisionID] ve kişi sayılarını yazar.
   [State] 112'nin numarasıdır (0 satılabilir); 1: hiç kontrat yok ya da kişi sayısı uymuyor.
   Kontrat verilmemişse satılabilir olanların en ucuzu, hiçbiri satılamıyorsa fiyatı olanların en ucuzu seçilir. */
CREATE OR ALTER PROCEDURE [booking].[PriceBookingRooms]
(
    @OperatorID int,
    @CountryID  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowNo int, @HotelID int, @RoomID int, @BoardID int, @SoldDate date, @ArrivalDate date, @Nights smallint;
    DECLARE @Rooms smallint, @Adult smallint, @AdultAges varchar(100), @ChildAges varchar(100), @ContractID int;
    DECLARE @IsHoneymoon tinyint, @IsCompanyCard tinyint, @IsExpedient tinyint, @IsSpecialPrice tinyint, @OfferID int;

    CREATE TABLE #StayOffers
    (
        [OfferID] int NOT NULL PRIMARY KEY, [ContractID] int NOT NULL, [RevisionID] int NOT NULL,
        [BuyingContractID] int NULL, [BuyingRevisionID] int NULL, [RoomID] int NOT NULL, [BoardID] int NOT NULL,
        [CurrencyID] int NOT NULL, [ContractPaxID] int NULL, [BuyingPaxID] int NULL,
        [Adult] smallint NOT NULL DEFAULT ((0)), [Child] smallint NOT NULL DEFAULT ((0)),
        [Infant] smallint NOT NULL DEFAULT ((0)), [SellingTotal] numeric(15, 3) NULL,
        [BuyingTotal] numeric(15, 3) NULL, [FreeRooms] int NOT NULL DEFAULT ((0)),
        [State] tinyint NOT NULL DEFAULT ((0)), [NextContractID] int NULL, [NextRevisionID] int NULL,
        [NextDate] date NULL, [NextBoardID] int NULL, [NextPaxID] int NULL, [NextBuyingContractID] int NULL,
        [NextBuyingRevisionID] int NULL, [NextBuyingPaxID] int NULL
    );
    CREATE TABLE #StayNights
    (
        [StayID] int NOT NULL, [StayDate] date NOT NULL, [BaseRate] numeric(15, 3) NULL,
        [AdultRate] numeric(15, 3) NULL, [ChildRate] numeric(15, 3) NULL, [FinalRate] numeric(15, 3) NULL
    );
    CREATE TABLE #StayActions
    (
        [StayID] int NOT NULL, [StepNo] bigint NOT NULL, [ActionID] int NOT NULL, [CategoryID] int NOT NULL,
        [AmountTypeID] int NOT NULL, [AffectingID] int NOT NULL, [Calculation] tinyint NOT NULL,
        [Amount] numeric(15, 3) NOT NULL, [ChildAmount] numeric(15, 3) NOT NULL, [Nights] int NOT NULL,
        [DateFrom] date NULL, [DateTo] date NULL
    );

    SET @RowNo = (SELECT MIN(R.[RowNo]) FROM #SaveRooms AS R WHERE R.[NeedsPrice] = 1);

    WHILE @RowNo IS NOT NULL   -- fiyatı değişen oda sayısı kadar (çoğunlukla 1); 112 bir odayı fiyatlar
    BEGIN
        SELECT @HotelID = R.[HotelID], @RoomID = R.[RoomID], @BoardID = R.[BoardID], @SoldDate = R.[SoldDate],
               @ArrivalDate = R.[ArrivalDate], @Nights = DATEDIFF(DAY, R.[ArrivalDate], R.[DepartureDate]),
               @Adult = R.[Adult], @AdultAges = R.[AdultAges], @ChildAges = R.[ChildAges],
               @ContractID = R.[ContractID], @IsHoneymoon = R.[IsHoneymoon], @IsCompanyCard = R.[IsCompanyCard],
               @IsExpedient = R.[IsExpedient], @IsSpecialPrice = R.[IsSpecialPrice], @OfferID = NULL
        FROM   #SaveRooms AS R
        WHERE  R.[RowNo] = @RowNo;

        -- Bu kayıtta aynı odadan kaç tane isteniyor: ucuz kontratta hepsine yer yoksa seçilmesin.
        SELECT @Rooms = COUNT(*)
        FROM   #SaveRooms AS R
        WHERE  R.[NeedsPrice] = 1
        AND    R.[HotelID] = @HotelID
        AND    R.[RoomID] = @RoomID
        AND    R.[ArrivalDate] < DATEADD(DAY, @Nights, @ArrivalDate)
        AND    R.[DepartureDate] > @ArrivalDate;

        DELETE FROM #StayOffers;
        DELETE FROM #StayNights;
        DELETE FROM #StayActions;

        EXECUTE [contract].[FillStayOffers] @OperatorID = @OperatorID, @HotelID = @HotelID, @RoomID = @RoomID,
            @BoardID = @BoardID, @CountryID = @CountryID, @SoldDate = @SoldDate, @ArrivalDate = @ArrivalDate,
            @Nights = @Nights, @Rooms = @Rooms, @Adult = @Adult, @AdultAges = @AdultAges, @ChildAges = @ChildAges,
            @IsHoneymoon = @IsHoneymoon, @IsCompanyCard = @IsCompanyCard, @IsExpedient = @IsExpedient,
            @IsDetailed = 1;

        -- Farklı dövizdeki kontratlar TL karşılığıyla sıralanır.
        SELECT TOP (1) @OfferID = O.[OfferID]
        FROM   #StayOffers AS O
               OUTER APPLY [system].[ExchangeRateOn](@SoldDate, O.[CurrencyID]) AS E
        WHERE  @ContractID IS NULL
        OR     O.[ContractID] = @ContractID
        ORDER BY CASE WHEN O.[State] = 0 THEN 0 WHEN O.[State] BETWEEN 4 AND 8 THEN 1 WHEN O.[State] = 3 THEN 2
                      ELSE 3 END,
                 IIF(O.[SellingTotal] IS NULL, 1, 0), O.[SellingTotal] * ISNULL(E.[Buying], 1), O.[ContractID],
                 O.[OfferID];

        UPDATE R
        SET    [State] = ISNULL(O.[State], 1),
               [HasPrice] = IIF(R.[IsSpecialPrice] = 1 OR O.[State] = 0 OR O.[State] BETWEEN 3 AND 8, 1, 0),
               [RevisionID] = O.[RevisionID],
               [BoardID] = ISNULL(R.[BoardID], O.[BoardID]),
               [Adult] = IIF(O.[Adult] + O.[Child] + O.[Infant] > 0, O.[Adult], R.[Adult]),
               [Child] = IIF(O.[Adult] + O.[Child] + O.[Infant] > 0, O.[Child], R.[Child]),
               [Infant] = IIF(O.[Adult] + O.[Child] + O.[Infant] > 0, O.[Infant], R.[Infant])
        FROM   #SaveRooms AS R
               LEFT JOIN #StayOffers AS O
                      ON O.[OfferID] = @OfferID
        WHERE  R.[RowNo] = @RowNo;

        INSERT INTO #SaveNights ([RowNo], [StayDate], [ContractID], [BuyingRevisionID], [BuyingCurrencyID],
                                 [BuyingAmount], [SellingRevisionID], [SellingCurrencyID], [SellingAmount])
        SELECT @RowNo, D.[StayDate], IIF(N.[IsNext] = 1, O.[NextContractID], O.[ContractID]),
               V.[RevisionID], C.[CurrencyID], IIF(R.[HasPrice] = 1, B.[FinalRate], NULL),
               IIF(N.[IsNext] = 1, O.[NextRevisionID], O.[RevisionID]), O.[CurrencyID],
               IIF(R.[HasPrice] = 1, S.[FinalRate], NULL)
        FROM   #SaveRooms AS R
               CROSS APPLY (SELECT TOP (@Nights) DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1,
                                                         @ArrivalDate) AS [StayDate]
                            FROM   sys.all_columns) AS D
               LEFT JOIN #StayOffers AS O
                      ON O.[OfferID] = @OfferID
               CROSS APPLY (SELECT IIF(D.[StayDate] >= O.[NextDate], 1, 0) AS [IsNext]) AS N
               CROSS APPLY (SELECT IIF(N.[IsNext] = 1, O.[NextBuyingRevisionID], O.[BuyingRevisionID])
                                       AS [RevisionID]) AS V
               LEFT JOIN [contract].[ContractRevisions] AS X
                      ON X.[RevisionID] = V.[RevisionID]
               LEFT JOIN [contract].[Contracts] AS C
                      ON C.[ContractID] = X.[ContractID]
               LEFT JOIN #StayNights AS S
                      ON  S.[StayID] = @OfferID * 2 - 1
                      AND S.[StayDate] = D.[StayDate]
               LEFT JOIN #StayNights AS B
                      ON  B.[StayID] = @OfferID * 2
                      AND B.[StayDate] = D.[StayDate]
        WHERE  R.[RowNo] = @RowNo;

        IF @IsSpecialPrice = 1   -- elle fiyat: kuruş farkı son geceye
            UPDATE N
            SET    [SellingCurrencyID] = R.[SellingCurrencyID],
                   [SellingAmount] = IIF(N.[StayDate] = DATEADD(DAY, -1, R.[DepartureDate]),
                                         R.[SellingPrice] - S.[Selling] * (@Nights - 1), S.[Selling]),
                   [BuyingCurrencyID] = IIF(R.[BuyingPrice] IS NULL, N.[BuyingCurrencyID], R.[BuyingCurrencyID]),
                   [BuyingAmount] = CASE WHEN R.[BuyingPrice] IS NULL THEN N.[BuyingAmount]
                                         WHEN N.[StayDate] = DATEADD(DAY, -1, R.[DepartureDate])
                                             THEN R.[BuyingPrice] - S.[Buying] * (@Nights - 1)
                                         ELSE S.[Buying] END
            FROM   #SaveNights AS N
                   INNER JOIN #SaveRooms AS R
                           ON R.[RowNo] = N.[RowNo]
                   CROSS APPLY (SELECT ROUND(R.[SellingPrice] / @Nights, 2, 1) AS [Selling],
                                       ROUND(R.[BuyingPrice] / @Nights, 2, 1) AS [Buying]) AS S
            WHERE  N.[RowNo] = @RowNo;

        INSERT INTO #SaveActions ([RowNo], [TypeID], [ActionID], [StepNo], [CategoryID], [AmountTypeID],
                                  [AffectingID], [Calculation], [Amount], [ChildAmount], [Nights], [DateFrom],
                                  [DateTo])
        SELECT @RowNo, IIF(A.[StayID] % 2 = 1, 201, 101), A.[ActionID], A.[StepNo], A.[CategoryID], A.[AmountTypeID],
               A.[AffectingID], A.[Calculation], A.[Amount], A.[ChildAmount], A.[Nights], A.[DateFrom], A.[DateTo]
        FROM   #StayActions AS A
               INNER JOIN #SaveRooms AS R
                       ON  R.[RowNo] = @RowNo
                       AND R.[HasPrice] = 1
        WHERE  A.[StayID] = @OfferID * 2
        OR    (A.[StayID] = @OfferID * 2 - 1 AND @IsSpecialPrice = 0);

        SET @RowNo = (SELECT MIN(R.[RowNo]) FROM #SaveRooms AS R WHERE R.[NeedsPrice] = 1 AND R.[RowNo] > @RowNo);
    END;
END
GO

/* Yeni kayıt (@BookingID NULL) ya da değişiklik. @Document camelCase JSON'dur; verilmeyen ya da null alan değişmez.
   marketID, countryID, companyID ve invoicingID'de 0 alanı boşaltır, specialID'de 0 normale (15140) döndürür.
     requestID (yalnızca yeni kayıtta: istemcinin ürettiği GUID; yinelemede aynısı),
     operatorID, companyID, agentID, voucher, soldDate, marketID, countryID, serviceID, channelID,
     status (1 kesin, 2 istek, 4 test, 5 opsiyon), optionUntil (UTC), reasonID, notes, overrideReason
     guests  [guestNo, guestType, titleID, nationalityID, firstName, lastName, birthDate, age, passport, email, phone]
     rooms   [bookingRoomID, hotelID, roomID, boardID, contractID, soldDate, arrivalDate, departureDate,
              guestNos [1, 2] ya da adult + adultAges '35,40' + childAges '7', isHoneymoon, isCompanyCard, isExpedient,
              isDirectPayment, specialID, invoicingID, sellingAmount + sellingCurrencyID (elle fiyat), buyingAmount +
              buyingCurrencyID, operatorAmount + operatorCurrencyID, recalculate (1: kontrat fiyatına dön)]
     flights [bookingFlightID, direction, flightDate, flightCode, portFrom, portTo, takeOff, landing, isNextDay,
              guestNos (verilmezse bütün misafirler)]
   guests ve flights verilirse TAM listedir: listede olmayan silinir. rooms yalnızca verilen odaları ekler ya da
   değiştirir; oda [CancelBooking] ile iptal edilir. Kapağın durumu iptal edilmemiş bütün odalara yazılır.
   API anahtarıyla: elle fiyat, kontrat seçimi, aşım, otele ödeme, şirket kartı ve expedient verilemez; satış günü
   bugündür. Sonuçta alış tutarı dönmez.
   Sonuçlar: 1) BookingID, Status, RowVersion, IsExisting, IsRepeated   2) odalar: durum, tutarlar, uyarılar.
   @IsQuiet 1: sonuç dönmez (başka yordamdan çağrı); numara @BookingID'dedir. */
CREATE OR ALTER PROCEDURE [booking].[SaveBooking]
(
    @BookingID    int           = NULL OUTPUT,
    @RowVersion   bigint        = NULL,
    @Document     nvarchar(max),
    @UserId       int,
    @UserTerminal varchar(60),
    @ApiKeyID     int           = NULL,
    @IsQuiet      bit           = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @IsNew bit = IIF(@BookingID IS NULL, 1, 0);
    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Level int = IIF(@BookingID IS NULL, 10443, 10442);
    DECLARE @ApiOperatorID int, @Resource nvarchar(255), @Result int, @HotelID int, @IsDone bit = 1;
    DECLARE @RequestText nvarchar(100), @RequestID uniqueidentifier, @IsRepeated bit = 0;
    DECLARE @IsExisting bit = 0, @IsStrict bit, @IsForced bit = 0, @ReadyTo date, @Message nvarchar(400);
    DECLARE @OperatorID int, @CompanyID int, @AgentID int, @Voucher varchar(40), @SoldDate date, @MarketID int;
    DECLARE @CountryID int, @ServiceID int, @ChannelID int, @Status tinyint, @OptionUntil datetime2(0);
    DECLARE @ReasonID int, @Notes nvarchar(400), @OverrideReason nvarchar(400);
    DECLARE @OldOperatorID int, @OldCompanyID int, @OldVoucher varchar(40), @OldSoldDate date, @OldStatus tinyint;
    DECLARE @OldVersion bigint, @OldHeader nvarchar(1000), @NewHeader nvarchar(1000);
    DECLARE @HasGuests bit, @HasFlights bit, @ArrivalDate date, @DepartureDate date;
    DECLARE @VATRate decimal(5, 2), @StayTaxRate decimal(5, 2);

    CREATE TABLE #SaveGuests
    (
        [GuestNo] smallint NOT NULL PRIMARY KEY, [BookingGuestID] int NULL, [GuestType] tinyint NOT NULL,
        [TitleID] int NOT NULL, [NationalityID] int NULL, [FirstName] nvarchar(40) NOT NULL,
        [LastName] nvarchar(120) NOT NULL, [BirthDate] date NULL, [Age] smallint NULL,
        [Passport] varchar(20) NOT NULL, [Email] varchar(80) NOT NULL, [Phone] varchar(20) NOT NULL
    );
    CREATE TABLE #SaveRooms
    (
        [RowNo] int NOT NULL PRIMARY KEY, [BookingRoomID] int NULL, [IsNew] bit NOT NULL, [IsListed] bit NOT NULL,
        [HotelID] int NULL, [RoomID] int NULL, [BoardID] int NULL, [ContractID] int NULL, [RevisionID] int NULL,
        [SoldDate] date NULL, [ArrivalDate] date NULL, [DepartureDate] date NULL, [GuestNos] nvarchar(max) NULL,
        [Adult] smallint NULL, [Child] smallint NOT NULL DEFAULT ((0)), [Infant] smallint NOT NULL DEFAULT ((0)),
        [AdultAges] varchar(100) NULL, [ChildAges] varchar(100) NULL, [IsHoneymoon] tinyint NOT NULL,
        [IsCompanyCard] tinyint NOT NULL, [IsExpedient] tinyint NOT NULL, [IsDirectPayment] tinyint NOT NULL,
        [IsSpecialPrice] tinyint NOT NULL, [SpecialID] int NOT NULL, [InvoicingID] int NULL,
        [SellingPrice] decimal(15, 2) NULL, [SellingCurrencyID] int NULL, [BuyingPrice] decimal(15, 2) NULL,
        [BuyingCurrencyID] int NULL, [OperatorPrice] decimal(15, 2) NULL, [OperatorCurrencyID] int NULL,
        [Recalculate] bit NOT NULL DEFAULT ((0)), [OldStatus] tinyint NULL, [Status] tinyint NULL,
        [IsSameStay] bit NOT NULL DEFAULT ((0)), [NeedsPrice] bit NOT NULL DEFAULT ((0)),
        [HasPrice] bit NOT NULL DEFAULT ((1)), [State] tinyint NOT NULL DEFAULT ((0)),
        [OldDetails] nvarchar(900) NULL, [Guests] int NULL
    );
    CREATE TABLE #SaveRoomGuests ([RowNo] int NOT NULL, [GuestNo] smallint NOT NULL, PRIMARY KEY ([RowNo], [GuestNo]));
    CREATE TABLE #SaveNights
    (
        [RowNo] int NOT NULL, [StayDate] date NOT NULL, [ContractID] int NULL, [BuyingRevisionID] int NULL,
        [BuyingCurrencyID] int NULL, [BuyingAmount] decimal(15, 2) NULL, [SellingRevisionID] int NULL,
        [SellingCurrencyID] int NULL, [SellingAmount] decimal(15, 2) NULL, PRIMARY KEY ([RowNo], [StayDate])
    );
    CREATE TABLE #SaveActions
    (
        [RowNo] int NOT NULL, [TypeID] smallint NOT NULL, [ActionID] int NOT NULL, [StepNo] smallint NOT NULL,
        [CategoryID] int NOT NULL, [AmountTypeID] int NOT NULL, [AffectingID] int NOT NULL,
        [Calculation] tinyint NOT NULL, [Amount] decimal(15, 3) NOT NULL, [ChildAmount] decimal(15, 3) NOT NULL,
        [Nights] smallint NOT NULL, [DateFrom] date NULL, [DateTo] date NULL
    );
    CREATE TABLE #SaveFlights
    (
        [RowNo] int NOT NULL PRIMARY KEY, [BookingFlightID] int NULL, [IsNew] bit NOT NULL, [Direction] tinyint NULL,
        [FlightDate] date NULL, [FlightCode] varchar(12) NOT NULL, [PortFrom] varchar(4) NOT NULL,
        [PortTo] varchar(4) NOT NULL, [TakeOff] time(0) NULL, [Landing] time(0) NULL, [IsNextDay] tinyint NOT NULL,
        [GuestNos] nvarchar(max) NULL
    );
    CREATE TABLE #SaveAmounts
    (
        [RowNo] int NOT NULL, [TypeID] smallint NOT NULL, [LineNo] smallint NOT NULL, [CurrencyID] int NOT NULL,
        [Amount] decimal(17, 4) NOT NULL, PRIMARY KEY ([RowNo], [TypeID], [LineNo])
    );
    CREATE TABLE #AllotmentNights
    (
        [HotelID] int NOT NULL, [OperatorID] int NOT NULL, [StayDate] date NOT NULL, [ContractID] int NOT NULL,
        [RoomID] int NOT NULL, [Rooms] int NOT NULL
    );
    CREATE TABLE #LockHotels ([HotelID] int NOT NULL PRIMARY KEY);

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, @ApiKeyID, @Level, @BookingID, @ApiOperatorID OUTPUT;

        IF ISNULL(ISJSON(@Document), 0) = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The booking document is not a valid JSON.';

        SET @HasGuests = IIF(JSON_QUERY(@Document, '$.guests') IS NULL, 0, 1);
        SET @HasFlights = IIF(JSON_QUERY(@Document, '$.flights') IS NULL, 0, 1);

        /* ---------- Kapak ---------- */
        SELECT @OperatorID = J.[OperatorID], @CompanyID = J.[CompanyID], @AgentID = J.[AgentID],
               @Voucher = TRIM(J.[Voucher]), @SoldDate = J.[SoldDate], @MarketID = J.[MarketID],
               @CountryID = J.[CountryID], @ServiceID = J.[ServiceID], @ChannelID = J.[ChannelID],
               @Status = J.[Status], @OptionUntil = J.[OptionUntil], @ReasonID = J.[ReasonID],
               @Notes = ISNULL(TRIM(J.[Notes]), N''), @OverrideReason = ISNULL(TRIM(J.[OverrideReason]), N''),
               @RequestText = IIF(@IsNew = 1, J.[RequestID], NULL)
        FROM   OPENJSON(@Document)
               WITH ([OperatorID] int '$.operatorID', [CompanyID] int '$.companyID', [AgentID] int '$.agentID',
                     [Voucher] varchar(40) '$.voucher', [SoldDate] date '$.soldDate', [MarketID] int '$.marketID',
                     [CountryID] int '$.countryID', [ServiceID] int '$.serviceID', [ChannelID] int '$.channelID',
                     [Status] tinyint '$.status', [OptionUntil] datetime2(0) '$.optionUntil',
                     [ReasonID] int '$.reasonID', [Notes] nvarchar(400) '$.notes',
                     [OverrideReason] nvarchar(400) '$.overrideReason', [RequestID] nvarchar(100) '$.requestID') AS J;

        SET @RequestID = TRY_CONVERT(uniqueidentifier, @RequestText);
        IF @RequestText IS NOT NULL AND @RequestID IS NULL
            EXECUTE [system].[RaiseError] 400, 0, N'The request number is not valid.';

        IF @ApiKeyID IS NOT NULL
        BEGIN
            IF ISNULL(@OperatorID, @ApiOperatorID) <> @ApiOperatorID OR @CompanyID IS NOT NULL
                EXECUTE [system].[RaiseError] 403, 0, N'The API key belongs to another operator.';
            IF @OverrideReason <> N''
               OR EXISTS (SELECT 1
                          FROM   OPENJSON(@Document, '$.rooms')
                                 WITH ([SellingAmount] decimal(15, 2) '$.sellingAmount',
                                       [BuyingAmount] decimal(15, 2) '$.buyingAmount', [ContractID] int '$.contractID',
                                       [IsDirectPayment] tinyint '$.isDirectPayment',
                                       [IsCompanyCard] tinyint '$.isCompanyCard',
                                       [IsExpedient] tinyint '$.isExpedient') AS J
                          WHERE  COALESCE(J.[SellingAmount], J.[BuyingAmount], J.[ContractID],
                                          NULLIF(J.[IsDirectPayment], 0), NULLIF(J.[IsCompanyCard], 0),
                                          NULLIF(J.[IsExpedient], 0)) IS NOT NULL)
                EXECUTE [system].[RaiseError] 400, 0, N'The document has a field that API keys cannot set.';

            SET @OperatorID = @ApiOperatorID;
            SET @ChannelID = 10020;
            SET @SoldDate = IIF(@IsNew = 1, @Today, NULL);
            SET @ReasonID = ISNULL(@ReasonID, 14956);   -- Tour Operator
        END;

        BEGIN TRANSACTION;

        IF @IsNew = 0
        BEGIN
            -- Kapak satırı kilitlenir; aynı rezervasyonun bütün işlemleri burada sıraya girer.
            SELECT @OldOperatorID = B.[OperatorID], @OldCompanyID = B.[CompanyID], @OldVoucher = B.[Voucher],
                   @OldSoldDate = B.[SoldDate], @OldStatus = B.[Status], @OldVersion = CONVERT(bigint, B.[Version]),
                   @ServiceID = ISNULL(@ServiceID, B.[ServiceID]), @AgentID = ISNULL(@AgentID, B.[AgentID]),
                   @Voucher = ISNULL(@Voucher, B.[Voucher]), @SoldDate = ISNULL(@SoldDate, B.[SoldDate]),
                   @MarketID = ISNULL(@MarketID, B.[MarketID]), @CountryID = ISNULL(@CountryID, B.[CountryID]),
                   @ChannelID = B.[ChannelID], @Status = ISNULL(@Status, B.[Status]),
                   @OptionUntil = ISNULL(@OptionUntil, B.[OptionUntil]),
                   @OperatorID = ISNULL(@OperatorID, B.[OperatorID]), @CompanyID = ISNULL(@CompanyID, B.[CompanyID]),
                   @OldHeader = (SELECT B.[OperatorID] AS [operatorID], B.[CompanyID] AS [companyID],
                                        B.[AgentID] AS [agentID], B.[Voucher] AS [voucher], B.[SoldDate] AS [soldDate],
                                        B.[MarketID] AS [marketID], B.[CountryID] AS [countryID],
                                        B.[ServiceID] AS [serviceID]
                                 FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
            FROM   [booking].[Bookings] AS B WITH (UPDLOCK, ROWLOCK)
            WHERE  B.[BookingID] = @BookingID;

            IF @RowVersion IS NULL OR @RowVersion <> @OldVersion
                EXECUTE [system].[RaiseError] 409, 0, N'The booking was changed by another user. Please refresh it.';
            IF @OldStatus = 3
                EXECUTE [system].[RaiseError] 422, 0, N'The booking is cancelled. Reopen it first.';
        END;

        /* ---------- İsteğin tekrarı: diğer kurallardan önce bakılır, ilk kayıt onlardan geçmiştir ---------- */
        IF @RequestID IS NOT NULL
        BEGIN
            SET @Resource = CONCAT(N'booking.request.', @RequestID);
            EXECUTE @Result = sys.sp_getapplock @Resource = @Resource, @LockMode = 'Exclusive',
                                                @LockOwner = 'Transaction', @LockTimeout = 15000;
            IF @Result < 0
                EXECUTE [system].[RaiseError] 409, 0, N'The same booking is being saved. Please try again.';

            SELECT @IsExisting = 1, @IsRepeated = 1, @BookingID = B.[BookingID], @OldOperatorID = B.[OperatorID]
            FROM   [booking].[Bookings] AS B
            WHERE  B.[RequestID] = @RequestID;

            IF @IsRepeated = 1 AND @ApiKeyID IS NOT NULL AND ISNULL(@OldOperatorID, 0) <> @ApiOperatorID
                EXECUTE [system].[RaiseError] 409, 0, N'The request number has already been used.';
        END;

        -- 0 alanı boşaltır; verilmeyen alan yukarıda kayıttaki değerini aldı.
        SELECT @OperatorID = NULLIF(@OperatorID, 0), @CompanyID = NULLIF(@CompanyID, 0),
               @MarketID = NULLIF(@MarketID, 0), @CountryID = NULLIF(@CountryID, 0);

        SET @ServiceID = ISNULL(@ServiceID, 0);
        SET @OperatorID = IIF(@ServiceID = 100546, NULL, @OperatorID);
        SET @AgentID = ISNULL(@AgentID, 0);
        SET @Voucher = ISNULL(@Voucher, '');
        SET @SoldDate = ISNULL(@SoldDate, @Today);
        SET @ChannelID = ISNULL(@ChannelID, 10018);
        SET @Status = ISNULL(@Status, 1);
        SET @OptionUntil = IIF(@Status = 5, @OptionUntil, NULL);
        SET @IsStrict = IIF(@IsNew = 0 OR @ChannelID = 10018, 1, 0);

        SET @Message = CASE
            WHEN @IsRepeated = 1 THEN NULL
            WHEN @ServiceID = 0 THEN N'The service type is required.'
            WHEN @ServiceID = 100546 AND @CompanyID IS NULL
                THEN N'The transfer company is required for this service type.'
            WHEN @ServiceID <> 100546 AND @CompanyID IS NOT NULL AND @OldCompanyID IS NULL
                THEN N'A transfer company can be given only for transfer bookings.'
            WHEN @ServiceID <> 100546 AND @OperatorID IS NULL THEN N'The operator is required.'
            WHEN @Status NOT IN (1, 2, 4, 5) THEN N'The booking status is not valid.'
            WHEN @Status = 5 AND @OptionUntil IS NULL THEN N'The option needs an expiry time.'
            WHEN @Status = 5 AND @OptionUntil <= @Now AND (@IsNew = 1 OR @OldStatus <> 5)
                THEN N'The option expiry time has passed.'
            WHEN @SoldDate > @Today THEN N'The sales date cannot be in the future.' END;
        IF @Message IS NOT NULL
            EXECUTE [system].[RaiseError] 400, 0, @Message;

        SET @CompanyID = IIF(@ServiceID = 100546, @CompanyID, NULL);

        /* ---------- Voucher tekrarı ---------- */
        IF @IsRepeated = 0 AND @Voucher <> ''
                          AND (@IsNew = 1 OR @Voucher <> @OldVoucher
                               OR ISNULL(@OperatorID, 0) <> ISNULL(@OldOperatorID, 0)
                               OR ISNULL(@CompanyID, 0) <> ISNULL(@OldCompanyID, 0))
        BEGIN
            SET @Resource = CONCAT(N'booking.voucher.', @OperatorID, N'.', @CompanyID, N'.', UPPER(@Voucher));
            EXECUTE @Result = sys.sp_getapplock @Resource = @Resource, @LockMode = 'Exclusive',
                                                @LockOwner = 'Transaction', @LockTimeout = 15000;
            IF @Result < 0
                EXECUTE [system].[RaiseError] 409, 0, N'The same voucher is being saved. Please try again.';

            SELECT TOP (1) @IsExisting = 1, @Result = B.[BookingID]
            FROM   [booking].[Bookings] AS B
            WHERE  B.[Voucher] = @Voucher
            AND    B.[Active] = 1
            AND    B.[Status] <> 3
            AND   (B.[OperatorID] = @OperatorID OR B.[CompanyID] = @CompanyID)
            AND   (@BookingID IS NULL OR B.[BookingID] <> @BookingID)
            ORDER BY B.[BookingID];

            IF @IsExisting = 1 AND @IsNew = 0
                EXECUTE [system].[RaiseError] 409, 0, N'Another booking of the operator has the same voucher.';
            IF @IsExisting = 1
                SET @BookingID = @Result;
        END;

        IF @IsExisting = 0
        BEGIN
            /* ---------- Misafirler ---------- */
            IF @HasGuests = 1
            BEGIN
                IF EXISTS (SELECT 1
                           FROM   OPENJSON(@Document, '$.guests') AS J
                           GROUP BY ISNULL(TRY_CONVERT(int, JSON_VALUE(J.[value], '$.guestNo')), J.[key] + 1)
                           HAVING COUNT(*) > 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'Two guests have the same number.';

                INSERT INTO #SaveGuests ([GuestNo], [BookingGuestID], [GuestType], [TitleID], [NationalityID],
                                         [FirstName], [LastName], [BirthDate], [Age], [Passport], [Email], [Phone])
                SELECT N.[GuestNo], O.[BookingGuestID], T.[GuestType],
                       ISNULL(G.[TitleID], CHOOSE(T.[GuestType], 13078, 13080, 13081)), G.[NationalityID],
                       ISNULL(TRIM(G.[FirstName]), N''), ISNULL(TRIM(G.[LastName]), N''), G.[BirthDate], G.[Age],
                       ISNULL(TRIM(G.[Passport]), ''), ISNULL(TRIM(G.[Email]), ''), ISNULL(TRIM(G.[Phone]), '')
                FROM   OPENJSON(@Document, '$.guests') AS J
                       CROSS APPLY OPENJSON(J.[value])
                                   WITH ([GuestNo] smallint '$.guestNo', [GuestType] tinyint '$.guestType',
                                         [TitleID] int '$.titleID', [NationalityID] int '$.nationalityID',
                                         [FirstName] nvarchar(40) '$.firstName', [LastName] nvarchar(120) '$.lastName',
                                         [BirthDate] date '$.birthDate', [Age] smallint '$.age',
                                         [Passport] varchar(20) '$.passport', [Email] varchar(80) '$.email',
                                         [Phone] varchar(20) '$.phone') AS G
                       CROSS APPLY (SELECT ISNULL(G.[GuestNo], J.[key] + 1) AS [GuestNo]) AS N
                       CROSS APPLY [booking].[StayAge](G.[BirthDate], G.[Age], @SoldDate) AS A
                       CROSS APPLY (SELECT ISNULL(G.[GuestType], CASE WHEN A.[Age] < 2 THEN 3 WHEN A.[Age] < 18 THEN 2
                                                                      ELSE 1 END) AS [GuestType]) AS T
                       LEFT JOIN [booking].[BookingGuests] AS O
                              ON  O.[BookingID] = @BookingID
                              AND O.[GuestNo] = N.[GuestNo]
                              AND O.[Active] = 1;
            END
            ELSE IF @IsNew = 0
                INSERT INTO #SaveGuests ([GuestNo], [BookingGuestID], [GuestType], [TitleID], [NationalityID],
                                         [FirstName], [LastName], [BirthDate], [Age], [Passport], [Email], [Phone])
                SELECT G.[GuestNo], G.[BookingGuestID], G.[GuestType], G.[TitleID], G.[NationalityID], G.[FirstName],
                       G.[LastName], G.[BirthDate], G.[Age], G.[Passport], G.[Email], G.[Phone]
                FROM   [booking].[BookingGuests] AS G
                WHERE  G.[BookingID] = @BookingID
                AND    G.[Active] = 1;

            /* ---------- Odalar: önce iptal edilmemiş mevcut odalar, sonra belgedekiler ---------- */
            INSERT INTO #SaveRooms ([RowNo], [BookingRoomID], [IsNew], [IsListed], [HotelID], [RoomID], [BoardID],
                                    [RevisionID], [SoldDate], [ArrivalDate], [DepartureDate], [Adult], [Child],
                                    [Infant], [AdultAges], [ChildAges], [IsHoneymoon], [IsCompanyCard], [IsExpedient],
                                    [IsDirectPayment], [IsSpecialPrice], [SpecialID], [InvoicingID], [OldStatus],
                                    [OldDetails])
            SELECT 100000 + ROW_NUMBER() OVER (ORDER BY R.[BookingRoomID]), R.[BookingRoomID], 0, 0, R.[HotelID],
                   R.[RoomID], R.[BoardID], R.[RevisionID], IIF(R.[SoldDate] = @OldSoldDate, @SoldDate, R.[SoldDate]),
                   R.[ArrivalDate], R.[DepartureDate], R.[Adult], R.[Child], R.[Infant], R.[AdultAges], R.[ChildAges],
                   R.[IsHoneymoon], R.[IsCompanyCard], R.[IsExpedient], R.[IsDirectPayment], R.[IsSpecialPrice],
                   R.[SpecialID], R.[InvoicingID], R.[Status],
                   (SELECT R.[HotelID] AS [hotelID], R.[RoomID] AS [roomID], R.[BoardID] AS [boardID],
                           R.[SoldDate] AS [soldDate], R.[ArrivalDate] AS [arrivalDate],
                           R.[DepartureDate] AS [departureDate], R.[Adult] AS [adult], R.[Child] AS [child],
                           R.[Infant] AS [infant], R.[Status] AS [status],
                           (SELECT SUM(A.[Amount]) FROM [booking].[BookingAmounts] AS A
                            WHERE  A.[BookingRoomID] = R.[BookingRoomID] AND A.[TypeID] = 201 AND A.[Active] = 1)
                               AS [selling]
                    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
            FROM   [booking].[BookingRooms] AS R
            WHERE  R.[BookingID] = @BookingID
            AND    R.[Active] = 1
            AND    R.[Status] <> 3;

            SELECT J.[key] + 1 AS [RowNo], D.*
            INTO   #DocRooms
            FROM   OPENJSON(@Document, '$.rooms') AS J
                   CROSS APPLY OPENJSON(J.[value])
                               WITH ([BookingRoomID] int '$.bookingRoomID', [HotelID] int '$.hotelID',
                                     [RoomID] int '$.roomID', [BoardID] int '$.boardID',
                                     [ContractID] int '$.contractID', [SoldDate] date '$.soldDate',
                                     [ArrivalDate] date '$.arrivalDate',
                                     [DepartureDate] date '$.departureDate',
                                     [GuestNos] nvarchar(max) '$.guestNos' AS JSON,
                                     [Adult] smallint '$.adult', [AdultAges] varchar(100) '$.adultAges',
                                     [ChildAges] varchar(100) '$.childAges', [IsHoneymoon] tinyint '$.isHoneymoon',
                                     [IsCompanyCard] tinyint '$.isCompanyCard', [IsExpedient] tinyint '$.isExpedient',
                                     [IsDirectPayment] tinyint '$.isDirectPayment', [SpecialID] int '$.specialID',
                                     [InvoicingID] int '$.invoicingID',
                                     [SellingAmount] decimal(15, 2) '$.sellingAmount',
                                     [SellingCurrencyID] int '$.sellingCurrencyID',
                                     [BuyingAmount] decimal(15, 2) '$.buyingAmount',
                                     [BuyingCurrencyID] int '$.buyingCurrencyID',
                                     [OperatorAmount] decimal(15, 2) '$.operatorAmount',
                                     [OperatorCurrencyID] int '$.operatorCurrencyID',
                                     [Recalculate] tinyint '$.recalculate') AS D;

            IF EXISTS (SELECT 1 FROM #DocRooms AS D
                       WHERE  D.[BookingRoomID] IS NOT NULL
                       AND    NOT EXISTS (SELECT 1 FROM #SaveRooms AS R WHERE R.[BookingRoomID] = D.[BookingRoomID]))
                EXECUTE [system].[RaiseError] 422, 0, N'The room is not in this booking or it is cancelled.';
            IF EXISTS (SELECT 1 FROM #DocRooms AS D WHERE D.[BookingRoomID] IS NOT NULL
                       GROUP BY D.[BookingRoomID] HAVING COUNT(*) > 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The same room is given twice.';
            IF @ServiceID = 100546 AND EXISTS (SELECT 1 FROM #DocRooms)
                EXECUTE [system].[RaiseError] 400, 0, N'A transfer booking cannot have rooms.';

            UPDATE R
            SET    [IsListed] = 1,
                   [ContractID] = D.[ContractID],
                   [HotelID] = ISNULL(D.[HotelID], R.[HotelID]), [RoomID] = ISNULL(D.[RoomID], R.[RoomID]),
                   [BoardID] = ISNULL(D.[BoardID], R.[BoardID]),
                   [SoldDate] = IIF(@ApiKeyID IS NULL, ISNULL(D.[SoldDate], R.[SoldDate]), R.[SoldDate]),
                   [ArrivalDate] = ISNULL(D.[ArrivalDate], R.[ArrivalDate]),
                   [DepartureDate] = ISNULL(D.[DepartureDate], R.[DepartureDate]), [GuestNos] = D.[GuestNos],
                   [Adult] = ISNULL(D.[Adult], R.[Adult]), [AdultAges] = ISNULL(D.[AdultAges], R.[AdultAges]),
                   [ChildAges] = ISNULL(D.[ChildAges], R.[ChildAges]),
                   [IsHoneymoon] = ISNULL(D.[IsHoneymoon], R.[IsHoneymoon]),
                   [IsCompanyCard] = ISNULL(D.[IsCompanyCard], R.[IsCompanyCard]),
                   [IsExpedient] = ISNULL(D.[IsExpedient], R.[IsExpedient]),
                   [IsDirectPayment] = ISNULL(D.[IsDirectPayment], R.[IsDirectPayment]),
                   [IsSpecialPrice] = CASE WHEN D.[SellingAmount] IS NOT NULL THEN 1 WHEN D.[Recalculate] = 1 THEN 0
                                           ELSE R.[IsSpecialPrice] END,
                   [SpecialID] = ISNULL(NULLIF(ISNULL(D.[SpecialID], R.[SpecialID]), 0), 15140),
                   [InvoicingID] = NULLIF(ISNULL(D.[InvoicingID], R.[InvoicingID]), 0),
                   [SellingPrice] = D.[SellingAmount],
                   [SellingCurrencyID] = D.[SellingCurrencyID], [BuyingPrice] = D.[BuyingAmount],
                   [BuyingCurrencyID] = D.[BuyingCurrencyID], [OperatorPrice] = D.[OperatorAmount],
                   [OperatorCurrencyID] = D.[OperatorCurrencyID], [Recalculate] = IIF(D.[Recalculate] = 1, 1, 0)
            FROM   #SaveRooms AS R
                   INNER JOIN #DocRooms AS D
                           ON D.[BookingRoomID] = R.[BookingRoomID];

            INSERT INTO #SaveRooms ([RowNo], [IsNew], [IsListed], [HotelID], [RoomID], [BoardID], [ContractID],
                                    [SoldDate], [ArrivalDate], [DepartureDate], [GuestNos], [Adult], [AdultAges],
                                    [ChildAges], [IsHoneymoon], [IsCompanyCard], [IsExpedient], [IsDirectPayment],
                                    [IsSpecialPrice], [SpecialID], [InvoicingID], [SellingPrice], [SellingCurrencyID],
                                    [BuyingPrice], [BuyingCurrencyID], [OperatorPrice], [OperatorCurrencyID])
            SELECT D.[RowNo], 1, 1, D.[HotelID], D.[RoomID], D.[BoardID], D.[ContractID],
                   IIF(@ApiKeyID IS NULL, ISNULL(D.[SoldDate], @SoldDate), @Today), D.[ArrivalDate], D.[DepartureDate],
                   D.[GuestNos], D.[Adult], D.[AdultAges], D.[ChildAges], ISNULL(D.[IsHoneymoon], 0),
                   ISNULL(D.[IsCompanyCard], 0), ISNULL(D.[IsExpedient], 0), ISNULL(D.[IsDirectPayment], 0),
                   IIF(D.[SellingAmount] IS NULL, 0, 1), ISNULL(NULLIF(D.[SpecialID], 0), 15140),
                   NULLIF(D.[InvoicingID], 0),
                   D.[SellingAmount], D.[SellingCurrencyID], D.[BuyingAmount], D.[BuyingCurrencyID],
                   D.[OperatorAmount], D.[OperatorCurrencyID]
            FROM   #DocRooms AS D
            WHERE  D.[BookingRoomID] IS NULL;

            SET @Message = (SELECT TOP (1) CASE
                WHEN R.[HotelID] IS NULL OR R.[ArrivalDate] IS NULL OR R.[DepartureDate] IS NULL
                    THEN N'The hotel, arrival date and departure date of the room are required.'
                WHEN DATEDIFF(DAY, R.[ArrivalDate], R.[DepartureDate]) NOT BETWEEN 1 AND 365
                    THEN N'The departure date must be 1 to 365 days after the arrival date.'
                WHEN R.[SoldDate] > @Today THEN N'The sales date cannot be in the future.'
                WHEN NOT EXISTS (SELECT 1 FROM [common].[Rooms] AS X
                                 WHERE X.[RoomID] = R.[RoomID] AND X.[HotelID] = R.[HotelID])
                    THEN N'The room does not belong to the hotel.'
                WHEN R.[SellingPrice] IS NOT NULL AND R.[SellingCurrencyID] IS NULL
                     OR R.[BuyingPrice] IS NOT NULL AND R.[BuyingCurrencyID] IS NULL
                     OR R.[OperatorPrice] IS NOT NULL AND R.[OperatorCurrencyID] IS NULL
                    THEN N'The currency of the amount is required.'
                WHEN R.[BuyingPrice] IS NOT NULL AND R.[SellingPrice] IS NULL
                    THEN N'The manual buying price needs a manual selling price.'
                WHEN R.[SellingPrice] < 0 OR R.[BuyingPrice] < 0 OR R.[OperatorPrice] < 0
                    THEN N'The amount cannot be negative.' END
                            FROM   #SaveRooms AS R
                            WHERE  R.[IsListed] = 1
                            ORDER BY R.[RowNo]);
            IF @Message IS NOT NULL
                EXECUTE [system].[RaiseError] 400, 0, @Message;

            /* ---------- Odanın misafirleri ve giriş günündeki yaşları ---------- */
            INSERT INTO #SaveRoomGuests ([RowNo], [GuestNo])
            SELECT DISTINCT R.[RowNo], CONVERT(smallint, J.[value])
            FROM   #SaveRooms AS R
                   CROSS APPLY OPENJSON(R.[GuestNos]) AS J
            UNION
            SELECT R.[RowNo], G.[GuestNo]
            FROM   #SaveRooms AS R
                   INNER JOIN [booking].[BookingRoomGuests] AS L
                           ON L.[BookingRoomID] = R.[BookingRoomID]
                   INNER JOIN #SaveGuests AS G
                           ON G.[BookingGuestID] = L.[BookingGuestID]
            WHERE  R.[GuestNos] IS NULL
            UNION
            -- Tek odalı yeni kayıtta kişi sayısı verilmemişse bütün misafirler o odadadır.
            SELECT R.[RowNo], G.[GuestNo]
            FROM   #SaveRooms AS R
                   CROSS JOIN #SaveGuests AS G
            WHERE  @IsNew = 1
            AND    R.[GuestNos] IS NULL
            AND    R.[Adult] IS NULL
            AND   (SELECT COUNT(*) FROM #SaveRooms) = 1;

            IF EXISTS (SELECT 1 FROM #SaveRoomGuests AS L
                       WHERE NOT EXISTS (SELECT 1 FROM #SaveGuests AS G WHERE G.[GuestNo] = L.[GuestNo]))
                EXECUTE [system].[RaiseError] 400, 0, N'The room has a guest number that is not in the guest list.';

            UPDATE R
            SET    [Guests] = S.[Guests], [Adult] = S.[Adult], [Child] = S.[Guests] - S.[Adult], [Infant] = 0,
                   [AdultAges] = ISNULL(S.[AdultAges], ''),
                   [ChildAges] = IIF(S.[Unknown] > 0, NULL, ISNULL(S.[ChildAges], ''))
            FROM   #SaveRooms AS R
                   -- Yaşı bilinen misafirde yaş geçerlidir; çocuk ile yetişkini kontratın sınırı ayırır (112).
                   CROSS APPLY (SELECT COUNT(*) AS [Guests], SUM(T.[IsAdult]) AS [Adult],
                                       SUM(IIF(T.[IsAdult] = 0 AND A.[Age] IS NULL, 1, 0)) AS [Unknown],
                                       STRING_AGG(IIF(T.[IsAdult] = 1, CONVERT(varchar(3), A.[Age]), NULL), ',')
                                           WITHIN GROUP (ORDER BY A.[Age] DESC) AS [AdultAges],
                                       STRING_AGG(IIF(T.[IsAdult] = 0, CONVERT(varchar(3), A.[Age]), NULL), ',')
                                           WITHIN GROUP (ORDER BY A.[Age] DESC) AS [ChildAges]
                                FROM   #SaveRoomGuests AS L
                                       INNER JOIN #SaveGuests AS G
                                               ON G.[GuestNo] = L.[GuestNo]
                                       CROSS APPLY [booking].[StayAge](G.[BirthDate], G.[Age], R.[ArrivalDate]) AS A
                                       CROSS APPLY (SELECT IIF(A.[Age] >= 18
                                                               OR A.[Age] IS NULL AND G.[GuestType] = 1, 1, 0)
                                                               AS [IsAdult]) AS T
                                WHERE  L.[RowNo] = R.[RowNo]) AS S
            WHERE  S.[Guests] > 0;

            -- Misafirsiz oda: yaşlar belgeden ya da kayıttan; sıra fiyatı etkilemesin diye büyükten küçüğe.
            UPDATE R
            SET    [AdultAges] = IIF(R.[AdultAges] IS NULL AND R.[IsNew] = 0, NULL, ISNULL(A.[Ages], '')),
                   [ChildAges] = IIF(R.[ChildAges] IS NULL AND R.[IsNew] = 0, NULL, ISNULL(C.[Ages], '')),
                   [Guests] = IIF(R.[ChildAges] IS NULL AND R.[IsNew] = 0, R.[Adult] + R.[Child] + R.[Infant],
                                  X.[Adult] + C.[Count]),
                   [Adult] = IIF(R.[ChildAges] IS NULL AND R.[IsNew] = 0, R.[Adult], X.[Adult]),
                   [Child] = IIF(R.[ChildAges] IS NULL AND R.[IsNew] = 0, R.[Child], C.[Count]),
                   [Infant] = IIF(R.[ChildAges] IS NULL AND R.[IsNew] = 0, R.[Infant], 0)
            FROM   #SaveRooms AS R
                   CROSS APPLY (SELECT STRING_AGG(T.[Age], ',') WITHIN GROUP (ORDER BY T.[Age] DESC) AS [Ages],
                                       COUNT(T.[Age]) AS [Count]
                                FROM   STRING_SPLIT(R.[AdultAges], ',') AS S
                                       CROSS APPLY (SELECT TRY_CONVERT(tinyint, NULLIF(TRIM(S.[value]), ''))
                                                               AS [Age]) AS T) AS A
                   CROSS APPLY (SELECT STRING_AGG(T.[Age], ',') WITHIN GROUP (ORDER BY T.[Age] DESC) AS [Ages],
                                       COUNT(T.[Age]) AS [Count]
                                FROM   STRING_SPLIT(R.[ChildAges], ',') AS S
                                       CROSS APPLY (SELECT TRY_CONVERT(tinyint, NULLIF(TRIM(S.[value]), ''))
                                                               AS [Age]) AS T) AS C
                   -- Kayıttaki kişi sayısı kontratın sınıflamasıdır; belge yaş verdiyse yetişkin de belgeden gelir.
                   CROSS APPLY (SELECT IIF(R.[IsNew] = 0 AND R.[Adult] = E.[Adult] AND R.[ChildAges] = E.[ChildAges],
                                           E.[Adult] + E.[Child] + E.[Infant] - C.[Count],
                                           ISNULL(R.[Adult], A.[Count])) AS [Adult]
                                FROM  (SELECT 1 AS [One]) AS O
                                       LEFT JOIN [booking].[BookingRooms] AS E
                                              ON E.[BookingRoomID] = R.[BookingRoomID]) AS X
            WHERE  R.[Guests] IS NULL;

            /* ---------- Ne değişti ---------- */
            UPDATE R
            SET    [Status] = @Status,
                   [IsSameStay] = V.[IsSameStay],
                   [NeedsPrice] = IIF(V.[IsSameStay] = 0 OR R.[SellingPrice] IS NOT NULL OR R.[Recalculate] = 1
                                      OR R.[ContractID] IS NOT NULL OR R.[IsDirectPayment] <> E.[IsDirectPayment]
                                      OR (@Status IN (1, 5) AND R.[OldStatus] NOT IN (1, 5) AND P.[Missing] > 0), 1, 0)
            FROM   #SaveRooms AS R
                   LEFT JOIN [booking].[BookingRooms] AS E
                          ON E.[BookingRoomID] = R.[BookingRoomID]
                   CROSS APPLY (SELECT COUNT(*) AS [Missing]
                                FROM   [booking].[BookingRoomNights] AS N
                                WHERE  N.[BookingRoomID] = R.[BookingRoomID]
                                AND   (N.[SellingAmount] IS NULL OR N.[SellingRevisionID] IS NULL)) AS P
                   CROSS APPLY (SELECT IIF(R.[IsNew] = 0 AND E.[HotelID] = R.[HotelID]
                                           AND ISNULL(E.[RoomID], 0) = ISNULL(R.[RoomID], 0)
                                           AND ISNULL(E.[BoardID], 0) = ISNULL(R.[BoardID], 0)
                                           AND E.[SoldDate] = R.[SoldDate] AND E.[ArrivalDate] = R.[ArrivalDate]
                                           AND E.[DepartureDate] = R.[DepartureDate]
                                           AND E.[IsHoneymoon] = R.[IsHoneymoon]
                                           AND E.[IsCompanyCard] = R.[IsCompanyCard]
                                           AND E.[IsExpedient] = R.[IsExpedient]
                                           AND ISNULL(@OperatorID, 0) = ISNULL(@OldOperatorID, 0)
                                           AND E.[Adult] + E.[Child] + E.[Infant] = R.[Guests]
                                           -- Eskiden gelen odanın yaşları bilinmez; kişi sayısı aynıysa değişmemiştir.
                                           AND (E.[AdultAges] IS NULL OR E.[AdultAges] = R.[AdultAges])
                                           AND (E.[ChildAges] IS NULL OR E.[ChildAges] = R.[ChildAges]), 1, 0)
                                           AS [IsSameStay]) AS V;

            SET @Message = (SELECT TOP (1) CASE
                WHEN R.[RoomID] IS NULL THEN N'The room type is required.'
                WHEN ISNULL(R.[Guests], 0) < 1 OR R.[Adult] < 0 THEN N'The room needs at least one guest.'
                WHEN R.[ChildAges] IS NULL THEN N'The age or birth date of the children is required.'
                WHEN R.[IsSpecialPrice] = 1 AND R.[SellingPrice] IS NULL
                    THEN N'The room has a manual price. Enter the new price or recalculate it.'
                WHEN R.[IsNew] = 0 AND R.[IsSameStay] = 0 AND @ReasonID IS NULL
                    THEN N'The reason of the change is required.' END
                            FROM   #SaveRooms AS R
                            WHERE  R.[NeedsPrice] = 1
                            ORDER BY R.[RowNo]);
            IF @Message IS NOT NULL
                EXECUTE [system].[RaiseError] 400, 0, @Message;

            UPDATE #SaveRooms SET [AdultAges] = ISNULL([AdultAges], '') WHERE [NeedsPrice] = 1;

            IF @ReasonID IS NOT NULL AND @ReasonID NOT BETWEEN 14952 AND 14960
                EXECUTE [system].[RaiseError] 400, 0, N'The reason of the change is not valid.';

            IF EXISTS (SELECT 1
                       FROM   #SaveRooms AS R
                              INNER JOIN [booking].[BookingAmounts] AS A
                                      ON A.[BookingRoomID] = R.[BookingRoomID]
                       WHERE  A.[Active] = 1
                       AND    A.[AccountingID] > 0
                       AND   (R.[NeedsPrice] = 1 OR R.[Status] <> R.[OldStatus] OR R.[OperatorPrice] IS NOT NULL))
                EXECUTE [system].[RaiseError] 422, 0,
                    N'The room has been transferred to accounting and cannot be changed.';

            IF EXISTS (SELECT 1
                       FROM   #SaveRooms AS R
                              INNER JOIN [booking].[BookingRooms] AS E
                                      ON E.[BookingRoomID] = R.[BookingRoomID]
                       WHERE  E.[LockedBy] IS NOT NULL
                       AND   (R.[NeedsPrice] = 1 OR R.[Status] <> R.[OldStatus] OR R.[OperatorPrice] IS NOT NULL
                              OR R.[SpecialID] <> E.[SpecialID]
                              OR ISNULL(R.[InvoicingID], 0) <> ISNULL(E.[InvoicingID], 0)))
                EXECUTE [system].[RaiseError] 422, 0, N'The room is locked. Unlock it first.';

            /* ---------- Kontenjan: oteller kilitlenir, eski geceler bırakılır, fiyat hesaplanır, yeniler düşer --- */
            INSERT INTO #LockHotels ([HotelID])
            SELECT R.[HotelID]
            FROM   #SaveRooms AS R
            WHERE (R.[NeedsPrice] = 1 OR R.[Status] <> R.[OldStatus])
            AND    R.[HotelID] IS NOT NULL
            UNION
            SELECT E.[HotelID]
            FROM   #SaveRooms AS R
                   INNER JOIN [booking].[BookingRooms] AS E
                           ON E.[BookingRoomID] = R.[BookingRoomID]
            WHERE  R.[NeedsPrice] = 1
            OR     R.[Status] <> R.[OldStatus];

            EXECUTE [booking].[LockBookingHotels];

            INSERT INTO #AllotmentNights ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Rooms])
            SELECT E.[HotelID], @OldOperatorID, N.[StayDate], N.[AllotmentContractID], E.[RoomID], COUNT(*)
            FROM   #SaveRooms AS R
                   INNER JOIN [booking].[BookingRooms] AS E
                           ON E.[BookingRoomID] = R.[BookingRoomID]
                   INNER JOIN [booking].[BookingRoomNights] AS N
                           ON N.[BookingRoomID] = R.[BookingRoomID]
            WHERE  N.[AllotmentContractID] IS NOT NULL
            AND   (R.[NeedsPrice] = 1 OR R.[Status] NOT IN (1, 5))
            GROUP BY E.[HotelID], N.[StayDate], N.[AllotmentContractID], E.[RoomID];

            IF @@ROWCOUNT > 0
                EXECUTE [booking].[MoveAllotments] @Direction = -1;

            IF EXISTS (SELECT 1 FROM #SaveRooms AS R WHERE R.[NeedsPrice] = 1)
            BEGIN
                EXECUTE [booking].[PriceBookingRooms] @OperatorID, @CountryID;

                IF @IsStrict = 1 AND EXISTS (SELECT 1 FROM #SaveRooms AS R
                                             WHERE R.[HasPrice] = 0 AND R.[Status] IN (1, 5))
                    EXECUTE [system].[RaiseError] 422, 0,
                        N'No contract has a price for this stay. Check the guests or enter a manual price.';
            END;

            -- Fiyatı değişmeyen ama kesine dönen oda, kayıtlı gecelerinin kontratından düşer.
            INSERT INTO #SaveNights ([RowNo], [StayDate], [ContractID])
            SELECT R.[RowNo], N.[StayDate], V.[ContractID]
            FROM   #SaveRooms AS R
                   INNER JOIN [booking].[BookingRoomNights] AS N
                           ON N.[BookingRoomID] = R.[BookingRoomID]
                   LEFT JOIN [contract].[ContractRevisions] AS V
                          ON V.[RevisionID] = N.[SellingRevisionID]
            WHERE  R.[NeedsPrice] = 0
            AND    R.[Status] IN (1, 5)
            AND    R.[OldStatus] NOT IN (1, 5);

            -- Kayıtlı oda kesine dönerken giriş gününün kuralları bugüne göre de aranır.
            UPDATE R
            SET    [State] = IIF(L.[MinStay] > DATEDIFF(DAY, R.[ArrivalDate], R.[DepartureDate]), 6, 7)
            FROM   #SaveRooms AS R
                   INNER JOIN #SaveNights AS N
                           ON  N.[RowNo] = R.[RowNo]
                           AND N.[StayDate] = R.[ArrivalDate]
                   CROSS APPLY [booking].[ArrivalLimits](R.[HotelID], @OperatorID, N.[ContractID], R.[RoomID],
                                                         R.[ArrivalDate]) AS L
            WHERE  R.[IsNew] = 0
            AND    R.[Status] IN (1, 5)
            AND    R.[OldStatus] NOT IN (1, 5)
            AND    R.[State] IN (0, 2)
            AND   (L.[MinStay] > DATEDIFF(DAY, R.[ArrivalDate], R.[DepartureDate])
                   OR L.[ReleaseDays] > 0 AND L.[ReleaseDays] > DATEDIFF(DAY, @Today, R.[ArrivalDate]));

            DELETE FROM #AllotmentNights;
            INSERT INTO #AllotmentNights ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Rooms])
            SELECT R.[HotelID], @OperatorID, N.[StayDate], N.[ContractID], R.[RoomID], COUNT(*)
            FROM   #SaveNights AS N
                   INNER JOIN #SaveRooms AS R
                           ON R.[RowNo] = N.[RowNo]
            WHERE  R.[Status] IN (1, 5)
            AND    N.[ContractID] IS NOT NULL
            GROUP BY R.[HotelID], N.[StayDate], N.[ContractID], R.[RoomID];

            -- Elle fiyatlı odada 112'nin "fiyat yok" sonucu (2) engel değildir.
            IF EXISTS (SELECT 1 FROM #SaveRooms AS R
                       WHERE  R.[Status] IN (1, 5)
                       AND   (R.[HasPrice] = 0 OR R.[State] NOT IN (0, 2)))
               OR EXISTS (SELECT 1 FROM #SaveNights AS N
                                 INNER JOIN #SaveRooms AS R ON R.[RowNo] = N.[RowNo] AND R.[Status] IN (1, 5)
                          WHERE N.[ContractID] IS NULL)
                SET @IsDone = 0;

            IF @IsDone = 1 AND EXISTS (SELECT 1 FROM #AllotmentNights)
            BEGIN
                SAVE TRANSACTION [BookingHold];
                EXECUTE [booking].[MoveAllotments] @Direction = 1, @IsDone = @IsDone OUTPUT;
                IF @IsDone = 0
                BEGIN
                    ROLLBACK TRANSACTION [BookingHold];
                    UPDATE #SaveRooms SET [State] = 8 WHERE [State] IN (0, 2) AND [Status] IN (1, 5);
                END;
            END;

            IF @IsDone = 0 AND @IsStrict = 0
                UPDATE #SaveRooms SET [Status] = 2;   -- yeni kaydın bütün odaları istek olur

            IF @IsDone = 0 AND @IsStrict = 1
            BEGIN
                IF @OverrideReason = N''
                    EXECUTE [system].[RaiseError] 422, 0,
                        N'Not available (allotment, release or minimum stay). A supervisor can save it with a reason.';
                EXECUTE [system].[RequireGrant] @UserId, 10294, 10440;
                EXECUTE [booking].[MoveAllotments] @Direction = 1, @Force = 1;
                SET @IsForced = 1;
            END;

            SET @Status = IIF(@IsDone = 0 AND @IsStrict = 0, 2, @Status);
            SET @OptionUntil = IIF(@Status = 5, @OptionUntil, NULL);

            /* ---------- Uçuşlar ---------- */
            IF @HasFlights = 1
            BEGIN
                INSERT INTO #SaveFlights ([RowNo], [BookingFlightID], [IsNew], [Direction], [FlightDate], [FlightCode],
                                          [PortFrom], [PortTo], [TakeOff], [Landing], [IsNextDay], [GuestNos])
                SELECT J.[key] + 1, F.[BookingFlightID], IIF(F.[BookingFlightID] IS NULL, 1, 0), F.[Direction],
                       -- COLLATE: Türkçe sıralamada UPPER('ist') = 'İST' olurdu.
                       F.[FlightDate], ISNULL(UPPER(TRIM(F.[FlightCode] COLLATE Latin1_General_100_CI_AS)), ''),
                       ISNULL(UPPER(TRIM(F.[PortFrom] COLLATE Latin1_General_100_CI_AS)), ''),
                       ISNULL(UPPER(TRIM(F.[PortTo] COLLATE Latin1_General_100_CI_AS)), ''),
                       F.[TakeOff], F.[Landing], ISNULL(F.[IsNextDay], 0), F.[GuestNos]
                FROM   OPENJSON(@Document, '$.flights') AS J
                       CROSS APPLY OPENJSON(J.[value])
                                   WITH ([BookingFlightID] int '$.bookingFlightID', [Direction] tinyint '$.direction',
                                         [FlightDate] date '$.flightDate', [FlightCode] varchar(12) '$.flightCode',
                                         [PortFrom] varchar(4) '$.portFrom', [PortTo] varchar(4) '$.portTo',
                                         [TakeOff] time(0) '$.takeOff', [Landing] time(0) '$.landing',
                                         [IsNextDay] tinyint '$.isNextDay',
                                         [GuestNos] nvarchar(max) '$.guestNos' AS JSON
                                         ) AS F;

                IF EXISTS (SELECT 1 FROM #SaveFlights AS F
                           WHERE  ISNULL(F.[Direction], 0) NOT IN (1, 2)
                           OR     F.[FlightDate] IS NULL
                           OR     F.[IsNew] = 0
                                  AND NOT EXISTS (SELECT 1 FROM [booking].[BookingFlights] AS E
                                                  WHERE  E.[BookingFlightID] = F.[BookingFlightID]
                                                  AND    E.[BookingID] = @BookingID
                                                  AND    E.[Active] = 1)
                           OR     EXISTS (SELECT 1 FROM OPENJSON(F.[GuestNos]) AS J
                                          WHERE NOT EXISTS (SELECT 1 FROM #SaveGuests AS G
                                                            WHERE G.[GuestNo] = TRY_CONVERT(smallint, J.[value]))))
                    EXECUTE [system].[RaiseError] 400, 0,
                        N'The direction, date or guest list of a flight is not valid.';
            END;

            SELECT @ArrivalDate = MIN(D.[DateFrom]), @DepartureDate = MAX(D.[DateTo])
            FROM  (SELECT R.[ArrivalDate] AS [DateFrom], R.[DepartureDate] AS [DateTo] FROM #SaveRooms AS R
                   UNION ALL
                   SELECT F.[FlightDate], F.[FlightDate] FROM #SaveFlights AS F
                   UNION ALL
                   SELECT F.[FlightDate], F.[FlightDate]
                   FROM   [booking].[BookingFlights] AS F
                   WHERE  F.[BookingID] = @BookingID
                   AND    F.[Active] = 1
                   AND    F.[Status] <> 3
                   AND    @HasFlights = 0) AS D;

            IF @ArrivalDate IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The booking needs at least one room or one flight.';

            /* ---------- Yazma: kapak ---------- */
            IF @IsNew = 1
            BEGIN
                SET @BookingID = NEXT VALUE FOR [booking].[BookingID];
                INSERT INTO [booking].[Bookings] ([BookingID], [OperatorID], [CompanyID], [AgentID], [Voucher],
                                                  [SoldDate], [ArrivalDate], [DepartureDate], [MarketID], [CountryID],
                                                  [ServiceID], [ChannelID], [Status], [OptionUntil], [RequestID],
                                                  [CreatedBy], [CreatedTerminal], [UpdatedBy], [UpdatedTerminal])
                VALUES (@BookingID, @OperatorID, @CompanyID, @AgentID, @Voucher, @SoldDate, @ArrivalDate,
                        @DepartureDate, @MarketID, @CountryID, @ServiceID, @ChannelID, @Status, @OptionUntil,
                        @RequestID, @UserId, @UserTerminal, @UserId, @UserTerminal);
            END
            ELSE
                UPDATE [booking].[Bookings]   -- alt satır değişse de sürüm ilerler
                SET    [OperatorID] = @OperatorID, [CompanyID] = @CompanyID, [AgentID] = @AgentID,
                       [Voucher] = @Voucher, [SoldDate] = @SoldDate, [ArrivalDate] = @ArrivalDate,
                       [DepartureDate] = @DepartureDate, [MarketID] = @MarketID, [CountryID] = @CountryID,
                       [ServiceID] = @ServiceID, [Status] = @Status, [OptionUntil] = @OptionUntil,
                       [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
                WHERE  [BookingID] = @BookingID;

            /* ---------- Yazma: misafirler ---------- */
            IF @HasGuests = 1
            BEGIN
                UPDATE G
                SET    [GuestType] = S.[GuestType], [TitleID] = S.[TitleID], [NationalityID] = S.[NationalityID],
                       [FirstName] = S.[FirstName], [LastName] = S.[LastName], [BirthDate] = S.[BirthDate],
                       [Age] = S.[Age], [Passport] = S.[Passport], [Email] = S.[Email], [Phone] = S.[Phone],
                       [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
                FROM   #SaveGuests AS S
                       INNER JOIN [booking].[BookingGuests] AS G
                               ON G.[BookingGuestID] = S.[BookingGuestID]
                WHERE  EXISTS (SELECT G.[GuestType], G.[TitleID], G.[NationalityID], G.[FirstName], G.[LastName],
                                      G.[BirthDate], G.[Age], G.[Passport], G.[Email], G.[Phone]
                               EXCEPT
                               SELECT S.[GuestType], S.[TitleID], S.[NationalityID], S.[FirstName], S.[LastName],
                                      S.[BirthDate], S.[Age], S.[Passport], S.[Email], S.[Phone]);

                DELETE L
                FROM   [booking].[BookingRoomGuests] AS L
                       INNER JOIN [booking].[BookingGuests] AS G
                               ON G.[BookingGuestID] = L.[BookingGuestID]
                WHERE  G.[BookingID] = @BookingID
                AND    NOT EXISTS (SELECT 1 FROM #SaveGuests AS S WHERE S.[BookingGuestID] = G.[BookingGuestID]);

                DELETE L
                FROM   [booking].[BookingFlightGuests] AS L
                       INNER JOIN [booking].[BookingGuests] AS G
                               ON G.[BookingGuestID] = L.[BookingGuestID]
                WHERE  G.[BookingID] = @BookingID
                AND    NOT EXISTS (SELECT 1 FROM #SaveGuests AS S WHERE S.[BookingGuestID] = G.[BookingGuestID]);

                UPDATE G
                SET    [Active] = 0, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
                FROM   [booking].[BookingGuests] AS G
                WHERE  G.[BookingID] = @BookingID
                AND    G.[Active] = 1
                AND    NOT EXISTS (SELECT 1 FROM #SaveGuests AS S WHERE S.[BookingGuestID] = G.[BookingGuestID]);

                INSERT INTO [booking].[BookingGuests] ([BookingID], [GuestNo], [GuestType], [TitleID], [NationalityID],
                                                       [FirstName], [LastName], [BirthDate], [Age], [Passport],
                                                       [Email], [Phone], [CreatedBy], [CreatedTerminal], [UpdatedBy],
                                                       [UpdatedTerminal])
                SELECT @BookingID, S.[GuestNo], S.[GuestType], S.[TitleID], S.[NationalityID], S.[FirstName],
                       S.[LastName], S.[BirthDate], S.[Age], S.[Passport], S.[Email], S.[Phone], @UserId,
                       @UserTerminal, @UserId, @UserTerminal
                FROM   #SaveGuests AS S
                WHERE  S.[BookingGuestID] IS NULL;

                UPDATE S
                SET    [BookingGuestID] = G.[BookingGuestID]
                FROM   #SaveGuests AS S
                       INNER JOIN [booking].[BookingGuests] AS G
                               ON  G.[BookingID] = @BookingID
                               AND G.[GuestNo] = S.[GuestNo]
                               AND G.[Active] = 1
                WHERE  S.[BookingGuestID] IS NULL;
            END;

            /* ---------- Yazma: odalar ---------- */
            UPDATE #SaveRooms SET [BookingRoomID] = NEXT VALUE FOR [booking].[BookingRoomID] WHERE [IsNew] = 1;

            INSERT INTO [booking].[BookingRooms] ([BookingRoomID], [BookingID], [HotelID], [RoomID], [BoardID],
                                                  [RevisionID], [SoldDate], [ArrivalDate], [DepartureDate], [Adult],
                                                  [Child], [Infant], [AdultAges], [ChildAges], [IsHoneymoon],
                                                  [IsCompanyCard], [IsExpedient], [IsSpecialPrice], [IsDirectPayment],
                                                  [SpecialID], [InvoicingID], [Status], [CreatedBy], [CreatedTerminal],
                                                  [UpdatedBy], [UpdatedTerminal])
            SELECT R.[BookingRoomID], @BookingID, R.[HotelID], R.[RoomID], R.[BoardID], R.[RevisionID], R.[SoldDate],
                   R.[ArrivalDate], R.[DepartureDate], R.[Adult], R.[Child], R.[Infant], R.[AdultAges], R.[ChildAges],
                   R.[IsHoneymoon], R.[IsCompanyCard], R.[IsExpedient], R.[IsSpecialPrice], R.[IsDirectPayment],
                   R.[SpecialID], R.[InvoicingID], R.[Status], @UserId, @UserTerminal, @UserId, @UserTerminal
            FROM   #SaveRooms AS R
            WHERE  R.[IsNew] = 1;

            UPDATE E
            SET    [HotelID] = R.[HotelID], [RoomID] = R.[RoomID], [BoardID] = R.[BoardID],
                   [RevisionID] = R.[RevisionID], [SoldDate] = R.[SoldDate], [ArrivalDate] = R.[ArrivalDate],
                   [DepartureDate] = R.[DepartureDate],
                   [Adult] = IIF(R.[NeedsPrice] = 1, R.[Adult], E.[Adult]),
                   [Child] = IIF(R.[NeedsPrice] = 1, R.[Child], E.[Child]),
                   [Infant] = IIF(R.[NeedsPrice] = 1, R.[Infant], E.[Infant]),
                   [AdultAges] = IIF(R.[NeedsPrice] = 1, R.[AdultAges], E.[AdultAges]),
                   [ChildAges] = IIF(R.[NeedsPrice] = 1, R.[ChildAges], E.[ChildAges]),
                   [IsHoneymoon] = R.[IsHoneymoon], [IsCompanyCard] = R.[IsCompanyCard],
                   [IsExpedient] = R.[IsExpedient], [IsSpecialPrice] = R.[IsSpecialPrice],
                   [IsDirectPayment] = R.[IsDirectPayment], [SpecialID] = R.[SpecialID],
                   [InvoicingID] = R.[InvoicingID], [Status] = R.[Status], [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            FROM   #SaveRooms AS R
                   INNER JOIN [booking].[BookingRooms] AS E
                           ON E.[BookingRoomID] = R.[BookingRoomID]
            WHERE  R.[IsNew] = 0
            AND   (R.[NeedsPrice] = 1 OR R.[Status] <> R.[OldStatus] OR R.[SpecialID] <> E.[SpecialID]
                   OR ISNULL(R.[InvoicingID], 0) <> ISNULL(E.[InvoicingID], 0));

            DELETE L
            FROM   [booking].[BookingRoomGuests] AS L
                   INNER JOIN #SaveRooms AS R
                           ON R.[BookingRoomID] = L.[BookingRoomID]
            WHERE  R.[GuestNos] IS NOT NULL
            AND    NOT EXISTS (SELECT 1
                               FROM   #SaveRoomGuests AS X
                                      INNER JOIN #SaveGuests AS G ON G.[GuestNo] = X.[GuestNo]
                               WHERE  X.[RowNo] = R.[RowNo] AND G.[BookingGuestID] = L.[BookingGuestID]);

            INSERT INTO [booking].[BookingRoomGuests] ([BookingRoomID], [BookingGuestID])
            SELECT R.[BookingRoomID], G.[BookingGuestID]
            FROM   #SaveRoomGuests AS X
                   INNER JOIN #SaveRooms AS R
                           ON R.[RowNo] = X.[RowNo]
                   INNER JOIN #SaveGuests AS G
                           ON G.[GuestNo] = X.[GuestNo]
            WHERE  NOT EXISTS (SELECT 1 FROM [booking].[BookingRoomGuests] AS L
                               WHERE L.[BookingRoomID] = R.[BookingRoomID] AND L.[BookingGuestID] = G.[BookingGuestID]);

            /* ---------- Yazma: geceler, aksiyonlar, tutarlar ---------- */
            DELETE N
            FROM   [booking].[BookingRoomNights] AS N
                   INNER JOIN #SaveRooms AS R
                           ON  R.[BookingRoomID] = N.[BookingRoomID]
                           AND R.[NeedsPrice] = 1
                           AND R.[IsNew] = 0;

            INSERT INTO [booking].[BookingRoomNights] ([BookingRoomID], [StayDate], [BuyingRevisionID],
                                                       [BuyingCurrencyID], [BuyingAmount], [SellingRevisionID],
                                                       [SellingCurrencyID], [SellingAmount], [AllotmentContractID])
            SELECT R.[BookingRoomID], N.[StayDate], N.[BuyingRevisionID], N.[BuyingCurrencyID], N.[BuyingAmount],
                   N.[SellingRevisionID], N.[SellingCurrencyID], N.[SellingAmount],
                   IIF(R.[Status] IN (1, 5), N.[ContractID], NULL)
            FROM   #SaveNights AS N
                   INNER JOIN #SaveRooms AS R
                           ON  R.[RowNo] = N.[RowNo]
                           AND R.[NeedsPrice] = 1;

            -- Yalnızca durumu değişen odalar: kontenjan işareti
            UPDATE N
            SET    [AllotmentContractID] = S.[ContractID]
            FROM   [booking].[BookingRoomNights] AS N
                   INNER JOIN #SaveRooms AS R
                           ON  R.[BookingRoomID] = N.[BookingRoomID]
                           AND R.[NeedsPrice] = 0
                   LEFT JOIN #SaveNights AS S
                          ON  S.[RowNo] = R.[RowNo]
                          AND S.[StayDate] = N.[StayDate]
            WHERE  (R.[Status] IN (1, 5) AND R.[OldStatus] NOT IN (1, 5))
            OR     (R.[Status] NOT IN (1, 5) AND N.[AllotmentContractID] IS NOT NULL);

            DELETE A
            FROM   [booking].[BookingRoomActions] AS A
                   INNER JOIN #SaveRooms AS R
                           ON  R.[BookingRoomID] = A.[BookingRoomID]
                           AND R.[NeedsPrice] = 1;

            INSERT INTO [booking].[BookingRoomActions] ([BookingRoomID], [TypeID], [ActionID], [StepNo], [CategoryID],
                                                        [AmountTypeID], [AffectingID], [Calculation], [Amount],
                                                        [ChildAmount], [Nights], [DateFrom], [DateTo])
            SELECT R.[BookingRoomID], A.[TypeID], A.[ActionID], A.[StepNo], A.[CategoryID], A.[AmountTypeID],
                   A.[AffectingID], A.[Calculation], A.[Amount], A.[ChildAmount], A.[Nights], A.[DateFrom], A.[DateTo]
            FROM   #SaveActions AS A
                   INNER JOIN #SaveRooms AS R
                           ON R.[RowNo] = A.[RowNo];

            INSERT INTO #SaveAmounts ([RowNo], [TypeID], [LineNo], [CurrencyID], [Amount])
            SELECT R.[RowNo], T.[TypeID],
                   ROW_NUMBER() OVER (PARTITION BY R.[RowNo], T.[TypeID] ORDER BY MIN(N.[StayDate]), V.[CurrencyID]),
                   V.[CurrencyID], IIF(R.[IsDirectPayment] = 1, 0, SUM(V.[Amount]))
            FROM   #SaveNights AS N
                   INNER JOIN #SaveRooms AS R
                           ON  R.[RowNo] = N.[RowNo]
                           AND R.[NeedsPrice] = 1
                   CROSS JOIN (VALUES (101), (201)) AS T ([TypeID])
                   CROSS APPLY (SELECT IIF(T.[TypeID] = 101, N.[BuyingAmount], N.[SellingAmount]) AS [Amount],
                                       IIF(T.[TypeID] = 101, N.[BuyingCurrencyID], N.[SellingCurrencyID])
                                           AS [CurrencyID]) AS V
            WHERE  V.[Amount] IS NOT NULL
            GROUP BY R.[RowNo], T.[TypeID], V.[CurrencyID], R.[IsDirectPayment]
            UNION ALL
            SELECT R.[RowNo], 999, 1, R.[OperatorCurrencyID], R.[OperatorPrice]
            FROM   #SaveRooms AS R
            WHERE  R.[OperatorPrice] IS NOT NULL;

            SELECT @VATRate = MAX(IIF(P.[Code] = 'BookingVATRate', P.[IntValue], 0)),
                   @StayTaxRate = MAX(IIF(P.[Code] = 'BookingStayTaxRate', P.[IntValue], 0))
            FROM   [system].[SystemParameters] AS P
            WHERE  P.[Code] IN ('BookingVATRate', 'BookingStayTaxRate');
            SET @ReadyTo = [system].[ExchangeRatesReadyTo]();

            UPDATE A
            SET    [Active] = 0, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            FROM   [booking].[BookingAmounts] AS A
                   INNER JOIN #SaveRooms AS R
                           ON R.[BookingRoomID] = A.[BookingRoomID]
            WHERE  A.[Active] = 1
            AND   (R.[NeedsPrice] = 1 AND A.[TypeID] IN (101, 201)
                   OR R.[OperatorPrice] IS NOT NULL AND A.[TypeID] = 999);

            INSERT INTO [booking].[BookingAmounts] ([BookingID], [BookingRoomID], [TypeID], [LineNo], [CurrencyID],
                                                    [NetAmount], [VATRate], [VATAmount], [StayTaxRate],
                                                    [StayTaxAmount], [Amount], [RateDate], [ExchangeRate], [EuroRate],
                                                    [CreatedBy], [CreatedTerminal], [UpdatedBy], [UpdatedTerminal])
            SELECT @BookingID, R.[BookingRoomID], S.[TypeID], S.[LineNo], S.[CurrencyID],
                   S.[Amount] - X.[VAT] - X.[StayTax], @VATRate, X.[VAT], @StayTaxRate, X.[StayTax], S.[Amount],
                   K.[RateDate], K.[Rate], K.[Euro], @UserId, @UserTerminal, @UserId, @UserTerminal
            FROM   #SaveAmounts AS S
                   INNER JOIN #SaveRooms AS R
                           ON R.[RowNo] = S.[RowNo]
                   CROSS APPLY (SELECT ROUND(S.[Amount] * @VATRate / (100 + @VATRate + @StayTaxRate), 4) AS [VAT],
                                       ROUND(S.[Amount] * @StayTaxRate / (100 + @VATRate + @StayTaxRate), 4)
                                           AS [StayTax]) AS X
                   OUTER APPLY (SELECT C.[RateDate], C.[Buying] AS [Rate], E.[Buying] AS [Euro]
                                FROM   [system].[ExchangeRateOn](R.[SoldDate], S.[CurrencyID]) AS C
                                       CROSS JOIN [system].[ExchangeRateOn](R.[SoldDate], 30059) AS E
                                WHERE  R.[SoldDate] <= @ReadyTo
                                AND    C.[Buying] > 0
                                AND    E.[Buying] > 0) AS K;

            /* ---------- Yazma: uçuşlar ---------- */
            IF @HasFlights = 1
            BEGIN
                UPDATE F
                SET    [Active] = 0, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
                FROM   [booking].[BookingFlights] AS F
                WHERE  F.[BookingID] = @BookingID
                AND    F.[Active] = 1
                AND    NOT EXISTS (SELECT 1 FROM #SaveFlights AS S WHERE S.[BookingFlightID] = F.[BookingFlightID]);

                UPDATE F
                SET    [Direction] = S.[Direction], [FlightDate] = S.[FlightDate], [FlightCode] = S.[FlightCode],
                       [PortFrom] = S.[PortFrom], [PortTo] = S.[PortTo], [TakeOff] = S.[TakeOff],
                       [Landing] = S.[Landing], [IsNextDay] = S.[IsNextDay], [UpdatedBy] = @UserId,
                       [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
                FROM   #SaveFlights AS S
                       INNER JOIN [booking].[BookingFlights] AS F
                               ON F.[BookingFlightID] = S.[BookingFlightID];

                UPDATE #SaveFlights
                SET    [BookingFlightID] = NEXT VALUE FOR [booking].[BookingFlightID]
                WHERE  [IsNew] = 1;

                INSERT INTO [booking].[BookingFlights] ([BookingFlightID], [BookingID], [Direction], [FlightDate],
                                                        [FlightCode], [PortFrom], [PortTo], [TakeOff], [Landing],
                                                        [IsNextDay], [Status], [CreatedBy], [CreatedTerminal],
                                                        [UpdatedBy], [UpdatedTerminal])
                SELECT S.[BookingFlightID], @BookingID, S.[Direction], S.[FlightDate], S.[FlightCode], S.[PortFrom],
                       S.[PortTo], S.[TakeOff], S.[Landing], S.[IsNextDay], @Status, @UserId, @UserTerminal, @UserId,
                       @UserTerminal
                FROM   #SaveFlights AS S
                WHERE  S.[IsNew] = 1;

                DELETE L
                FROM   [booking].[BookingFlightGuests] AS L
                       INNER JOIN #SaveFlights AS S
                               ON S.[BookingFlightID] = L.[BookingFlightID]
                WHERE  S.[GuestNos] IS NOT NULL
                AND    NOT EXISTS (SELECT 1
                                   FROM   OPENJSON(S.[GuestNos]) AS J
                                          INNER JOIN #SaveGuests AS G ON G.[GuestNo] = TRY_CONVERT(smallint, J.[value])
                                   WHERE  G.[BookingGuestID] = L.[BookingGuestID]);

                INSERT INTO [booking].[BookingFlightGuests] ([BookingFlightID], [BookingGuestID])
                SELECT S.[BookingFlightID], G.[BookingGuestID]
                FROM   #SaveFlights AS S
                       CROSS JOIN #SaveGuests AS G
                WHERE  (S.[GuestNos] IS NULL AND S.[IsNew] = 1
                        OR EXISTS (SELECT 1 FROM OPENJSON(S.[GuestNos]) AS J
                                   WHERE TRY_CONVERT(smallint, J.[value]) = G.[GuestNo]))
                AND    NOT EXISTS (SELECT 1 FROM [booking].[BookingFlightGuests] AS L
                                   WHERE  L.[BookingFlightID] = S.[BookingFlightID]
                                   AND    L.[BookingGuestID] = G.[BookingGuestID]);
            END;

            UPDATE [booking].[BookingFlights]
            SET    [Status] = @Status, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            WHERE  [BookingID] = @BookingID
            AND    [Active] = 1
            AND    [Status] NOT IN (3, @Status);

            /* ---------- Geçmiş ---------- */
            SET @NewHeader = (SELECT @OperatorID AS [operatorID], @CompanyID AS [companyID], @AgentID AS [agentID],
                                     @Voucher AS [voucher], @SoldDate AS [soldDate], @MarketID AS [marketID],
                                     @CountryID AS [countryID], @ServiceID AS [serviceID]
                              FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

            INSERT INTO [booking].[BookingChanges] ([BookingID], [BookingRoomID], [ChangeType], [ReasonID], [Notes],
                                                    [Details], [ChangedBy], [ChangedTerminal])
            SELECT @BookingID, C.[BookingRoomID], C.[ChangeType], IIF(@IsNew = 1, NULL, @ReasonID),
                   IIF(C.[ChangeType] = 'Overbooked', @OverrideReason, @Notes), C.[Details], @UserId, @UserTerminal
            FROM  (SELECT NULL AS [BookingRoomID], 'Created' AS [ChangeType],
                          CONCAT(N'{"new":', @NewHeader, N'}') AS [Details]
                   WHERE  @IsNew = 1
                   UNION ALL
                   SELECT NULL, 'BookingChanged', CONCAT(N'{"old":', @OldHeader, N',"new":', @NewHeader, N'}')
                   WHERE  @IsNew = 0
                   AND    @OldHeader <> @NewHeader
                   UNION ALL
                   SELECT NULL, 'StatusChanged', CONCAT(N'{"old":', @OldStatus, N',"new":', @Status, N'}')
                   WHERE  @IsNew = 0
                   AND    @OldStatus <> @Status
                   UNION ALL
                   SELECT NULL, 'GuestsChanged', CONCAT(N'{"guests":', (SELECT COUNT(*) FROM #SaveGuests), N'}')
                   WHERE  @IsNew = 0
                   AND    @HasGuests = 1
                   UNION ALL
                   SELECT NULL, 'FlightsChanged', CONCAT(N'{"flights":', (SELECT COUNT(*) FROM #SaveFlights), N'}')
                   WHERE  @IsNew = 0
                   AND    @HasFlights = 1
                   UNION ALL
                   SELECT R.[BookingRoomID], IIF(R.[IsNew] = 1, 'RoomAdded', 'RoomChanged'),
                          CONCAT(N'{', IIF(R.[IsNew] = 1, N'', CONCAT(N'"old":', R.[OldDetails], N',')), N'"new":',
                                 (SELECT R.[HotelID] AS [hotelID], R.[RoomID] AS [roomID], R.[BoardID] AS [boardID],
                                         R.[SoldDate] AS [soldDate], R.[ArrivalDate] AS [arrivalDate],
                                         R.[DepartureDate] AS [departureDate], R.[Adult] AS [adult],
                                         R.[Child] AS [child], R.[Infant] AS [infant], R.[Status] AS [status],
                                         (SELECT SUM(A.[Amount]) FROM #SaveAmounts AS A
                                          WHERE A.[RowNo] = R.[RowNo] AND A.[TypeID] = 201) AS [selling]
                                  FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), N'}')
                   FROM   #SaveRooms AS R
                   WHERE  R.[NeedsPrice] = 1
                   UNION ALL
                   SELECT R.[BookingRoomID], 'Overbooked', CONCAT(N'{"state":', R.[State], N'}')
                   FROM   #SaveRooms AS R
                   WHERE  @IsForced = 1
                   AND    R.[State] NOT IN (0, 2)) AS C;

            EXECUTE [booking].[RequestConfirmations] @BookingID, @UserId, @UserTerminal;
        END;

        IF @IsQuiet = 0
        BEGIN
            SELECT B.[BookingID], B.[Status], CONVERT(bigint, B.[Version]) AS [RowVersion], @IsExisting AS [IsExisting],
                   @IsRepeated AS [IsRepeated], 1 AS [RequestResult]
            FROM   [booking].[Bookings] AS B
            WHERE  B.[BookingID] = @BookingID;

            SET @ReadyTo = ISNULL(@ReadyTo, [system].[ExchangeRatesReadyTo]());

            SELECT R.[BookingRoomID], S.[RowNo], R.[HotelID], R.[RoomID], R.[BoardID], R.[ArrivalDate],
                   R.[DepartureDate], R.[Status], ISNULL(S.[State], 0) AS [State], A.[SellingCurrencyID],
                   A.[SellingAmount],
                   IIF(@ApiKeyID IS NULL, A.[BuyingCurrencyID], NULL) AS [BuyingCurrencyID],
                   IIF(@ApiKeyID IS NULL, A.[BuyingAmount], NULL) AS [BuyingAmount],
                   CONCAT_WS(',', IIF(S.[HasPrice] = 0, 'NoPrice', NULL),
                             IIF(S.[State] NOT IN (0, 2) AND S.[HasPrice] = 1, 'NotAvailable', NULL),
                             IIF(@ApiKeyID IS NULL AND R.[IsDirectPayment] = 0 AND A.[SellingEUR] < A.[BuyingEUR],
                                 'SellingBelowBuying', NULL),
                             IIF(A.[OperatorAmount] <> A.[SellingAmount]
                                 OR A.[OperatorCurrencyID] <> A.[SellingCurrencyID], 'OperatorPriceDiffers', NULL),
                             IIF(@ApiKeyID IS NULL AND R.[SoldDate] <= @ReadyTo AND A.[NoRates] > 0, 'NoExchangeRate',
                                 NULL),
                             IIF(EXISTS (SELECT 1 FROM [booking].[RoomGuestTypes](R.[BookingRoomID]) AS T
                                         WHERE T.[IsDifferent] = 1), 'GuestTypeDiffers', NULL))
                       AS [Warnings]
            FROM   [booking].[BookingRooms] AS R
                   LEFT JOIN #SaveRooms AS S
                          ON S.[BookingRoomID] = R.[BookingRoomID]
                   -- Kur henüz yoksa aynı dövizdeki tutarlar doğrudan karşılaştırılır.
                   CROSS APPLY (SELECT MAX(IIF(X.[TypeID] = 201, X.[CurrencyID], NULL)) AS [SellingCurrencyID],
                                       SUM(IIF(X.[TypeID] = 201, X.[Amount], NULL)) AS [SellingAmount],
                                       MAX(IIF(X.[TypeID] = 101, X.[CurrencyID], NULL)) AS [BuyingCurrencyID],
                                       SUM(IIF(X.[TypeID] = 101, X.[Amount], NULL)) AS [BuyingAmount],
                                       MAX(IIF(X.[TypeID] = 999, X.[CurrencyID], NULL)) AS [OperatorCurrencyID],
                                       SUM(IIF(X.[TypeID] = 999, X.[Amount], NULL)) AS [OperatorAmount],
                                       SUM(IIF(X.[ExchangeRate] IS NULL, 1, 0)) AS [NoRates],
                                       IIF(MIN(X.[AllCurrencies]) = 1, SUM(IIF(X.[TypeID] = 201, X.[Amount], NULL)),
                                           SUM(IIF(X.[TypeID] = 201, X.[AmountEUR], NULL))) AS [SellingEUR],
                                       IIF(MIN(X.[AllCurrencies]) = 1, SUM(IIF(X.[TypeID] = 101, X.[Amount], NULL)),
                                           SUM(IIF(X.[TypeID] = 101, X.[AmountEUR], NULL))) AS [BuyingEUR]
                                FROM  (SELECT Y.[TypeID], Y.[CurrencyID], Y.[Amount], Y.[AmountEUR], Y.[ExchangeRate],
                                              IIF(MIN(IIF(Y.[TypeID] = 999, NULL, Y.[CurrencyID])) OVER ()
                                                  = MAX(IIF(Y.[TypeID] = 999, NULL, Y.[CurrencyID])) OVER (), 1, 0)
                                                  AS [AllCurrencies]
                                       FROM   [booking].[BookingAmounts] AS Y
                                       WHERE  Y.[BookingRoomID] = R.[BookingRoomID]
                                       AND    Y.[Active] = 1
                                       AND    Y.[TypeID] IN (101, 201, 999)) AS X) AS A
            WHERE  R.[BookingID] = @BookingID
            AND    R.[Active] = 1
            AND    R.[Status] <> 3
            ORDER BY R.[BookingRoomID];
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (547, 241, 242, 245, 248, 295, 515, 8114, 13609)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the booking is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 1205: iki değişiklik birbirinin gecelerini bekledi. 13535: kayıt bu işlem başladıktan sonra değişti.
        IF ERROR_NUMBER() IN (1205, 13535)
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

/* Bugün iptal edilse kesilecek ceza; kayıt değiştirmez. Satır yoksa ceza yoktur. API anahtarı alışı (101) görmez. */
CREATE OR ALTER PROCEDURE [booking].[GetCancelPreview]
(
    @BookingID int,
    @UserId    int,
    @ApiKeyID  int = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    EXECUTE [booking].[RequireBookingAccess] @UserId, @ApiKeyID, 10444, @BookingID;

    SELECT R.[BookingRoomID], P.[TypeID], P.[DaysBefore], P.[DateFrom], P.[Nights], P.[CurrencyID], P.[Amount]
    FROM   [booking].[BookingRooms] AS R
           CROSS APPLY [booking].[RoomPenalties](R.[BookingRoomID], @Today, NULL) AS P
    WHERE  R.[BookingID] = @BookingID
    AND    R.[Active] = 1
    AND    R.[Status] = 1
    AND   (@ApiKeyID IS NULL OR P.[TypeID] = 201)
    ORDER BY R.[BookingRoomID], P.[TypeID];
END
GO

/* @BookingRoomIDs NULL: bütün rezervasyon; doluysa virgüllü oda listesi. Son oda da iptal olunca kapak ve uçuşlar iptal
   olur. Ceza yalnızca kesin odaya kesilir; @PenaltyNights kontratın yerine geçer (0: ceza yok) ve not ister.
   API anahtarı @RowVersion vermeyebilir. */
CREATE OR ALTER PROCEDURE [booking].[CancelBooking]
(
    @BookingID      int,
    @RowVersion     bigint        = NULL,
    @BookingRoomIDs varchar(max)  = NULL,
    @ReasonID       int           = NULL,
    @Notes          nvarchar(400) = N'',
    @PenaltyNights  smallint      = NULL,
    @UserId         int,
    @UserTerminal   varchar(60),
    @ApiKeyID       int           = NULL,
    @IsQuiet        bit           = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Version bigint, @Status tinyint, @OperatorID int, @IsAll bit = 0;

    CREATE TABLE #CancelRooms ([BookingRoomID] int NOT NULL PRIMARY KEY, [Status] tinyint NOT NULL);
    CREATE TABLE #AllotmentNights
    (
        [HotelID] int NOT NULL, [OperatorID] int NOT NULL, [StayDate] date NOT NULL, [ContractID] int NOT NULL,
        [RoomID] int NOT NULL, [Rooms] int NOT NULL
    );
    CREATE TABLE #LockHotels ([HotelID] int NOT NULL PRIMARY KEY);

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, @ApiKeyID, 10442, @BookingID;

        SET @Notes = ISNULL(TRIM(@Notes), N'');
        SET @ReasonID = IIF(@ApiKeyID IS NULL, @ReasonID, ISNULL(@ReasonID, 14956));

        IF @ReasonID IS NULL OR @ReasonID NOT BETWEEN 14952 AND 14960
            EXECUTE [system].[RaiseError] 400, 0, N'The reason of the cancellation is required.';
        IF @PenaltyNights < 0
            EXECUTE [system].[RaiseError] 400, 0, N'The penalty nights cannot be negative.';
        IF @PenaltyNights IS NOT NULL AND (@ApiKeyID IS NOT NULL OR @Notes = N'')
            EXECUTE [system].[RaiseError] 400, 0, N'A manual penalty needs a note and cannot be given with an API key.';

        BEGIN TRANSACTION;

        SELECT @Version = CONVERT(bigint, B.[Version]), @Status = B.[Status], @OperatorID = B.[OperatorID]
        FROM   [booking].[Bookings] AS B WITH (UPDLOCK, ROWLOCK)
        WHERE  B.[BookingID] = @BookingID;

        IF ISNULL(@RowVersion, IIF(@ApiKeyID IS NULL, 0, @Version)) <> @Version
            EXECUTE [system].[RaiseError] 409, 0, N'The booking was changed by another user. Please refresh it.';
        IF @Status = 3
            EXECUTE [system].[RaiseError] 422, 0, N'The booking is already cancelled.';

        INSERT INTO #CancelRooms ([BookingRoomID], [Status])
        SELECT R.[BookingRoomID], R.[Status]
        FROM   [booking].[BookingRooms] AS R
        WHERE  R.[BookingID] = @BookingID
        AND    R.[Active] = 1
        AND    R.[Status] <> 3
        AND   (@BookingRoomIDs IS NULL
               OR R.[BookingRoomID] IN (SELECT TRY_CONVERT(int, V.[value])
                                         FROM   STRING_SPLIT(@BookingRoomIDs, ',') AS V));

        IF @BookingRoomIDs IS NOT NULL
           AND (SELECT COUNT(*) FROM #CancelRooms)
               <> (SELECT COUNT(DISTINCT TRIM(V.[value])) FROM STRING_SPLIT(@BookingRoomIDs, ',') AS V)
            EXECUTE [system].[RaiseError] 422, 0, N'The room is not in this booking or it is cancelled.';

        IF EXISTS (SELECT 1
                   FROM   #CancelRooms AS C
                          INNER JOIN [booking].[BookingAmounts] AS A
                                  ON A.[BookingRoomID] = C.[BookingRoomID]
                   WHERE  A.[Active] = 1
                   AND    A.[AccountingID] > 0)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The room has been transferred to accounting and cannot be cancelled.';

        IF EXISTS (SELECT 1
                   FROM   #CancelRooms AS C
                          INNER JOIN [booking].[BookingRooms] AS R
                                  ON R.[BookingRoomID] = C.[BookingRoomID]
                   WHERE  R.[LockedBy] IS NOT NULL)
            EXECUTE [system].[RaiseError] 422, 0, N'The room is locked. Unlock it first.';

        SET @IsAll = IIF(EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS R
                                 WHERE  R.[BookingID] = @BookingID AND R.[Active] = 1 AND R.[Status] <> 3
                                 AND    NOT EXISTS (SELECT 1 FROM #CancelRooms AS C
                                                    WHERE C.[BookingRoomID] = R.[BookingRoomID])), 0, 1);

        -- Yalnızca uçuş ya da transfer içeren kayıtta oda yoktur; bütünü iptal edilirken muhasebeye bakılır.
        IF @IsAll = 1 AND EXISTS (SELECT 1 FROM [booking].[BookingAmounts] AS A
                                  WHERE  A.[BookingID] = @BookingID AND A.[BookingRoomID] IS NULL
                                  AND    A.[Active] = 1 AND A.[AccountingID] > 0)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The booking has been transferred to accounting and cannot be cancelled.';

        INSERT INTO [booking].[BookingPenalties] ([BookingID], [BookingRoomID], [KindID], [TypeID], [DaysBefore],
                                                  [DateFrom], [Nights], [CurrencyID], [Amount], [IsManual], [Notes],
                                                  [CreatedBy], [CreatedTerminal], [UpdatedBy], [UpdatedTerminal])
        SELECT @BookingID, C.[BookingRoomID], 1, P.[TypeID], P.[DaysBefore], P.[DateFrom], P.[Nights],
               P.[CurrencyID], P.[Amount], IIF(@PenaltyNights IS NULL, 0, 1), @Notes, @UserId, @UserTerminal, @UserId,
               @UserTerminal
        FROM   #CancelRooms AS C
               CROSS APPLY [booking].[RoomPenalties](C.[BookingRoomID], @Today, @PenaltyNights) AS P
        WHERE  C.[Status] = 1;

        INSERT INTO #LockHotels ([HotelID])
        SELECT DISTINCT R.[HotelID]
        FROM   #CancelRooms AS C
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = C.[BookingRoomID];

        EXECUTE [booking].[LockBookingHotels];

        INSERT INTO #AllotmentNights ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Rooms])
        SELECT R.[HotelID], @OperatorID, N.[StayDate], N.[AllotmentContractID], R.[RoomID], COUNT(*)
        FROM   #CancelRooms AS C
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = C.[BookingRoomID]
               INNER JOIN [booking].[BookingRoomNights] AS N
                       ON N.[BookingRoomID] = C.[BookingRoomID]
        WHERE  N.[AllotmentContractID] IS NOT NULL
        GROUP BY R.[HotelID], N.[StayDate], N.[AllotmentContractID], R.[RoomID];

        EXECUTE [booking].[MoveAllotments] @Direction = -1;

        UPDATE N
        SET    [AllotmentContractID] = NULL
        FROM   #CancelRooms AS C
               INNER JOIN [booking].[BookingRoomNights] AS N
                       ON N.[BookingRoomID] = C.[BookingRoomID]
        WHERE  N.[AllotmentContractID] IS NOT NULL;

        UPDATE R
        SET    [Status] = 3, [CancelledOn] = @Today, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt] = @Now
        FROM   #CancelRooms AS C
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = C.[BookingRoomID];

        IF @IsAll = 1
            UPDATE [booking].[BookingFlights]
            SET    [Status] = 3, [CancelledOn] = @Today, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = @Now
            WHERE  [BookingID] = @BookingID
            AND    [Active] = 1
            AND    [Status] <> 3;

        UPDATE [booking].[Bookings]
        SET    [Status] = IIF(@IsAll = 1, 3, [Status]), [CancelledOn] = IIF(@IsAll = 1, @Today, [CancelledOn]),
               [OptionUntil] = IIF(@IsAll = 1, NULL, [OptionUntil]), [UpdatedBy] = @UserId,
               [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        WHERE  [BookingID] = @BookingID;

        INSERT INTO [booking].[BookingChanges] ([BookingID], [BookingRoomID], [ChangeType], [ReasonID], [Notes],
                                                [Details], [ChangedBy], [ChangedTerminal])
        SELECT @BookingID, C.[BookingRoomID], 'Cancelled', @ReasonID, @Notes,
               CONCAT(N'{"old":', C.[Status], N',"new":3}'), @UserId, @UserTerminal
        FROM   #CancelRooms AS C
        UNION ALL
        SELECT @BookingID, NULL, 'Cancelled', @ReasonID, @Notes, CONCAT(N'{"old":', @Status, N',"new":3}'), @UserId,
               @UserTerminal
        WHERE  @IsAll = 1;

        EXECUTE [booking].[RequestConfirmations] @BookingID, @UserId, @UserTerminal;

        IF @IsQuiet = 0
        BEGIN
            SELECT B.[BookingID], B.[Status], CONVERT(bigint, B.[Version]) AS [RowVersion], 1 AS [RequestResult]
            FROM   [booking].[Bookings] AS B
            WHERE  B.[BookingID] = @BookingID;

            SELECT P.[BookingRoomID], P.[TypeID], P.[DaysBefore], P.[DateFrom], P.[Nights], P.[CurrencyID], P.[Amount]
            FROM   [booking].[BookingPenalties] AS P
                   INNER JOIN #CancelRooms AS C
                           ON C.[BookingRoomID] = P.[BookingRoomID]
            WHERE  P.[KindID] = 1
            AND    P.[Active] = 1
            AND   (@ApiKeyID IS NULL OR P.[TypeID] = 201)
            ORDER BY P.[BookingRoomID], P.[TypeID];
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (547, 245, 515)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the booking is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        IF ERROR_NUMBER() IN (1205, 13535)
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

/* İptal edilen odaları, kayıtlı fiyatlarıyla geri açar. Yer yoksa 422; yetkili @OverrideReason yazarak açar.
   İptal cezaları kalkar. Kapak iptalse kapak ve uçuşlar da açılır. */
CREATE OR ALTER PROCEDURE [booking].[ReopenBooking]
(
    @BookingID      int,
    @RowVersion     bigint,
    @BookingRoomIDs varchar(max)  = NULL,
    @ReasonID       int,
    @Notes          nvarchar(400) = N'',
    @OverrideReason nvarchar(400) = N'',
    @UserId         int,
    @UserTerminal   varchar(60),
    @IsQuiet        bit           = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Version bigint, @Status tinyint, @NewStatus tinyint, @OperatorID int, @CompanyID int;
    DECLARE @Voucher varchar(40), @Resource nvarchar(255), @Result int, @IsDone bit = 1, @IsForced bit = 0;

    CREATE TABLE #OpenRooms ([BookingRoomID] int NOT NULL PRIMARY KEY);
    CREATE TABLE #AllotmentNights
    (
        [HotelID] int NOT NULL, [OperatorID] int NOT NULL, [StayDate] date NOT NULL, [ContractID] int NOT NULL,
        [RoomID] int NOT NULL, [Rooms] int NOT NULL
    );
    CREATE TABLE #LockHotels ([HotelID] int NOT NULL PRIMARY KEY);

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, NULL, 10442, @BookingID;

        SET @Notes = ISNULL(TRIM(@Notes), N'');
        SET @OverrideReason = ISNULL(TRIM(@OverrideReason), N'');

        IF @ReasonID IS NULL OR @ReasonID NOT BETWEEN 14952 AND 14960
            EXECUTE [system].[RaiseError] 400, 0, N'The reason of the change is required.';

        BEGIN TRANSACTION;

        SELECT @Version = CONVERT(bigint, B.[Version]), @Status = B.[Status], @OperatorID = B.[OperatorID],
               @CompanyID = B.[CompanyID], @Voucher = B.[Voucher]
        FROM   [booking].[Bookings] AS B WITH (UPDLOCK, ROWLOCK)
        WHERE  B.[BookingID] = @BookingID;

        IF ISNULL(@RowVersion, 0) <> @Version
            EXECUTE [system].[RaiseError] 409, 0, N'The booking was changed by another user. Please refresh it.';

        SET @NewStatus = IIF(@Status = 3, 1, @Status);

        -- İptalden sonra aynı voucher yeniden gelmiş olabilir.
        IF @Status = 3 AND @Voucher <> ''
        BEGIN
            SET @Resource = CONCAT(N'booking.voucher.', @OperatorID, N'.', @CompanyID, N'.', UPPER(@Voucher));
            EXECUTE @Result = sys.sp_getapplock @Resource = @Resource, @LockMode = 'Exclusive',
                                                @LockOwner = 'Transaction', @LockTimeout = 15000;
            IF @Result < 0
                EXECUTE [system].[RaiseError] 409, 0, N'The same voucher is being saved. Please try again.';
            IF EXISTS (SELECT 1 FROM [booking].[Bookings] AS B
                       WHERE  B.[Voucher] = @Voucher AND B.[Active] = 1 AND B.[Status] <> 3
                       AND   (B.[OperatorID] = @OperatorID OR B.[CompanyID] = @CompanyID)
                       AND    B.[BookingID] <> @BookingID)
                EXECUTE [system].[RaiseError] 409, 0, N'Another booking of the operator has the same voucher.';
        END;

        INSERT INTO #OpenRooms ([BookingRoomID])
        SELECT R.[BookingRoomID]
        FROM   [booking].[BookingRooms] AS R
        WHERE  R.[BookingID] = @BookingID
        AND    R.[Active] = 1
        AND    R.[Status] = 3
        AND   (@BookingRoomIDs IS NULL
               OR R.[BookingRoomID] IN (SELECT TRY_CONVERT(int, V.[value])
                                         FROM   STRING_SPLIT(@BookingRoomIDs, ',') AS V));

        IF @BookingRoomIDs IS NOT NULL
           AND (SELECT COUNT(*) FROM #OpenRooms)
               <> (SELECT COUNT(DISTINCT TRIM(V.[value])) FROM STRING_SPLIT(@BookingRoomIDs, ',') AS V)
           OR @Status <> 3 AND NOT EXISTS (SELECT 1 FROM #OpenRooms)
            EXECUTE [system].[RaiseError] 422, 0, N'The room is not in this booking or it is not cancelled.';

        IF EXISTS (SELECT 1
                   FROM   #OpenRooms AS O
                          INNER JOIN [booking].[BookingRooms] AS R
                                  ON R.[BookingRoomID] = O.[BookingRoomID]
                   WHERE  R.[LockedBy] IS NOT NULL)
            EXECUTE [system].[RaiseError] 422, 0, N'The room is locked. Unlock it first.';

        IF @NewStatus IN (1, 5)
        BEGIN
            INSERT INTO #LockHotels ([HotelID])
            SELECT DISTINCT R.[HotelID]
            FROM   #OpenRooms AS O
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON R.[BookingRoomID] = O.[BookingRoomID];

            EXECUTE [booking].[LockBookingHotels];

            INSERT INTO #AllotmentNights ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Rooms])
            SELECT R.[HotelID], @OperatorID, N.[StayDate], V.[ContractID], R.[RoomID], COUNT(*)
            FROM   #OpenRooms AS O
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON R.[BookingRoomID] = O.[BookingRoomID]
                   INNER JOIN [booking].[BookingRoomNights] AS N
                           ON N.[BookingRoomID] = O.[BookingRoomID]
                   INNER JOIN [contract].[ContractRevisions] AS V
                           ON V.[RevisionID] = N.[SellingRevisionID]
            WHERE  R.[RoomID] IS NOT NULL
            GROUP BY R.[HotelID], N.[StayDate], V.[ContractID], R.[RoomID];

            -- Kontratı bilinmeyen gece (eskiden gelen ya da elle fiyatlı) kontenjandan düşemez.
            IF EXISTS (SELECT 1
                       FROM   #OpenRooms AS O
                              INNER JOIN [booking].[BookingRooms] AS R
                                      ON R.[BookingRoomID] = O.[BookingRoomID]
                       WHERE  R.[RoomID] IS NULL
                       OR     R.[Nights] <> (SELECT COUNT(*) FROM [booking].[BookingRoomNights] AS N
                                             WHERE  N.[BookingRoomID] = R.[BookingRoomID]
                                             AND    N.[SellingRevisionID] IS NOT NULL))
                SET @IsDone = 0;

            -- Giriş gününün release ve minimum konaklama kuralı
            IF EXISTS (SELECT 1
                       FROM   #OpenRooms AS O
                              INNER JOIN [booking].[BookingRooms] AS R
                                      ON R.[BookingRoomID] = O.[BookingRoomID]
                              INNER JOIN [booking].[BookingRoomNights] AS N
                                      ON  N.[BookingRoomID] = R.[BookingRoomID]
                                      AND N.[StayDate] = R.[ArrivalDate]
                              INNER JOIN [contract].[ContractRevisions] AS V
                                      ON V.[RevisionID] = N.[SellingRevisionID]
                              CROSS APPLY [booking].[ArrivalLimits](R.[HotelID], @OperatorID, V.[ContractID],
                                                                    R.[RoomID], R.[ArrivalDate]) AS L
                       WHERE  L.[MinStay] > R.[Nights]
                       OR     L.[ReleaseDays] > 0 AND L.[ReleaseDays] > DATEDIFF(DAY, @Today, R.[ArrivalDate]))
                SET @IsDone = 0;

            IF @IsDone = 1 AND EXISTS (SELECT 1 FROM #AllotmentNights)
            BEGIN
                SAVE TRANSACTION [BookingHold];
                EXECUTE [booking].[MoveAllotments] @Direction = 1, @IsDone = @IsDone OUTPUT;
                IF @IsDone = 0
                    ROLLBACK TRANSACTION [BookingHold];
            END;

            IF @IsDone = 0
            BEGIN
                IF @OverrideReason = N''
                    EXECUTE [system].[RaiseError] 422, 0,
                        N'Not available (allotment, release or minimum stay). A supervisor can open it with a reason.';
                EXECUTE [system].[RequireGrant] @UserId, 10294, 10440;
                EXECUTE [booking].[MoveAllotments] @Direction = 1, @Force = 1;
                SET @IsForced = 1;
            END;

            UPDATE N
            SET    [AllotmentContractID] = V.[ContractID]
            FROM   #OpenRooms AS O
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON  R.[BookingRoomID] = O.[BookingRoomID]
                           AND R.[RoomID] IS NOT NULL
                   INNER JOIN [booking].[BookingRoomNights] AS N
                           ON N.[BookingRoomID] = O.[BookingRoomID]
                   INNER JOIN [contract].[ContractRevisions] AS V
                           ON V.[RevisionID] = N.[SellingRevisionID];
        END;

        UPDATE R
        SET    [Status] = @NewStatus, [CancelledOn] = NULL, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt] = @Now
        FROM   #OpenRooms AS O
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = O.[BookingRoomID];

        UPDATE P
        SET    [Active] = 0, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        FROM   #OpenRooms AS O
               INNER JOIN [booking].[BookingPenalties] AS P
                       ON P.[BookingRoomID] = O.[BookingRoomID]
        WHERE  P.[BookingID] = @BookingID
        AND    P.[KindID] = 1
        AND    P.[Active] = 1;

        IF @Status = 3
            UPDATE [booking].[BookingFlights]
            SET    [Status] = @NewStatus, [CancelledOn] = NULL, [UpdatedBy] = @UserId,
                   [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            WHERE  [BookingID] = @BookingID
            AND    [Active] = 1
            AND    [Status] = 3;

        UPDATE [booking].[Bookings]
        SET    [Status] = @NewStatus, [CancelledOn] = NULL, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt] = @Now
        WHERE  [BookingID] = @BookingID;

        INSERT INTO [booking].[BookingChanges] ([BookingID], [BookingRoomID], [ChangeType], [ReasonID], [Notes],
                                                [Details], [ChangedBy], [ChangedTerminal])
        SELECT @BookingID, C.[BookingRoomID], C.[ChangeType], @ReasonID, C.[Notes],
               CONCAT(N'{"old":3,"new":', @NewStatus, N'}'), @UserId, @UserTerminal
        FROM  (SELECT O.[BookingRoomID], 'Reopened' AS [ChangeType], @Notes AS [Notes] FROM #OpenRooms AS O
               UNION ALL
               SELECT NULL, 'Reopened', @Notes WHERE @Status = 3
               UNION ALL
               SELECT O.[BookingRoomID], 'Overbooked', @OverrideReason FROM #OpenRooms AS O WHERE @IsForced = 1) AS C;

        EXECUTE [booking].[RequestConfirmations] @BookingID, @UserId, @UserTerminal;

        IF @IsQuiet = 0
        BEGIN
            SELECT B.[BookingID], B.[Status], CONVERT(bigint, B.[Version]) AS [RowVersion], 1 AS [RequestResult]
            FROM   [booking].[Bookings] AS B
            WHERE  B.[BookingID] = @BookingID;
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (547, 245, 515)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the booking is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        IF ERROR_NUMBER() IN (1205, 13535)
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

/* Gelmeyen misafir. Alış ve satış için ayrı gece sayısı; ikisi de 0 ise no-show kaldırılır. @DateFrom verilmezse ya da
   girişten önceyse ilk geceden başlar. Ceza o gecelerin fiyatıdır. Oda kesin kalır, kontenjan bırakılmaz, odanın tutarı
   değişmez (eski kural). @IsOneWayTransfer yalnızca işarettir; transfer tutarı transferle birlikte hesaplanır. */
CREATE OR ALTER PROCEDURE [booking].[SetNoShow]
(
    @BookingID        int,
    @RowVersion       bigint,
    @BookingRoomID    int,
    @BuyingNights     smallint      = 0,
    @SellingNights    smallint      = 0,
    @DateFrom         date          = NULL,
    @IsOneWayTransfer tinyint       = 0,
    @Notes            nvarchar(400) = N'',
    @UserId           int,
    @UserTerminal     varchar(60),
    @IsQuiet          bit           = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @Version bigint, @ArrivalDate date, @DepartureDate date, @LockedBy int;

    BEGIN TRY
        EXECUTE [booking].[RequireBookingAccess] @UserId, NULL, 10442, @BookingID;

        SELECT @BuyingNights = ISNULL(@BuyingNights, 0), @SellingNights = ISNULL(@SellingNights, 0),
               @IsOneWayTransfer = ISNULL(@IsOneWayTransfer, 0),
               @Notes = ISNULL(TRIM(@Notes), N'');

        BEGIN TRANSACTION;

        SELECT @Version = CONVERT(bigint, B.[Version])
        FROM   [booking].[Bookings] AS B WITH (UPDLOCK, ROWLOCK)
        WHERE  B.[BookingID] = @BookingID;

        IF ISNULL(@RowVersion, 0) <> @Version
            EXECUTE [system].[RaiseError] 409, 0, N'The booking was changed by another user. Please refresh it.';

        SELECT @ArrivalDate = R.[ArrivalDate], @DepartureDate = R.[DepartureDate], @LockedBy = R.[LockedBy]
        FROM   [booking].[BookingRooms] AS R
        WHERE  R.[BookingRoomID] = @BookingRoomID
        AND    R.[BookingID] = @BookingID
        AND    R.[Active] = 1
        AND    R.[Status] = 1;

        IF @ArrivalDate IS NULL
            EXECUTE [system].[RaiseError] 422, 0, N'No-show can be set only for a confirmed room of the booking.';
        IF @LockedBy IS NOT NULL
            EXECUTE [system].[RaiseError] 422, 0, N'The room is locked. Unlock it first.';
        IF @ArrivalDate > @Today
            EXECUTE [system].[RaiseError] 422, 0, N'No-show cannot be set before the arrival date.';

        SET @DateFrom = IIF(@DateFrom IS NULL OR @DateFrom < @ArrivalDate, @ArrivalDate, @DateFrom);

        IF @BuyingNights < 0 OR @SellingNights < 0 OR @DateFrom >= @DepartureDate
           OR DATEADD(DAY, IIF(@BuyingNights > @SellingNights, @BuyingNights, @SellingNights), @DateFrom)
              > @DepartureDate
            EXECUTE [system].[RaiseError] 400, 0, N'The no-show nights are outside of the stay.';

        UPDATE [booking].[BookingPenalties]
        SET    [Active] = 0, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        WHERE  [BookingID] = @BookingID
        AND    [BookingRoomID] = @BookingRoomID
        AND    [KindID] = 2
        AND    [Active] = 1;

        INSERT INTO [booking].[BookingPenalties] ([BookingID], [BookingRoomID], [KindID], [TypeID], [DateFrom],
                                                  [Nights], [CurrencyID], [Amount], [IsManual], [IsOneWayTransfer],
                                                  [Notes], [CreatedBy], [CreatedTerminal], [UpdatedBy],
                                                  [UpdatedTerminal])
        SELECT @BookingID, @BookingRoomID, 2, T.[TypeID], @DateFrom, COUNT(*), P.[CurrencyID], SUM(P.[Amount]), 1,
               @IsOneWayTransfer, @Notes, @UserId, @UserTerminal, @UserId, @UserTerminal
        FROM  (VALUES (101, @BuyingNights), (201, @SellingNights)) AS T ([TypeID], [Nights])
               INNER JOIN [booking].[BookingRoomNights] AS N
                       ON  N.[BookingRoomID] = @BookingRoomID
                       AND N.[StayDate] >= @DateFrom
                       AND N.[StayDate] < DATEADD(DAY, T.[Nights], @DateFrom)
               CROSS APPLY (SELECT IIF(T.[TypeID] = 101, N.[BuyingAmount], N.[SellingAmount]) AS [Amount],
                                   IIF(T.[TypeID] = 101, N.[BuyingCurrencyID], N.[SellingCurrencyID])
                                       AS [CurrencyID]) AS P
        WHERE  P.[Amount] IS NOT NULL
        GROUP BY T.[TypeID], P.[CurrencyID];

        UPDATE [booking].[Bookings]
        SET    [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
        WHERE  [BookingID] = @BookingID;

        INSERT INTO [booking].[BookingChanges] ([BookingID], [BookingRoomID], [ChangeType], [Notes], [Details],
                                                [ChangedBy], [ChangedTerminal])
        VALUES (@BookingID, @BookingRoomID, 'NoShow', @Notes,
                CONCAT(N'{"new":{"buyingNights":', @BuyingNights, N',"sellingNights":', @SellingNights,
                       N',"dateFrom":"', CONVERT(char(10), @DateFrom, 23), N'"}}'), @UserId, @UserTerminal);

        IF @IsQuiet = 0
        BEGIN
            SELECT B.[BookingID], B.[Status], CONVERT(bigint, B.[Version]) AS [RowVersion], 1 AS [RequestResult]
            FROM   [booking].[Bookings] AS B
            WHERE  B.[BookingID] = @BookingID;

            SELECT P.[TypeID], P.[DateFrom], P.[Nights], P.[CurrencyID], P.[Amount]
            FROM   [booking].[BookingPenalties] AS P
            WHERE  P.[BookingID] = @BookingID
            AND    P.[BookingRoomID] = @BookingRoomID
            AND    P.[KindID] = 2
            AND    P.[Active] = 1
            ORDER BY P.[TypeID];
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (547, 245, 515)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the booking is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        IF ERROR_NUMBER() IN (1205, 13535)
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

/* Süresi dolan opsiyonları iptal eder ve kontenjanı bırakır; ceza kesilmez. Her rezervasyon ayrı transaction'dır: o
   anda düzenlenen ya da işlenemeyen kayıt ötekileri durdurmaz, sonraki turda yeniden denenir. Oteli 2 saniye
   kilitlenemeyen kaydın otelindeki öteki opsiyonlar da o turda beklenmez. Bir turda en çok 200 kayıt. Giriş kapalıyken
   bir şey yapmaz. Hata veren kayıt sıranın sonuna geçer ([OptionFailures]) ve aynı hatası günde bir kez loglanır.
   Sonuç: iptal edilen (Expired) ve sonraki tura kalan (Skipped) rezervasyon sayısı. */
CREATE OR ALTER PROCEDURE [booking].[ExpireOptions]
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Now datetime2(0) = SYSUTCDATETIME();
    DECLARE @BookingID int, @Expired int = 0, @Skipped int = 0, @Outer int = @@TRANCOUNT, @IsLogged bit;

    CREATE TABLE #Due ([BookingID] int NOT NULL PRIMARY KEY, [OptionUntil] datetime2(0) NOT NULL,
                       [Attempts] int NOT NULL);
    CREATE TABLE #Expired ([BookingID] int NOT NULL PRIMARY KEY, [OperatorID] int NULL);
    CREATE TABLE #AllotmentNights
    (
        [HotelID] int NOT NULL, [OperatorID] int NOT NULL, [StayDate] date NOT NULL, [ContractID] int NOT NULL,
        [RoomID] int NOT NULL, [Rooms] int NOT NULL
    );
    CREATE TABLE #LockHotels ([HotelID] int NOT NULL PRIMARY KEY);

    DELETE F
    FROM   [booking].[OptionFailures] AS F
    WHERE  NOT EXISTS (SELECT 1 FROM [booking].[Bookings] AS B
                       WHERE  B.[BookingID] = F.[BookingID]
                       AND    B.[Status] = 5
                       AND    B.[Active] = 1
                       AND    B.[OptionUntil] <= @Now);

    INSERT INTO #Due ([BookingID], [OptionUntil], [Attempts])
    SELECT TOP (200) B.[BookingID], B.[OptionUntil], ISNULL(F.[Attempts], 0)
    FROM   [booking].[Bookings] AS B
           LEFT JOIN [booking].[OptionFailures] AS F
                  ON F.[BookingID] = B.[BookingID]
    WHERE  B.[Status] = 5
    AND    B.[Active] = 1
    AND    B.[OptionUntil] <= @Now
    AND    EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
    ORDER BY ISNULL(F.[Attempts], 0), B.[OptionUntil];

    SET @BookingID = (SELECT TOP (1) D.[BookingID] FROM #Due AS D
                      ORDER BY D.[Attempts], D.[OptionUntil], D.[BookingID]);

    WHILE @BookingID IS NOT NULL   -- süresi dolan kayıt sayısı kadar (en çok 200)
    BEGIN
        DELETE FROM #Due WHERE [BookingID] = @BookingID;
        DELETE FROM #Expired;
        DELETE FROM #AllotmentNights;
        DELETE FROM #LockHotels;

        BEGIN TRY
            BEGIN TRANSACTION;

            INSERT INTO #Expired ([BookingID], [OperatorID])
            SELECT B.[BookingID], B.[OperatorID]
            FROM   [booking].[Bookings] AS B WITH (UPDLOCK, ROWLOCK, READPAST)
            WHERE  B.[BookingID] = @BookingID
            AND    B.[Status] = 5
            AND    B.[Active] = 1
            AND    B.[OptionUntil] <= @Now;

            SET @Skipped += IIF(@@ROWCOUNT = 0, 1, 0);

            INSERT INTO #LockHotels ([HotelID])
            SELECT DISTINCT R.[HotelID]
            FROM   #Expired AS X
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON  R.[BookingID] = X.[BookingID]
                           AND R.[Active] = 1;

            EXECUTE [booking].[LockBookingHotels] @LockTimeout = 2000;

            INSERT INTO #AllotmentNights ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Rooms])
            SELECT R.[HotelID], X.[OperatorID], N.[StayDate], N.[AllotmentContractID], R.[RoomID], COUNT(*)
            FROM   #Expired AS X
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON  R.[BookingID] = X.[BookingID]
                           AND R.[Active] = 1
                   INNER JOIN [booking].[BookingRoomNights] AS N
                           ON N.[BookingRoomID] = R.[BookingRoomID]
            WHERE  N.[AllotmentContractID] IS NOT NULL
            GROUP BY R.[HotelID], X.[OperatorID], N.[StayDate], N.[AllotmentContractID], R.[RoomID];

            EXECUTE [booking].[MoveAllotments] @Direction = -1;

            UPDATE N
            SET    [AllotmentContractID] = NULL
            FROM   #Expired AS X
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON R.[BookingID] = X.[BookingID]
                   INNER JOIN [booking].[BookingRoomNights] AS N
                           ON N.[BookingRoomID] = R.[BookingRoomID]
            WHERE  N.[AllotmentContractID] IS NOT NULL;

            UPDATE R
            SET    [Status] = 3, [CancelledOn] = @Today, [UpdatedBy] = NULL, [UpdatedTerminal] = 'HVSERVER',
                   [UpdatedAt] = @Now
            FROM   #Expired AS X
                   INNER JOIN [booking].[BookingRooms] AS R
                           ON R.[BookingID] = X.[BookingID]
            WHERE  R.[Active] = 1
            AND    R.[Status] <> 3;

            UPDATE F
            SET    [Status] = 3, [CancelledOn] = @Today, [UpdatedBy] = NULL, [UpdatedTerminal] = 'HVSERVER',
                   [UpdatedAt] = @Now
            FROM   #Expired AS X
                   INNER JOIN [booking].[BookingFlights] AS F
                           ON F.[BookingID] = X.[BookingID]
            WHERE  F.[Active] = 1
            AND    F.[Status] <> 3;

            -- [OptionUntil] kalır: ne zaman dolduğu görünsün.
            UPDATE B
            SET    [Status] = 3, [CancelledOn] = @Today, [UpdatedBy] = NULL, [UpdatedTerminal] = 'HVSERVER',
                   [UpdatedAt] = @Now
            FROM   #Expired AS X
                   INNER JOIN [booking].[Bookings] AS B
                           ON B.[BookingID] = X.[BookingID];

            INSERT INTO [booking].[BookingChanges] ([BookingID], [ChangeType], [Details], [ChangedTerminal])
            SELECT X.[BookingID], 'OptionExpired', N'{"old":5,"new":3}', 'HVSERVER'
            FROM   #Expired AS X;

            SET @Expired += (SELECT COUNT(*) FROM #Expired);
            COMMIT TRANSACTION;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            IF ERROR_NUMBER() NOT IN (50409, 1205, 13535)
            BEGIN
                SET @IsLogged = IIF(EXISTS (SELECT 1 FROM [booking].[OptionFailures] AS F
                                            WHERE  F.[BookingID] = @BookingID
                                            AND    F.[ErrorNumber] = ERROR_NUMBER()
                                            AND    F.[ErrorLine] = ERROR_LINE()
                                            AND    F.[LoggedAt] > DATEADD(DAY, -1, @Now)), 1, 0);

                UPDATE F
                SET    [Attempts] += 1, [ErrorNumber] = ERROR_NUMBER(), [ErrorLine] = ERROR_LINE(), [LastAt] = @Now,
                       [LoggedAt] = IIF(@IsLogged = 1, F.[LoggedAt], @Now)
                FROM   [booking].[OptionFailures] AS F
                WHERE  F.[BookingID] = @BookingID;

                IF @@ROWCOUNT = 0
                    INSERT INTO [booking].[OptionFailures] ([BookingID], [ErrorNumber], [ErrorLine], [LastAt],
                                                              [LoggedAt])
                    SELECT @BookingID, ERROR_NUMBER(), ERROR_LINE(), @Now, @Now
                    WHERE  NOT EXISTS (SELECT 1 FROM [booking].[OptionFailures] AS F WITH (UPDLOCK, HOLDLOCK)
                                       WHERE F.[BookingID] = @BookingID);

                IF @IsLogged = 0
                    EXECUTE [system].[ErrorLoger];
            END;
            IF @Outer > 0
                THROW;   -- dıştaki transaction da geri alındı; çağıran bilmelidir

            SET @Skipped += 1;

            IF ERROR_NUMBER() = 50409
            BEGIN
                DELETE D
                FROM   #Due AS D
                WHERE  EXISTS (SELECT 1
                               FROM   [booking].[BookingRooms] AS R
                                      INNER JOIN [booking].[BookingRooms] AS S
                                              ON  S.[HotelID] = R.[HotelID]
                                              AND S.[BookingID] = @BookingID
                                              AND S.[Active] = 1
                               WHERE  R.[BookingID] = D.[BookingID]
                               AND    R.[Active] = 1);
                SET @Skipped += @@ROWCOUNT;
            END;
        END CATCH;

        SET @BookingID = (SELECT TOP (1) D.[BookingID] FROM #Due AS D
                          ORDER BY D.[Attempts], D.[OptionUntil], D.[BookingID]);
    END;

    SELECT @Expired AS [Expired], @Skipped AS [Skipped];
END
GO

/* Satış günündeki kuru boş kalan tutarları, o güne kadarki bültenler okununca doldurur. Dolu kura dokunmaz.
   @IsJob 1 (servis görevi): rezervasyon girişi kapalıyken bir şey yapmaz; o dönemde kuru aktarım (128) yazar ve ikisi
   aynı anda çalışmamalıdır. Elle çağrı (varsayılan 0) her zaman çalışır.
   Sonuç: doldurulan (Filled) ve döviz listede olmadığı için doldurulamayan (Missing) satır sayısı. */
CREATE OR ALTER PROCEDURE [booking].[FillBookingRates]
(
    @IsJob bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ReadyTo date = [system].[ExchangeRatesReadyTo]();
    DECLARE @Filled int;

    IF @IsJob = 1
       AND NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                       WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
    BEGIN
        SELECT 0 AS [Filled], 0 AS [Missing];
        RETURN;
    END;

    BEGIN TRY
        UPDATE A
        SET    [RateDate] = C.[RateDate], [ExchangeRate] = C.[Buying], [EuroRate] = E.[Buying], [UpdatedBy] = NULL,
               [UpdatedTerminal] = 'HVSERVER', [UpdatedAt] = SYSUTCDATETIME()
        FROM   [booking].[BookingAmounts] AS A
               INNER JOIN [booking].[Bookings] AS B
                       ON B.[BookingID] = A.[BookingID]
               LEFT JOIN [booking].[BookingRooms] AS R
                      ON R.[BookingRoomID] = A.[BookingRoomID]
               CROSS APPLY (SELECT ISNULL(R.[SoldDate], B.[SoldDate]) AS [SoldDate]) AS S
               CROSS APPLY [system].[ExchangeRateOn](S.[SoldDate], A.[CurrencyID]) AS C
               CROSS APPLY [system].[ExchangeRateOn](S.[SoldDate], 30059) AS E
        WHERE  A.[Active] = 1
        AND    A.[ExchangeRate] IS NULL
        AND    S.[SoldDate] <= @ReadyTo
        AND    C.[Buying] > 0
        AND    E.[Buying] > 0;

        SET @Filled = @@ROWCOUNT;

        -- Missing: bültenleri okunduğu hâlde kuru olmayan tutar; dövizi kur listesinde değildir (126 RateCurrencies).
        SELECT @Filled AS [Filled], COUNT(*) AS [Missing]
        FROM   [booking].[BookingAmounts] AS A
               INNER JOIN [booking].[Bookings] AS B
                       ON B.[BookingID] = A.[BookingID]
               LEFT JOIN [booking].[BookingRooms] AS R
                      ON R.[BookingRoomID] = A.[BookingRoomID]
        WHERE  A.[Active] = 1
        AND    A.[ExchangeRate] IS NULL
        AND    ISNULL(R.[SoldDate], B.[SoldDate]) <= @ReadyTo;
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO
