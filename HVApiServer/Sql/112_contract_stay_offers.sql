/* ============================================================================
   HappyVerse - Satış sorgusu: kontrat seçimi, misafir eşleştirme ve satış denetimi (26.12.2026)
   Tekrar çalıştırılabilir. Önce 104 ve 106 çalışmış olmalıdır.

   [contract].[FillStayOffers]  bir otelde satılabilecek odaları bulur, #StayOffers'a yazar. İç yordam.
   [contract].[GetStayOffers]   aynı sonucu döndürür. Rezervasyon anındaki denetim ve HVApiServer'ın bellekteki
                                hesabının ölçütü budur; entegratör aramaları buraya gelmez.

   Kontrat  : Yayındaki, dışa açık ve satış günü uyan revizyon; operatör kontratın sahibidir ya da açık paylaşımı
              vardır. Misafirin ülkesi verildiyse kontratın pazarında olmalıdır. Satış kontratının (13807) alış fiyatı
              bağlı alış kontratından, bağlı kontrat satılamıyorsa otelin uyan alış kontratından gelir; o da yoksa
              satılmaz. Alışa bağlanmamış satış kontratının alış fiyatı kendi fiyatıdır. Satışı ayrı olmayan
              alış kontratı (13806) kendi fiyatıyla satılır.
   Misafir  : Yaşı odanın en büyük çocuk yaşından küçük olan çocuk, kontratın bebek yaşından küçük olan bebektir;
              diğerleri yetişkindir. Çocuk kombinasyonu olmayan odada sınır 17'dir; oda yine de çocuk kabul ediyorsa
              ([ChildMax] > 0) çocuklar yetişkin kombinasyonuyla satılır, etmiyorsa satılmaz.
              [ExtraInfant] odada bebek, sığıyorsa kombinasyona girmez. Çocuklar yaşa göre büyükten küçüğe sıralanır
              ([ChildrenID] 21923: küçükten büyüğe).
   Kontenjan: Operatörün satırı izin vermelidir; satırı olmayan gün satılmaz. Kontratın genel satırı yalnızca satan
              operatör kontratın sahibiyse aranır, paylaşılan operatörün satışını engellemez (karar 28.12.2026).
              Serbest satış kontratında (Contracts.IsFreeSale) sayı aranmaz, [FreeRooms] 999 döner; diğer kurallar
              geçerlidir. İşaretsiz kontratta 0 kontenjan "yer yok" demektir.
              Yalnızca konaklanan geceler aranır, çıkış günü aranmaz (karar 26.12.2026; eski sistem onu da arıyordu).
              Minimum konaklama ve release giriş gününden okunur.
   [State]  : 0 satılabilir   1 kombinasyon yok   2 fiyat yok   3 oda operatöre kapalı   4 kontenjan satırı eksik
              5 stop sale   6 minimum konaklama   7 release   8 kontenjan yetersiz   9 pansiyon kontratta yok
   İki kontrat: Konaklamayı tek kontrat kapsamıyorsa uç uca gelen iki kontrat birlikte satılır: girişi kapsayan
              kontratın bittiği günün ertesinde başlayan, para birimi aynı, odası ortak olan kontrat. Biri satış,
              diğeri alış kontratı olabilir. Ülke verilmediyse pazarları kesişmelidir. İkinci kontrat [Next...]
              sütunlarındadır; [BoardID]
              ilk kontratınkidir, pansiyonlar farklı olabilir (karar 26.12.2026). Her kontrat kendi gecelerinde satışa
              izin vermelidir. Üç kontrata yayılan konaklama bulunmaz. Fiyatı bulan kombinasyon her kontratın kendi yaş
              sınırlarıyladır; aksiyonlardaki yetişkin ve çocuk sayısı eski sistemdeki gibi ilk kontratınkidir.
   Ayrıntı  : @IsDetailed 1 ise fiyatın geceleri ve uygulanan aksiyonlar da yazılır (fiyat sorgusu, Sql\118).
   Eski karşılığı: HAPPYBOOKS.calculation.Rates ve HAPPYCONTRACTS.shares.GetBookingRestrictions. Karşılaştırma:
              HVTests\Sql\K112_compare_old_stay_offers.sql
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Çağıran #StayOffers'ı oluşturur (sütunlar [GetStayOffers]'taki gibidir). @RoomID NULL: bütün odalar. @BoardID NULL:
   kontratın pansiyonu. @AdultAges boş olabilir; doluysa yetişkin sayısı kadar yaş taşır (Senior indirimi için).
   @IsDetailed 1: çağıranın oluşturduğu #StayNights ve #StayActions da doldurulur (sütunlar [CalcStayPrices] @View 2 ve
   3'teki gibidir); [StayID] satışta OfferID * 2 - 1, alışta OfferID * 2'dir. */
CREATE OR ALTER PROCEDURE [contract].[FillStayOffers]
(
    @OperatorID    int,
    @HotelID       int,
    @RoomID        int          = NULL,
    @BoardID       int          = NULL,
    @CountryID     int          = NULL,
    @SoldDate      date,
    @ArrivalDate   date,
    @Nights        smallint,
    @Rooms         smallint     = 1,
    @Adult         smallint,
    @AdultAges     varchar(100) = '',
    @ChildAges     varchar(100) = '',
    @IsHoneymoon   tinyint      = 0,
    @IsCompanyCard tinyint      = 0,
    @IsExpedient   tinyint      = 0,
    @IsDetailed    bit          = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @LastNight date = DATEADD(DAY, @Nights - 1, @ArrivalDate);
    DECLARE @Stays [contract].[StayList];
    DECLARE @Nexts [contract].[StayNextList];
    DECLARE @Total  int;

    CREATE TABLE #Revisions
    (
        [RevisionID]       int NOT NULL PRIMARY KEY,
        [ContractID]       int NOT NULL,
        [Part]             tinyint NOT NULL,   -- 0 bütün konaklama, 1 yalnızca başı, 2 yalnızca sonu
        [DateFrom]         date NOT NULL,
        [DateTo]           date NOT NULL,
        [OperatorID]       int NOT NULL,
        [UsageID]          int NOT NULL,
        [BuyingContractID] int NULL,
        [BoardID]          int NOT NULL,
        [CurrencyID]       int NOT NULL,
        [ChildrenID]       int NOT NULL,
        [InfantAge]        decimal(5, 2) NOT NULL,
        [IsFreeSale]       tinyint NOT NULL
    );

    -- [Age] NULL: yaşı bilinmeyen yetişkin
    CREATE TABLE #People ([No] int NOT NULL PRIMARY KEY, [Age] int NULL);

    -- Bir revizyonun bir odası: misafirler burada sayılır. Alış ve satış ayrı satırdır.
    CREATE TABLE #Sides
    (
        [RevisionID]     int           NOT NULL,
        [RoomID]         int           NOT NULL,
        [ContractRoomID] int           NOT NULL,
        [ChildrenID]     int           NOT NULL,
        [MaxAge]         numeric(6, 2) NOT NULL,
        [InfantAge]      decimal(5, 2) NOT NULL,
        [ExtraInfant]    tinyint       NOT NULL,
        [InfantMax]      tinyint       NOT NULL,
        [ChildrenAsAdult] bit          NOT NULL,
        [Adult]          smallint      NOT NULL DEFAULT ((0)),
        [Child]          smallint      NOT NULL DEFAULT ((0)),
        [Infant]         smallint      NOT NULL DEFAULT ((0)),
        [ContractPaxID]  int           NULL,
        [ChildAges]      varchar(100)  NOT NULL DEFAULT (''),
        PRIMARY KEY ([RevisionID], [RoomID])
    );

    CREATE TABLE #Totals
    (
        [StayID]     int            NOT NULL PRIMARY KEY,
        [IsPriced]   int            NOT NULL,
        [BaseTotal]  numeric(38, 3) NOT NULL,
        [FinalTotal] numeric(38, 3) NOT NULL
    );

    /* ---------- Kontratlar ---------- */
    INSERT INTO #Revisions ([ContractID], [RevisionID], [Part], [DateFrom], [DateTo], [OperatorID], [UsageID],
                            [BuyingContractID], [BoardID], [CurrencyID], [ChildrenID], [InfantAge], [IsFreeSale])
    SELECT C.[ContractID], R.[RevisionID], V.[Part], R.[DateFrom], R.[DateTo], C.[OperatorID], C.[UsageID],
           C.[BuyingContractID], C.[BoardID], C.[CurrencyID], C.[ChildrenID], C.[InfantAge],
           C.[IsFreeSale]
    FROM   [contract].[Contracts] AS C
           CROSS JOIN (VALUES (0), (1), (2)) AS V ([Part])
           CROSS APPLY (SELECT TOP (1) X.[RevisionID], X.[DateFrom], X.[DateTo]
                        FROM   [contract].[ContractRevisions] AS X
                        WHERE  X.[ContractID] = C.[ContractID]
                        AND    X.[Active] = 1
                        AND    X.[Status] = 1
                        AND    X.[SalesFrom] <= @SoldDate
                        AND    X.[SalesTo] >= @SoldDate
                        AND    X.[DateFrom] <= @LastNight
                        AND    X.[DateTo] >= @ArrivalDate
                        AND    V.[Part] = CASE WHEN X.[DateFrom] <= @ArrivalDate AND X.[DateTo] >= @LastNight THEN 0
                                               WHEN X.[DateFrom] <= @ArrivalDate THEN 1
                                               WHEN X.[DateTo] >= @LastNight THEN 2 END
                        ORDER BY X.[RevisionNo] DESC) AS R
    WHERE  C.[HotelID] = @HotelID
    AND    C.[Active] = 1
    AND    C.[IsExporting] = 1
    AND    (C.[OperatorID] = @OperatorID
            OR EXISTS (SELECT 1 FROM [contract].[ContractShares] AS S
                       WHERE  S.[ContractID] = C.[ContractID]
                       AND    S.[OperatorID] = @OperatorID
                       AND    S.[Active] = 1
                       AND    S.[IsExporting] = 1))
    AND    (@CountryID IS NULL
            OR EXISTS (SELECT 1 FROM [contract].[ContractMarkets] AS M
                       WHERE  M.[ContractID] = C.[ContractID]
                       AND    M.[CountryID] = @CountryID
                       AND    M.[Active] = 1));

    -- Bütün konaklamayı kapsayan kontratın parçaya ihtiyacı yoktur.
    DELETE R
    FROM   #Revisions AS R
    WHERE  R.[Part] <> 0
    AND    EXISTS (SELECT 1 FROM #Revisions AS X WHERE X.[ContractID] = R.[ContractID] AND X.[Part] = 0);

    /* ---------- Satış ve alış eşleri ---------- */
    INSERT INTO #StayOffers ([OfferID], [ContractID], [RevisionID], [BuyingContractID], [BuyingRevisionID], [RoomID],
                             [BoardID], [CurrencyID])
    SELECT ROW_NUMBER() OVER (ORDER BY S.[ContractID], K.[Order], K.[RoomID]), S.[ContractID], S.[RevisionID],
           B.[ContractID], B.[RevisionID], K.[RoomID], ISNULL(@BoardID, S.[BoardID]), S.[CurrencyID]
    FROM   #Revisions AS S
           INNER JOIN [contract].[ContractRooms] AS K
                   ON  K.[RevisionID] = S.[RevisionID]
                   AND K.[Active] = 1
                   AND (@RoomID IS NULL OR K.[RoomID] = @RoomID)
           OUTER APPLY (SELECT TOP (1) X.[ContractID], X.[RevisionID]
                        FROM   #Revisions AS X
                        WHERE  X.[Part] = 0
                        AND    ((S.[UsageID] = 13806 OR S.[BuyingContractID] IS NULL)
                                AND X.[ContractID] = S.[ContractID]
                                OR S.[BuyingContractID] IS NOT NULL AND X.[UsageID] = 13806)
                        AND    EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS Y
                                       WHERE  Y.[RevisionID] = X.[RevisionID]
                                       AND    Y.[RoomID] = K.[RoomID]
                                       AND    Y.[Active] = 1)
                        ORDER BY IIF(X.[ContractID] = S.[BuyingContractID], 0, 1), X.[ContractID] DESC) AS B
    WHERE  S.[Part] = 0
    AND    (S.[UsageID] = 13807
            OR NOT EXISTS (SELECT 1 FROM #Revisions AS Z
                           WHERE Z.[BuyingContractID] = S.[ContractID] AND Z.[Part] = 0));

    /* ---------- Uç uca gelen iki kontrat ---------- */
    SET @Total = (SELECT COUNT(*) FROM #StayOffers);

    INSERT INTO #StayOffers ([OfferID], [ContractID], [RevisionID], [BuyingContractID], [BuyingRevisionID], [RoomID],
                             [BoardID], [CurrencyID], [NextContractID], [NextRevisionID], [NextDate], [NextBoardID],
                             [NextBuyingContractID], [NextBuyingRevisionID])
    SELECT @Total + ROW_NUMBER() OVER (ORDER BY S.[ContractID], T.[ContractID], K.[Order], K.[RoomID]),
           S.[ContractID], S.[RevisionID], B.[ContractID], B.[RevisionID], K.[RoomID], ISNULL(@BoardID, S.[BoardID]),
           S.[CurrencyID], T.[ContractID], T.[RevisionID], T.[DateFrom], T.[BoardID], D.[ContractID], D.[RevisionID]
    FROM   #Revisions AS S
           INNER JOIN #Revisions AS T
                   ON  T.[Part] = 2
                   AND T.[ContractID] <> S.[ContractID]
                   AND T.[DateFrom] = DATEADD(DAY, 1, S.[DateTo])
                   AND T.[CurrencyID] = S.[CurrencyID]
           INNER JOIN [contract].[ContractRooms] AS K
                   ON  K.[RevisionID] = S.[RevisionID]
                   AND K.[Active] = 1
                   AND (@RoomID IS NULL OR K.[RoomID] = @RoomID)
           INNER JOIN [contract].[ContractRooms] AS L
                   ON  L.[RevisionID] = T.[RevisionID]
                   AND L.[RoomID] = K.[RoomID]
                   AND L.[Active] = 1
           OUTER APPLY (SELECT TOP (1) X.[ContractID], X.[RevisionID]
                        FROM   #Revisions AS X
                        WHERE  X.[Part] <> 2
                        AND    X.[DateTo] >= S.[DateTo]
                        AND    ((S.[UsageID] = 13806 OR S.[BuyingContractID] IS NULL)
                                AND X.[RevisionID] = S.[RevisionID]
                                OR S.[UsageID] = 13807 AND S.[BuyingContractID] IS NOT NULL AND X.[UsageID] = 13806)
                        AND    EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS Y
                                       WHERE  Y.[RevisionID] = X.[RevisionID]
                                       AND    Y.[RoomID] = K.[RoomID]
                                       AND    Y.[Active] = 1)
                        ORDER BY IIF(X.[ContractID] = S.[BuyingContractID], 0, 1), X.[ContractID] DESC) AS B
           OUTER APPLY (SELECT TOP (1) X.[ContractID], X.[RevisionID]
                        FROM   #Revisions AS X
                        WHERE  X.[Part] <> 1
                        AND    X.[DateFrom] <= T.[DateFrom]
                        AND    ((T.[UsageID] = 13806 OR T.[BuyingContractID] IS NULL)
                                AND X.[RevisionID] = T.[RevisionID]
                                OR T.[UsageID] = 13807 AND T.[BuyingContractID] IS NOT NULL AND X.[UsageID] = 13806)
                        AND    EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS Y
                                       WHERE  Y.[RevisionID] = X.[RevisionID]
                                       AND    Y.[RoomID] = K.[RoomID]
                                       AND    Y.[Active] = 1)
                        ORDER BY IIF(X.[ContractID] = T.[BuyingContractID], 0, 1), X.[ContractID] DESC) AS D
    WHERE  S.[Part] = 1
    -- Satış kontratı bağlanmış alış kontratı ayrıca satılmaz.
    AND    NOT EXISTS (SELECT 1 FROM #Revisions AS Z
                       WHERE  S.[UsageID] <> 13807 AND Z.[BuyingContractID] = S.[ContractID] AND Z.[Part] <> 2
                       OR     T.[UsageID] <> 13807 AND Z.[BuyingContractID] = T.[ContractID] AND Z.[Part] <> 1)
    AND    (@CountryID IS NOT NULL
            OR EXISTS (SELECT 1
                       FROM   [contract].[ContractMarkets] AS M
                              INNER JOIN [contract].[ContractMarkets] AS N
                                      ON  N.[ContractID] = T.[ContractID]
                                      AND N.[CountryID] = M.[CountryID]
                                      AND N.[Active] = 1
                       WHERE  M.[ContractID] = S.[ContractID]
                       AND    M.[Active] = 1));

    /* ---------- Misafirler ---------- */
    INSERT INTO #People ([No], [Age])
    SELECT ROW_NUMBER() OVER (ORDER BY V.[IsChild], Z.[ordinal]), TRY_CONVERT(int, Z.[value])
    FROM   (VALUES (0, @AdultAges), (1, @ChildAges)) AS V ([IsChild], [Ages])
           CROSS APPLY STRING_SPLIT(V.[Ages], ',', 1) AS Z
    WHERE  TRY_CONVERT(int, NULLIF(Z.[value], '')) >= 0;

    -- Yaşı verilmeyen yetişkinler
    SET @Total = @Adult - IIF(@AdultAges = '', 0, LEN(@AdultAges) - LEN(REPLACE(@AdultAges, ',', '')) + 1);

    INSERT INTO #People ([No], [Age])
    SELECT 1000 + V.[No], NULL
    FROM  (SELECT TOP (IIF(@Total > 0, @Total, 0)) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No]
           FROM   sys.all_columns) AS V;

    INSERT INTO #Sides ([RevisionID], [RoomID], [ContractRoomID], [ChildrenID], [MaxAge], [InfantAge], [ExtraInfant],
                        [InfantMax], [ChildrenAsAdult])
    SELECT X.[RevisionID], X.[RoomID], K.[ContractRoomID], R.[ChildrenID],
           ISNULL(P.[MaxAge], 17), R.[InfantAge], K.[ExtraInfant], K.[InfantMax],
           IIF(P.[MaxAge] IS NULL AND K.[ChildMax] > 0, 1, 0)
    FROM  (SELECT O.[RevisionID], O.[RoomID] FROM #StayOffers AS O
           UNION
           SELECT O.[BuyingRevisionID], O.[RoomID] FROM #StayOffers AS O WHERE O.[BuyingRevisionID] IS NOT NULL
           UNION
           SELECT O.[NextRevisionID], O.[RoomID] FROM #StayOffers AS O WHERE O.[NextRevisionID] IS NOT NULL
           UNION
           SELECT O.[NextBuyingRevisionID], O.[RoomID] FROM #StayOffers AS O
           WHERE  O.[NextBuyingRevisionID] IS NOT NULL) AS X
           INNER JOIN #Revisions AS R
                   ON R.[RevisionID] = X.[RevisionID]
           INNER JOIN [contract].[ContractRooms] AS K
                   ON  K.[RevisionID] = X.[RevisionID]
                   AND K.[RoomID] = X.[RoomID]
                   AND K.[Active] = 1
           OUTER APPLY (SELECT MAX(V.[Age]) AS [MaxAge]
                        FROM   [contract].[ContractRoomPaxes] AS Y
                               CROSS APPLY (VALUES (Y.[Child1To]), (Y.[Child2To]), (Y.[Child3To]), (Y.[Child4To]),
                                                   (Y.[Child5To])) AS V ([Age])
                        WHERE  Y.[ContractRoomID] = K.[ContractRoomID]
                        AND    Y.[Active] = 1
                        AND    Y.[IsOpen] = 1
                        AND    Y.[Child] >= 1) AS P;

    UPDATE S
    SET    [Adult] = G.[Adult], [Child] = G.[Child], [Infant] = G.[Infant], [ChildAges] = ISNULL(G.[ChildAges], '')
    FROM   #Sides AS S
           INNER JOIN (SELECT T.[RevisionID], T.[RoomID], SUM(IIF(T.[Kind] = 0, 1, 0)) AS [Adult],
                              SUM(IIF(T.[Kind] = 1, 1, 0)) AS [Child], SUM(IIF(T.[Kind] = 2, 1, 0)) AS [Infant],
                              STRING_AGG(IIF(T.[Kind] = 1, CONVERT(varchar(3), T.[Age]), NULL), ',') AS [ChildAges]
                       FROM  (SELECT X.[RevisionID], X.[RoomID], P.[Age],
                                     CASE WHEN P.[Age] < X.[MaxAge] AND P.[Age] < X.[InfantAge] THEN 2
                                          WHEN P.[Age] < X.[MaxAge] THEN 1
                                          ELSE 0 END AS [Kind]
                              FROM   #Sides AS X
                                     CROSS JOIN #People AS P) AS T
                       GROUP BY T.[RevisionID], T.[RoomID]) AS G
                   ON  G.[RevisionID] = S.[RevisionID]
                   AND G.[RoomID] = S.[RoomID];

    UPDATE S
    SET    [ContractPaxID] = M.[ContractPaxID]
    FROM   #Sides AS S
           CROSS APPLY (SELECT S.[Child] + IIF(S.[ExtraInfant] = 1 AND S.[InfantMax] >= S.[Infant], 0, S.[Infant])
                                   AS [Children]) AS T
           CROSS APPLY (SELECT S.[Adult] + IIF(S.[ChildrenAsAdult] = 1, T.[Children], 0) AS [Adult],
                               IIF(S.[ChildrenAsAdult] = 1, 0, T.[Children]) AS [Child]) AS N
           -- Kombinasyona giren çocuklar: büyük yaştan başlayarak N kişi
           CROSS APPLY (SELECT ISNULL(MAX(IIF(Y.[Pos] = 1, Y.[Age], NULL)), 0) AS [Age1],
                               ISNULL(MAX(IIF(Y.[Pos] = 2, Y.[Age], NULL)), 0) AS [Age2],
                               ISNULL(MAX(IIF(Y.[Pos] = 3, Y.[Age], NULL)), 0) AS [Age3],
                               ISNULL(MAX(IIF(Y.[Pos] = 4, Y.[Age], NULL)), 0) AS [Age4],
                               ISNULL(MAX(IIF(Y.[Pos] = 5, Y.[Age], NULL)), 0) AS [Age5]
                        FROM  (SELECT X.[Age], IIF(S.[ChildrenID] = 21923, N.[Child] + 1 - X.[No], X.[No]) AS [Pos]
                               FROM  (SELECT P.[Age], ROW_NUMBER() OVER (ORDER BY P.[Age] DESC, P.[No]) AS [No]
                                      FROM   #People AS P
                                      WHERE  P.[Age] < S.[MaxAge]) AS X
                               WHERE  X.[No] <= N.[Child]) AS Y) AS A
           CROSS APPLY (SELECT TOP (1) K.[ContractPaxID]
                        FROM   [contract].[ContractRoomPaxes] AS K
                        WHERE  K.[ContractRoomID] = S.[ContractRoomID]
                        AND    K.[Active] = 1
                        AND    K.[IsOpen] = 1
                        AND    K.[Adult] = N.[Adult]
                        AND    K.[Child] = N.[Child]
                        AND    (N.[Child] < 1 OR A.[Age1] BETWEEN K.[Child1From] AND K.[Child1To])
                        AND    (N.[Child] < 2 OR A.[Age2] BETWEEN K.[Child2From] AND K.[Child2To])
                        AND    (N.[Child] < 3 OR A.[Age3] BETWEEN K.[Child3From] AND K.[Child3To])
                        AND    (N.[Child] < 4 OR A.[Age4] BETWEEN K.[Child4From] AND K.[Child4To])
                        AND    (N.[Child] < 5 OR A.[Age5] BETWEEN K.[Child5From] AND K.[Child5To])
                        ORDER BY K.[PaxOrder] DESC) AS M;

    UPDATE O
    SET    [Adult] = S.[Adult], [Child] = S.[Child], [Infant] = S.[Infant], [ContractPaxID] = S.[ContractPaxID],
           [BuyingPaxID] = B.[ContractPaxID], [NextPaxID] = N.[ContractPaxID], [NextBuyingPaxID] = M.[ContractPaxID]
    FROM   #StayOffers AS O
           INNER JOIN #Sides AS S
                   ON  S.[RevisionID] = O.[RevisionID]
                   AND S.[RoomID] = O.[RoomID]
           LEFT JOIN #Sides AS B
                  ON  B.[RevisionID] = O.[BuyingRevisionID]
                  AND B.[RoomID] = O.[RoomID]
           LEFT JOIN #Sides AS N
                  ON  N.[RevisionID] = O.[NextRevisionID]
                  AND N.[RoomID] = O.[RoomID]
           LEFT JOIN #Sides AS M
                  ON  M.[RevisionID] = O.[NextBuyingRevisionID]
                  AND M.[RoomID] = O.[RoomID];

    /* ---------- Fiyat: satış tek, alış çift numaralı konaklamadır ---------- */
    INSERT INTO @Stays ([StayID], [RevisionID], [IsBuying], [OperatorID], [RoomID], [BoardID], [ContractPaxID],
                        [SoldDate], [ArrivalDate], [Nights], [Adult], [Child], [AdultAges], [ChildAges],
                        [IsHoneymoon], [IsCompanyCard], [IsExpedient])
    SELECT O.[OfferID] * 2 - 1 + V.[IsBuying], V.[RevisionID], V.[IsBuying], @OperatorID, O.[RoomID], O.[BoardID],
           V.[ContractPaxID], @SoldDate, @ArrivalDate, @Nights, S.[Adult], S.[Child], @AdultAges, S.[ChildAges],
           @IsHoneymoon, @IsCompanyCard, @IsExpedient
    FROM   #StayOffers AS O
           CROSS APPLY (VALUES (0, O.[RevisionID], O.[ContractPaxID], O.[NextPaxID]),
                               (1, O.[BuyingRevisionID], O.[BuyingPaxID], O.[NextBuyingPaxID]))
                               AS V ([IsBuying], [RevisionID], [ContractPaxID], [NextPaxID])
           INNER JOIN #Sides AS S
                   ON  S.[RevisionID] = V.[RevisionID]
                   AND S.[RoomID] = O.[RoomID]
    WHERE  V.[ContractPaxID] IS NOT NULL
    AND   (O.[NextContractID] IS NULL OR V.[NextPaxID] IS NOT NULL);

    INSERT INTO @Nexts ([StayID], [DateFrom], [RevisionID], [ContractPaxID], [Adult], [Child], [ChildAges])
    SELECT X.[StayID], O.[NextDate], V.[RevisionID], V.[ContractPaxID], X.[Adult], X.[Child], X.[ChildAges]
    FROM   #StayOffers AS O
           CROSS APPLY (VALUES (0, O.[NextRevisionID], O.[NextPaxID]),
                               (1, O.[NextBuyingRevisionID], O.[NextBuyingPaxID])) AS V ([IsBuying], [RevisionID],
                                                                                         [ContractPaxID])
           INNER JOIN @Stays AS X
                   ON X.[StayID] = O.[OfferID] * 2 - 1 + V.[IsBuying]
    WHERE  V.[RevisionID] IS NOT NULL;

    INSERT INTO #Totals ([StayID], [IsPriced], [BaseTotal], [FinalTotal])
    EXECUTE [contract].[CalcStayPrices] @Stays, @View = 1, @Nexts = @Nexts;

    UPDATE O
    SET    [SellingTotal] = S.[FinalTotal], [BuyingTotal] = B.[FinalTotal]
    FROM   #StayOffers AS O
           LEFT JOIN #Totals AS S
                  ON  S.[StayID] = O.[OfferID] * 2 - 1
                  AND S.[IsPriced] = 1
           LEFT JOIN #Totals AS B
                  ON  B.[StayID] = O.[OfferID] * 2
                  AND B.[IsPriced] = 1;

    IF @IsDetailed = 1
    BEGIN
        INSERT INTO #StayNights ([StayID], [StayDate], [BaseRate], [AdultRate], [ChildRate], [FinalRate])
        EXECUTE [contract].[CalcStayPrices] @Stays, @View = 2, @Nexts = @Nexts;

        INSERT INTO #StayActions ([StayID], [StepNo], [ActionID], [CategoryID], [AmountTypeID], [AffectingID],
                                  [Calculation], [Amount], [ChildAmount], [Nights], [DateFrom], [DateTo])
        EXECUTE [contract].[CalcStayPrices] @Stays, @View = 3, @Nexts = @Nexts;
    END;

    /* ---------- Pansiyon: kontratınkinden farklıysa onu veren bir aksiyon uygulanmış olmalıdır ---------- */
    IF EXISTS (SELECT 1 FROM #StayOffers AS O INNER JOIN #Revisions AS R ON R.[RevisionID] = O.[RevisionID]
               WHERE O.[BoardID] <> R.[BoardID])
    BEGIN
        CREATE TABLE #Applied
        (
            [StayID] int NOT NULL, [StepNo] bigint NOT NULL, [ActionID] int NOT NULL, [CategoryID] int NOT NULL,
            [AmountTypeID] int NOT NULL, [AffectingID] int NOT NULL, [Calculation] tinyint NOT NULL,
            [Amount] numeric(15, 3) NOT NULL, [ChildAmount] numeric(15, 3) NOT NULL, [Nights] int NOT NULL,
            [DateFrom] date NULL, [DateTo] date NULL
        );

        INSERT INTO #Applied ([StayID], [StepNo], [ActionID], [CategoryID], [AmountTypeID], [AffectingID],
                              [Calculation], [Amount], [ChildAmount], [Nights], [DateFrom], [DateTo])
        EXECUTE [contract].[CalcStayPrices] @Stays, @View = 3, @Nexts = @Nexts;

        UPDATE O
        SET    [State] = 9
        FROM   #StayOffers AS O
               INNER JOIN #Revisions AS R
                       ON R.[RevisionID] = O.[RevisionID]
        -- Ultra AI (100502) ile AI Ultra (100506) aynı pansiyondur.
        WHERE  IIF(O.[BoardID] = 100506, 100502, O.[BoardID]) <> IIF(R.[BoardID] = 100506, 100502, R.[BoardID])
        AND    NOT EXISTS (SELECT 1
                           FROM   #Applied AS X
                                  INNER JOIN [contract].[ContractActions] AS A
                                          ON A.[ActionID] = X.[ActionID]
                           WHERE  X.[StayID] = O.[OfferID] * 2 - 1
                           AND    IIF(A.[BoardID] = 100506, 100502, A.[BoardID])
                                  = IIF(O.[BoardID] = 100506, 100502, O.[BoardID]));
    END;

    /* ---------- Satış denetimi ---------- */
    UPDATE O
    SET    [FreeRooms] = ISNULL(L.[FreeRooms], 0),
           [State] = CASE WHEN O.[ContractPaxID] IS NULL
                               OR O.[NextContractID] IS NOT NULL AND O.[NextPaxID] IS NULL THEN 1
                          WHEN O.[SellingTotal] IS NULL OR O.[BuyingTotal] IS NULL THEN 2
                          WHEN O.[State] = 9             THEN 9
                          WHEN EXISTS (SELECT 1
                                       FROM   #Revisions AS R
                                       WHERE  R.[RevisionID] IN (O.[RevisionID], O.[NextRevisionID])
                                       AND    R.[OperatorID] <> @OperatorID
                                       AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRoomShares] AS H
                                                          WHERE  H.[ContractID] = R.[ContractID]
                                                          AND    H.[RoomID] = O.[RoomID]
                                                          AND    H.[OperatorID] = @OperatorID
                                                          AND    H.[Active] = 1
                                                          AND    H.[IsOpen] = 1
                                                          AND    H.[IsExporting] = 1)) THEN 3
                          WHEN L.[Days] < L.[Needed]     THEN 4
                          WHEN L.[Stops] > 0             THEN 5
                          WHEN L.[MinStay] > @Nights     THEN 6
                          WHEN L.[ReleaseDays] > DATEDIFF(DAY, @SoldDate, @ArrivalDate) THEN 7
                          WHEN L.[FreeRooms] < @Rooms    THEN 8
                          ELSE 0 END
    FROM   #StayOffers AS O
           -- Her kontrat kendi gecelerinde: operatörün satırı, kontratın sahibiyse genel satır (0) da
           CROSS APPLY (SELECT SUM(DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1) AS [Needed], SUM(D.[Days]) AS [Days],
                               SUM(D.[Stops]) AS [Stops], MAX(D.[MinStay]) AS [MinStay],
                               MAX(D.[ReleaseDays]) AS [ReleaseDays],
                               MIN(IIF(R.[IsFreeSale] = 1 AND D.[Days] > 0, 999, D.[FreeRooms])) AS [FreeRooms]
                        FROM  (VALUES (O.[RevisionID], @ArrivalDate,
                                       ISNULL(DATEADD(DAY, -1, O.[NextDate]), @LastNight)),
                                      (O.[NextRevisionID], O.[NextDate], @LastNight))
                                      AS P ([RevisionID], [DateFrom], [DateTo])
                               INNER JOIN #Revisions AS R
                                       ON R.[RevisionID] = P.[RevisionID]
                               CROSS JOIN (VALUES (0), (@OperatorID)) AS V ([OperatorID])
                               CROSS APPLY (SELECT COUNT(*) AS [Days], ISNULL(SUM(IIF(A.[IsStopped] = 1, 1, 0)), 0)
                                                       AS [Stops],
                                                   MAX(IIF(A.[StayDate] = @ArrivalDate, A.[MinStay], 0))
                                                       AS [MinStay],
                                                   MAX(IIF(A.[StayDate] = @ArrivalDate, A.[ReleaseDays], 0))
                                                       AS [ReleaseDays],
                                                   MIN(A.[Allotment] - A.[Sold]) AS [FreeRooms]
                                            FROM   [contract].[Allotments] AS A WITH (FORCESEEK)
                                            WHERE  A.[HotelID] = @HotelID
                                            AND    A.[OperatorID] = V.[OperatorID]
                                            AND    A.[StayDate] BETWEEN P.[DateFrom] AND P.[DateTo]
                                            AND    A.[ContractID] = R.[ContractID]
                                            AND    A.[RoomID] = O.[RoomID]) AS D
                        WHERE  V.[OperatorID] = @OperatorID
                        OR     R.[OperatorID] = @OperatorID) AS L;
END
GO

/* @AllStates 0: yalnızca satılabilenler. */
CREATE OR ALTER PROCEDURE [contract].[GetStayOffers]
(
    @OperatorID    int,
    @HotelID       int,
    @RoomID        int          = NULL,
    @BoardID       int          = NULL,
    @CountryID     int          = NULL,
    @SoldDate      date         = NULL,
    @ArrivalDate   date,
    @Nights        smallint,
    @Rooms         smallint     = 1,
    @Adult         smallint,
    @AdultAges     varchar(100) = '',
    @ChildAges     varchar(100) = '',
    @IsHoneymoon   tinyint      = 0,
    @IsCompanyCard tinyint      = 0,
    @IsExpedient   tinyint      = 0,
    @AllStates     bit          = 0
)
AS
BEGIN
    SET NOCOUNT ON;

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

    BEGIN TRY
        IF @Nights NOT BETWEEN 1 AND 365 OR @Rooms NOT BETWEEN 1 AND 99 OR @Adult NOT BETWEEN 1 AND 20
           OR @ArrivalDate IS NULL
            EXECUTE [system].[RaiseError] 422, 0, N'The stay is not valid.';

        SET @SoldDate = ISNULL(@SoldDate, CONVERT(date, SYSDATETIME()));

        EXECUTE [contract].[FillStayOffers] @OperatorID, @HotelID, @RoomID, @BoardID, @CountryID, @SoldDate,
                @ArrivalDate, @Nights, @Rooms, @Adult, @AdultAges, @ChildAges, @IsHoneymoon, @IsCompanyCard,
                @IsExpedient;

        SELECT O.[OfferID], O.[ContractID], O.[RevisionID], O.[BuyingContractID], O.[BuyingRevisionID], O.[RoomID],
               O.[BoardID], O.[CurrencyID], O.[ContractPaxID], O.[BuyingPaxID], O.[Adult], O.[Child], O.[Infant],
               O.[SellingTotal], O.[BuyingTotal], O.[FreeRooms], O.[State], O.[NextContractID], O.[NextRevisionID],
               O.[NextDate], O.[NextBoardID], O.[NextPaxID], O.[NextBuyingContractID], O.[NextBuyingRevisionID],
               O.[NextBuyingPaxID]
        FROM   #StayOffers AS O
        WHERE  @AllStates = 1
        OR     O.[State] = 0
        ORDER BY O.[OfferID];
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO
