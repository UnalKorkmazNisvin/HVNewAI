/* ============================================================================
   HappyVerse - Kontenjan ve satış durumu işlemleri (form 10247 Yield; 26.12.2026)
   Tekrar çalıştırılabilir. Önce 093 ve 096 (bu aşamayla değişen halleri), 106 ve R001 çalışmış olmalıdır.

   İşlemler ([TypeID]; eski yields.SaveActions):
     14209 Fixed         kontenjan = sayı              14213 Release Day   release = sayı
     14210 Add on Sales  kontenjan = satılan + sayı    14207 Minimum Stay  en az konaklama = sayı
     14211 Add           kontenjan + sayı              14214 Stop Sales    otel onaylayınca satış kapanır
     14212 Reduce        kontenjan - sayı, en az 0     14215 Open Sales    satış açılır
     14216 Free Sales    kontenjan = 99, satış açılır
   Kurallar:  - Stop sale beklemede başlar; onaylanan satırın günleri kapanır. Diğer işlemler hemen uygulanır.
              - 'AllotmentUndoMinutes' (15) dakika içinde işlem silinebilir, etkisi geri alınır. Stop sale ancak bu süre
                dolunca yanıtlanır. Girilen işlem değiştirilmez: süre geçtiyse yeni işlem girilir.
              - Kontenjanı başka operatörün havuzunda olan operatör, havuzuyla birlikte değişir. Stop sale onayı, ana
                kodu (AlterCode) aynı olan bütün operatörler içindir.
              - Oda kartında ana oda (CommonID) varsa işlem onun satırlarına yazılır.
              - Aynı otelin, operatörü ortak ve tarihleri kesişen başka sezon kontratı varsa aynı günlerin oradaki
                satırları da değişir (sezon geçişi).
   Gün satırı: yayındaki kontratın her günü x odası x (0 + operatörleri). Kontrat değişince eksik satır açılır, var olan
               satırın değeri korunur; tarih ya da oda dışında kalan, satışı olmayan satır silinir. Operatörler:
               paylaşımdakiler ve kontratın kendi operatörü ([contract].[AllotmentOperators]).
   Yetki     : yazma 10247; okuma kontrat formlarından biri. 'ContractEntryOpen' = 0 iken yazma 422 döner (093).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* İşlem türünün değiştirdiği alan. Geri alırken, sonraki işlemin aynı alanı değiştirip değiştirmediği buna bakar. */
CREATE OR ALTER FUNCTION [contract].[AllotmentTypes] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[TypeID], V.[Field], V.[HasQuantity], V.[IsDelta]
    FROM  (VALUES (14207, 'MinStay',   1, 0),
                  (14209, 'Allotment', 1, 0),
                  (14210, 'Allotment', 1, 0),
                  (14211, 'Allotment', 1, 1),
                  (14212, 'Allotment', 1, 1),
                  (14213, 'Release',   1, 0),
                  (14214, 'Stop',      0, 0),
                  (14215, 'Stop',      0, 0),
                  (14216, 'Allotment', 0, 0),
                  (14216, 'Stop',      0, 0)) AS V ([TypeID], [Field], [HasQuantity], [IsDelta]);
GO

/* Operatörün ana kod grubu: ana kodu (AlterCode) kendisininkiyle aynı olan ve kodu o ana kod olan operatörler. Ana
   kodu boş olan operatör tek başınadır. */
CREATE OR ALTER FUNCTION [contract].[OperatorGroup]
(
    @OperatorID int
)
RETURNS TABLE
AS
RETURN
    SELECT @OperatorID AS [OperatorID]
    UNION
    SELECT B.[OperatorID]
    FROM   [common].[Operators] AS A
           INNER JOIN [common].[Operators] AS B
                   ON B.[OperatorCode] = A.[AlterCode] OR B.[AlterCode] = A.[AlterCode]
    WHERE  A.[OperatorID] = @OperatorID
    AND    A.[AlterCode] <> '';
GO

/* Kontratın kendi satırı olan operatörleri, oda başına: paylaşımdakiler ve kontratın kendi operatörü. Satış denetimi
   operatörün satırını, operatör kontratın sahibiyse kontratın satırını da arar (112); eski sistemde operatör kendi
   kontratının paylaşımındadır.
   Kendi şirketlerimizin (21926) kontratında bu satır yoktur; eskiden gelmiş satırı varsa korunur. [Allotment] boşsa
   sayılar odanınkidir. */
CREATE OR ALTER FUNCTION [contract].[AllotmentOperators]
(
    @ContractID int
)
RETURNS TABLE
AS
RETURN
    SELECT S.[RoomID], S.[OperatorID], ISNULL(S.[PoolOperatorID], S.[OperatorID]) AS [PoolOperatorID],
           S.[Allotment], S.[SingleUse], S.[Guaranteed]
    FROM   [contract].[ContractRoomShares] AS S
    WHERE  S.[ContractID] = @ContractID
    AND    S.[Active] = 1
    UNION ALL
    SELECT K.[RoomID], C.[OperatorID], C.[OperatorID], NULL, NULL, NULL
    FROM   [contract].[Contracts] AS C
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[OperatorID]
           CROSS APPLY (SELECT DISTINCT X.[RoomID]
                        FROM   [contract].[ContractRevisions] AS R
                               INNER JOIN [contract].[ContractRooms] AS X
                                       ON  X.[RevisionID] = R.[RevisionID]
                                       AND X.[Active] = 1
                        WHERE  R.[ContractID] = C.[ContractID]
                        AND    R.[Active] = 1) AS K
    WHERE  C.[ContractID] = @ContractID
    AND   (O.[CategoryID] <> 21926
           OR EXISTS (SELECT 1 FROM [contract].[Allotments] AS A
                      WHERE  A.[HotelID] = C.[HotelID]
                      AND    A.[OperatorID] = C.[OperatorID]
                      AND    A.[ContractID] = C.[ContractID]))
    AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRoomShares] AS H
                       WHERE  H.[ContractID] = C.[ContractID]
                       AND    H.[RoomID] = K.[RoomID]
                       AND    H.[OperatorID] = C.[OperatorID]
                       AND    H.[Active] = 1);
GO

/* Yayındaki kontratın gün satırlarını tamamlar (kural script'in başında). Yayında revizyonu olmayan kontratın satırı
   açılmaz, varsa da dokunulmaz. Çağıranın transaction'ında çalışır. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[FitContractAllotments]
(
    @ContractID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HotelID int = NULL;

    SELECT @HotelID = C.[HotelID]
    FROM   [contract].[Contracts] AS C
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1
    AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                   WHERE R.[ContractID] = C.[ContractID] AND R.[Active] = 1 AND R.[Status] = 1);

    IF @HotelID IS NULL
        RETURN;

    -- Günler: aynı günü birden çok revizyon tutuyorsa sonuncusunun dönemi geçerlidir.
    CREATE TABLE #FitDays
    (
        [StayDate]    date    NOT NULL PRIMARY KEY,
        [RevisionID]  int     NOT NULL,
        [MinStay]     tinyint NOT NULL,
        [ReleaseDays] tinyint NOT NULL
    );

    INSERT INTO #FitDays ([StayDate], [RevisionID], [MinStay], [ReleaseDays])
    SELECT X.[StayDate], X.[RevisionID], X.[MinStay], X.[ReleaseDays]
    FROM  (SELECT D.[StayDate], R.[RevisionID], IIF(P.[MinStay] > 255, 255, P.[MinStay]) AS [MinStay],
                  IIF(P.[ReleaseDays] > 255, 255, P.[ReleaseDays]) AS [ReleaseDays],
                  ROW_NUMBER() OVER (PARTITION BY D.[StayDate] ORDER BY R.[RevisionNo] DESC) AS [No]
           FROM   [contract].[ContractRevisions] AS R
                  INNER JOIN [contract].[ContractPeriods] AS P
                          ON  P.[RevisionID] = R.[RevisionID]
                          AND P.[Active] = 1
                  CROSS APPLY (SELECT TOP (DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1)
                                      DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1, P.[DateFrom])
                                          AS [StayDate]
                               FROM   sys.all_columns) AS D
           WHERE  R.[ContractID] = @ContractID
           AND    R.[Active] = 1
           AND    R.[Status] = 1) AS X
    WHERE  X.[No] = 1;

    CREATE TABLE #FitRows
    (
        [OperatorID]  int      NOT NULL,
        [StayDate]    date     NOT NULL,
        [RoomID]      int      NOT NULL,
        [Allotment]   smallint NOT NULL,
        [SingleUse]   smallint NOT NULL,
        [Guaranteed]  smallint NOT NULL,
        [ReleaseDays] tinyint  NOT NULL,
        [MinStay]     tinyint  NOT NULL,
        PRIMARY KEY ([OperatorID], [StayDate], [RoomID])
    );

    INSERT INTO #FitRows ([OperatorID], [StayDate], [RoomID], [Allotment], [SingleUse], [Guaranteed], [ReleaseDays],
                          [MinStay])
    SELECT 0, D.[StayDate], K.[RoomID], K.[Allotment], K.[SingleUse], K.[Guaranteed], D.[ReleaseDays], D.[MinStay]
    FROM   #FitDays AS D
           INNER JOIN [contract].[ContractRooms] AS K
                   ON  K.[RevisionID] = D.[RevisionID]
                   AND K.[Active] = 1;

    INSERT INTO #FitRows ([OperatorID], [StayDate], [RoomID], [Allotment], [SingleUse], [Guaranteed], [ReleaseDays],
                          [MinStay])
    SELECT S.[OperatorID], F.[StayDate], F.[RoomID], ISNULL(S.[Allotment], F.[Allotment]),
           ISNULL(S.[SingleUse], F.[SingleUse]), ISNULL(S.[Guaranteed], F.[Guaranteed]), F.[ReleaseDays], F.[MinStay]
    FROM   #FitRows AS F
           INNER JOIN [contract].[AllotmentOperators](@ContractID) AS S
                   ON S.[RoomID] = F.[RoomID]
    WHERE  F.[OperatorID] = 0;

    DELETE A
    FROM   [contract].[Allotments] AS A
    WHERE  A.[HotelID] = @HotelID
    AND    A.[ContractID] = @ContractID
    AND    A.[Sold] = 0
    AND    NOT EXISTS (SELECT 1 FROM #FitRows AS F
                       WHERE  F.[OperatorID] = A.[OperatorID]
                       AND    F.[StayDate] = A.[StayDate]
                       AND    F.[RoomID] = A.[RoomID]);

    INSERT INTO [contract].[Allotments]
           ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Allotment], [SingleUse], [Guaranteed],
            [ReleaseDays], [MinStay])
    SELECT @HotelID, F.[OperatorID], F.[StayDate], @ContractID, F.[RoomID], F.[Allotment], F.[SingleUse],
           F.[Guaranteed], F.[ReleaseDays], F.[MinStay]
    FROM   #FitRows AS F
    WHERE  NOT EXISTS (SELECT 1 FROM [contract].[Allotments] AS A
                       WHERE  A.[HotelID] = @HotelID
                       AND    A.[OperatorID] = F.[OperatorID]
                       AND    A.[StayDate] = F.[StayDate]
                       AND    A.[ContractID] = @ContractID
                       AND    A.[RoomID] = F.[RoomID]);
END
GO

/* #Changes'teki günleri yazar ve değişikliği kaydeder. Apply / Revert ortak kısmı. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[WriteAllotmentChanges]
(
    @AllotmentActionID int,
    @HotelID           int,
    @StepNo            smallint,
    @IsRevert          bit,
    @UserId            int
)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE A
    SET    [Allotment]   = C.[NewAllotment],
           [SingleUse]   = C.[NewSingleUse],
           [Guaranteed]  = C.[NewGuaranteed],
           [ReleaseDays] = C.[NewReleaseDays],
           [MinStay]     = C.[NewMinStay],
           [IsStopped]   = C.[NewIsStopped]
    FROM   #Changes AS C
           INNER JOIN [contract].[Allotments] AS A
                   ON  A.[HotelID] = @HotelID
                   AND A.[OperatorID] = C.[OperatorID]
                   AND A.[StayDate] = C.[StayDate]
                   AND A.[ContractID] = C.[ContractID]
                   AND A.[RoomID] = C.[RoomID];

    INSERT INTO [contract].[AllotmentChanges]
           ([AllotmentActionID], [HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [StepNo], [IsRevert],
            [OldAllotment], [NewAllotment], [OldSingleUse], [NewSingleUse], [OldGuaranteed], [NewGuaranteed],
            [OldReleaseDays], [NewReleaseDays], [OldMinStay], [NewMinStay], [OldIsStopped], [NewIsStopped],
            [ChangedBy])
    SELECT @AllotmentActionID, @HotelID, C.[OperatorID], C.[StayDate], C.[ContractID], C.[RoomID], @StepNo, @IsRevert,
           C.[Allotment], C.[NewAllotment], C.[SingleUse], C.[NewSingleUse], C.[Guaranteed], C.[NewGuaranteed],
           C.[ReleaseDays], C.[NewReleaseDays], C.[MinStay], C.[NewMinStay], C.[IsStopped], C.[NewIsStopped], @UserId
    FROM   #Changes AS C;
END
GO

/* #ApplyItems'taki ([AllotmentActionItemID]) onaylı satırları günlere uygular ve değişen günleri yazar. Çağıran, otel
   kilidini almış ve #ApplyItems'ı doldurmuş olmalıdır. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[ApplyAllotmentItems]
(
    @AllotmentActionID int,
    @UserId            int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HotelID  int;
    DECLARE @TypeID   int;
    DECLARE @DateFrom date;
    DECLARE @DateTo   date;
    DECLARE @StepNo   smallint;

    SELECT @HotelID  = A.[HotelID],
           @TypeID   = A.[TypeID],
           @DateFrom = A.[DateFrom],
           @DateTo   = A.[DateTo]
    FROM   [contract].[AllotmentActions] AS A
    WHERE  A.[AllotmentActionID] = @AllotmentActionID
    AND    A.[Active] = 1;

    CREATE TABLE #Targets
    (
        [ContractID] int      NOT NULL,
        [RoomID]     int      NOT NULL,
        [OperatorID] int      NOT NULL,
        [Quantity]   smallint NULL,
        [SingleUse]  smallint NULL,
        [Guaranteed] smallint NULL,
        PRIMARY KEY ([OperatorID], [ContractID], [RoomID])
    );

    WITH Items AS
    (
        SELECT I.[AllotmentActionItemID], I.[ContractID], I.[OperatorID], I.[Quantity], I.[SingleUse], I.[Guaranteed],
               ISNULL(NULLIF(K.[CommonID], 0), K.[RoomID]) AS [RoomID],
               ISNULL(NULLIF(I.[OperatorID], 0), C.[OperatorID]) AS [KeyOperatorID], C.[SeasonID]
        FROM   #ApplyItems AS X
               INNER JOIN [contract].[AllotmentActionItems] AS I
                       ON  I.[AllotmentActionItemID] = X.[AllotmentActionItemID]
                       AND I.[AllotmentActionID] = @AllotmentActionID
                       AND I.[Confirmation] = 1
                       AND I.[Active] = 1
               INNER JOIN [contract].[Contracts] AS C
                       ON C.[ContractID] = I.[ContractID]
               INNER JOIN [common].[Rooms] AS K
                       ON K.[RoomID] = I.[RoomID]
    ),
    Pairs AS
    (
        SELECT DISTINCT I.[ContractID], I.[KeyOperatorID], I.[SeasonID] FROM Items AS I
    ),
    Seasons AS
    (
        -- Sezon geçişi: otelin başka sezondaki en yeni kontratı; satış kontratı varsa o.
        SELECT P.[ContractID], P.[KeyOperatorID], ISNULL(S.[ContractID], N.[ContractID]) AS [OtherContractID]
        FROM   Pairs AS P
               CROSS APPLY (SELECT TOP (1) O.[ContractID]
                            FROM   [contract].[Contracts] AS O
                            WHERE  O.[HotelID] = @HotelID
                            AND    O.[SeasonID] <> P.[SeasonID]
                            AND    O.[Active] = 1
                            AND    EXISTS (SELECT 1
                                           FROM   [contract].[ContractOperators]() AS H
                                                  INNER JOIN [contract].[OperatorGroup](P.[KeyOperatorID]) AS G
                                                          ON G.[OperatorID] = H.[OperatorID]
                                                  INNER JOIN [common].[Operators] AS W
                                                          ON W.[OperatorID] = H.[OperatorID]
                                           WHERE  H.[ContractID] = O.[ContractID]
                                           AND   (W.[CategoryID] <> 21926 OR H.[OperatorID] <> O.[OperatorID]))
                            ORDER BY O.[ContractID] DESC) AS N
               OUTER APPLY (SELECT TOP (1) Y.[ContractID]
                            FROM   [contract].[Contracts] AS Y
                            WHERE  Y.[BuyingContractID] = N.[ContractID]
                            AND    Y.[Active] = 1
                            ORDER BY Y.[ContractID] DESC) AS S
        WHERE  @TypeID <> 14214
        AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                       WHERE  R.[ContractID] = P.[ContractID]
                       AND    R.[Active] = 1
                       AND    R.[DateFrom] <= @DateTo
                       AND    R.[DateTo] >= @DateFrom)
    ),
    Cells AS
    (
        SELECT V.[ContractID], I.[RoomID], O.[OperatorID], I.[Quantity], I.[SingleUse], I.[Guaranteed],
               ROW_NUMBER() OVER (PARTITION BY V.[ContractID], I.[RoomID], O.[OperatorID]
                                  ORDER BY IIF(O.[OperatorID] = I.[OperatorID], 0, 1), I.[AllotmentActionItemID] DESC)
                   AS [No]
        FROM   Items AS I
               LEFT JOIN Seasons AS S
                      ON  S.[ContractID] = I.[ContractID]
                      AND S.[KeyOperatorID] = I.[KeyOperatorID]
               CROSS APPLY (SELECT I.[ContractID]
                            UNION
                            SELECT S.[OtherContractID] WHERE S.[OtherContractID] IS NOT NULL) AS V
               CROSS APPLY (SELECT I.[OperatorID]
                            UNION
                            SELECT G.[OperatorID]
                            FROM   [contract].[OperatorGroup](I.[OperatorID]) AS G
                            WHERE  @TypeID = 14214) AS O
    )
    INSERT INTO #Targets ([ContractID], [RoomID], [OperatorID], [Quantity], [SingleUse], [Guaranteed])
    SELECT C.[ContractID], C.[RoomID], C.[OperatorID], C.[Quantity], C.[SingleUse], C.[Guaranteed]
    FROM   Cells AS C
    WHERE  C.[No] = 1;

    CREATE TABLE #ApplyDays ([StayDate] date NOT NULL PRIMARY KEY);
    INSERT INTO #ApplyDays ([StayDate])
    SELECT TOP (DATEDIFF(DAY, @DateFrom, @DateTo) + 1)
           DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1, @DateFrom)
    FROM   sys.all_columns;

    SELECT @StepNo = ISNULL(MAX(H.[StepNo]), 0) + 1
    FROM   [contract].[AllotmentChanges] AS H
    WHERE  H.[AllotmentActionID] = @AllotmentActionID;

    SELECT A.[OperatorID], A.[StayDate], A.[ContractID], A.[RoomID], A.[Allotment], A.[SingleUse], A.[Guaranteed],
           A.[ReleaseDays], A.[MinStay], A.[IsStopped], N.[Allotment] AS [NewAllotment],
           N.[SingleUse] AS [NewSingleUse], N.[Guaranteed] AS [NewGuaranteed], N.[ReleaseDays] AS [NewReleaseDays],
           N.[MinStay] AS [NewMinStay], N.[IsStopped] AS [NewIsStopped]
    INTO   #Changes
    FROM   #Targets AS T
           CROSS JOIN #ApplyDays AS D
           INNER JOIN [contract].[Allotments] AS A WITH (UPDLOCK)
                   ON  A.[HotelID] = @HotelID
                   AND A.[OperatorID] = T.[OperatorID]
                   AND A.[StayDate] = D.[StayDate]
                   AND A.[ContractID] = T.[ContractID]
                   AND A.[RoomID] = T.[RoomID]
           CROSS APPLY (SELECT CONVERT(smallint, CASE WHEN @TypeID = 14216          THEN 99
                                                      WHEN T.[Quantity] IS NULL     THEN A.[Allotment]
                                                      WHEN @TypeID = 14209          THEN T.[Quantity]
                                                      WHEN @TypeID = 14210          THEN A.[Sold] + T.[Quantity]
                                                      WHEN @TypeID = 14211          THEN A.[Allotment] + T.[Quantity]
                                                      WHEN @TypeID = 14212
                                                          THEN IIF(A.[Allotment] < T.[Quantity], 0,
                                                                   A.[Allotment] - T.[Quantity])
                                                      ELSE A.[Allotment] END) AS [Allotment],
                               CONVERT(smallint, CASE WHEN T.[SingleUse] IS NULL    THEN A.[SingleUse]
                                                      WHEN @TypeID IN (14209, 14210) THEN T.[SingleUse]
                                                      WHEN @TypeID = 14211          THEN A.[SingleUse] + T.[SingleUse]
                                                      WHEN @TypeID = 14212
                                                          THEN IIF(A.[SingleUse] < T.[SingleUse], 0,
                                                                   A.[SingleUse] - T.[SingleUse])
                                                      ELSE A.[SingleUse] END) AS [SingleUse],
                               CONVERT(smallint, CASE WHEN T.[Guaranteed] IS NULL   THEN A.[Guaranteed]
                                                      WHEN @TypeID IN (14209, 14210) THEN T.[Guaranteed]
                                                      WHEN @TypeID = 14211          THEN A.[Guaranteed] + T.[Guaranteed]
                                                      WHEN @TypeID = 14212
                                                          THEN IIF(A.[Guaranteed] < T.[Guaranteed], 0,
                                                                   A.[Guaranteed] - T.[Guaranteed])
                                                      ELSE A.[Guaranteed] END) AS [Guaranteed],
                               CONVERT(tinyint, IIF(@TypeID = 14213, T.[Quantity], A.[ReleaseDays])) AS [ReleaseDays],
                               CONVERT(tinyint, IIF(@TypeID = 14207, T.[Quantity], A.[MinStay])) AS [MinStay],
                               CONVERT(bit, CASE WHEN @TypeID = 14214 THEN 1
                                                 WHEN @TypeID IN (14215, 14216) THEN 0
                                                 ELSE A.[IsStopped] END) AS [IsStopped]) AS N
    WHERE  NOT EXISTS (SELECT A.[Allotment], A.[SingleUse], A.[Guaranteed], A.[ReleaseDays], A.[MinStay],
                              A.[IsStopped]
                       INTERSECT
                       SELECT N.[Allotment], N.[SingleUse], N.[Guaranteed], N.[ReleaseDays], N.[MinStay],
                              N.[IsStopped]);

    EXECUTE [contract].[WriteAllotmentChanges] @AllotmentActionID, @HotelID, @StepNo, 0, @UserId;
END
GO

/* İşlemin etkisini geri alır. Ekleme / azaltmada fark geri verilir; sonradan sabit değer yazan işlem varsa gün
   olduğu gibi kalır. Diğerlerinde önceki değere, yalnızca günün değeri
   hâlâ bu işlemin yazdığı değerse ve aynı alanı değiştiren daha sonraki bir işlem yoksa dönülür. İç yordam. */
CREATE OR ALTER PROCEDURE [contract].[RevertAllotmentAction]
(
    @AllotmentActionID int,
    @UserId            int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HotelID  int;
    DECLARE @TypeID   int;
    DECLARE @DateFrom date;
    DECLARE @DateTo   date;
    DECLARE @StepNo   smallint;

    SELECT @HotelID  = A.[HotelID],
           @TypeID   = A.[TypeID],
           @DateFrom = A.[DateFrom],
           @DateTo   = A.[DateTo]
    FROM   [contract].[AllotmentActions] AS A
    WHERE  A.[AllotmentActionID] = @AllotmentActionID;

    SELECT @StepNo = ISNULL(MAX(H.[StepNo]), 0) + 1
    FROM   [contract].[AllotmentChanges] AS H
    WHERE  H.[AllotmentActionID] = @AllotmentActionID;

    -- Aynı alanı değiştiren sonraki işlemlerin hücreleri.
    SELECT DISTINCT T.[Field], T.[IsDelta], I.[ContractID], ISNULL(NULLIF(K.[CommonID], 0), K.[RoomID]) AS [RoomID],
           I.[OperatorID], L.[DateFrom], L.[DateTo]
    INTO   #Later
    FROM   [contract].[AllotmentActions] AS L
           INNER JOIN [contract].[AllotmentTypes]() AS T
                   ON  T.[TypeID] = L.[TypeID]
                   AND T.[Field] IN (SELECT X.[Field] FROM [contract].[AllotmentTypes]() AS X
                                     WHERE X.[TypeID] = @TypeID)
           INNER JOIN [contract].[AllotmentActionItems] AS I
                   ON  I.[AllotmentActionID] = L.[AllotmentActionID]
                   AND I.[Confirmation] = 1
                   AND I.[Active] = 1
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = I.[RoomID]
    WHERE  L.[HotelID] = @HotelID
    AND    L.[AllotmentActionID] > @AllotmentActionID
    AND    L.[Active] = 1
    AND    L.[DateFrom] <= @DateTo
    AND    L.[DateTo] >= @DateFrom;

    SELECT A.[OperatorID], A.[StayDate], A.[ContractID], A.[RoomID], A.[Allotment], A.[SingleUse], A.[Guaranteed],
           A.[ReleaseDays], A.[MinStay], A.[IsStopped], N.[Allotment] AS [NewAllotment],
           N.[SingleUse] AS [NewSingleUse], N.[Guaranteed] AS [NewGuaranteed], N.[ReleaseDays] AS [NewReleaseDays],
           N.[MinStay] AS [NewMinStay], N.[IsStopped] AS [NewIsStopped]
    INTO   #Changes
    FROM   [contract].[AllotmentChanges] AS H
           INNER JOIN [contract].[Allotments] AS A WITH (UPDLOCK)
                   ON  A.[HotelID] = H.[HotelID]
                   AND A.[OperatorID] = H.[OperatorID]
                   AND A.[StayDate] = H.[StayDate]
                   AND A.[ContractID] = H.[ContractID]
                   AND A.[RoomID] = H.[RoomID]
           OUTER APPLY (SELECT MAX(IIF(L.[Field] = 'Stop', 1, 0)) AS [IsStop],
                               MAX(IIF(L.[Field] <> 'Stop', 1, 0)) AS [IsValue],
                               MAX(IIF(L.[Field] <> 'Stop' AND L.[IsDelta] = 0, 1, 0)) AS [IsSet]
                        FROM   #Later AS L
                        WHERE  L.[ContractID] = H.[ContractID]
                        AND    L.[RoomID] = H.[RoomID]
                        AND    H.[StayDate] BETWEEN L.[DateFrom] AND L.[DateTo]
                        AND    H.[OperatorID] = L.[OperatorID]) AS Z
           CROSS APPLY (SELECT CONVERT(smallint, CASE WHEN Z.[IsSet] = 1 THEN A.[Allotment]
                                                      WHEN @TypeID IN (14211, 14212)
                                                          THEN IIF(A.[Allotment] + H.[OldAllotment] < H.[NewAllotment],
                                                                   0, A.[Allotment] + H.[OldAllotment]
                                                                      - H.[NewAllotment])
                                                      WHEN A.[Allotment] = H.[NewAllotment]
                                                           AND ISNULL(Z.[IsValue], 0) = 0 THEN H.[OldAllotment]
                                                      ELSE A.[Allotment] END) AS [Allotment],
                               CONVERT(smallint, CASE WHEN Z.[IsSet] = 1 THEN A.[SingleUse]
                                                      WHEN @TypeID IN (14211, 14212)
                                                          THEN IIF(A.[SingleUse] + H.[OldSingleUse] < H.[NewSingleUse],
                                                                   0, A.[SingleUse] + H.[OldSingleUse]
                                                                      - H.[NewSingleUse])
                                                      WHEN A.[SingleUse] = H.[NewSingleUse]
                                                           AND ISNULL(Z.[IsValue], 0) = 0 THEN H.[OldSingleUse]
                                                      ELSE A.[SingleUse] END) AS [SingleUse],
                               CONVERT(smallint, CASE WHEN Z.[IsSet] = 1 THEN A.[Guaranteed]
                                                      WHEN @TypeID IN (14211, 14212)
                                                          THEN IIF(A.[Guaranteed] + H.[OldGuaranteed]
                                                                       < H.[NewGuaranteed],
                                                                   0, A.[Guaranteed] + H.[OldGuaranteed]
                                                                      - H.[NewGuaranteed])
                                                      WHEN A.[Guaranteed] = H.[NewGuaranteed]
                                                           AND ISNULL(Z.[IsValue], 0) = 0 THEN H.[OldGuaranteed]
                                                      ELSE A.[Guaranteed] END) AS [Guaranteed],
                               IIF(A.[ReleaseDays] = H.[NewReleaseDays] AND ISNULL(Z.[IsValue], 0) = 0,
                                   H.[OldReleaseDays], A.[ReleaseDays]) AS [ReleaseDays],
                               IIF(A.[MinStay] = H.[NewMinStay] AND ISNULL(Z.[IsValue], 0) = 0, H.[OldMinStay],
                                   A.[MinStay]) AS [MinStay],
                               IIF(A.[IsStopped] = H.[NewIsStopped] AND ISNULL(Z.[IsStop], 0) = 0, H.[OldIsStopped],
                                   A.[IsStopped]) AS [IsStopped]) AS N
    WHERE  H.[AllotmentActionID] = @AllotmentActionID
    AND    H.[IsRevert] = 0
    AND    NOT EXISTS (SELECT A.[Allotment], A.[SingleUse], A.[Guaranteed], A.[ReleaseDays], A.[MinStay],
                              A.[IsStopped]
                       INTERSECT
                       SELECT N.[Allotment], N.[SingleUse], N.[Guaranteed], N.[ReleaseDays], N.[MinStay],
                              N.[IsStopped]);

    EXECUTE [contract].[WriteAllotmentChanges] @AllotmentActionID, @HotelID, @StepNo, 1, @UserId;
END
GO

/* Kontratın gün x oda durumu; @OperatorID 0 ise bütün kontratın satırı. ContractFree, operatör seçiliyken kontratın
   bütününde kalan sayıdır: satış için ikisinin de izin vermesi gerekir. Tarih verilmezse kontratın ilk günü; aralık en
   çok 62 gündür. DateFrom / DateTo kolonları kontratın satırı olan ilk ve son gündür. */
CREATE OR ALTER PROCEDURE [contract].[GetAllotmentsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @OperatorID int        = 0,
    @RoomID     int        = 0,
    @DateFrom   date       = NULL,
    @DateTo     date       = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HotelID  int  = NULL;
    DECLARE @FirstDay date = NULL;
    DECLARE @LastDay  date = NULL;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT @HotelID = C.[HotelID]
    FROM   [contract].[Contracts] AS C
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1;

    SELECT @FirstDay = MIN(R.[DateFrom]),
           @LastDay  = MAX(R.[DateTo])
    FROM   [contract].[ContractRevisions] AS R
    WHERE  R.[ContractID] = @ContractID
    AND    R.[Active] = 1;

    SET @DateFrom = ISNULL(@DateFrom, @FirstDay);
    SET @DateTo   = ISNULL(@DateTo, EOMONTH(@DateFrom));

    IF DATEDIFF(DAY, @DateFrom, @DateTo) > 61
        EXECUTE [system].[RaiseError] 400, 0, N'The date range can be at most 62 days.';

    SELECT K.[RoomID], K.[ContractCode], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName],
           A.[OperatorID], A.[StayDate], A.[Allotment], A.[SingleUse], A.[Guaranteed], A.[Sold],
           A.[Allotment] - A.[Sold] AS [Free], A.[ReleaseDays], A.[MinStay],
           CONVERT(tinyint, A.[IsStopped]) AS [IsStopped],
           ISNULL(M.[Allotment] - M.[Sold], A.[Allotment] - A.[Sold]) AS [ContractFree], @FirstDay AS [DateFrom],
           @LastDay AS [DateTo]
    FROM   [contract].[Allotments] AS A
           INNER JOIN (SELECT X.[RoomID], X.[ContractCode], X.[Order],
                              ROW_NUMBER() OVER (PARTITION BY X.[RoomID] ORDER BY R.[RevisionNo]) AS [No]
                       FROM   [contract].[ContractRevisions] AS R
                              INNER JOIN [contract].[ContractRooms] AS X
                                      ON  X.[RevisionID] = R.[RevisionID]
                                      AND X.[Active] = 1
                       WHERE  R.[ContractID] = @ContractID
                       AND    R.[Active] = 1) AS K
                   ON  K.[RoomID] = A.[RoomID]
                   AND K.[No] = 1
           INNER JOIN [common].[Rooms] AS O
                   ON O.[RoomID] = A.[RoomID]
           OUTER APPLY [system].[CaptionTexts](O.[RoomName], @Language) AS N
           LEFT JOIN [contract].[Allotments] AS M
                  ON  @OperatorID > 0
                  AND M.[HotelID] = A.[HotelID]
                  AND M.[OperatorID] = 0
                  AND M.[StayDate] = A.[StayDate]
                  AND M.[ContractID] = A.[ContractID]
                  AND M.[RoomID] = A.[RoomID]
    WHERE  A.[HotelID] = @HotelID
    AND    A.[OperatorID] = ISNULL(@OperatorID, 0)
    AND    A.[StayDate] BETWEEN @DateFrom AND @DateTo
    AND    A.[ContractID] = @ContractID
    AND    (ISNULL(@RoomID, 0) <= 0 OR A.[RoomID] = @RoomID)
    ORDER BY K.[Order], K.[RoomID], A.[StayDate]
    OPTION (RECOMPILE);
END
GO

/* İşlemler, en yenisi başta. @ContractID ya da @HotelID verilmezse bütün oteller (izleme). @Waiting 1: yalnızca otelin
   yanıtını bekleyen stop sale'ler. @DateFrom / @DateTo: konaklama tarihleri bu aralıkla kesişen işlemler.
   Waiting, Confirmed, Rejected satır sayılarıdır. @PageSize boş ise 100, en çok 500. */
CREATE OR ALTER PROCEDURE [contract].[GetAllotmentActionsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @HotelID    int        = 0,
    @ContractID int        = 0,
    @TypeID     int        = 0,
    @Waiting    tinyint    = 0,
    @DateFrom   date       = NULL,
    @DateTo     date       = NULL,
    @Page       int        = NULL,
    @PageSize   int        = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Size    int      = IIF(ISNULL(@PageSize, 0) <= 0, 100, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip    bigint   = IIF(ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint));
    DECLARE @Minutes int      = 15;
    DECLARE @Now     datetime2(0) = SYSUTCDATETIME();

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT @Minutes = P.[IntValue] FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'AllotmentUndoMinutes';

    SELECT A.[AllotmentActionID], A.[HotelID], A.[TypeID], A.[DateFrom], A.[DateTo], A.[Quantity], A.[SingleUse],
           A.[Guaranteed], A.[ActionDate], A.[Notes], A.[CreatedAt], A.[CreatedBy], A.[CreatedTerminal],
           COUNT(*) OVER () AS [TotalCount], CONVERT(bigint, A.[Version]) AS [RowVersion]
    INTO   #Page
    FROM   [contract].[AllotmentActions] AS A
    WHERE  A.[Active] = 1
    AND    (ISNULL(@HotelID, 0) <= 0 OR A.[HotelID] = @HotelID)
    AND    (ISNULL(@TypeID, 0) <= 0 OR A.[TypeID] = @TypeID)
    AND    (@DateFrom IS NULL OR A.[DateTo] >= @DateFrom)
    AND    (@DateTo IS NULL OR A.[DateFrom] <= @DateTo)
    AND    (ISNULL(@ContractID, 0) <= 0
            OR EXISTS (SELECT 1 FROM [contract].[AllotmentActionItems] AS I
                       WHERE  I.[AllotmentActionID] = A.[AllotmentActionID]
                       AND    I.[ContractID] = @ContractID
                       AND    I.[Active] = 1))
    AND    (ISNULL(@Waiting, 0) = 0
            OR EXISTS (SELECT 1 FROM [contract].[AllotmentActionItems] AS I
                       WHERE  I.[AllotmentActionID] = A.[AllotmentActionID]
                       AND    I.[Confirmation] = 0
                       AND    I.[Active] = 1))
    ORDER BY A.[AllotmentActionID] DESC
    OFFSET @Skip * @Size ROWS FETCH NEXT @Size ROWS ONLY
    OPTION (RECOMPILE);

    SELECT A.[AllotmentActionID], A.[HotelID], ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName],
           A.[TypeID], ISNULL(NULLIF(TN.TextUser, N''), ISNULL(TN.TextEN, N'')) AS [TypeName], A.[DateFrom],
           A.[DateTo], ISNULL(A.[Quantity], I.[Quantity]) AS [Quantity], A.[SingleUse], A.[Guaranteed],
           A.[ActionDate], A.[Notes], I.[Rooms], I.[Operators], I.[Waiting], I.[Confirmed], I.[Rejected],
           ISNULL(NULLIF(U.[FullName], N''), A.[CreatedTerminal]) AS [CreatedByName], A.[CreatedAt],
           IIF(A.[CreatedAt] > DATEADD(MINUTE, -@Minutes, @Now), 1, 0) AS [CanDelete], A.[RowVersion], A.[TotalCount]
    FROM   #Page AS A
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = A.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Captions] AS C
                  ON C.[CaptionID] = A.[TypeID]
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS TN
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = A.[CreatedBy]
           OUTER APPLY (SELECT MAX(X.[Quantity]) AS [Quantity], COUNT(DISTINCT X.[RoomID]) AS [Rooms],
                               COUNT(DISTINCT X.[OperatorID]) AS [Operators],
                               SUM(IIF(X.[Confirmation] = 0, 1, 0)) AS [Waiting],
                               SUM(IIF(X.[Confirmation] = 1, 1, 0)) AS [Confirmed],
                               SUM(IIF(X.[Confirmation] = 3, 1, 0)) AS [Rejected]
                        FROM   [contract].[AllotmentActionItems] AS X
                        WHERE  X.[AllotmentActionID] = A.[AllotmentActionID]
                        AND    (ISNULL(@ContractID, 0) <= 0 OR X.[ContractID] = @ContractID)
                        AND    X.[Active] = 1) AS I
    ORDER BY A.[AllotmentActionID] DESC;
END
GO

/* İşlemin satırları. @ContractID verilirse yalnızca o kontratınkiler. */
CREATE OR ALTER PROCEDURE [contract].[GetAllotmentActionItemsList]
(
    @UserId            int,
    @Language          varchar(3) = 'EN',
    @AllotmentActionID int        = 0,
    @ContractID        int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT I.[AllotmentActionItemID], I.[AllotmentActionID], I.[ContractID], I.[RoomID],
           ISNULL(NULLIF(K.[HotelCode], ''), K.[RoomCode]) AS [RoomCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName], I.[OperatorID],
           ISNULL(O.[OperatorCode], N'') AS [OperatorCode], I.[Quantity], I.[SingleUse], I.[Guaranteed],
           I.[Confirmation], I.[ConfirmedAt], I.[Reply], CONVERT(bigint, I.[Version]) AS [RowVersion]
    FROM   [contract].[AllotmentActionItems] AS I
           INNER JOIN [common].[Rooms] AS K
                   ON K.[RoomID] = I.[RoomID]
           OUTER APPLY [system].[CaptionTexts](K.[RoomName], @Language) AS N
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = I.[OperatorID]
    WHERE  I.[AllotmentActionID] = @AllotmentActionID
    AND    (ISNULL(@ContractID, 0) <= 0 OR I.[ContractID] = @ContractID)
    AND    I.[Active] = 1
    ORDER BY I.[ContractID], IIF(I.[OperatorID] = 0, 0, 1), O.[Order], O.[OperatorCode], K.[Order], I.[RoomID];
END
GO

/* Bir günün değişiklik geçmişi, en yenisi başta: eski sistemden gelenler (Sql\109) ve burada yapılan işlemler. */
CREATE OR ALTER PROCEDURE [contract].[GetAllotmentHistoryList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0,
    @RoomID     int        = 0,
    @OperatorID int        = 0,
    @StayDate   date       = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @HotelID int = NULL;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT @HotelID = C.[HotelID]
    FROM   [contract].[Contracts] AS C
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1;

    SELECT TOP (500) X.[ChangedAt], X.[Allotment], X.[SingleUse], X.[Guaranteed], X.[Sold], X.[ReleaseDays],
           X.[MinStay], X.[IsStopped], X.[IsRevert], X.[AllotmentActionID], ISNULL(A.[TypeID], 0) AS [TypeID],
           ISNULL(NULLIF(TN.TextUser, N''), ISNULL(TN.TextEN, N'')) AS [TypeName],
           ISNULL(U.[FullName], N'') AS [ChangedByName]
    FROM  (SELECT H.[ChangedAt], H.[Allotment], H.[SingleUse], H.[Guaranteed], CONVERT(int, H.[Sold]) AS [Sold],
                  H.[ReleaseDays], H.[MinStay], CONVERT(tinyint, H.[IsStopped]) AS [IsStopped], 0 AS [IsRevert],
                  H.[ActionID] AS [AllotmentActionID], H.[ChangedBy]
           FROM   [contract].[AllotmentHistory] AS H
           WHERE  H.[HotelID] = @HotelID
           AND    H.[ContractID] = @ContractID
           AND    H.[RoomID] = @RoomID
           AND    H.[OperatorID] = @OperatorID
           AND    H.[StayDate] = @StayDate
           UNION ALL
           SELECT H.[ChangedAt], H.[NewAllotment], H.[NewSingleUse], H.[NewGuaranteed], NULL, H.[NewReleaseDays],
                  H.[NewMinStay], CONVERT(tinyint, H.[NewIsStopped]), CONVERT(int, H.[IsRevert]),
                  H.[AllotmentActionID], H.[ChangedBy]
           FROM   [contract].[AllotmentChanges] AS H
           WHERE  H.[HotelID] = @HotelID
           AND    H.[ContractID] = @ContractID
           AND    H.[RoomID] = @RoomID
           AND    H.[OperatorID] = @OperatorID
           AND    H.[StayDate] = @StayDate) AS X
           LEFT JOIN [contract].[AllotmentActions] AS A
                  ON A.[AllotmentActionID] = X.[AllotmentActionID]
           LEFT JOIN [system].[Captions] AS C
                  ON C.[CaptionID] = A.[TypeID]
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS TN
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = X.[ChangedBy]
    ORDER BY X.[ChangedAt] DESC, X.[AllotmentActionID] DESC
    OPTION (RECOMPILE);
END
GO

/* @Request: CREATE | UPDATE (yalnızca @Notes) | DELETE (süresi içinde; etkisi geri alınır).
   @ItemsJson: [{"contractID":1,"roomID":0,"operatorID":0,"quantity":5}]. roomID 0 kontratın bütün odaları; operatorID 0
   bütün kontrat, -1 kontratın bütün operatörleridir. Stop sale operatöredir, 0 da bütün operatörler sayılır. quantity,
   singleUse ve guaranteed verilmezse işlemin değeri geçerlidir. NULL sayı "değişmez" demektir. */
CREATE OR ALTER PROCEDURE [contract].[CrudAllotmentActions]
(
    @AllotmentActionID int,
    @HotelID           int           = NULL,
    @TypeID            int           = NULL,
    @DateFrom          date          = NULL,
    @DateTo            date          = NULL,
    @Quantity          smallint      = NULL,
    @SingleUse         smallint      = NULL,
    @Guaranteed        smallint      = NULL,
    @Notes             nvarchar(400) = NULL,
    @ItemsJson         nvarchar(max) = NULL,
    @RowVersion        bigint        = NULL,
    @UserId            int,
    @UserTerminal      varchar(60),
    @Request           varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int          = [system].[EntityFormID]('AllotmentActions', 0);   -- 10247
    DECLARE @Now        datetime2(0) = SYSUTCDATETIME();
    DECLARE @Minutes    int          = 15;
    DECLARE @CreatedAt  datetime2(0);
    DECLARE @RowVer     bigint;
    DECLARE @ContractID int;
    DECLARE @Message    nvarchar(400);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
    EXECUTE [contract].[RequireEntryOpen];

    IF @Request <> 'CREATE'
    BEGIN
        SET @HotelID = NULL;
        SELECT @HotelID = A.[HotelID]
        FROM   [contract].[AllotmentActions] AS A
        WHERE  A.[AllotmentActionID] = @AllotmentActionID
        AND    A.[Active] = 1;

        IF @HotelID IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
    END;

    CREATE TABLE #Items
    (
        [ContractID] int      NOT NULL,
        [RoomID]     int      NOT NULL,
        [OperatorID] int      NOT NULL,
        [Quantity]   smallint NULL,
        [SingleUse]  smallint NULL,
        [Guaranteed] smallint NULL
    );
    CREATE TABLE #ApplyItems ([AllotmentActionItemID] int NOT NULL PRIMARY KEY);

    IF @Request = 'CREATE'
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [contract].[AllotmentTypes]() AS T WHERE T.[TypeID] = @TypeID)
            EXECUTE [system].[RaiseError] 400, 0, N'The type of the action is not valid.';

        IF @DateFrom IS NULL OR @DateTo IS NULL OR @DateFrom > @DateTo OR DATEDIFF(DAY, @DateFrom, @DateTo) > 800
            EXECUTE [system].[RaiseError] 400, 0, N'The dates of the action are not valid.';

        IF ISJSON(ISNULL(@ItemsJson, N'')) = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The rows of the action are not valid JSON.';

        IF @Quantity NOT BETWEEN 0 AND 999 OR @SingleUse NOT BETWEEN 0 AND 999 OR @Guaranteed NOT BETWEEN 0 AND 999
            EXECUTE [system].[RaiseError] 400, 0, N'The number must be between 0 and 999.';

        INSERT INTO #Items ([ContractID], [RoomID], [OperatorID], [Quantity], [SingleUse], [Guaranteed])
        SELECT ISNULL(J.[ContractID], 0), ISNULL(J.[RoomID], 0),
               IIF(@TypeID = 14214 AND ISNULL(J.[OperatorID], 0) = 0, -1, ISNULL(J.[OperatorID], 0)),
               TRY_CONVERT(smallint, ISNULL(J.[Quantity], @Quantity)),
               TRY_CONVERT(smallint, ISNULL(J.[SingleUse], @SingleUse)),
               TRY_CONVERT(smallint, ISNULL(J.[Guaranteed], @Guaranteed))
        FROM   OPENJSON(@ItemsJson) WITH ([ContractID] int '$.contractID', [RoomID] int '$.roomID',
                                          [OperatorID] int '$.operatorID', [Quantity] int '$.quantity',
                                          [SingleUse] int '$.singleUse', [Guaranteed] int '$.guaranteed') AS J;

        IF NOT EXISTS (SELECT 1 FROM #Items)
            EXECUTE [system].[RaiseError] 400, 0, N'Select at least one room.';

        IF EXISTS (SELECT 1 FROM #Items AS I
                   WHERE  I.[Quantity] NOT BETWEEN 0 AND 999
                   OR     I.[SingleUse] NOT BETWEEN 0 AND 999
                   OR     I.[Guaranteed] NOT BETWEEN 0 AND 999)
            EXECUTE [system].[RaiseError] 400, 0, N'The number must be between 0 and 999.';

        IF @TypeID IN (14207, 14213)
           AND EXISTS (SELECT 1 FROM #Items AS I WHERE I.[Quantity] IS NULL OR I.[Quantity] > 255)
            EXECUTE [system].[RaiseError] 400, 0, N'The number of days must be between 0 and 255.';

        IF @TypeID IN (14209, 14210, 14211, 14212)
           AND EXISTS (SELECT 1 FROM #Items AS I
                       WHERE COALESCE(I.[Quantity], I.[SingleUse], I.[Guaranteed]) IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'The number of rooms is required.';

        IF EXISTS (SELECT 1
                   FROM   #Items AS I
                          LEFT JOIN [contract].[Contracts] AS C
                                 ON  C.[ContractID] = I.[ContractID]
                                 AND C.[HotelID] = @HotelID
                                 AND C.[Active] = 1
                   WHERE  C.[ContractID] IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'The contract does not belong to the hotel.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] 0, @HotelID;

        IF @Request = 'CREATE'
        BEGIN
            -- Satırlar açılır: 0 / -1 seçimleri ve kontenjan havuzu.
            SELECT X.[ContractID], X.[RoomID], X.[OperatorID], X.[Quantity], X.[SingleUse], X.[Guaranteed]
            INTO   #Rows
            FROM  (SELECT I.[ContractID], K.[RoomID], O.[OperatorID], I.[Quantity], I.[SingleUse], I.[Guaranteed],
                          ROW_NUMBER() OVER (PARTITION BY I.[ContractID], K.[RoomID], O.[OperatorID]
                                             ORDER BY IIF(I.[RoomID] = 0, 1, 0), IIF(I.[OperatorID] = -1, 1, 0),
                                                      IIF(I.[OperatorID] = O.[OperatorID], 0, 1)) AS [No]
                   FROM   #Items AS I
                          INNER JOIN (SELECT DISTINCT R.[ContractID], X.[RoomID]
                                      FROM   [contract].[ContractRevisions] AS R
                                             INNER JOIN [contract].[ContractRooms] AS X
                                                     ON  X.[RevisionID] = R.[RevisionID]
                                                     AND X.[Active] = 1
                                      WHERE  R.[Active] = 1
                                      AND    R.[ContractID] IN (SELECT Y.[ContractID] FROM #Items AS Y)) AS K
                                  ON  K.[ContractID] = I.[ContractID]
                                  AND I.[RoomID] IN (0, K.[RoomID])
                          CROSS APPLY (SELECT 0 AS [OperatorID]
                                       WHERE  I.[OperatorID] = 0
                                       UNION
                                       SELECT B.[OperatorID]
                                       FROM   [contract].[AllotmentOperators](I.[ContractID]) AS S
                                              INNER JOIN [contract].[AllotmentOperators](I.[ContractID]) AS B
                                                      ON  B.[RoomID] = S.[RoomID]
                                                      AND B.[PoolOperatorID] = S.[PoolOperatorID]
                                       WHERE  S.[RoomID] = K.[RoomID]
                                       AND    I.[OperatorID] <> 0
                                       AND    I.[OperatorID] IN (-1, S.[OperatorID])) AS O) AS X
            WHERE  X.[No] = 1;

            -- Seçilen her satırın en az bir karşılığı olmalı: olmayan oda ya da operatör sessizce atlanmaz.
            SELECT TOP (1) @Message = CONCAT(N'This room and operator are not together in contract ', I.[ContractID],
                                             N': ', ISNULL(NULLIF(K.[HotelCode], ''), K.[RoomCode]),
                                             N' / ' + O.[OperatorCode], N'.')
            FROM   #Items AS I
                   LEFT JOIN [common].[Rooms] AS K
                          ON K.[RoomID] = I.[RoomID]
                   LEFT JOIN [common].[Operators] AS O
                          ON O.[OperatorID] = I.[OperatorID]
            WHERE  NOT EXISTS (SELECT 1 FROM #Rows AS R
                               WHERE  R.[ContractID] = I.[ContractID]
                               AND    I.[RoomID] IN (0, R.[RoomID])
                               AND    (I.[OperatorID] = -1 OR I.[OperatorID] = R.[OperatorID]))
            ORDER BY I.[ContractID], I.[RoomID], I.[OperatorID];

            IF @Message IS NOT NULL
                EXECUTE [system].[RaiseError] 400, 0, @Message;

            SELECT TOP (1) @ContractID = R.[ContractID] FROM #Rows AS R ORDER BY R.[ContractID];
            WHILE @ContractID IS NOT NULL      -- işlemdeki kontrat sayısı kadar (çoğunlukla 1)
            BEGIN
                EXECUTE [contract].[FitContractAllotments] @ContractID;
                SET @ContractID = (SELECT MIN(R.[ContractID]) FROM #Rows AS R WHERE R.[ContractID] > @ContractID);
            END;

            SET @AllotmentActionID = NEXT VALUE FOR [contract].[AllotmentActionID];

            INSERT INTO [contract].[AllotmentActions]
                   ([AllotmentActionID], [HotelID], [TypeID], [DateFrom], [DateTo], [Quantity], [SingleUse],
                    [Guaranteed], [ActionDate], [SentAt], [Notes], [CreatedBy], [CreatedTerminal], [CreatedAt])
            VALUES (@AllotmentActionID, @HotelID, @TypeID, @DateFrom, @DateTo, @Quantity, @SingleUse, @Guaranteed,
                    CONVERT(date, SYSDATETIME()), IIF(@TypeID = 14214, @Now, NULL), ISNULL(@Notes, N''), @UserId,
                    @UserTerminal, @Now);

            INSERT INTO [contract].[AllotmentActionItems]
                   ([AllotmentActionItemID], [AllotmentActionID], [ContractID], [RoomID], [OperatorID], [Quantity],
                    [SingleUse], [Guaranteed], [Confirmation], [ConfirmedAt], [CreatedBy], [CreatedTerminal])
            SELECT NEXT VALUE FOR [contract].[AllotmentActionItemID], @AllotmentActionID, R.[ContractID], R.[RoomID],
                   R.[OperatorID], R.[Quantity], R.[SingleUse], R.[Guaranteed], IIF(@TypeID = 14214, 0, 1),
                   IIF(@TypeID = 14214, NULL, @Now), @UserId, @UserTerminal
            FROM   #Rows AS R;

            IF @TypeID <> 14214
            BEGIN
                INSERT INTO #ApplyItems ([AllotmentActionItemID])
                SELECT I.[AllotmentActionItemID]
                FROM   [contract].[AllotmentActionItems] AS I
                WHERE  I.[AllotmentActionID] = @AllotmentActionID;

                EXECUTE [contract].[ApplyAllotmentItems] @AllotmentActionID, @UserId;
            END;
        END
        ELSE
        BEGIN
            SELECT @RowVer    = CONVERT(bigint, A.[Version]),
                   @CreatedAt = A.[CreatedAt]
            FROM   [contract].[AllotmentActions] AS A WITH (UPDLOCK, HOLDLOCK)
            WHERE  A.[AllotmentActionID] = @AllotmentActionID
            AND    A.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'UPDATE'
        BEGIN
            IF COALESCE(@TypeID, @Quantity, @SingleUse, @Guaranteed) IS NOT NULL OR @DateFrom IS NOT NULL
               OR @DateTo IS NOT NULL OR @ItemsJson IS NOT NULL
                EXECUTE [system].[RaiseError] 422, 0,
                    N'Only the notes of an action can be changed. Delete it or enter a new action.';

            UPDATE [contract].[AllotmentActions]
            SET    [Notes]           = ISNULL(@Notes, [Notes]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = @Now
            WHERE  [AllotmentActionID] = @AllotmentActionID;
        END
        ELSE IF @Request = 'DELETE'
        BEGIN
            SELECT @Minutes = P.[IntValue]
            FROM   [system].[SystemParameters] AS P
            WHERE  P.[Code] = 'AllotmentUndoMinutes';

            IF @CreatedAt <= DATEADD(MINUTE, -@Minutes, @Now)
                EXECUTE [system].[RaiseError] 422, 0,
                    N'The time to delete this action is over. Enter a new action instead.';

            EXECUTE [contract].[RevertAllotmentAction] @AllotmentActionID, @UserId;

            UPDATE [contract].[AllotmentActionItems]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            WHERE  [AllotmentActionID] = @AllotmentActionID
            AND    [Active] = 1;

            UPDATE [contract].[AllotmentActions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = @Now
            WHERE  [AllotmentActionID] = @AllotmentActionID;
        END;

        COMMIT TRANSACTION;

        SELECT @AllotmentActionID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() = 547
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values of the action is not valid.';

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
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

/* Stop sale'e otelin yanıtı: yalnızca UPDATE. @Confirmation 1 onay (günler kapanır), 3 ret. Bekleyen satır, ana kodu
   aynı operatörlerin aynı oda satırlarıyla birlikte yanıtlanır; @AllItems 1 ise işlemin aynı kontrattaki bekleyen bütün
   satırları: aktarılan işlem birden çok kontratı kapsayabilir, ekran tek kontratı gösterir. Süre dolmadan 422. */
CREATE OR ALTER PROCEDURE [contract].[CrudAllotmentActionItems]
(
    @AllotmentActionItemID int,
    @AllotmentActionID     int           = NULL,
    @AllItems              tinyint       = NULL,
    @Confirmation          tinyint       = NULL,
    @Reply                 nvarchar(400) = NULL,
    @RowVersion            bigint        = NULL,
    @UserId                int,
    @UserTerminal          varchar(60),
    @Request               varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID     int          = [system].[EntityFormID]('AllotmentActions', 0);   -- 10247
    DECLARE @Now        datetime2(0) = SYSUTCDATETIME();
    DECLARE @Minutes    int          = 15;
    DECLARE @HotelID    int          = NULL;
    DECLARE @ActionID   int          = NULL;
    DECLARE @SentAt     datetime2(0);
    DECLARE @ContractID int;
    DECLARE @RoomID     int;
    DECLARE @OperatorID int;
    DECLARE @State      tinyint;
    DECLARE @RowVer     bigint;

    IF @Request <> 'UPDATE'
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be UPDATE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;
    EXECUTE [contract].[RequireEntryOpen];

    IF ISNULL(@Confirmation, 0) NOT IN (1, 3)
        EXECUTE [system].[RaiseError] 400, 0, N'The confirmation must be 1 (confirmed) or 3 (rejected).';

    SELECT @ActionID   = I.[AllotmentActionID],
           @ContractID = I.[ContractID],
           @RoomID     = I.[RoomID],
           @OperatorID = I.[OperatorID]
    FROM   [contract].[AllotmentActionItems] AS I
    WHERE  I.[AllotmentActionItemID] = @AllotmentActionItemID
    AND   (@AllotmentActionID IS NULL OR I.[AllotmentActionID] = @AllotmentActionID)
    AND    I.[Active] = 1;

    SELECT @HotelID = A.[HotelID],
           @SentAt  = ISNULL(A.[SentAt], A.[CreatedAt])
    FROM   [contract].[AllotmentActions] AS A
    WHERE  A.[AllotmentActionID] = @ActionID
    AND    A.[TypeID] = 14214
    AND    A.[Active] = 1;

    IF @HotelID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    SELECT @Minutes = P.[IntValue] FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'AllotmentUndoMinutes';

    IF @SentAt > DATEADD(MINUTE, -@Minutes, @Now)
        EXECUTE [system].[RaiseError] 422, 0, N'The stop sale was sent just now. It can be answered a little later.';

    CREATE TABLE #ApplyItems ([AllotmentActionItemID] int NOT NULL PRIMARY KEY);

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE [contract].[LockContractHotel] 0, @HotelID;

        IF NOT EXISTS (SELECT 1 FROM [contract].[AllotmentActions] AS A
                       WHERE A.[AllotmentActionID] = @ActionID AND A.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF ISNULL(@AllItems, 0) = 0
        BEGIN
            SELECT @RowVer = CONVERT(bigint, I.[Version]),
                   @State  = I.[Confirmation]
            FROM   [contract].[AllotmentActionItems] AS I WITH (UPDLOCK, HOLDLOCK)
            WHERE  I.[AllotmentActionItemID] = @AllotmentActionItemID;

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            IF @State <> 0
                EXECUTE [system].[RaiseError] 409, 0, N'This stop sale was already answered.';
        END;

        INSERT INTO #ApplyItems ([AllotmentActionItemID])
        SELECT I.[AllotmentActionItemID]
        FROM   [contract].[AllotmentActionItems] AS I WITH (UPDLOCK)
        WHERE  I.[AllotmentActionID] = @ActionID
        AND    I.[Active] = 1
        AND    I.[Confirmation] = 0
        AND    I.[ContractID] = @ContractID
        AND    (@AllItems = 1
                OR (I.[RoomID] = @RoomID
                    AND I.[OperatorID] IN (SELECT G.[OperatorID] FROM [contract].[OperatorGroup](@OperatorID) AS G)));

        IF NOT EXISTS (SELECT 1 FROM #ApplyItems)
            EXECUTE [system].[RaiseError] 409, 0, N'This stop sale was already answered.';

        UPDATE I
        SET    [Confirmation]    = @Confirmation,
               [ConfirmedAt]     = @Now,
               [Reply]           = ISNULL(@Reply, N''),
               [UpdatedBy]       = @UserId,
               [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt]       = @Now
        FROM   [contract].[AllotmentActionItems] AS I
               INNER JOIN #ApplyItems AS X
                       ON X.[AllotmentActionItemID] = I.[AllotmentActionItemID];

        IF @Confirmation = 1
            EXECUTE [contract].[ApplyAllotmentItems] @ActionID, @UserId;

        COMMIT TRANSACTION;

        SELECT @AllotmentActionItemID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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
