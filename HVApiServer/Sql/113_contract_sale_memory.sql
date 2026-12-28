/* ============================================================================
   HappyVerse - Satış belleği: HVApiServer'ın aramayı bellekte hesaplaması için okuma yordamları (27.12.2026)
   Tekrar çalıştırılabilir. Önce 112 çalışmış olmalıdır.

   [contract].[GetSaleCatalog]           satılabilir kontratların tarih, oda, kombinasyon, fiyat ve aksiyonları
   [contract].[GetSaleCatalogChanges]    verilen sürümden beri değişen kontratlar
   [contract].[GetSaleAllotments]        kontenjan günleri; ardışık aynı günler tek satırdır
   [contract].[GetSaleAllotmentChanges]  verilen sürümden beri değişen kontenjan günleri
   [contract].[CheckSaleAccess]          kullanıcının satış sorgusu yetkisi

   Biçim    : Okuma hızlı olsun diye bütün sütunlar tam sayıdır. Tarih 30.12.1899'dan beri gün (Delphi TDate), fiyat
              kuruş, aksiyon tutarı ve yaş binde birdir. Kolon ve sonuç sırası uSaleLoader.pas ile aynı olmalıdır.
   Hesap    : [FillStayOffers] (112) ile aynı sonucu vermelidir; kural değişirse ikisi birlikte değişir.
   Sürüm    : Kontrat tarafında rowversion, kontenjan tarafında Change Tracking (7 gün saklanır).
              Kontenjan sürümü geçersizse [IsReset] = 1 döner; bütün kontenjan yeniden okunmalıdır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Kontenjan tablosunda 80 milyon satır vardır; satıra sürüm kolonu eklemek yerine yalnızca değişen satırlar izlenir. */
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_databases AS D WHERE D.[database_id] = DB_ID(N'HAPPYALLOTMENTS'))
    ALTER DATABASE [HAPPYALLOTMENTS] SET CHANGE_TRACKING = ON (CHANGE_RETENTION = 7 DAYS, AUTO_CLEANUP = ON);
GO

EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables AS T
                   WHERE T.[object_id] = OBJECT_ID(N''[allotment].[Allotments]''))
        ALTER TABLE [allotment].[Allotments] ENABLE CHANGE_TRACKING WITH (TRACK_COLUMNS_UPDATED = OFF);';
GO

/* @ContractIDs NULL: bugün ve sonrasında konaklaması olan, yayında bir revizyonu bulunan bütün kontratlar.
   Sonuçlar: 1) sürüm  2) kontratlar  3) revizyonlar  4) paylaşılan operatörler ve ülkeler  5) operatöre açık odalar
             6) odalar  7) kombinasyonlar  8) dönemler  9) fiyatlar  10) aksiyonlar  11) aksiyon operatörleri
             12) aksiyon odaları  13) birlikte kullanılamayan aksiyonlar  14) "7 kal 6 öde" satırları */
CREATE OR ALTER PROCEDURE [contract].[GetSaleCatalog]
(
    @ContractIDs varchar(max) = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Zero    date   = '18991230';
    DECLARE @Today   date   = CONVERT(date, SYSDATETIME());
    DECLARE @Version bigint = CONVERT(bigint, MIN_ACTIVE_ROWVERSION());

    CREATE TABLE #Contracts ([ContractID] int NOT NULL PRIMARY KEY);
    CREATE TABLE #Revisions ([RevisionID] int NOT NULL PRIMARY KEY, [ContractID] int NOT NULL);
    CREATE TABLE #Actions ([ActionID] int NOT NULL PRIMARY KEY, [ContractID] int NOT NULL);

    BEGIN TRY
        INSERT INTO #Contracts ([ContractID])
        SELECT C.[ContractID]
        FROM   [contract].[Contracts] AS C
        WHERE  C.[Active] = 1
        AND    C.[IsExporting] = 1
        AND    (@ContractIDs IS NULL
                OR C.[ContractID] IN (SELECT TRY_CONVERT(int, V.[value]) FROM STRING_SPLIT(@ContractIDs, ',') AS V))
        AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                       WHERE  R.[ContractID] = C.[ContractID] AND R.[Active] = 1 AND R.[Status] = 1
                       AND    R.[DateTo] >= @Today);

        INSERT INTO #Revisions ([RevisionID], [ContractID])
        SELECT R.[RevisionID], R.[ContractID]
        FROM   [contract].[ContractRevisions] AS R
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = R.[ContractID]
        WHERE  R.[Active] = 1
        AND    R.[Status] = 1
        AND    R.[DateTo] >= @Today;

        -- Ana revizyonu yayında olmayan kontratın aksiyonları uygulanmaz.
        INSERT INTO #Actions ([ActionID], [ContractID])
        SELECT A.[ActionID], A.[ContractID]
        FROM   [contract].[ContractActions] AS A
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = A.[ContractID]
        WHERE  A.[Active] = 1
        AND    A.[Status] = 1
        AND    A.[IsExporting] = 1
        AND    A.[DateTo] >= @Today
        AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS M
                       WHERE  M.[ContractID] = A.[ContractID] AND M.[RevisionNo] = 0 AND M.[Active] = 1
                       AND    M.[Status] = 1);

        SELECT @Version AS [Version];

        SELECT C.[ContractID], C.[HotelID], C.[OperatorID], C.[UsageID], ISNULL(C.[BuyingContractID], 0)
                   AS [BuyingContractID], C.[BoardID], C.[CurrencyID], C.[ChildrenID],
               CONVERT(int, C.[InfantAge] * 1000) AS [InfantAge], CONVERT(int, C.[IsFreeSale]) AS [IsFreeSale]
        FROM   [contract].[Contracts] AS C
               INNER JOIN #Contracts AS X
                       ON X.[ContractID] = C.[ContractID]
        ORDER BY C.[ContractID];

        SELECT R.[ContractID], R.[RevisionID], DATEDIFF(DAY, @Zero, R.[DateFrom]) AS [DateFrom],
               DATEDIFF(DAY, @Zero, R.[DateTo]) AS [DateTo], DATEDIFF(DAY, @Zero, R.[SalesFrom]) AS [SalesFrom],
               DATEDIFF(DAY, @Zero, R.[SalesTo]) AS [SalesTo]
        FROM   [contract].[ContractRevisions] AS R
               INNER JOIN #Revisions AS X
                       ON X.[RevisionID] = R.[RevisionID]
        ORDER BY R.[ContractID], R.[RevisionNo] DESC;

        SELECT V.[ContractID], V.[Kind], V.[ValueID]
        FROM  (SELECT S.[ContractID], 1 AS [Kind], S.[OperatorID] AS [ValueID]
               FROM   [contract].[ContractShares] AS S
               WHERE  S.[Active] = 1
               AND    S.[IsExporting] = 1
               UNION
               SELECT M.[ContractID], 2, M.[CountryID]
               FROM   [contract].[ContractMarkets] AS M
               WHERE  M.[Active] = 1) AS V
               INNER JOIN #Contracts AS X
                       ON X.[ContractID] = V.[ContractID]
        ORDER BY V.[ContractID], V.[Kind], V.[ValueID];

        SELECT DISTINCT H.[ContractID], H.[RoomID], H.[OperatorID]
        FROM   [contract].[ContractRoomShares] AS H
               INNER JOIN #Contracts AS X
                       ON X.[ContractID] = H.[ContractID]
        WHERE  H.[Active] = 1
        AND    H.[IsOpen] = 1
        AND    H.[IsExporting] = 1
        ORDER BY H.[ContractID], H.[RoomID], H.[OperatorID];

        SELECT X.[ContractID], K.[RevisionID], K.[ContractRoomID], K.[RoomID], K.[ExtraInfant], K.[InfantMax],
               K.[ChildMax]
        FROM   [contract].[ContractRooms] AS K
               INNER JOIN #Revisions AS X
                       ON X.[RevisionID] = K.[RevisionID]
        WHERE  K.[Active] = 1
        ORDER BY X.[ContractID], K.[RevisionID], K.[Order], K.[RoomID];

        SELECT P.[ContractRoomID], P.[ContractPaxID], P.[Adult], P.[Child],
               CONVERT(int, P.[Child1From] * 1000) AS [Child1From], CONVERT(int, P.[Child1To] * 1000) AS [Child1To],
               CONVERT(int, P.[Child2From] * 1000) AS [Child2From], CONVERT(int, P.[Child2To] * 1000) AS [Child2To],
               CONVERT(int, P.[Child3From] * 1000) AS [Child3From], CONVERT(int, P.[Child3To] * 1000) AS [Child3To],
               CONVERT(int, P.[Child4From] * 1000) AS [Child4From], CONVERT(int, P.[Child4To] * 1000) AS [Child4To],
               CONVERT(int, P.[Child5From] * 1000) AS [Child5From], CONVERT(int, P.[Child5To] * 1000) AS [Child5To]
        FROM   [contract].[ContractRoomPaxes] AS P
               INNER JOIN [contract].[ContractRooms] AS K
                       ON  K.[ContractRoomID] = P.[ContractRoomID]
                       AND K.[Active] = 1
               INNER JOIN #Revisions AS X
                       ON X.[RevisionID] = K.[RevisionID]
        WHERE  P.[Active] = 1
        AND    P.[IsOpen] = 1
        ORDER BY P.[ContractRoomID], P.[PaxOrder] DESC;

        SELECT P.[RevisionID], P.[PeriodID], DATEDIFF(DAY, @Zero, P.[DateFrom]) AS [DateFrom],
               DATEDIFF(DAY, @Zero, P.[DateTo]) AS [DateTo]
        FROM   [contract].[ContractPeriods] AS P
               INNER JOIN #Revisions AS X
                       ON X.[RevisionID] = P.[RevisionID]
        WHERE  P.[Active] = 1
        ORDER BY P.[RevisionID], P.[DateFrom], P.[PeriodID];

        SELECT P.[ContractRoomID], P.[ContractPaxID], P.[PeriodID],
               CONVERT(int, CONVERT(numeric(15, 2), P.[AdultRate]) * 100) AS [AdultRate],
               CONVERT(int, CONVERT(numeric(15, 2), P.[ChildRate]) * 100) AS [ChildRate],
               CONVERT(int, CONVERT(numeric(15, 2), P.[TotalRate]) * 100) AS [TotalRate]
        FROM   #Revisions AS X
               CROSS APPLY [contract].[RoomPrices](X.[RevisionID]) AS P
        WHERE  P.[IsOpen] = 1
        AND    P.[DateTo] >= @Today
        ORDER BY P.[ContractRoomID];

        SELECT A.[ContractID], A.[ActionID], A.[CategoryID], IIF(A.[AmountTypeID] = 14041, 1, 0) AS [IsPercent],
               IIF(A.[AmountTypeID] = 14040, 1, 0) AS [IsAmount], A.[ApplicationID], A.[AffectingID],
               ISNULL(A.[RelationID], 0) AS [RelationID], ISNULL(A.[OptionID], 0) AS [OptionID],
               ISNULL(A.[BoardID], 0) AS [BoardID], A.[Calculation], DATEDIFF(DAY, @Zero, A.[DateFrom]) AS [DateFrom],
               DATEDIFF(DAY, @Zero, A.[DateTo]) AS [DateTo], DATEDIFF(DAY, @Zero, A.[SalesFrom]) AS [SalesFrom],
               DATEDIFF(DAY, @Zero, A.[SalesTo]) AS [SalesTo],
               ISNULL(DATEDIFF(DAY, @Zero, A.[Signed]), 0) AS [Signed], CONVERT(bigint, A.[Amount] * 1000) AS [Amount],
               CONVERT(bigint, A.[ChildAmount] * 1000) AS [ChildAmount],
               CONVERT(int, A.[ChildAgeFrom] * 1000) AS [ChildAgeFrom],
               CONVERT(int, A.[ChildAgeTo] * 1000) AS [ChildAgeTo], A.[DayAgeMin], A.[DayAgeMax]
        FROM   [contract].[ContractActions] AS A
               INNER JOIN #Actions AS X
                       ON X.[ActionID] = A.[ActionID]
        ORDER BY A.[ContractID], A.[ActionID];

        -- Boş değer (-1): aksiyonunki geçerlidir.
        SELECT O.[ActionID], O.[OperatorID], O.[IsBuying], O.[IsSelling], IIF(O.[Amount] IS NULL, 0, 1) AS [HasAmount],
               CONVERT(bigint, ISNULL(O.[Amount], 0) * 1000) AS [Amount],
               ISNULL(CONVERT(int, O.[Calculation]), -1) AS [Calculation],
               ISNULL(DATEDIFF(DAY, @Zero, O.[DateFrom]), -1) AS [DateFrom],
               ISNULL(DATEDIFF(DAY, @Zero, O.[DateTo]), -1) AS [DateTo],
               ISNULL(DATEDIFF(DAY, @Zero, O.[SalesFrom]), -1) AS [SalesFrom],
               ISNULL(DATEDIFF(DAY, @Zero, O.[SalesTo]), -1) AS [SalesTo]
        FROM   [contract].[ContractActionOperators] AS O
               INNER JOIN #Actions AS X
                       ON X.[ActionID] = O.[ActionID]
        WHERE  O.[Active] = 1
        ORDER BY O.[ActionID], O.[OperatorID];

        SELECT DISTINCT R.[ActionID], R.[RoomID]
        FROM   [contract].[ContractActionRooms] AS R
               INNER JOIN #Actions AS X
                       ON X.[ActionID] = R.[ActionID]
        WHERE  R.[Active] = 1
        ORDER BY R.[ActionID], R.[RoomID];

        SELECT V.[ActionID], V.[OtherActionID]
        FROM  (SELECT B.[ActionID], B.[OtherActionID]
               FROM   [contract].[ContractActionCombos] AS B
               WHERE  B.[Active] = 1
               UNION
               SELECT B.[OtherActionID], B.[ActionID]
               FROM   [contract].[ContractActionCombos] AS B
               WHERE  B.[Active] = 1) AS V
               INNER JOIN #Actions AS X
                       ON X.[ActionID] = V.[ActionID]
               INNER JOIN #Actions AS Y
                       ON  Y.[ActionID] = V.[OtherActionID]
                       AND Y.[ContractID] = X.[ContractID]
        ORDER BY V.[ActionID], V.[OtherActionID];

        SELECT A.[ActionID], J.[Stay], J.[Pay]
        FROM   [contract].[ContractActions] AS A
               INNER JOIN #Actions AS X
                       ON X.[ActionID] = A.[ActionID]
               CROSS APPLY OPENJSON(NULLIF(A.[StayPay], '')) WITH ([Stay] smallint, [Pay] smallint) AS J
        WHERE  A.[CategoryID] = 14106
        AND    A.[RelationID] = 13978
        AND    J.[Pay] > 0
        AND    J.[Stay] > J.[Pay]
        ORDER BY A.[ActionID], J.[Stay];
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* 1) yeni sürüm   2) değişen kontratlar. Artık satılamayan kontrat da listelenir; [GetSaleCatalog] onu döndürmez. */
CREATE OR ALTER PROCEDURE [contract].[GetSaleCatalogChanges]
(
    @Version bigint
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @From rowversion = CONVERT(rowversion, @Version);
    DECLARE @To   bigint     = CONVERT(bigint, MIN_ACTIVE_ROWVERSION());

    BEGIN TRY
        SELECT @To AS [Version];

        SELECT C.[ContractID] FROM [contract].[Contracts] AS C WHERE C.[Version] >= @From
        UNION
        SELECT R.[ContractID] FROM [contract].[ContractRevisions] AS R WHERE R.[Version] >= @From
        UNION
        SELECT S.[ContractID] FROM [contract].[ContractShares] AS S WHERE S.[Version] >= @From
        UNION
        SELECT M.[ContractID] FROM [contract].[ContractMarkets] AS M WHERE M.[Version] >= @From
        UNION
        SELECT H.[ContractID] FROM [contract].[ContractRoomShares] AS H WHERE H.[Version] >= @From
        UNION
        SELECT R.[ContractID]
        FROM  (SELECT K.[RevisionID] FROM [contract].[ContractRooms] AS K WHERE K.[Version] >= @From
               UNION
               SELECT P.[RevisionID] FROM [contract].[ContractPeriods] AS P WHERE P.[Version] >= @From
               UNION
               SELECT K.[RevisionID]
               FROM  (SELECT P.[ContractRoomID] FROM [contract].[ContractRoomPaxes] AS P WHERE P.[Version] >= @From
                      UNION
                      SELECT T.[ContractRoomID] FROM [contract].[ContractRates] AS T WHERE T.[Version] >= @From
                      UNION
                      SELECT P.[ContractRoomID]
                      FROM   [contract].[ContractRatePaxes] AS E
                             INNER JOIN [contract].[ContractRoomPaxes] AS P
                                     ON P.[ContractPaxID] = E.[ContractPaxID]
                      WHERE  E.[Version] >= @From) AS V
                      INNER JOIN [contract].[ContractRooms] AS K
                              ON K.[ContractRoomID] = V.[ContractRoomID]) AS X
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON R.[RevisionID] = X.[RevisionID]
        UNION
        SELECT A.[ContractID]
        FROM  (SELECT A.[ActionID] FROM [contract].[ContractActions] AS A WHERE A.[Version] >= @From
               UNION
               SELECT O.[ActionID] FROM [contract].[ContractActionOperators] AS O WHERE O.[Version] >= @From
               UNION
               SELECT R.[ActionID] FROM [contract].[ContractActionRooms] AS R WHERE R.[Version] >= @From
               UNION
               SELECT B.[ActionID] FROM [contract].[ContractActionCombos] AS B WHERE B.[Version] >= @From) AS X
               INNER JOIN [contract].[ContractActions] AS A
                       ON A.[ActionID] = X.[ActionID]
        OPTION (RECOMPILE);
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* Bugün ve sonrasının günleri. Otel aralığıyla parça parça ve birkaç bağlantıyla okunabilir. [GetSaleCatalog] ile aynı
   anda okunmak zorunda değildir: sürüm bu okumadan ÖNCE [GetSaleAllotmentChanges] @Version = NULL ile alınır. */
CREATE OR ALTER PROCEDURE [contract].[GetSaleAllotments]
(
    @HotelFrom int = 0,
    @HotelTo   int = 2147483647
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Zero  date = '18991230';
    DECLARE @Today date = CONVERT(date, SYSDATETIME());

    BEGIN TRY
        SELECT G.[ContractID], G.[RoomID], G.[OperatorID], MIN(G.[StayDay]) AS [DateFrom], COUNT(*) AS [Days],
               G.[FreeRooms], G.[ReleaseDays], G.[MinStay], G.[IsStopped]
        FROM  (SELECT D.[ContractID], D.[RoomID], D.[OperatorID], D.[StayDay], D.[FreeRooms], D.[ReleaseDays],
                      D.[MinStay], D.[IsStopped],
                      D.[StayDay] - ROW_NUMBER() OVER (PARTITION BY D.[ContractID], D.[RoomID], D.[OperatorID],
                                                                    D.[FreeRooms], D.[ReleaseDays], D.[MinStay],
                                                                    D.[IsStopped]
                                                       ORDER BY D.[StayDay]) AS [GroupNo]
               FROM  (SELECT A.[ContractID], A.[RoomID], A.[OperatorID],
                             DATEDIFF(DAY, @Zero, A.[StayDate]) AS [StayDay], A.[Allotment] - A.[Sold] AS [FreeRooms],
                             A.[ReleaseDays], A.[MinStay], CONVERT(int, A.[IsStopped]) AS [IsStopped]
                      FROM   [contract].[Allotments] AS A
                      WHERE  A.[HotelID] BETWEEN @HotelFrom AND @HotelTo
                      AND    A.[StayDate] >= @Today) AS D) AS G
        GROUP BY G.[ContractID], G.[RoomID], G.[OperatorID], G.[FreeRooms], G.[ReleaseDays], G.[MinStay],
                 G.[IsStopped], G.[GroupNo]
        ORDER BY G.[ContractID], G.[RoomID], G.[OperatorID]
        OPTION (RECOMPILE);
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* 1) [Version]: bir sonraki okumada verilecek sürüm, [IsReset]   2) değişen günler; [IsMissing] 1: satır silindi.
   @Version NULL: yalnızca güncel sürüm döner. */
CREATE OR ALTER PROCEDURE [contract].[GetSaleAllotmentChanges]
(
    @Version bigint = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Current bigint;
    DECLARE @Oldest  bigint;
    DECLARE @IsReset int;
    DECLARE @Today   date = CONVERT(date, SYSDATETIME());

    BEGIN TRY
        EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
            SET @Current = CHANGE_TRACKING_CURRENT_VERSION();
            SET @Oldest = CHANGE_TRACKING_MIN_VALID_VERSION(OBJECT_ID(N''[allotment].[Allotments]''));',
            N'@Current bigint OUTPUT, @Oldest bigint OUTPUT', @Current OUTPUT, @Oldest OUTPUT;

        SET @IsReset = IIF(@Version IS NULL OR @Version < @Oldest OR @Version > @Current, 1, 0);

        SELECT @Current AS [Version], @IsReset AS [IsReset];

        IF @IsReset = 0
            EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
                SELECT T.[HotelID], T.[ContractID], T.[RoomID], T.[OperatorID],
                       DATEDIFF(DAY, @Zero, T.[StayDate]) AS [StayDay], ISNULL(A.[Allotment] - A.[Sold], 0)
                           AS [FreeRooms], CONVERT(int, ISNULL(A.[ReleaseDays], 0)) AS [ReleaseDays],
                       CONVERT(int, ISNULL(A.[MinStay], 0)) AS [MinStay],
                       CONVERT(int, ISNULL(A.[IsStopped], 0)) AS [IsStopped],
                       IIF(A.[HotelID] IS NULL, 1, 0) AS [IsMissing]
                FROM   CHANGETABLE(CHANGES [allotment].[Allotments], @Version) AS T
                       LEFT JOIN [allotment].[Allotments] AS A
                              ON  A.[HotelID] = T.[HotelID]
                              AND A.[OperatorID] = T.[OperatorID]
                              AND A.[StayDate] = T.[StayDate]
                              AND A.[ContractID] = T.[ContractID]
                              AND A.[RoomID] = T.[RoomID]
                WHERE  T.[StayDate] >= @Today
                AND    T.[SYS_CHANGE_VERSION] <= @Current
                ORDER BY T.[ContractID], T.[RoomID], T.[OperatorID], T.[StayDate]
                OPTION (RECOMPILE);',
                N'@Version bigint, @Current bigint, @Zero date, @Today date', @Version, @Current, '18991230', @Today;
    END TRY
    BEGIN CATCH
        EXECUTE [system].[ErrorLoger];
        THROW;
    END CATCH
END
GO

/* Satış sorgusunu kullanma yetkisi: Contracts formu, Read. HVApiServer sonucu kısa süre bellekte tutar. */
CREATE OR ALTER PROCEDURE [contract].[CheckSaleAccess]
(
    @UsersID int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [system].[RequireGrant] @UsersID, 10240, 10444;
END
GO
