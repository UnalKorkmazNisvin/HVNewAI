/* ============================================================================
   HappyVerse - [common].[RoomPaxes]: odaların kişi kombinasyonları (05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 039_common_rooms.sql çalışmış olmalıdır; bu dosya
   CrudRooms'u değiştirmez, oda kaydından sonra üreticiyi CrudRooms çağırır (039'daki çağrı).

   Yordamlar:
     BuildRoomPaxes    : üretim kuralları (iç yordam; kontrat odaları da kullanır, Sql\096).
     SetRoomPaxes      : kombinasyon üreticisi (eski [tscommon].[tspSetRoomPaxes], set-based). İç yordam; yetki
                         denetimi yapmaz (CrudRooms ve bakım script'leri çağırır). @Preview = 1: hiçbir kayda
                         yazmaz, sonucu [common].[RoomPaxesGenerated] tablosuna koyar (aktarılan veriyle
                         karşılaştırma; 042_common_roompaxes_compare.sql).
     GetRoomPaxesList  : odanın kombinasyonları (oda formundaki Paxes sekmesi).
     CrudRoomPaxes     : yalnızca UPDATE: Aktif ([Status]) ve Görünüm ([Category]) işaretleri (eski UPDATEPAX).

   Üretim kuralları (eski yordamdan; tarihler o yordamın açıklamalarındaki kullanıcı kararlarıdır):
     - Odalar: aktif oda, aktif otel. MaxPax 0 ise AdultMax + ChildMax (2026-07-14; TotalBed kullanılmaz).
     - Yetişkin çarpanları Details.Adults listesidir. Liste AdultMin..AdultMax aralığını birebir karşılamıyorsa
       yeniden kurulur ve Rooms.Details'e yazılır (2026-10-20): aralıktaki girilmiş çarpan (> 0) korunur, eksik
       yetişkin formülle gelir, aralık dışı satır silinir. Formül: 1 yetişkin 1,5 (2026-09-14); standart yatak
       sayısında yetişkin sayısı; üstünde standart + 0,7 x fark; altında yetişkin sayısı.
     - Çocuk yaş bantları Details.childAges: N. çocuğun bantları Ord N1..N5 (Age > 0); bandın başlangıcı bir
       önceki Ord'un yaşı (yuvarlanır; N0 = 0), indirimi kendi Disc'i. Bandı girilmemiş çocuk, girilmiş son
       çocuğun bantlarını alır (2026-08-07). Otel Adult Only ise (Hotels.Details $.Operationals.AdultOnly = 1)
       çocuklu kombinasyon üretilmez (2026-07-24).
     - Kombinasyonlar: her yetişkin sayısı (AdultMin..AdultMax) ve 0..ChildMax çocuk, yetişkin + çocuk <= MaxPax;
       çocuklar bantların bütün seçimleriyle.
     - Aynı çocukların farklı sırayla yazılmış kopyası tek satır kalır (2026-10-22; ChildrenID 21924 "Entered
       Order" hariç). Kalan kopya hesap türüne göre seçilir: 21922 Age Descending büyük bandı öne, 21923 Age
       Ascending küçük bandı öne alır.
     - PaxOrder = yetişkin, çocuk, bantlar sırasıyla 11, 12, ... (konumsal sıra numarasıdır).
       AdultMultiply = yetişkin çarpanı; ChildMultiply = çocukların (100 - Disc) / 100 toplamı.
     - Görünüm ([Category]): bebek bandı (0 < bant sonu <= odanın InfantAge'i) içeren kombinasyon 0, diğerleri 1
       (2026-07-11); var olan satırda kombinasyon aynı kaldıysa kullanıcının işareti korunur (2026-08-07).
     - Üretilmeyen eski satırlar silinmez, Level = 3 olur; üretilenler Level = 1.
   Eski yordamdan bilerek farklı (05.12.2026):
     - ChildMax'ın üstündeki çocuk bantları kullanılmaz (eski yordam ChildMax'ı yalnızca bant mirasında
       denetliyordu).
     - Kopya silme aynı çocuk kümesinin bütün sıralamalarını kapsar (eski yordam yalnızca iki çocuğun yer
       değiştirdiği kopyaları siliyordu; üç farklı bantlı çocukta döngüsel kopya kalıyordu).
     - Kombinasyon aynı kaldıysa Aktif işareti ([Status]) korunur (eski yordam her üretimde 1 yapıyordu).
     - Standart yatağın 5 ve daha fazla üstündeki yetişkinde formül 0,7 x fark (eski yordam 4,2 yazıyordu).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Üreticinin deneme çıktısı (@Preview = 1). Asıl tablo değildir; uygulama okumaz. */
IF OBJECT_ID(N'[common].[RoomPaxesGenerated]', N'U') IS NULL
BEGIN
    CREATE TABLE [common].[RoomPaxesGenerated]
    (
        [RoomID]        int           NOT NULL,
        [PaxOrder]      smallint      NOT NULL,
        [HotelID]       int           NOT NULL,
        [Adult]         smallint      NOT NULL,
        [Child]         smallint      NOT NULL,
        [Child1From]    smallint      NOT NULL,
        [Child1To]      numeric(6, 2) NOT NULL,
        [Child1Disc]    numeric(6, 2) NOT NULL,
        [Child2From]    smallint      NOT NULL,
        [Child2To]      numeric(6, 2) NOT NULL,
        [Child2Disc]    numeric(6, 2) NOT NULL,
        [Child3From]    smallint      NOT NULL,
        [Child3To]      numeric(6, 2) NOT NULL,
        [Child3Disc]    numeric(6, 2) NOT NULL,
        [Child4From]    smallint      NOT NULL,
        [Child4To]      numeric(6, 2) NOT NULL,
        [Child4Disc]    numeric(6, 2) NOT NULL,
        [Child5From]    smallint      NOT NULL,
        [Child5To]      numeric(6, 2) NOT NULL,
        [Child5Disc]    numeric(6, 2) NOT NULL,
        [AdultMultiply] numeric(8, 3) NOT NULL,
        [ChildMultiply] numeric(7, 3) NOT NULL,
        [Category]      tinyint       NOT NULL,
        [GeneratedAt]   datetime2     NOT NULL
                      CONSTRAINT [DF_common_RoomPaxesGenerated_GeneratedAt] DEFAULT (GETDATE()),
        CONSTRAINT [PK_common_RoomPaxesGenerated] PRIMARY KEY ([RoomID], [PaxOrder])
    );
END;
GO

/* Kombinasyon üreticisinin çekirdeği: çağıranın doldurduğu #Rooms'tan #AdultsOld, #Adults ve #Paxes tablolarını
   doldurur; hiçbir kayda yazmaz. Dört tabloyu çağıran açar (SetRoomPaxes ve [contract].[SetContractRoomPaxes], 096).
   #Rooms.[RoomID] yalnızca anahtardır: otel odasında RoomID, kontrat odasında ContractRoomID. */
CREATE OR ALTER PROCEDURE [common].[BuildRoomPaxes]
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @CalcAscending int = 21923;   -- ChildCalculation: Age Ascending
    DECLARE @CalcEntered   int = 21924;   -- ChildCalculation: Entered Order

    /* Yetişkin çarpanları: kayıttaki liste ve odanın aralığı. */
    INSERT INTO #AdultsOld
    SELECT R.[RoomID], ISNULL(A.[Adult], 0), ISNULL(A.[Multi], 0), CAST(J.[key] AS int)
    FROM   #Rooms AS R
           CROSS APPLY OPENJSON(R.[Details], N'$.Adults') AS J
           CROSS APPLY OPENJSON(J.[value]) WITH ([Adult] smallint, [Multi] numeric(8, 3)) AS A;

    WITH Numbers AS
    (
        SELECT TOP (256) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS smallint) AS [N]
        FROM   sys.all_objects
    )
    INSERT INTO #Adults
    SELECT R.[RoomID], N.[N],
           ISNULL((SELECT TOP (1) O.[Multi]
                   FROM   #AdultsOld AS O
                   WHERE  O.[RoomID] = R.[RoomID]
                   AND    O.[Adult] = N.[N]
                   AND    O.[Multi] > 0
                   ORDER BY O.[Ord]),
                  CASE WHEN N.[N] = 1          THEN 1.5
                       WHEN N.[N] > R.[StdBed] THEN R.[StdBed] + 0.7 * (N.[N] - R.[StdBed])
                       ELSE N.[N]
                  END)
    FROM   #Rooms AS R
           INNER JOIN Numbers AS N
                   ON N.[N] BETWEEN R.[AdultMin] AND R.[AdultMax];

    /* Çocuk yaş bantları: Ord = çocuk x 10 + bant (N0 bandın başı, N1..N5 bant sonları). */
    CREATE TABLE #Ages
    (
        [RoomID] int           NOT NULL,
        [Ord]    smallint      NOT NULL,
        [Age]    numeric(7, 2) NOT NULL,
        [Disc]   numeric(7, 2) NOT NULL
    );

    INSERT INTO #Ages
    SELECT R.[RoomID], A.[Ord], ISNULL(A.[Age], 0), ISNULL(A.[Disc], 0)
    FROM   #Rooms AS R
           CROSS APPLY OPENJSON(R.[Details], N'$.childAges')
                       WITH ([Ord] smallint, [Age] numeric(7, 2), [Disc] numeric(10, 2)) AS A
    WHERE  R.[ChildMax] > 0
    AND    R.[AdultOnly] = 0
    AND    A.[Ord] BETWEEN 11 AND 55;

    CREATE TABLE #OwnBands
    (
        [RoomID]  int           NOT NULL,
        [Child]   tinyint       NOT NULL,
        [Band]    tinyint       NOT NULL,
        [FromAge] smallint      NOT NULL,
        [ToAge]   numeric(6, 2) NOT NULL,
        [Disc]    numeric(6, 2) NOT NULL
    );

    INSERT INTO #OwnBands
    SELECT A.[RoomID], A.[Ord] / 10, A.[Ord] % 10,
           CAST(ROUND(ISNULL(P.[Age], 0), 0) AS smallint), A.[Age], A.[Disc]
    FROM   #Ages AS A
           LEFT JOIN #Ages AS P
                  ON P.[RoomID] = A.[RoomID]
                 AND P.[Ord] = A.[Ord] - 1
    WHERE  A.[Ord] % 10 BETWEEN 1 AND 5
    AND    A.[Age] > 0;

    -- Bandı girilmemiş çocuk, bandı girilmiş en yakın önceki çocuğun bantlarını alır; ChildMax'ın üstü alınmaz.
    CREATE TABLE #Bands
    (
        [RoomID]  int           NOT NULL,
        [Child]   tinyint       NOT NULL,
        [Band]    tinyint       NOT NULL,
        [FromAge] smallint      NOT NULL,
        [ToAge]   numeric(6, 2) NOT NULL,
        [Disc]    numeric(6, 2) NOT NULL
    );

    WITH Slots AS
    (
        SELECT R.[RoomID], CAST(S.[Child] AS tinyint) AS [Child]
        FROM   #Rooms AS R
               CROSS JOIN (VALUES (1), (2), (3), (4), (5)) AS S ([Child])
        WHERE  S.[Child] <= R.[ChildMax]
    ),
    Source AS
    (
        SELECT S.[RoomID], S.[Child],
               (SELECT MAX(O.[Child])
                FROM   #OwnBands AS O
                WHERE  O.[RoomID] = S.[RoomID]
                AND    O.[Child] <= S.[Child]) AS [FromChild]
        FROM   Slots AS S
    )
    INSERT INTO #Bands
    SELECT S.[RoomID], S.[Child], O.[Band], O.[FromAge], O.[ToAge], O.[Disc]
    FROM   Source AS S
           INNER JOIN #OwnBands AS O
                   ON O.[RoomID] = S.[RoomID]
                  AND O.[Child] = S.[FromChild]
    -- Birinci çocuğun bandı yoksa çocuklu kombinasyon yoktur.
    WHERE  EXISTS (SELECT 1 FROM #OwnBands AS F WHERE F.[RoomID] = S.[RoomID] AND F.[Child] = 1);

    /* Kombinasyonlar: yetişkin satırı, sonra çocuklar sırayla eklenir (yetişkin + çocuk <= MaxPax). */
    CREATE TABLE #Combos
    (
        [RoomID] int           NOT NULL,
        [Adult]  smallint      NOT NULL,
        [Child]  smallint      NOT NULL,
        [Multi]  numeric(8, 3) NOT NULL,
        [C10] smallint NOT NULL, [C11] numeric(6, 2) NOT NULL, [C12] numeric(6, 2) NOT NULL,
        [C20] smallint NOT NULL, [C21] numeric(6, 2) NOT NULL, [C22] numeric(6, 2) NOT NULL,
        [C30] smallint NOT NULL, [C31] numeric(6, 2) NOT NULL, [C32] numeric(6, 2) NOT NULL,
        [C40] smallint NOT NULL, [C41] numeric(6, 2) NOT NULL, [C42] numeric(6, 2) NOT NULL,
        [C50] smallint NOT NULL, [C51] numeric(6, 2) NOT NULL, [C52] numeric(6, 2) NOT NULL
    );

    WITH Paxes AS
    (
        SELECT A.[RoomID], A.[Adult], CAST(0 AS smallint) AS [Child], A.[Multi],
               CAST(0 AS smallint) AS [C10], CAST(0 AS numeric(6, 2)) AS [C11], CAST(0 AS numeric(6, 2)) AS [C12],
               CAST(0 AS smallint) AS [C20], CAST(0 AS numeric(6, 2)) AS [C21], CAST(0 AS numeric(6, 2)) AS [C22],
               CAST(0 AS smallint) AS [C30], CAST(0 AS numeric(6, 2)) AS [C31], CAST(0 AS numeric(6, 2)) AS [C32],
               CAST(0 AS smallint) AS [C40], CAST(0 AS numeric(6, 2)) AS [C41], CAST(0 AS numeric(6, 2)) AS [C42],
               CAST(0 AS smallint) AS [C50], CAST(0 AS numeric(6, 2)) AS [C51], CAST(0 AS numeric(6, 2)) AS [C52]
        FROM   #Adults AS A
               INNER JOIN #Rooms AS R
                       ON R.[RoomID] = A.[RoomID]
        WHERE  A.[Adult] <= R.[MaxPax]
        UNION ALL
        SELECT P.[RoomID], P.[Adult], CAST(P.[Child] + 1 AS smallint), P.[Multi],
               IIF(B.[Child] = 1, B.[FromAge], P.[C10]), IIF(B.[Child] = 1, B.[ToAge], P.[C11]),
               IIF(B.[Child] = 1, B.[Disc], P.[C12]),
               IIF(B.[Child] = 2, B.[FromAge], P.[C20]), IIF(B.[Child] = 2, B.[ToAge], P.[C21]),
               IIF(B.[Child] = 2, B.[Disc], P.[C22]),
               IIF(B.[Child] = 3, B.[FromAge], P.[C30]), IIF(B.[Child] = 3, B.[ToAge], P.[C31]),
               IIF(B.[Child] = 3, B.[Disc], P.[C32]),
               IIF(B.[Child] = 4, B.[FromAge], P.[C40]), IIF(B.[Child] = 4, B.[ToAge], P.[C41]),
               IIF(B.[Child] = 4, B.[Disc], P.[C42]),
               IIF(B.[Child] = 5, B.[FromAge], P.[C50]), IIF(B.[Child] = 5, B.[ToAge], P.[C51]),
               IIF(B.[Child] = 5, B.[Disc], P.[C52])
        FROM   Paxes AS P
               INNER JOIN #Rooms AS R
                       ON R.[RoomID] = P.[RoomID]
               INNER JOIN #Bands AS B
                       ON B.[RoomID] = P.[RoomID]
                      AND B.[Child] = P.[Child] + 1
        WHERE  P.[Adult] + P.[Child] + 1 <= R.[MaxPax]
    )
    INSERT INTO #Combos
    SELECT P.[RoomID], P.[Adult], P.[Child], P.[Multi],
           P.[C10], P.[C11], P.[C12], P.[C20], P.[C21], P.[C22], P.[C30], P.[C31], P.[C32],
           P.[C40], P.[C41], P.[C42], P.[C50], P.[C51], P.[C52]
    FROM   Paxes AS P
    OPTION (MAXRECURSION 10);

    /* Kopya silme ve sıra numarası. Kopya anahtarı: çocukların bantları sıralı (sıra farkı yok sayılır). */
    WITH Keyed AS
    (
        SELECT C.*, R.[ChildrenID], R.[InfantAge],
               (SELECT STRING_AGG(CONCAT(K.[F], '-', K.[T]), '|') WITHIN GROUP (ORDER BY K.[T], K.[F])
                FROM   (VALUES (C.[C10], C.[C11]), (C.[C20], C.[C21]), (C.[C30], C.[C31]),
                               (C.[C40], C.[C41]), (C.[C50], C.[C51])) AS K ([F], [T])
                WHERE  K.[T] > 0) AS [ChildKey]
        FROM   #Combos AS C
               INNER JOIN #Rooms AS R
                       ON R.[RoomID] = C.[RoomID]
    ),
    Ranked AS
    (
        SELECT K.*,
               ROW_NUMBER() OVER (PARTITION BY K.[RoomID], K.[Adult], K.[Child],
                                               IIF(K.[ChildrenID] = @CalcEntered OR K.[Child] < 2,
                                                   CONCAT(K.[C10], '-', K.[C11], '|', K.[C20], '-', K.[C21], '|',
                                                          K.[C30], '-', K.[C31], '|', K.[C40], '-', K.[C41], '|',
                                                          K.[C50], '-', K.[C51]),
                                                   K.[ChildKey])
                                  ORDER BY IIF(K.[ChildrenID] = @CalcAscending, K.[C10], -K.[C10]), K.[C11],
                                           IIF(K.[ChildrenID] = @CalcAscending, K.[C20], -K.[C20]), K.[C21],
                                           IIF(K.[ChildrenID] = @CalcAscending, K.[C30], -K.[C30]), K.[C31],
                                           IIF(K.[ChildrenID] = @CalcAscending, K.[C40], -K.[C40]), K.[C41],
                                           IIF(K.[ChildrenID] = @CalcAscending, K.[C50], -K.[C50]), K.[C51])
                   AS [Copy]
        FROM   Keyed AS K
    )
    INSERT INTO #Paxes
    SELECT K.[RoomID],
           CAST(ROW_NUMBER() OVER (PARTITION BY K.[RoomID]
                                   ORDER BY K.[Adult], K.[Child], K.[C10], K.[C11], K.[C20], K.[C21], K.[C30],
                                            K.[C31], K.[C40], K.[C41], K.[C50], K.[C51]) + 10 AS smallint),
           K.[Adult], K.[Child], K.[Multi],
           CAST((IIF(K.[C11] = 0, 0, 100 - K.[C12]) + IIF(K.[C21] = 0, 0, 100 - K.[C22])
                 + IIF(K.[C31] = 0, 0, 100 - K.[C32]) + IIF(K.[C41] = 0, 0, 100 - K.[C42])
                 + IIF(K.[C51] = 0, 0, 100 - K.[C52])) / 100 AS numeric(7, 3)),
           IIF((K.[C11] > 0 AND K.[C11] <= K.[InfantAge]) OR (K.[C21] > 0 AND K.[C21] <= K.[InfantAge])
               OR (K.[C31] > 0 AND K.[C31] <= K.[InfantAge]) OR (K.[C41] > 0 AND K.[C41] <= K.[InfantAge])
               OR (K.[C51] > 0 AND K.[C51] <= K.[InfantAge]), 1, 0),
           K.[C10], K.[C11], K.[C12], K.[C20], K.[C21], K.[C22], K.[C30], K.[C31], K.[C32],
           K.[C40], K.[C41], K.[C42], K.[C50], K.[C51], K.[C52]
    FROM   Ranked AS K
    WHERE  K.[Copy] = 1;
END
GO

CREATE OR ALTER PROCEDURE [common].[SetRoomPaxes]
(
    @RoomID       int = 0,
    @HotelID      int = 0,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Preview      bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @PaxIconID int = 1465;

    CREATE TABLE #Rooms
    (
        [RoomID]      int           NOT NULL PRIMARY KEY,
        [HotelID]     int           NOT NULL,
        [Order]       smallint      NOT NULL,
        [ChildrenID]  int           NOT NULL,
        [RoomCode]    nvarchar(10)  NOT NULL,
        [AlterCode]   varchar(10)   NOT NULL,
        [BaseCode]    varchar(10)   NOT NULL,
        [BaseValues]  varchar(20)   NOT NULL,
        [StdBed]      smallint      NOT NULL,
        [AdultMin]    smallint      NOT NULL,
        [AdultMax]    smallint      NOT NULL,
        [ChildMax]    smallint      NOT NULL,
        [MaxPax]      smallint      NOT NULL,
        [InfantAge]   numeric(6, 2) NOT NULL,
        [AdultOnly]   bit           NOT NULL,
        [Details]     varchar(max)  NOT NULL
    );

    INSERT INTO #Rooms
    SELECT R.[RoomID], R.[HotelID], R.[Order], ISNULL(R.[ChildrenID], 0), LEFT(R.[RoomCode], 10),
           LEFT(R.[AlterCode], 10), LEFT(R.[BaseCode], 10), R.[BaseValues],
           IIF(R.[StandartBed] > 0, R.[StandartBed], R.[AdultMin]), R.[AdultMin], R.[AdultMax],
           IIF(R.[ChildMax] > 5, 5, R.[ChildMax]),
           IIF(R.[MaxPax] > 0, R.[MaxPax], R.[AdultMax] + R.[ChildMax]), R.[InfantAge],
           IIF(ISNULL(TRY_CONVERT(int, JSON_VALUE(IIF(ISJSON(H.[Details]) = 1, H.[Details], '{}'),
                                                  '$.Operationals.AdultOnly')), 0) = 1, 1, 0),
           IIF(ISJSON(R.[Details]) = 1, R.[Details], '{}')
    FROM   [common].[Rooms] AS R
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = R.[HotelID]
                  AND H.[Active] = 1
    WHERE  R.[Active] = 1
    AND    (ISNULL(@RoomID, 0) <= 0 OR R.[RoomID] = @RoomID)
    AND    (ISNULL(@HotelID, 0) <= 0 OR R.[HotelID] = @HotelID);

    IF NOT EXISTS (SELECT 1 FROM #Rooms)
        RETURN;

    /* Yetişkin çarpanları (#AdultsOld: kayıttaki liste, #Adults: odanın aralığı) ve kombinasyonlar. */
    CREATE TABLE #AdultsOld
    (
        [RoomID] int           NOT NULL,
        [Adult]  smallint      NOT NULL,
        [Multi]  numeric(8, 3) NOT NULL,
        [Ord]    int           NOT NULL
    );

    CREATE TABLE #Adults
    (
        [RoomID] int           NOT NULL,
        [Adult]  smallint      NOT NULL,
        [Multi]  numeric(8, 3) NOT NULL,
        PRIMARY KEY ([RoomID], [Adult])
    );

    CREATE TABLE #Paxes
    (
        [RoomID]   int           NOT NULL,
        [PaxOrder] smallint      NOT NULL,
        [Adult]    smallint      NOT NULL,
        [Child]    smallint      NOT NULL,
        [Multi]    numeric(8, 3) NOT NULL,
        [ChdMulti] numeric(7, 3) NOT NULL,
        [Infant]   bit           NOT NULL,
        [C10] smallint NOT NULL, [C11] numeric(6, 2) NOT NULL, [C12] numeric(6, 2) NOT NULL,
        [C20] smallint NOT NULL, [C21] numeric(6, 2) NOT NULL, [C22] numeric(6, 2) NOT NULL,
        [C30] smallint NOT NULL, [C31] numeric(6, 2) NOT NULL, [C32] numeric(6, 2) NOT NULL,
        [C40] smallint NOT NULL, [C41] numeric(6, 2) NOT NULL, [C42] numeric(6, 2) NOT NULL,
        [C50] smallint NOT NULL, [C51] numeric(6, 2) NOT NULL, [C52] numeric(6, 2) NOT NULL,
        PRIMARY KEY ([RoomID], [PaxOrder])
    );

    EXECUTE [common].[BuildRoomPaxes];

    -- Liste aralığı birebir karşılamıyorsa (sayı, aralık dışı satır, eksik yetişkin) kayda yazılır.
    UPDATE C
    SET    C.[Details]         = JSON_MODIFY(R.[Details], N'$.Adults',
                                             JSON_QUERY((SELECT A.[Adult] AS [Adult], A.[Multi] AS [Multi]
                                                         FROM   #Adults AS A
                                                         WHERE  A.[RoomID] = R.[RoomID]
                                                         ORDER BY A.[Adult]
                                                         FOR JSON PATH))),
           C.[UpdatedBy]       = @UserId,
           C.[UpdatedTerminal] = @UserTerminal,
           C.[UpdatedAt]       = SYSUTCDATETIME()
    FROM   [common].[Rooms] AS C
           INNER JOIN #Rooms AS R
                   ON R.[RoomID] = C.[RoomID]
    WHERE  @Preview = 0
    AND    R.[AdultMax] >= R.[AdultMin]
    AND    ((SELECT COUNT(*) FROM #AdultsOld AS O WHERE O.[RoomID] = R.[RoomID]) <> R.[AdultMax] - R.[AdultMin] + 1
            OR EXISTS (SELECT 1
                       FROM   #AdultsOld AS O
                       WHERE  O.[RoomID] = R.[RoomID]
                       AND    (O.[Adult] < R.[AdultMin] OR O.[Adult] > R.[AdultMax]))
            OR (SELECT COUNT(DISTINCT O.[Adult])
                FROM   #AdultsOld AS O
                WHERE  O.[RoomID] = R.[RoomID]
                AND    O.[Adult] BETWEEN R.[AdultMin] AND R.[AdultMax]) <> R.[AdultMax] - R.[AdultMin] + 1);

    /* Deneme: sonuç yalnızca [common].[RoomPaxesGenerated]'a yazılır (odaların önceki deneme satırları silinir). */
    IF @Preview = 1
    BEGIN
        DELETE G
        FROM   [common].[RoomPaxesGenerated] AS G
               INNER JOIN #Rooms AS R
                       ON R.[RoomID] = G.[RoomID];

        INSERT INTO [common].[RoomPaxesGenerated]
            ([RoomID], [PaxOrder], [HotelID], [Adult], [Child],
             [Child1From], [Child1To], [Child1Disc], [Child2From], [Child2To], [Child2Disc],
             [Child3From], [Child3To], [Child3Disc], [Child4From], [Child4To], [Child4Disc],
             [Child5From], [Child5To], [Child5Disc], [AdultMultiply], [ChildMultiply], [Category])
        SELECT P.[RoomID], P.[PaxOrder], R.[HotelID], P.[Adult], P.[Child],
               P.[C10], P.[C11], P.[C12], P.[C20], P.[C21], P.[C22], P.[C30], P.[C31], P.[C32],
               P.[C40], P.[C41], P.[C42], P.[C50], P.[C51], P.[C52], P.[Multi], P.[ChdMulti],
               IIF(P.[Infant] = 1, 0, 1)
        FROM   #Paxes AS P
               INNER JOIN #Rooms AS R
                       ON R.[RoomID] = P.[RoomID];
        RETURN;
    END;

    /* Yazma: (RoomID, PaxOrder) satırı varsa güncellenir, yoksa eklenir; üretilmeyen satır Level = 3 olur.
       Değeri değişmeyen satır güncellenmez (temporal geçmiş şişmesin). */
    BEGIN TRANSACTION;

    UPDATE X
    SET    X.[Level]           = 3,
           X.[UpdatedBy]       = @UserId,
           X.[UpdatedTerminal] = @UserTerminal,
           X.[UpdatedAt]       = SYSUTCDATETIME()
    FROM   [common].[RoomPaxes] AS X
           INNER JOIN #Rooms AS R
                   ON R.[RoomID] = X.[RoomID]
    WHERE  X.[Active] = 1
    AND    X.[Level] <> 3
    AND    NOT EXISTS (SELECT 1 FROM #Paxes AS P WHERE P.[RoomID] = X.[RoomID] AND P.[PaxOrder] = X.[PaxOrder]);

    UPDATE X
    SET    X.[Order]           = R.[Order],
           X.[Adult]           = P.[Adult],
           X.[Child]           = P.[Child],
           X.[Child1From]      = P.[C10], X.[Child1To] = P.[C11], X.[Child1Disc] = P.[C12],
           X.[Child2From]      = P.[C20], X.[Child2To] = P.[C21], X.[Child2Disc] = P.[C22],
           X.[Child3From]      = P.[C30], X.[Child3To] = P.[C31], X.[Child3Disc] = P.[C32],
           X.[Child4From]      = P.[C40], X.[Child4To] = P.[C41], X.[Child4Disc] = P.[C42],
           X.[Child5From]      = P.[C50], X.[Child5To] = P.[C51], X.[Child5Disc] = P.[C52],
           X.[AdultMultiply]   = P.[Multi],
           X.[ChildMultiply]   = P.[ChdMulti],
           X.[HotelID]         = R.[HotelID],
           X.[RoomCode]        = R.[RoomCode],
           X.[ContractCode]    = R.[AlterCode],
           X.[BaseCode]        = R.[BaseCode],
           X.[BaseFormula]     = R.[BaseValues],
           -- Bebekli kombinasyon gizli; kombinasyon değiştiyse görünür, aynıysa kullanıcının işareti kalır.
           X.[Category]        = CASE WHEN P.[Infant] = 1 THEN 0
                                      WHEN V.[Changed] = 1 THEN 1
                                      ELSE X.[Category]
                                 END,
           X.[Status]          = IIF(V.[Changed] = 1, 1, X.[Status]),
           X.[Level]           = 1,
           X.[UpdatedBy]       = @UserId,
           X.[UpdatedTerminal] = @UserTerminal,
           X.[UpdatedAt]       = SYSUTCDATETIME()
    FROM   [common].[RoomPaxes] AS X
           INNER JOIN #Paxes AS P
                   ON P.[RoomID] = X.[RoomID]
                  AND P.[PaxOrder] = X.[PaxOrder]
           INNER JOIN #Rooms AS R
                   ON R.[RoomID] = X.[RoomID]
           CROSS APPLY (SELECT IIF(X.[Adult] <> P.[Adult] OR X.[Child] <> P.[Child] OR X.[Child1To] <> P.[C11]
                                   OR X.[Child2To] <> P.[C21] OR X.[Child3To] <> P.[C31] OR X.[Child4To] <> P.[C41]
                                   OR X.[Child5To] <> P.[C51], 1, 0) AS [Changed]) AS V
    WHERE  X.[Active] = 1
    AND    (V.[Changed] = 1
            OR X.[Level] <> 1 OR X.[Order] <> R.[Order]
            OR X.[Child1From] <> P.[C10] OR X.[Child1Disc] <> P.[C12]
            OR X.[Child2From] <> P.[C20] OR X.[Child2Disc] <> P.[C22]
            OR X.[Child3From] <> P.[C30] OR X.[Child3Disc] <> P.[C32]
            OR X.[Child4From] <> P.[C40] OR X.[Child4Disc] <> P.[C42]
            OR X.[Child5From] <> P.[C50] OR X.[Child5Disc] <> P.[C52]
            OR ISNULL(X.[AdultMultiply], -1) <> P.[Multi] OR ISNULL(X.[ChildMultiply], -1) <> P.[ChdMulti]
            OR X.[HotelID] <> R.[HotelID] OR X.[RoomCode] <> R.[RoomCode] OR X.[ContractCode] <> R.[AlterCode]
            OR X.[BaseCode] <> R.[BaseCode] OR X.[BaseFormula] <> R.[BaseValues]
            OR (P.[Infant] = 1 AND X.[Category] <> 0));

    INSERT INTO [common].[RoomPaxes]
        ([RoomID], [Order], [PaxOrder], [Adult], [Child],
         [Child1From], [Child1To], [Child1Disc], [Child2From], [Child2To], [Child2Disc],
         [Child3From], [Child3To], [Child3Disc], [Child4From], [Child4To], [Child4Disc],
         [Child5From], [Child5To], [Child5Disc], [AdultMultiply], [ChildMultiply], [HotelID], [RoomCode],
         [ContractCode], [BaseCode], [BaseFormula], [Category], [Level], [Status], [IconID], [Active],
         [CreatedBy], [CreatedTerminal])
    SELECT P.[RoomID], R.[Order], P.[PaxOrder], P.[Adult], P.[Child],
           P.[C10], P.[C11], P.[C12], P.[C20], P.[C21], P.[C22], P.[C30], P.[C31], P.[C32],
           P.[C40], P.[C41], P.[C42], P.[C50], P.[C51], P.[C52], P.[Multi], P.[ChdMulti], R.[HotelID],
           R.[RoomCode], R.[AlterCode], R.[BaseCode], R.[BaseValues], IIF(P.[Infant] = 1, 0, 1), 1, 1,
           @PaxIconID, 1, @UserId, @UserTerminal
    FROM   #Paxes AS P
           INNER JOIN #Rooms AS R
                   ON R.[RoomID] = P.[RoomID]
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [common].[RoomPaxes] AS X
                       WHERE  X.[RoomID] = P.[RoomID]
                       AND    X.[PaxOrder] = P.[PaxOrder]
                       AND    X.[Active] = 1);

    COMMIT TRANSACTION;
END
GO

/* Odanın kombinasyonları (Paxes sekmesi). @Level: 0 = yalnızca geçerli (Level 1), 1 = eskiler dahil.
   ChildText: çocukların bantları ("0-2,99 %100 + 3-11,99 %50"). */
CREATE OR ALTER PROCEDURE [common].[GetRoomPaxesList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @RoomID   int,
    @Level    tinyint = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Rooms', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT X.[RoomPaxID], X.[RoomID], X.[PaxOrder], X.[Adult], X.[Child],
           (SELECT STRING_AGG(CONCAT(K.[F], '-', FORMAT(K.[T], N'0.##'), ' %', FORMAT(K.[D], N'0.##')), ' + ')
                   WITHIN GROUP (ORDER BY K.[N])
            FROM   (VALUES (1, X.[Child1From], X.[Child1To], X.[Child1Disc]),
                           (2, X.[Child2From], X.[Child2To], X.[Child2Disc]),
                           (3, X.[Child3From], X.[Child3To], X.[Child3Disc]),
                           (4, X.[Child4From], X.[Child4To], X.[Child4Disc]),
                           (5, X.[Child5From], X.[Child5To], X.[Child5Disc])) AS K ([N], [F], [T], [D])
            WHERE  K.[T] > 0) AS [ChildText],
           X.[Child1From], X.[Child1To], X.[Child1Disc], X.[Child2From], X.[Child2To], X.[Child2Disc],
           X.[Child3From], X.[Child3To], X.[Child3Disc], X.[Child4From], X.[Child4To], X.[Child4Disc],
           X.[Child5From], X.[Child5To], X.[Child5Disc], X.[AdultMultiply], X.[ChildMultiply],
           X.[Category], X.[Level], X.[Status]
    FROM   [common].[RoomPaxes] AS X
    WHERE  X.[RoomID] = @RoomID
    AND    X.[Active] = 1
    AND    (ISNULL(@Level, 0) = 1 OR X.[Level] = 1)
    ORDER BY X.[PaxOrder]
    OPTION (RECOMPILE);
END
GO

/* Yalnızca UPDATE: Aktif ([Status], 0/1) ve Görünüm ([Category], 0/1) işaretleri; NULL gelen değişmez.
   Kombinasyonlar üreticiyle (SetRoomPaxes) oluşur; elle ekleme ve silme yoktur (422).
   Yetki: Rooms formu Update (10442). Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudRoomPaxes]
(
    @RoomPaxID    int,
    @Category     tinyint = NULL,
    @Status       tinyint = NULL,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Rooms', 0);

    IF ISNULL(@Request, '') <> 'UPDATE'
        EXECUTE [system].[RaiseError] 422, 0, N'Room pax combinations are created by the room; only flags can change.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    IF @Category NOT IN (0, 1) OR @Status NOT IN (0, 1)
        EXECUTE [system].[RaiseError] 400, 0, N'Flags must be 0 or 1.';

    UPDATE X
    SET    X.[Category]        = ISNULL(@Category, X.[Category]),
           X.[Status]          = ISNULL(@Status, X.[Status]),
           X.[UpdatedBy]       = @UserId,
           X.[UpdatedTerminal] = @UserTerminal,
           X.[UpdatedAt]       = SYSUTCDATETIME()
    FROM   [common].[RoomPaxes] AS X
    WHERE  X.[RoomPaxID] = @RoomPaxID
    AND    X.[Active] = 1;

    IF @@ROWCOUNT = 0
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    SELECT @RoomPaxID AS ItemID, 1 AS RequestResult;
END
GO
