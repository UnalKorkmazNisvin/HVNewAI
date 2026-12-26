/* ============================================================================
   HappyVerse - Aksiyonlu konaklama fiyatı (25.12.2026; iki kontrata yayılan konaklama 26.12.2026)
   Tekrar çalıştırılabilir. Önce 099 ve 102 çalışmış olmalıdır.

   [contract].[StayList]        hesaplanacak konaklamalar: her satır bir oda, tek taraf (alış ya da satış)
   [contract].[StayNextList]    konaklamanın ikinci kontratı (varsa): başladığı gece, revizyonu ve misafirleri
   [contract].[CalcStayPrices]  gecelik kontrat fiyatlarına ([contract].[RoomPrices]) aksiyonları uygular

   Sonuç eski sistemin hesabıyla (HAPPYBOOKS.calculation.Promos, ApplyStandardPromos) aynıdır; karşılaştırma:
   HVTests\Sql\K104_compare_old_action_prices.sql.

   Hangi aksiyon uygulanır?
     - Kontrat yayında, aksiyon onaylı ve dışa açık, imza günü gelmiş; satış günü satış tarihlerinde; oda ve operatör
       (alışta IsBuying, satışta IsSelling) aksiyonda seçili.
     - Tarih: 14128'de giriş günü, diğerlerinde konaklamanın bir gecesi aksiyonun tarihlerindedir.
     - Satışta operatöre özel tarih, tutar ve hesap sırası da geçerlidir; alışta yalnızca kart okunur.
     - Türe göre: EB (14107, 14108) en az gece; SPO (14116) en az gece ve varsa pansiyon; pansiyon farkı (14109)
       pansiyon; uzun konaklama (14106) ilişkisine göre gece; Senior (14113) yaş; Honeymooner (14114), Company Card
       (14115), Expedient (14123) işareti; Compulsory (14117) ve Free (14122) her zaman. Diğer türler fiyata girmez.
     - Pansiyonda Ultra AI (100502) ile AI Ultra (100506) aynı sayılır.
   Nasıl uygulanır?
     - Sıra: hesap sırası, sonra yeni imzalı olan, sonra büyük numara. Her adım bir öncekinin sonucuna uygulanır.
     - Aynı hesap sırasındaki yüzdeler toplanır ve tek adımda uygulanır (Senior hariç: o yalnızca yaşı tutan
       yetişkinlerin payına uygulanır).
     - Birlikte kullanılamayan aksiyon (ContractActionCombos): önceki adımda uygulanmış olan varsa hiç uygulanmaz; aynı
       adımdaysa yalnızca adımı başlatan aksiyonun geçerli olmadığı gecelerde uygulanır.
     - Zorunlu ücret ve pansiyon farkında çocuk yaşı aksiyonun üst yaşından büyükse yetişkin sayılır, alt yaşından
       küçükse sayılmaz.
     - Gecelik fiyat aksiyonlardan önce kuruşa yuvarlanır; sonraki adımlar üç hanelidir.
     - İki kontrata yayılan konaklamada her gecenin fiyatı kendi kontratındandır; aksiyonların hepsi önce küçük
       numaralı kontratınkiler olmak üzere sırayla uygulanır. Gece sayısı koşulu bütün konaklamaya bakar. Giriş
       gününe bağlı aksiyon diğer kontratın gecelerine de uygulanır (eski sistemdeki gibi; karar 26.12.2026).
     - Bir gecenin fiyatı yoksa konaklama satılamaz: [IsPriced] 0, toplam 0.
   Adımlar sırayla uygulandığından yordam aksiyon sayısı kadar döner; her dönüş bütün konaklamalar için tek ifadedir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF TYPE_ID(N'[contract].[StayList]') IS NULL
    CREATE TYPE [contract].[StayList] AS TABLE
    (
        [StayID]        int          NOT NULL PRIMARY KEY,
        [RevisionID]    int          NOT NULL,
        [IsBuying]      tinyint      NOT NULL,               -- 1 alış, 0 satış
        [OperatorID]    int          NOT NULL,
        [RoomID]        int          NOT NULL,
        [BoardID]       int          NOT NULL,
        [ContractPaxID] int          NOT NULL,               -- odanın kombinasyonu
        [SoldDate]      date         NOT NULL,
        [ArrivalDate]   date         NOT NULL,
        [Nights]        smallint     NOT NULL,
        [Adult]         smallint     NOT NULL,
        [Child]         smallint     NOT NULL,               -- bebek hariç
        [AdultAges]     varchar(100) NOT NULL DEFAULT (''),  -- '35,62'
        [ChildAges]     varchar(100) NOT NULL DEFAULT (''),  -- '7,11'
        [IsHoneymoon]   tinyint      NOT NULL DEFAULT ((0)),
        [IsCompanyCard] tinyint      NOT NULL DEFAULT ((0)),
        [IsExpedient]   tinyint      NOT NULL DEFAULT ((0)),
        CHECK ([Nights] BETWEEN 1 AND 365)
    );
GO

IF TYPE_ID(N'[contract].[StayNextList]') IS NULL
    CREATE TYPE [contract].[StayNextList] AS TABLE
    (
        [StayID]        int          NOT NULL PRIMARY KEY,
        [DateFrom]      date         NOT NULL,               -- ikinci kontratın ilk gecesi
        [RevisionID]    int          NOT NULL,
        [ContractPaxID] int          NOT NULL,
        [Adult]         smallint     NOT NULL,
        [Child]         smallint     NOT NULL,
        [ChildAges]     varchar(100) NOT NULL DEFAULT ('')
    );
GO

/* @View: 0 bütün sonuçlar, 1 yalnızca toplamlar, 2 yalnızca geceler, 3 yalnızca uygulanan aksiyonlar.
   Sonuçlar: 1) StayID, IsPriced, BaseTotal, FinalTotal   2) geceler   3) uygulanan aksiyonlar; [StepNo] aynı olanlar
   birlikte uygulanmıştır, [Nights] geçerli olduğu gece sayısıdır. @Today imza günü içindir (NULL: bugün).
   @Nexts verilmezse her konaklama tek kontratlıdır. */
CREATE OR ALTER PROCEDURE [contract].[CalcStayPrices]
(
    @Stays [contract].[StayList] READONLY,
    @Today date    = NULL,
    @View  tinyint = 0,
    @Nexts [contract].[StayNextList] READONLY
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Step  int = 0;
    DECLARE @Steps int;
    DECLARE @Rows  int = 1;

    SET @Today = ISNULL(@Today, CONVERT(date, SYSDATETIME()));

    -- Konaklamanın kontratları: 1, iki kontrata yayılıyorsa 2
    CREATE TABLE #Parts
    (
        [StayID]        int          NOT NULL,
        [PartNo]        tinyint      NOT NULL,
        [RevisionID]    int          NOT NULL,
        [RoomID]        int          NOT NULL,
        [ContractPaxID] int          NOT NULL,
        [DateFrom]      date         NOT NULL,
        [Nights]        smallint     NOT NULL,
        [Adult]         smallint     NOT NULL,
        [Child]         smallint     NOT NULL,
        [AdultAges]     varchar(100) NOT NULL,
        [ChildAges]     varchar(100) NOT NULL,
        PRIMARY KEY ([StayID], [PartNo])
    );

    CREATE TABLE #Nights
    (
        [StayID]     int            NOT NULL,
        [StayDate]   date           NOT NULL,
        [BaseRate]   numeric(15, 3) NOT NULL,
        [AdultRate]  numeric(15, 3) NOT NULL,
        [ChildRate]  numeric(15, 3) NOT NULL,
        [FinalRate]  numeric(15, 3) NOT NULL,
        PRIMARY KEY ([StayID], [StayDate])
    );

    -- Yetişkinlerde [No] büyüktür: çocuk yaşı kurallarına girmezler.
    CREATE TABLE #Guests
    (
        [StayID] int     NOT NULL,
        [PartNo] tinyint NOT NULL,
        [No]     int     NOT NULL,
        [Age]    int     NOT NULL,
        PRIMARY KEY ([StayID], [PartNo], [No])
    );

    CREATE TABLE #Items
    (
        [StayID]        int            NOT NULL,
        [No]            int            NOT NULL,
        [PartNo]        tinyint        NOT NULL,
        [ActionID]      int            NOT NULL,
        [ContractID]    int            NOT NULL,
        [CategoryID]    int            NOT NULL,
        [IsPercent]     tinyint        NOT NULL,
        [ApplicationID] int            NOT NULL,
        [AffectingID]   int            NOT NULL,
        [OptionID]      int            NOT NULL,
        [Calculation]   tinyint        NOT NULL,
        [DateFrom]      date           NOT NULL,
        [DateTo]        date           NOT NULL,
        [Amount]        numeric(15, 3) NOT NULL,   -- işaretli; kişi başıysa kişi sayısıyla çarpılmış
        [ChildAmount]   numeric(15, 3) NOT NULL,
        [Seniors]       smallint       NOT NULL,
        [FreeNights]    smallint       NOT NULL,
        [IsLate]        tinyint        NOT NULL,   -- giriş günü (operatöre özel) başlangıçtan önce: gecesi yoktur
        [State]         tinyint        NOT NULL DEFAULT ((0)),  -- 0 bekliyor, 1 uygulandı, 2 uygulanmaz, 3 açık adım
        [IsMain]        tinyint        NOT NULL DEFAULT ((0)),  -- adımı başlatan aksiyon
        [StepNo]        int            NOT NULL DEFAULT ((0)),
        PRIMARY KEY ([StayID], [No]),
        UNIQUE ([StayID], [ActionID])
    );

    CREATE TABLE #Combos
    (
        [StayID] int NOT NULL,
        [No]     int NOT NULL,
        [Other]  int NOT NULL,
        PRIMARY KEY ([StayID], [No], [Other])
    );

    CREATE TABLE #Picked ([StayID] int NOT NULL PRIMARY KEY, [No] int NOT NULL);

    CREATE TABLE #Effects
    (
        [StayID]   int  NOT NULL,
        [No]       int  NOT NULL,
        [StayDate] date NOT NULL,
        [StepNo]   int  NOT NULL,
        PRIMARY KEY ([StayID], [No], [StayDate])
    );

    INSERT INTO #Parts ([StayID], [PartNo], [RevisionID], [RoomID], [ContractPaxID], [DateFrom], [Nights], [Adult],
                        [Child], [AdultAges], [ChildAges])
    SELECT S.[StayID], 1, S.[RevisionID], S.[RoomID], S.[ContractPaxID], S.[ArrivalDate],
           ISNULL(DATEDIFF(DAY, S.[ArrivalDate], X.[DateFrom]), S.[Nights]), S.[Adult], S.[Child], S.[AdultAges],
           S.[ChildAges]
    FROM   @Stays AS S
           LEFT JOIN @Nexts AS X
                  ON X.[StayID] = S.[StayID]
    UNION ALL
    SELECT S.[StayID], 2, X.[RevisionID], S.[RoomID], X.[ContractPaxID], X.[DateFrom],
           S.[Nights] - DATEDIFF(DAY, S.[ArrivalDate], X.[DateFrom]), X.[Adult], X.[Child], S.[AdultAges],
           X.[ChildAges]
    FROM   @Nexts AS X
           INNER JOIN @Stays AS S
                   ON S.[StayID] = X.[StayID];

    /* ---------- Gecelik kontrat fiyatı ---------- */
    WITH Digits AS
    (
        SELECT V.[N] FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS V ([N])
    ),
    Numbers AS
    (
        SELECT A.[N] + 10 * B.[N] + 100 * C.[N] AS [N]
        FROM   Digits AS A
               CROSS JOIN Digits AS B
               CROSS JOIN Digits AS C
        WHERE  C.[N] <= 3
    )
    INSERT INTO #Nights ([StayID], [StayDate], [BaseRate], [AdultRate], [ChildRate], [FinalRate])
    -- Eski sistem gecelik fiyatı aksiyonlardan önce kuruşa yuvarlar: toplam, yetişkin ve çocuk ayrı ayrı.
    SELECT S.[StayID], D.[StayDate], CONVERT(numeric(15, 2), P.[TotalRate]), CONVERT(numeric(15, 2), P.[AdultRate]),
           CONVERT(numeric(15, 2), P.[ChildRate]), CONVERT(numeric(15, 2), P.[TotalRate])
    FROM   #Parts AS S
           INNER JOIN Numbers AS N
                   ON N.[N] < S.[Nights]
           CROSS APPLY (SELECT DATEADD(DAY, N.[N], S.[DateFrom]) AS [StayDate]) AS D
           CROSS APPLY (SELECT TOP (1) Y.[AdultRate], Y.[ChildRate], Y.[TotalRate]
                        FROM   [contract].[RoomPrices](S.[RevisionID]) AS Y
                        WHERE  Y.[RoomID] = S.[RoomID]
                        AND    Y.[ContractPaxID] = S.[ContractPaxID]
                        AND    Y.[IsOpen] = 1
                        AND    Y.[DateFrom] <= D.[StayDate]
                        AND    Y.[DateTo] >= D.[StayDate]
                        ORDER BY Y.[DateFrom]) AS P
    WHERE  P.[TotalRate] > 0
    OPTION (RECOMPILE, MAXDOP 1);   -- tek konaklama ile toplu hesabın planı ayrıdır; ortak plan tek konaklamada 1 sn sürdü

    /* Bir gecesi fiyatsız konaklama satılamaz. */
    DELETE N
    FROM   #Nights AS N
           INNER JOIN @Stays AS S
                   ON S.[StayID] = N.[StayID]
    WHERE  S.[Nights] > (SELECT COUNT(*) FROM #Nights AS X WHERE X.[StayID] = N.[StayID]);

    INSERT INTO #Guests ([StayID], [PartNo], [No], [Age])
    SELECT S.[StayID], S.[PartNo],
           V.[Offset] + ROW_NUMBER() OVER (PARTITION BY S.[StayID], S.[PartNo], V.[Offset]
                                           ORDER BY TRY_CONVERT(int, Z.[value]) DESC),
           TRY_CONVERT(int, Z.[value])
    FROM   #Parts AS S
           CROSS APPLY (VALUES (0, S.[ChildAges]), (1000, S.[AdultAges])) AS V ([Offset], [Ages])
           CROSS APPLY STRING_SPLIT(V.[Ages], ',') AS Z
    WHERE  Z.[value] <> ''
    AND    TRY_CONVERT(int, Z.[value]) IS NOT NULL;

    /* ---------- Konaklamaya uyan aksiyonlar ---------- */
    INSERT INTO #Items ([StayID], [No], [PartNo], [ActionID], [ContractID], [CategoryID], [IsPercent],
                        [ApplicationID], [AffectingID], [OptionID], [Calculation], [DateFrom], [DateTo], [Amount],
                        [ChildAmount], [Seniors], [FreeNights], [IsLate])
    SELECT S.[StayID],
           ROW_NUMBER() OVER (PARTITION BY S.[StayID]
                              ORDER BY A.[ContractID], V.[Calculation], A.[Signed] DESC, A.[ActionID] DESC),
           Q.[PartNo], A.[ActionID], A.[ContractID], A.[CategoryID], IIF(A.[AmountTypeID] = 14041, 1, 0),
           A.[ApplicationID], A.[AffectingID], ISNULL(A.[OptionID], 0), V.[Calculation], V.[DateFrom], V.[DateTo],
           V.[Amount] * G.[Sign] * IIF(G.[IsPerPerson] = 1, Q.[Adult] + K.[Older], 1),
           A.[ChildAmount] * G.[Sign] * IIF(G.[IsPerPerson] = 1, Q.[Child] - K.[Older] - K.[Younger], 1),
           K.[Seniors], ISNULL(F.[FreeNights], 0),
           IIF(A.[ApplicationID] = 14128 AND S.[ArrivalDate] < V.[DateFrom], 1, 0)
    FROM   @Stays AS S
           INNER JOIN #Parts AS Q
                   ON Q.[StayID] = S.[StayID]
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[RevisionID] = Q.[RevisionID]
                   AND R.[Active] = 1
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[ContractID] = R.[ContractID]
                   AND C.[Active] = 1
                   AND C.[IsExporting] = 1
                   -- Eski sistem: konaklamanın bir kontratı satış kontratıysa (13807) satışta yalnızca onun aksiyonları
                   -- uygulanır; alış kontratının geceleri aksiyonsuz kalır.
                   AND (S.[IsBuying] = 1
                        OR C.[UsageID] = 13807
                        OR NOT EXISTS (SELECT 1
                                       FROM   #Parts AS P
                                              INNER JOIN [contract].[ContractRevisions] AS E
                                                      ON E.[RevisionID] = P.[RevisionID]
                                              INNER JOIN [contract].[Contracts] AS D
                                                      ON D.[ContractID] = E.[ContractID]
                                       WHERE  P.[StayID] = S.[StayID]
                                       AND    P.[PartNo] <> Q.[PartNo]
                                       AND    D.[UsageID] = 13807))
           INNER JOIN [contract].[ContractActions] AS A
                   ON  A.[ContractID] = C.[ContractID]
                   AND A.[Active] = 1
                   AND A.[Status] = 1
                   AND A.[IsExporting] = 1
           INNER JOIN [contract].[ContractActionOperators] AS O
                   ON  O.[ActionID] = A.[ActionID]
                   AND O.[OperatorID] = S.[OperatorID]
                   AND O.[Active] = 1
                   AND IIF(S.[IsBuying] = 1, O.[IsBuying], O.[IsSelling]) = 1
           INNER JOIN [contract].[ContractActionRooms] AS X
                   ON  X.[ActionID] = A.[ActionID]
                   AND X.[RoomID] = S.[RoomID]
                   AND X.[Active] = 1
           CROSS APPLY (SELECT DATEADD(DAY, S.[Nights], S.[ArrivalDate]) AS [DepartureDate],
                               -- Ultra AI ile AI Ultra aynı pansiyondur.
                               IIF(A.[BoardID] = 100506, 100502, A.[BoardID]) AS [ActionBoard],
                               IIF(S.[BoardID] = 100506, 100502, S.[BoardID]) AS [StayBoard]) AS B
           CROSS APPLY (SELECT IIF(S.[IsBuying] = 1, A.[Amount], ISNULL(O.[Amount], A.[Amount])) AS [Amount],
                               IIF(S.[IsBuying] = 1, A.[Calculation], ISNULL(O.[Calculation], A.[Calculation]))
                                   AS [Calculation],
                               IIF(S.[IsBuying] = 1, A.[DateFrom], ISNULL(O.[DateFrom], A.[DateFrom])) AS [DateFrom],
                               IIF(S.[IsBuying] = 1, A.[DateTo], ISNULL(O.[DateTo], A.[DateTo])) AS [DateTo],
                               IIF(S.[IsBuying] = 1, A.[SalesFrom], ISNULL(O.[SalesFrom], A.[SalesFrom]))
                                   AS [SalesFrom],
                               IIF(S.[IsBuying] = 1, A.[SalesTo], ISNULL(O.[SalesTo], A.[SalesTo])) AS [SalesTo]) AS V
           CROSS APPLY (SELECT IIF(A.[AffectingID] IN (13962, 13964, 13971, 13973, 13975), -1, 1) AS [Sign],
                               IIF(A.[AmountTypeID] = 14040 AND A.[AffectingID] IN (13962, 13963, 13973, 13974), 1, 0)
                                   AS [IsPerPerson]) AS G
           -- Yaş kuralı: en büyük [Child] çocuk; yalnızca zorunlu ücret ile pansiyona bağlı pansiyon farkı ve SPO'da
           CROSS APPLY (SELECT IIF(A.[CategoryID] = 14117
                                   OR (A.[CategoryID] IN (14109, 14116) AND A.[BoardID] IS NOT NULL), 1, 0)
                                   AS [IsByAge]) AS H
           CROSS APPLY (SELECT ISNULL(SUM(Y.[IsOlder]), 0) AS [Older], ISNULL(SUM(Y.[IsYounger]), 0) AS [Younger],
                               ISNULL(SUM(Y.[IsSenior]), 0) AS [Seniors]
                        FROM  (SELECT IIF(H.[IsByAge] = 1 AND U.[No] <= Q.[Child] AND U.[Age] > A.[ChildAgeTo], 1, 0)
                                          AS [IsOlder],
                                      IIF(H.[IsByAge] = 1 AND U.[No] <= Q.[Child] AND U.[Age] < A.[ChildAgeFrom],
                                          1, 0) AS [IsYounger],
                                      IIF(U.[Age] >= A.[DayAgeMax], 1, 0) AS [IsSenior]
                               FROM   #Guests AS U
                               WHERE  U.[StayID] = S.[StayID]
                               AND    U.[PartNo] = Q.[PartNo]) AS Y) AS K
           -- "7 kal 6 öde": konaklamaya yeten ilk satır
           OUTER APPLY (SELECT TOP (1) J.[Stay] - J.[Pay] AS [FreeNights]
                        FROM   OPENJSON(NULLIF(A.[StayPay], '')) WITH ([Stay] smallint, [Pay] smallint) AS J
                        WHERE  A.[CategoryID] = 14106
                        AND    A.[RelationID] = 13978
                        AND    J.[Stay] >= S.[Nights]
                        AND    J.[Pay] < S.[Nights]
                        AND    J.[Pay] > 0
                        ORDER BY J.[Stay]) AS F
    WHERE  EXISTS (SELECT 1 FROM #Nights AS N WHERE N.[StayID] = S.[StayID])
    AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS M
                   WHERE  M.[ContractID] = C.[ContractID] AND M.[RevisionNo] = 0 AND M.[Active] = 1
                   AND    M.[Status] = 1)
    AND    ISNULL(A.[Signed], @Today) <= @Today
    AND    A.[SalesFrom] <= S.[SoldDate]
    AND    A.[SalesTo] >= S.[SoldDate]
    AND    V.[SalesFrom] <= S.[SoldDate]
    AND    V.[SalesTo] >= S.[SoldDate]
    AND    A.[DateTo] >= S.[ArrivalDate]
    AND    V.[DateTo] >= S.[ArrivalDate]
    AND    A.[DateFrom] < B.[DepartureDate]
    AND    V.[DateFrom] < B.[DepartureDate]
    -- Kontratın kendi operatörüne satışta eski sistem giriş gününü burada elemez, aksiyonun gecelerini boşaltır.
    AND   (A.[ApplicationID] <> 14128
           OR V.[DateFrom] <= S.[ArrivalDate]
           OR (S.[IsBuying] = 0 AND C.[OperatorID] = S.[OperatorID]))
    AND    CASE WHEN A.[CategoryID] IN (14107, 14108) THEN IIF(A.[DayAgeMax] <= S.[Nights], 1, 0)
                WHEN A.[CategoryID] = 14116
                    THEN IIF(A.[DayAgeMax] <= S.[Nights]
                             AND (B.[ActionBoard] IS NULL OR B.[ActionBoard] = B.[StayBoard]), 1, 0)
                WHEN A.[CategoryID] = 14109 THEN IIF(B.[ActionBoard] = B.[StayBoard], 1, 0)
                WHEN A.[CategoryID] = 14106
                    THEN CASE WHEN A.[RelationID] IN (13979, 13980, 13981) THEN IIF(A.[DayAgeMax] <= S.[Nights], 1, 0)
                              WHEN A.[RelationID] = 13982
                                  THEN IIF(S.[Nights] BETWEEN A.[DayAgeMin] AND A.[DayAgeMax], 1, 0)
                              WHEN A.[RelationID] = 13978 THEN IIF(F.[FreeNights] > 0, 1, 0)
                              ELSE 0 END
                WHEN A.[CategoryID] = 14113 THEN IIF(A.[DayAgeMax] > 0 AND K.[Seniors] > 0, 1, 0)
                WHEN A.[CategoryID] = 14114 THEN IIF(S.[IsHoneymoon] = 1, 1, 0)
                WHEN A.[CategoryID] = 14115 THEN IIF(S.[IsCompanyCard] = 1, 1, 0)
                WHEN A.[CategoryID] = 14123 THEN IIF(S.[IsExpedient] = 1, 1, 0)
                WHEN A.[CategoryID] IN (14117, 14122) THEN 1
                ELSE 0 END = 1;

    INSERT INTO #Combos ([StayID], [No], [Other])
    SELECT A.[StayID], V.[No], V.[Other]
    FROM   #Items AS A
           INNER JOIN [contract].[ContractActionCombos] AS X
                   ON  X.[ActionID] = A.[ActionID]
                   AND X.[Active] = 1
           INNER JOIN #Items AS B
                   ON  B.[StayID] = A.[StayID]
                   AND B.[ContractID] = A.[ContractID]
                   AND B.[ActionID] = X.[OtherActionID]
           CROSS APPLY (VALUES (A.[No], B.[No]), (B.[No], A.[No])) AS V ([No], [Other]);

    /* ---------- Hangi aksiyon hangi adımda? ----------
       Açık adımı olan konaklamaya sıradaki uyumlu yüzde eklenir; eklenecek kalmadıysa adım kapanır ve sıradaki uyumlu
       aksiyon yeni adımı başlatır. Tutar türündeki aksiyon tek başına bir adımdır. */
    WHILE @Rows > 0
    BEGIN
        SET @Step += 1;

        -- Açık adıma sıradaki yüzde
        TRUNCATE TABLE #Picked;
        INSERT INTO #Picked ([StayID], [No])
        SELECT I.[StayID], MIN(I.[No])
        FROM   #Items AS M
               INNER JOIN #Items AS I
                       ON  I.[StayID] = M.[StayID]
                       AND I.[ContractID] = M.[ContractID]
                       AND I.[Calculation] = M.[Calculation]
                       AND I.[State] = 0
                       AND I.[IsPercent] = 1
                       AND I.[CategoryID] <> 14113
        WHERE  M.[State] = 3
        AND    NOT EXISTS (SELECT 1
                           FROM   #Combos AS X
                                  INNER JOIN #Items AS P
                                          ON  P.[StayID] = X.[StayID]
                                          AND P.[No] = X.[Other]
                           WHERE  X.[StayID] = I.[StayID]
                           AND    X.[No] = I.[No]
                           AND    P.[State] = 1
                           AND    (P.[IsMain] = 0 OR P.[IsLate] = 0))
        GROUP BY I.[StayID];

        UPDATE I
        SET    [State] = 1, [StepNo] = M.[StepNo]
        FROM   #Items AS I
               INNER JOIN #Picked AS P
                       ON  P.[StayID] = I.[StayID]
                       AND P.[No] = I.[No]
               INNER JOIN #Items AS M
                       ON  M.[StayID] = I.[StayID]
                       AND M.[State] = 3;
        SET @Rows = @@ROWCOUNT;

        -- Eklenecek yüzde kalmadı: adım kapanır, sıranın aynı yerinde kalan yüzdeler uygulanmaz.
        UPDATE I
        SET    [State] = 2
        FROM   #Items AS I
               INNER JOIN #Items AS M
                       ON  M.[StayID] = I.[StayID]
                       AND M.[State] = 3
                       AND M.[ContractID] = I.[ContractID]
                       AND M.[Calculation] = I.[Calculation]
        WHERE  I.[State] = 0
        AND    I.[IsPercent] = 1
        AND    I.[CategoryID] <> 14113
        AND    NOT EXISTS (SELECT 1 FROM #Picked AS P WHERE P.[StayID] = I.[StayID]);

        UPDATE M
        SET    [State] = 1
        FROM   #Items AS M
        WHERE  M.[State] = 3
        AND    NOT EXISTS (SELECT 1 FROM #Picked AS P WHERE P.[StayID] = M.[StayID]);
        SET @Rows += @@ROWCOUNT;

        -- Açık adımı olmayan konaklamada yeni adım
        TRUNCATE TABLE #Picked;
        INSERT INTO #Picked ([StayID], [No])
        SELECT I.[StayID], MIN(I.[No])
        FROM   #Items AS I
        WHERE  I.[State] = 0
        AND    NOT EXISTS (SELECT 1 FROM #Items AS M WHERE M.[StayID] = I.[StayID] AND M.[State] = 3)
        AND    NOT EXISTS (SELECT 1
                           FROM   #Combos AS X
                                  INNER JOIN #Items AS P
                                          ON  P.[StayID] = X.[StayID]
                                          AND P.[No] = X.[Other]
                           WHERE  X.[StayID] = I.[StayID]
                           AND    X.[No] = I.[No]
                           AND    P.[State] = 1
                           AND    (P.[IsMain] = 0 OR P.[IsLate] = 0))
        GROUP BY I.[StayID];

        -- Sırası geçen uyumsuz aksiyon bir daha denenmez.
        UPDATE I
        SET    [State] = 2
        FROM   #Items AS I
               INNER JOIN #Picked AS P
                       ON  P.[StayID] = I.[StayID]
                       AND P.[No] > I.[No]
        WHERE  I.[State] = 0;

        UPDATE I
        SET    [State] = IIF(I.[IsPercent] = 1, 3, 1), [IsMain] = 1, [StepNo] = @Step
        FROM   #Items AS I
               INNER JOIN #Picked AS P
                       ON  P.[StayID] = I.[StayID]
                       AND P.[No] = I.[No];
        SET @Rows += @@ROWCOUNT;
    END;

    /* ---------- Uygulanan aksiyonların geceleri ---------- */
    INSERT INTO #Effects ([StayID], [No], [StayDate], [StepNo])
    SELECT I.[StayID], I.[No], N.[StayDate], I.[StepNo]
    FROM   #Items AS I
           INNER JOIN @Stays AS S
                   ON S.[StayID] = I.[StayID]
           INNER JOIN #Nights AS N
                   ON N.[StayID] = I.[StayID]
    WHERE  I.[State] = 1
    AND    I.[IsLate] = 0
    AND    CASE WHEN I.[IsPercent] = 0 AND I.[AffectingID] IN (13971, 13972, 13973, 13974)
                    -- Konaklamada bir kez: son geceye yazılır.
                    THEN IIF(N.[StayDate] = DATEADD(DAY, S.[Nights] - 1, S.[ArrivalDate]), 1, 0)
                WHEN I.[ApplicationID] IN (14129, 14130)
                    THEN IIF(N.[StayDate] BETWEEN I.[DateFrom] AND I.[DateTo], 1, 0)
                ELSE 1 END = 1;

    -- Aynı adımda, adımı başlatanla birlikte kullanılamayan aksiyon onun gecelerinde uygulanmaz.
    DELETE E
    FROM   #Effects AS E
           INNER JOIN #Combos AS X
                   ON  X.[StayID] = E.[StayID]
                   AND X.[No] = E.[No]
           INNER JOIN #Items AS M
                   ON  M.[StayID] = X.[StayID]
                   AND M.[No] = X.[Other]
                   AND M.[IsMain] = 1
                   AND M.[StepNo] = E.[StepNo]
           INNER JOIN #Effects AS N
                   ON  N.[StayID] = M.[StayID]
                   AND N.[No] = M.[No]
                   AND N.[StayDate] = E.[StayDate];

    /* ---------- Adımların fiyata uygulanması ---------- */
    SET @Steps = (SELECT MAX(I.[StepNo]) FROM #Items AS I);
    SET @Step = 1;

    WHILE @Step <= @Steps
    BEGIN
        WITH Changes AS
        (
            SELECT M.[StayID], N.[StayDate], M.[CategoryID], M.[IsPercent], M.[Seniors], Q.[Adult], Q.[Child],
                   M.[OptionID], M.[FreeNights], S.[Nights], S.[ArrivalDate],
                   CONVERT(numeric(15, 3), ISNULL(T.[Amount], 0)) AS [Amount],
                   CONVERT(numeric(15, 3), IIF(Q.[Child] > 0, ISNULL(T.[ChildAmount], 0), 0)) AS [ChildAmount]
            FROM   #Items AS M
                   INNER JOIN @Stays AS S
                           ON S.[StayID] = M.[StayID]
                   INNER JOIN #Parts AS Q
                           ON  Q.[StayID] = M.[StayID]
                           AND Q.[PartNo] = M.[PartNo]
                   INNER JOIN #Nights AS N
                           ON N.[StayID] = M.[StayID]
                   OUTER APPLY (SELECT SUM(I.[Amount]) AS [Amount], SUM(I.[ChildAmount]) AS [ChildAmount]
                                FROM   #Effects AS E
                                       INNER JOIN #Items AS I
                                               ON  I.[StayID] = E.[StayID]
                                               AND I.[No] = E.[No]
                                WHERE  E.[StayID] = M.[StayID]
                                AND    E.[StepNo] = @Step
                                AND    E.[StayDate] = N.[StayDate]) AS T
            WHERE  M.[StepNo] = @Step
            AND    M.[IsMain] = 1
        )
        UPDATE N
        SET    [AdultRate] = V.[AdultRate],
               [ChildRate] = V.[ChildRate],
               [FinalRate] = V.[FinalRate]
        FROM   #Nights AS N
               INNER JOIN Changes AS C
                       ON  C.[StayID] = N.[StayID]
                       AND C.[StayDate] = N.[StayDate]
               -- Senior payı eski sistemde float hesaplanır; yuvarlaması aynı kalsın diye burada da öyledir.
               CROSS APPLY (SELECT CONVERT(numeric(15, 3),
                                           N.[AdultRate] + ((N.[AdultRate] * (C.[Amount]
                                               * (CONVERT(float, C.[Seniors])
                                                  / NULLIF(CONVERT(float, C.[Adult]), 0)))) / 100.0)) AS [AdultRate]
                           ) AS Y
               CROSS APPLY (SELECT CASE WHEN C.[FreeNights] = 0 THEN 0
                                        WHEN C.[OptionID] = 14064   -- son geceler
                                            THEN IIF(DATEDIFF(DAY, N.[StayDate], C.[ArrivalDate]) + C.[Nights]
                                                     <= C.[FreeNights], 1, 0)
                                        WHEN C.[OptionID] = 14066   -- ilk geceler
                                            THEN IIF(DATEDIFF(DAY, C.[ArrivalDate], N.[StayDate])
                                                     < C.[FreeNights], 1, 0)
                                        ELSE 0 END AS [IsFree]) AS F
               CROSS APPLY (SELECT IIF(F.[IsFree] = 1, 0, N.[AdultRate] + ((N.[AdultRate] * C.[Amount]) / 100))
                                       AS [AdultRate],
                                   IIF(F.[IsFree] = 1, 0, N.[ChildRate] + ((N.[ChildRate] * C.[Amount]) / 100))
                                       AS [ChildRate],
                                   IIF(F.[IsFree] = 1, 0, N.[FinalRate] + ((N.[FinalRate] * C.[Amount]) / 100))
                                       AS [FinalRate]
                            WHERE  C.[IsPercent] = 1
                            AND    C.[CategoryID] <> 14113
                            UNION ALL
                            SELECT Y.[AdultRate], N.[ChildRate], Y.[AdultRate] + N.[ChildRate]
                            WHERE  C.[IsPercent] = 1
                            AND    C.[CategoryID] = 14113
                            UNION ALL
                            SELECT IIF(F.[IsFree] = 1, 0, N.[AdultRate] + C.[Amount]),
                                   IIF(F.[IsFree] = 1, 0, N.[ChildRate] + C.[ChildAmount]),
                                   IIF(F.[IsFree] = 1, 0, N.[FinalRate] + C.[Amount] + C.[ChildAmount])
                            WHERE  C.[IsPercent] = 0) AS V;

        SET @Step += 1;
    END;

    /* ---------- Sonuçlar ---------- */
    IF @View IN (0, 1)
        SELECT S.[StayID], IIF(COUNT(N.[StayDate]) = 0, 0, 1) AS [IsPriced],
               ISNULL(SUM(N.[BaseRate]), 0) AS [BaseTotal], ISNULL(SUM(N.[FinalRate]), 0) AS [FinalTotal]
        FROM   @Stays AS S
               LEFT JOIN #Nights AS N
                      ON N.[StayID] = S.[StayID]
        GROUP BY S.[StayID]
        ORDER BY S.[StayID];

    IF @View IN (0, 2)
        SELECT N.[StayID], N.[StayDate], N.[BaseRate], N.[AdultRate], N.[ChildRate], N.[FinalRate]
        FROM   #Nights AS N
        ORDER BY N.[StayID], N.[StayDate];

    IF @View IN (0, 3)
        SELECT I.[StayID], DENSE_RANK() OVER (PARTITION BY I.[StayID] ORDER BY I.[StepNo]) AS [StepNo], I.[ActionID],
               I.[CategoryID], IIF(I.[IsPercent] = 1, 14041, 14040) AS [AmountTypeID], I.[AffectingID], I.[Calculation],
               I.[Amount], I.[ChildAmount], X.[Nights], X.[DateFrom], X.[DateTo]
        FROM   #Items AS I
               CROSS APPLY (SELECT COUNT(*) AS [Nights], MIN(E.[StayDate]) AS [DateFrom], MAX(E.[StayDate]) AS [DateTo]
                            FROM   #Effects AS E
                            WHERE  E.[StayID] = I.[StayID]
                            AND    E.[No] = I.[No]) AS X
        WHERE  X.[Nights] > 0
        ORDER BY I.[StayID], I.[StepNo], I.[No];
END
GO
