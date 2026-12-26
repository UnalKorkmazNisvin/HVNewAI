/* ============================================================================
   HappyVerse - Günlük kontenjan geçmişinin eski sistemden aktarımı (26.12.2026)
   Kaynak: HAPPYCONTRACTS.tscontract.RoomCountsHistory (yaklaşık 2 milyar satır) ve RoomCounts. Bu script yalnızca
   yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 106 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldAllotmentHistory];                 -- yalnızca durumu gösterir
              EXECUTE [contract].[ImportOldAllotmentHistory] @Apply = 1;      -- aktarır; yarıda kaldıysa sürdürür
              @MaxMinutes = 60 verilirse süre dolunca adım arasında durur; yeniden çalıştırınca kaldığı yerden sürer.
   Kapsam   : konaklama günü @FirstDate'te ya da sonra olan günler (varsayılan 2026-01-01; karar: Ünal, 26.12.2026).
              Tarih değişirse @Restart = 1 ile baştan alınır: bu tabloda yalnızca aktarılan geçmiş durur, yeni
              sistemin değişiklikleri [AllotmentChanges]'tedir.
   Yazılan  : yalnızca değerin gerçekten değiştiği satırlar (kontenjan, satılan, release, en az konaklama, satış
              durumu). Eskide aynı değerle yinelenen sürümler atlanır.
   Adımlar  : 1) eski geçmiş, bitiş anına göre @WindowDays günlük dilimlerle [AllotmentHistoryStage]'e okunur
              2) güncel satırların başlangıcı eklenir   3) otel grupları halinde [AllotmentHistory]'ye yazılır
              Her dilim ve grup ayrı transaction'dır; ilerleme [AllotmentHistoryProgress]'te durur.
   Yinelenen: eski sistemde aynı günün birden çok satırı olabiliyor; aynı anda değişen satırlardan biri kalır.
              Aktarım bitince [contract].[CleanAllotmentHistory] bunu kendisi yapar.
   Sonraki  : tamamlanmış aktarım yeniden çalıştırılırsa yalnızca son çalıştırmadan sonraki değişiklikler gelir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Aynı günün aynı anda birden çok kaydı varsa birini bırakır: günün güncel değerini taşıyanı, yoksa en düşük
   kontenjanlıyı (Sql\108 ile aynı kural). Sonra art arda aynı değeri taşıyan kayıtları atar. Yalnızca böyle günlerin
   kayıtları yeniden yazılır; otel grupları ayrı transaction'dır, yarıda kalırsa yeniden çalıştırılır.
     EXECUTE [contract].[CleanAllotmentHistory];              -- yalnızca sayar
     EXECUTE [contract].[CleanAllotmentHistory] @Apply = 1;   -- düzeltir */
CREATE OR ALTER PROCEDURE [contract].[CleanAllotmentHistory]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @BatchRows int    = 10000000;
    DECLARE @BatchNo   int    = 1;
    DECLARE @LastBatch int;
    DECLARE @FromHotel int;
    DECLARE @ToHotel   int;
    DECLARE @Days      bigint = 0;
    DECLARE @Before    bigint = 0;
    DECLARE @After     bigint = 0;

    SELECT X.[HotelID],
           CONVERT(int, (SUM(X.[Rows]) OVER (ORDER BY X.[HotelID] ROWS UNBOUNDED PRECEDING) - X.[Rows])
                        / @BatchRows) + 1 AS [BatchNo]
    INTO   #CleanHotels
    FROM  (SELECT H.[HotelID], COUNT_BIG(*) AS [Rows]
           FROM   [contract].[AllotmentHistory] AS H
           GROUP BY H.[HotelID]) AS X;

    SELECT @LastBatch = MAX(B.[BatchNo]) FROM #CleanHotels AS B;

    CREATE TABLE #CleanDays
    (
        [HotelID]    int  NOT NULL,
        [ContractID] int  NOT NULL,
        [RoomID]     int  NOT NULL,
        [OperatorID] int  NOT NULL,
        [StayDate]   date NOT NULL,
        PRIMARY KEY ([HotelID], [ContractID], [RoomID], [OperatorID], [StayDate])
    );

    WHILE @BatchNo <= @LastBatch
    BEGIN
        SELECT @FromHotel = MIN(B.[HotelID]), @ToHotel = MAX(B.[HotelID])
        FROM   #CleanHotels AS B
        WHERE  B.[BatchNo] = @BatchNo;

        TRUNCATE TABLE #CleanDays;
        INSERT INTO #CleanDays ([HotelID], [ContractID], [RoomID], [OperatorID], [StayDate])
        SELECT DISTINCT T.[HotelID], T.[ContractID], T.[RoomID], T.[OperatorID], T.[StayDate]
        FROM  (SELECT H.[HotelID], H.[ContractID], H.[RoomID], H.[OperatorID], H.[StayDate]
               FROM   [contract].[AllotmentHistory] AS H
               WHERE  H.[HotelID] BETWEEN @FromHotel AND @ToHotel
               GROUP BY H.[HotelID], H.[ContractID], H.[RoomID], H.[OperatorID], H.[StayDate], H.[ChangedAt]
               HAVING COUNT(*) > 1) AS T;
        SET @Days += @@ROWCOUNT;

        SELECT H.*
        INTO   #CleanRows
        FROM   [contract].[AllotmentHistory] AS H
               INNER JOIN #CleanDays AS D
                       ON  D.[HotelID] = H.[HotelID]
                       AND D.[ContractID] = H.[ContractID]
                       AND D.[RoomID] = H.[RoomID]
                       AND D.[OperatorID] = H.[OperatorID]
                       AND D.[StayDate] = H.[StayDate]
        WHERE  H.[HotelID] BETWEEN @FromHotel AND @ToHotel;
        SET @Before += @@ROWCOUNT;

        SELECT R.*
        INTO   #CleanSingle
        FROM  (SELECT W.*,
                      ROW_NUMBER() OVER (PARTITION BY W.[HotelID], W.[ContractID], W.[RoomID], W.[OperatorID],
                                                      W.[StayDate], W.[ChangedAt]
                                         ORDER BY IIF(A.[HotelID] IS NULL, 1, 0), W.[Allotment], W.[Sold] DESC,
                                                  W.[IsStopped] DESC, W.[ReleaseDays] DESC, W.[MinStay] DESC,
                                                  W.[SingleUse], W.[Guaranteed], W.[ActionID] DESC) AS [No]
               FROM   #CleanRows AS W
                      LEFT JOIN [contract].[Allotments] AS A
                             ON  A.[HotelID] = W.[HotelID]
                             AND A.[OperatorID] = W.[OperatorID]
                             AND A.[StayDate] = W.[StayDate]
                             AND A.[ContractID] = W.[ContractID]
                             AND A.[RoomID] = W.[RoomID]
                             AND A.[Allotment] = W.[Allotment]
                             AND A.[SingleUse] = W.[SingleUse]
                             AND A.[Guaranteed] = W.[Guaranteed]
                             AND A.[Sold] = W.[Sold]
                             AND A.[ReleaseDays] = W.[ReleaseDays]
                             AND A.[MinStay] = W.[MinStay]
                             AND A.[IsStopped] = W.[IsStopped]) AS R
        WHERE  R.[No] = 1;

        SELECT Y.*
        INTO   #CleanResult
        FROM  (SELECT S.*,
                      LAG(CONCAT(S.[Allotment], '|', S.[SingleUse], '|', S.[Guaranteed], '|', S.[Sold], '|',
                                 S.[ReleaseDays], '|', S.[MinStay], '|', S.[IsStopped]))
                          OVER (PARTITION BY S.[HotelID], S.[ContractID], S.[RoomID], S.[OperatorID], S.[StayDate]
                                ORDER BY S.[ChangedAt]) AS [Previous]
               FROM   #CleanSingle AS S) AS Y
        WHERE  Y.[Previous] IS NULL
        OR     Y.[Previous] <> CONCAT(Y.[Allotment], '|', Y.[SingleUse], '|', Y.[Guaranteed], '|', Y.[Sold], '|',
                                      Y.[ReleaseDays], '|', Y.[MinStay], '|', Y.[IsStopped]);
        SET @After += @@ROWCOUNT;

        IF @Apply = 1 AND EXISTS (SELECT 1 FROM #CleanDays)
        BEGIN
            BEGIN TRANSACTION;

            DELETE H
            FROM   [contract].[AllotmentHistory] AS H
                   INNER JOIN #CleanDays AS D
                           ON  D.[HotelID] = H.[HotelID]
                           AND D.[ContractID] = H.[ContractID]
                           AND D.[RoomID] = H.[RoomID]
                           AND D.[OperatorID] = H.[OperatorID]
                           AND D.[StayDate] = H.[StayDate]
            WHERE  H.[HotelID] BETWEEN @FromHotel AND @ToHotel;

            INSERT INTO [contract].[AllotmentHistory] WITH (TABLOCK)
                   ([HotelID], [ContractID], [RoomID], [OperatorID], [StayDate], [ChangedAt], [Allotment],
                    [SingleUse], [Guaranteed], [Sold], [ReleaseDays], [MinStay], [IsStopped], [ActionID],
                    [ChangedBy])
            SELECT W.[HotelID], W.[ContractID], W.[RoomID], W.[OperatorID], W.[StayDate], W.[ChangedAt],
                   W.[Allotment], W.[SingleUse], W.[Guaranteed], W.[Sold], W.[ReleaseDays], W.[MinStay],
                   W.[IsStopped], W.[ActionID], W.[ChangedBy]
            FROM   #CleanResult AS W
            ORDER BY W.[HotelID], W.[ContractID], W.[RoomID], W.[OperatorID], W.[StayDate], W.[ChangedAt]
            OPTION (MAXDOP 1);

            COMMIT TRANSACTION;
        END;

        DROP TABLE #CleanRows;
        DROP TABLE #CleanSingle;
        DROP TABLE #CleanResult;
        SET @BatchNo += 1;
    END;

    SELECT IIF(@Apply = 1, 'Cleaned', 'Nothing was changed') AS [Result], @Days AS [DaysWithRepeats],
           @Before AS [RowsOfTheseDays], @After AS [RowsKept];
END
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldAllotmentHistory]
(
    @Apply      bit  = 0,
    @FirstDate  date = '20260101',
    @Restart    bit  = 0,
    @MaxMinutes int  = 0,
    @WindowDays int  = 3
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @MinTime    datetime2(7)  = '19000101';
    DECLARE @StopAt     datetime2(0)  = IIF(@MaxMinutes > 0, DATEADD(MINUTE, @MaxMinutes, SYSUTCDATETIME()),
                                            '99991231');
    DECLARE @BatchRows  int           = 20000000;
    DECLARE @StoredDate date;
    DECLARE @LoadedTo   datetime2(7);
    DECLARE @RunTo      datetime2(7);
    DECLARE @StagedTo   datetime2(7);
    DECLARE @Published  int;
    DECLARE @NextTo     datetime2(7);
    DECLARE @LastHotel  int;
    DECLARE @IsRunning  bit           = 1;
    DECLARE @Result     int;
    DECLARE @Message    nvarchar(200);
    DECLARE @Clear      nvarchar(400);
    DECLARE @IsFinished bit           = 0;

    SELECT @StoredDate = P.[FirstDate], @LoadedTo = P.[LoadedTo]
    FROM   [contract].[AllotmentHistoryProgress] AS P;

    IF @Apply = 1 AND @Restart = 0 AND @StoredDate <> @FirstDate
        EXECUTE [system].[RaiseError] 422, 0,
            N'The history was imported with another first date. Use @Restart = 1 to import it again.';

    IF @Apply = 1
    BEGIN
        EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.history', @LockMode = 'Exclusive',
                                            @LockOwner = 'Session', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';
    END;

    BEGIN TRY
        IF @Apply = 1 AND (@Restart = 1 OR @StoredDate IS NULL)
        BEGIN
            SELECT @Clear = STRING_AGG(CONCAT(N'TRUNCATE TABLE ', S.[base_object_name], N';'), N' ')
            FROM   sys.synonyms AS S
            WHERE  S.[object_id] IN (OBJECT_ID(N'[contract].[AllotmentHistory]'),
                                     OBJECT_ID(N'[contract].[AllotmentHistoryStage]'));

            BEGIN TRANSACTION;
            EXECUTE sys.sp_executesql @Clear;
            DELETE FROM [contract].[AllotmentHistoryProgress];
            INSERT INTO [contract].[AllotmentHistoryProgress] ([FirstDate], [LoadedTo]) VALUES (@FirstDate, @MinTime);
            COMMIT TRANSACTION;
        END;

        SELECT @LoadedTo = P.[LoadedTo], @RunTo = P.[RunTo], @StagedTo = P.[StagedTo],
               @Published = P.[PublishedHotelID]
        FROM   [contract].[AllotmentHistoryProgress] AS P;

        IF @Apply = 1 AND @RunTo IS NULL
        BEGIN
            -- Yeni çalıştırma: bu andan sonraki değişiklikler bir sonrakine kalır.
            SET @RunTo = SYSUTCDATETIME();
            SET @Published = NULL;
            SELECT @StagedTo = ISNULL(MIN(H.[ValidTo]), @RunTo)
            FROM   [HAPPYCONTRACTS].[tscontract].[RoomCountsHistory] AS H
            WHERE  H.[ValidTo] > @LoadedTo;
            SET @StagedTo = IIF(@StagedTo > @RunTo, @RunTo, DATEADD(SECOND, -1, @StagedTo));

            SELECT @Clear = CONCAT(N'TRUNCATE TABLE ', S.[base_object_name], N';')
            FROM   sys.synonyms AS S
            WHERE  S.[object_id] = OBJECT_ID(N'[contract].[AllotmentHistoryStage]');

            BEGIN TRANSACTION;
            EXECUTE sys.sp_executesql @Clear;
            UPDATE [contract].[AllotmentHistoryProgress]
            SET    [RunTo] = @RunTo, [StagedTo] = @StagedTo, [PublishedHotelID] = NULL,
                   [UpdatedAt] = SYSUTCDATETIME();
            COMMIT TRANSACTION;
        END;

        /* ---------- 1) Eski geçmiş, dilim dilim ----------
           Bir günün sürümleri art arda olduğu için bitiş anına göre dilim, sürümlerin sırasını bozmaz. Dilimin içinde
           yinelenen değerler burada atlanır; dilimler arasındakiler 3. adımda.
           Batch mode kapalıdır: toplu modda sıralama, büyük dilimde dakikalarca tek çekirdekte kalabiliyor.
           Sonuç önce geçici tabloya alınır; toplu yazılan satırlar columnstore'a doğrudan sıkıştırılmış girer. */
        WHILE @Apply = 1 AND @Published IS NULL AND @StagedTo < @RunTo AND @IsRunning = 1
        BEGIN
            SET @NextTo = DATEADD(DAY, @WindowDays, @StagedTo);
            SET @NextTo = IIF(@NextTo > @RunTo, @RunTo, @NextTo);

            BEGIN TRANSACTION;

            SELECT Y.[HotelID], Y.[ContractID], Y.[RoomID], IIF(Y.[Type] = 101, 0, Y.[OperatorID]) AS [OperatorID],
                   Y.[StayDate], Y.[ValidFrom], Y.[Allotment], Y.[SingleUse], Y.[Guaranteed], Y.[Sold], Y.[ReleaseDays],
                   Y.[MinStay], CONVERT(bit, Y.[Stops]) AS [IsStopped], Y.[ActionID], Y.[UserID]
            INTO   #Window
            FROM  (SELECT X.*,
                          LAG(X.[Allotment]) OVER (PARTITION BY X.[CountID] ORDER BY X.[ValidFrom]) AS [PAllotment],
                          LAG(X.[SingleUse]) OVER (PARTITION BY X.[CountID] ORDER BY X.[ValidFrom]) AS [PSingleUse],
                          LAG(X.[Guaranteed]) OVER (PARTITION BY X.[CountID] ORDER BY X.[ValidFrom]) AS [PGuaranteed],
                          LAG(X.[Sold]) OVER (PARTITION BY X.[CountID] ORDER BY X.[ValidFrom]) AS [PSold],
                          LAG(X.[ReleaseDays]) OVER (PARTITION BY X.[CountID] ORDER BY X.[ValidFrom]) AS [PRelease],
                          LAG(X.[MinStay]) OVER (PARTITION BY X.[CountID] ORDER BY X.[ValidFrom]) AS [PMinStay],
                          LAG(X.[Stops]) OVER (PARTITION BY X.[CountID] ORDER BY X.[ValidFrom]) AS [PStops]
                   FROM  (SELECT H.[CountID], H.[HotelID], H.[ContractID], H.[RoomID], H.[OperatorID], H.[Type],
                                 H.[Date] AS [StayDate], H.[ValidFrom], ISNULL(H.[Allotment], 0) AS [Allotment],
                                 ISNULL(H.[SingleUse], 0) AS [SingleUse], ISNULL(H.[Guarantied], 0) AS [Guaranteed],
                                 ISNULL(H.[SoldAllotment], 0) AS [Sold], ISNULL(H.[ReleaseDay], 0) AS [ReleaseDays],
                                 ISNULL(H.[MinimumStay], 0) AS [MinStay], ISNULL(H.[StopsSale], 0) AS [Stops],
                                 ISNULL(H.[ActionID], 0) AS [ActionID], H.[UserID]
                          FROM   [HAPPYCONTRACTS].[tscontract].[RoomCountsHistory] AS H
                          WHERE  H.[ValidTo] > @StagedTo
                          AND    H.[ValidTo] <= @NextTo
                          AND    H.[ValidFrom] > @LoadedTo
                          AND    H.[ValidFrom] < H.[ValidTo]
                          AND    H.[Date] >= @FirstDate
                          AND    H.[Type] IN (101, 103)
                          AND    H.[IsActive] = 1
                          AND    H.[Status] = 1
                          AND    H.[PromoID] = 0) AS X) AS Y
            WHERE  Y.[PAllotment] IS NULL
            OR     Y.[Allotment] <> Y.[PAllotment]
            OR     Y.[SingleUse] <> Y.[PSingleUse]
            OR     Y.[Guaranteed] <> Y.[PGuaranteed]
            OR     Y.[Sold] <> Y.[PSold]
            OR     Y.[ReleaseDays] <> Y.[PRelease]
            OR     Y.[MinStay] <> Y.[PMinStay]
            OR     Y.[Stops] <> Y.[PStops]
            OPTION (RECOMPILE, USE HINT ('DISALLOW_BATCH_MODE'));

            INSERT INTO [contract].[AllotmentHistoryStage] WITH (TABLOCK)
                   ([HotelID], [ContractID], [RoomID], [OperatorID], [StayDate], [ChangedAt], [Allotment], [SingleUse],
                    [Guaranteed], [Sold], [ReleaseDays], [MinStay], [IsStopped], [ActionID], [ChangedBy])
            SELECT W.[HotelID], W.[ContractID], W.[RoomID], W.[OperatorID], W.[StayDate], W.[ValidFrom],
                   W.[Allotment], W.[SingleUse], W.[Guaranteed], W.[Sold], W.[ReleaseDays], W.[MinStay], W.[IsStopped],
                   W.[ActionID], W.[UserID]
            FROM   #Window AS W;

            DROP TABLE #Window;

            UPDATE [contract].[AllotmentHistoryProgress]
            SET    [StagedTo] = @NextTo, [UpdatedAt] = SYSUTCDATETIME();

            COMMIT TRANSACTION;

            SET @StagedTo = @NextTo;
            SET @Message = CONCAT(CONVERT(varchar(19), SYSDATETIME(), 120), N'  read up to ',
                                  CONVERT(varchar(19), @StagedTo, 120));
            RAISERROR (@Message, 0, 1) WITH NOWAIT;

            IF SYSUTCDATETIME() >= @StopAt
                SET @IsRunning = 0;
        END;

        /* ---------- 2) @RunTo anında geçerli olan sürümler ----------
           Önce RoomCounts, sonra geçmiş okunur: arada değişen satır iki kez gelebilir (3. adım atlar), kaçmaz. */
        IF @Apply = 1 AND @Published IS NULL AND @IsRunning = 1
        BEGIN
            BEGIN TRANSACTION;

            INSERT INTO [contract].[AllotmentHistoryStage] WITH (TABLOCK)
                   ([HotelID], [ContractID], [RoomID], [OperatorID], [StayDate], [ChangedAt], [Allotment], [SingleUse],
                    [Guaranteed], [Sold], [ReleaseDays], [MinStay], [IsStopped], [ActionID], [ChangedBy])
            SELECT O.[HotelID], O.[ContractID], O.[RoomID], IIF(O.[Type] = 101, 0, O.[OperatorID]), O.[Date],
                   O.[ValidFrom], ISNULL(O.[Allotment], 0), ISNULL(O.[SingleUse], 0), ISNULL(O.[Guarantied], 0),
                   ISNULL(O.[SoldAllotment], 0), ISNULL(O.[ReleaseDay], 0), ISNULL(O.[MinimumStay], 0),
                   CONVERT(bit, ISNULL(O.[StopsSale], 0)), ISNULL(O.[ActionID], 0), O.[UserID]
            FROM   [HAPPYCONTRACTS].[tscontract].[RoomCounts] AS O
            WHERE  O.[Date] >= @FirstDate
            AND    O.[ValidFrom] > @LoadedTo
            AND    O.[ValidFrom] <= @RunTo
            AND    O.[Type] IN (101, 103)
            AND    O.[IsActive] = 1
            AND    O.[Status] = 1
            AND    O.[PromoID] = 0;

            INSERT INTO [contract].[AllotmentHistoryStage] WITH (TABLOCK)
                   ([HotelID], [ContractID], [RoomID], [OperatorID], [StayDate], [ChangedAt], [Allotment], [SingleUse],
                    [Guaranteed], [Sold], [ReleaseDays], [MinStay], [IsStopped], [ActionID], [ChangedBy])
            SELECT O.[HotelID], O.[ContractID], O.[RoomID], IIF(O.[Type] = 101, 0, O.[OperatorID]), O.[Date],
                   O.[ValidFrom], ISNULL(O.[Allotment], 0), ISNULL(O.[SingleUse], 0), ISNULL(O.[Guarantied], 0),
                   ISNULL(O.[SoldAllotment], 0), ISNULL(O.[ReleaseDay], 0), ISNULL(O.[MinimumStay], 0),
                   CONVERT(bit, ISNULL(O.[StopsSale], 0)), ISNULL(O.[ActionID], 0), O.[UserID]
            FROM   [HAPPYCONTRACTS].[tscontract].[RoomCountsHistory] AS O
            WHERE  O.[ValidTo] > @RunTo
            AND    O.[ValidFrom] > @LoadedTo
            AND    O.[ValidFrom] <= @RunTo
            AND    O.[Date] >= @FirstDate
            AND    O.[Type] IN (101, 103)
            AND    O.[IsActive] = 1
            AND    O.[Status] = 1
            AND    O.[PromoID] = 0;

            SET @Published = 0;
            UPDATE [contract].[AllotmentHistoryProgress]
            SET    [PublishedHotelID] = @Published, [UpdatedAt] = SYSUTCDATETIME();

            COMMIT TRANSACTION;

            SET @Message = CONCAT(CONVERT(varchar(19), SYSDATETIME(), 120), N'  the current rows were read');
            RAISERROR (@Message, 0, 1) WITH NOWAIT;
        END;

        /* ---------- 3) Otel grupları halinde yazma ---------- */
        IF @Apply = 1 AND @Published IS NOT NULL AND @IsRunning = 1
        BEGIN
            SELECT X.[HotelID],
                   CONVERT(int, (SUM(X.[Rows]) OVER (ORDER BY X.[HotelID] ROWS UNBOUNDED PRECEDING) - X.[Rows])
                                / @BatchRows) + 1 AS [BatchNo]
            INTO   #Hotels
            FROM  (SELECT S.[HotelID], COUNT_BIG(*) AS [Rows]
                   FROM   [contract].[AllotmentHistoryStage] AS S
                   WHERE  S.[HotelID] > @Published
                   GROUP BY S.[HotelID]) AS X;

            WHILE @IsRunning = 1
                  AND EXISTS (SELECT 1 FROM #Hotels AS B WHERE B.[HotelID] > @Published)
            BEGIN
                SELECT @LastHotel = MAX(B.[HotelID])
                FROM   #Hotels AS B
                WHERE  B.[BatchNo] = (SELECT MIN(N.[BatchNo]) FROM #Hotels AS N WHERE N.[HotelID] > @Published);

                BEGIN TRANSACTION;

                -- Daha önce aktarılmış son durum, ilk yeni sürümün karşılaştırılacağı satırdır.
                SELECT Y.[HotelID], Y.[ContractID], Y.[RoomID], Y.[OperatorID], Y.[StayDate], Y.[ChangedAt],
                       Y.[Allotment], Y.[SingleUse], Y.[Guaranteed], Y.[Sold], Y.[ReleaseDays], Y.[MinStay],
                       CONVERT(bit, Y.[Stops]) AS [IsStopped], Y.[ActionID], Y.[ChangedBy]
                INTO   #Publish
                FROM  (SELECT X.*,
                              LAG(X.[Allotment]) OVER (PARTITION BY X.[ContractID], X.[RoomID], X.[OperatorID],
                                                       X.[StayDate] ORDER BY X.[ChangedAt], X.[IsNew]) AS [PAllotment],
                              LAG(X.[SingleUse]) OVER (PARTITION BY X.[ContractID], X.[RoomID], X.[OperatorID],
                                                       X.[StayDate] ORDER BY X.[ChangedAt], X.[IsNew]) AS [PSingleUse],
                              LAG(X.[Guaranteed]) OVER (PARTITION BY X.[ContractID], X.[RoomID], X.[OperatorID],
                                                        X.[StayDate] ORDER BY X.[ChangedAt], X.[IsNew])
                                  AS [PGuaranteed],
                              LAG(X.[Sold]) OVER (PARTITION BY X.[ContractID], X.[RoomID], X.[OperatorID], X.[StayDate]
                                                  ORDER BY X.[ChangedAt], X.[IsNew]) AS [PSold],
                              LAG(X.[ReleaseDays]) OVER (PARTITION BY X.[ContractID], X.[RoomID], X.[OperatorID],
                                                         X.[StayDate] ORDER BY X.[ChangedAt], X.[IsNew]) AS [PRelease],
                              LAG(X.[MinStay]) OVER (PARTITION BY X.[ContractID], X.[RoomID], X.[OperatorID],
                                                     X.[StayDate] ORDER BY X.[ChangedAt], X.[IsNew]) AS [PMinStay],
                              LAG(X.[Stops]) OVER (PARTITION BY X.[ContractID], X.[RoomID], X.[OperatorID],
                                                   X.[StayDate] ORDER BY X.[ChangedAt], X.[IsNew]) AS [PStops]
                       FROM  (SELECT S.[HotelID], S.[ContractID], S.[RoomID], S.[OperatorID], S.[StayDate],
                                     S.[ChangedAt], S.[Allotment], S.[SingleUse], S.[Guaranteed], S.[Sold],
                                     S.[ReleaseDays], S.[MinStay], CONVERT(tinyint, S.[IsStopped]) AS [Stops],
                                     S.[ActionID], S.[ChangedBy], 1 AS [IsNew]
                              FROM   [contract].[AllotmentHistoryStage] AS S
                              WHERE  S.[HotelID] > @Published
                              AND    S.[HotelID] <= @LastHotel
                              UNION ALL
                              SELECT H.[HotelID], H.[ContractID], H.[RoomID], H.[OperatorID], H.[StayDate],
                                     H.[ChangedAt], H.[Allotment], H.[SingleUse], H.[Guaranteed], H.[Sold],
                                     H.[ReleaseDays], H.[MinStay], CONVERT(tinyint, H.[IsStopped]), H.[ActionID],
                                     H.[ChangedBy], 0
                              FROM   [contract].[AllotmentHistory] AS H
                              WHERE  H.[HotelID] > @Published
                              AND    H.[HotelID] <= @LastHotel) AS X) AS Y
                WHERE  Y.[IsNew] = 1
                AND    (Y.[PAllotment] IS NULL
                        OR Y.[Allotment] <> Y.[PAllotment]
                        OR Y.[SingleUse] <> Y.[PSingleUse]
                        OR Y.[Guaranteed] <> Y.[PGuaranteed]
                        OR Y.[Sold] <> Y.[PSold]
                        OR Y.[ReleaseDays] <> Y.[PRelease]
                        OR Y.[MinStay] <> Y.[PMinStay]
                        OR Y.[Stops] <> Y.[PStops])
                OPTION (RECOMPILE, USE HINT ('DISALLOW_BATCH_MODE'));

                -- Sıralı yazılır: bir günün geçmişi okunurken tablonun yalnızca o oteli tutan parçaları okunur.
                INSERT INTO [contract].[AllotmentHistory] WITH (TABLOCK)
                       ([HotelID], [ContractID], [RoomID], [OperatorID], [StayDate], [ChangedAt], [Allotment],
                        [SingleUse], [Guaranteed], [Sold], [ReleaseDays], [MinStay], [IsStopped], [ActionID],
                        [ChangedBy])
                SELECT W.[HotelID], W.[ContractID], W.[RoomID], W.[OperatorID], W.[StayDate], W.[ChangedAt],
                       W.[Allotment], W.[SingleUse], W.[Guaranteed], W.[Sold], W.[ReleaseDays], W.[MinStay],
                       W.[IsStopped], W.[ActionID], W.[ChangedBy]
                FROM   #Publish AS W
                ORDER BY W.[HotelID], W.[ContractID], W.[RoomID], W.[OperatorID], W.[StayDate], W.[ChangedAt]
                OPTION (MAXDOP 1);

                DROP TABLE #Publish;

                UPDATE [contract].[AllotmentHistoryProgress]
                SET    [PublishedHotelID] = @LastHotel, [UpdatedAt] = SYSUTCDATETIME();

                COMMIT TRANSACTION;

                SET @Published = @LastHotel;
                SET @Message = CONCAT(CONVERT(varchar(19), SYSDATETIME(), 120), N'  written up to hotel ', @Published);
                RAISERROR (@Message, 0, 1) WITH NOWAIT;

                IF SYSUTCDATETIME() >= @StopAt
                    SET @IsRunning = 0;
            END;

            IF NOT EXISTS (SELECT 1 FROM #Hotels AS B WHERE B.[HotelID] > @Published)
            BEGIN
                SELECT @Clear = CONCAT(N'TRUNCATE TABLE ', S.[base_object_name], N';')
                FROM   sys.synonyms AS S
                WHERE  S.[object_id] = OBJECT_ID(N'[contract].[AllotmentHistoryStage]');

                SET @IsFinished = 1;

                BEGIN TRANSACTION;
                EXECUTE sys.sp_executesql @Clear;
                UPDATE [contract].[AllotmentHistoryProgress]
                SET    [LoadedTo] = @RunTo, [RunTo] = NULL, [StagedTo] = NULL, [PublishedHotelID] = NULL,
                       [UpdatedAt] = SYSUTCDATETIME();
                COMMIT TRANSACTION;
            END;
        END;

        IF @IsFinished = 1
            EXECUTE [contract].[CleanAllotmentHistory] @Apply = 1;

        IF @Apply = 1
            EXECUTE sys.sp_releaseapplock @Resource = N'contract.history', @LockOwner = 'Session';

        SELECT CASE WHEN P.[ProgressID] IS NULL THEN 'Not started' WHEN P.[RunTo] IS NULL THEN 'Finished'
                    WHEN P.[PublishedHotelID] IS NULL THEN 'Reading' ELSE 'Writing' END AS [State],
               P.[FirstDate], P.[LoadedTo], P.[RunTo], P.[StagedTo], P.[PublishedHotelID],
               (SELECT COUNT_BIG(*) FROM [contract].[AllotmentHistory] AS H) AS [HistoryRows],
               (SELECT COUNT_BIG(*) FROM [contract].[AllotmentHistoryStage] AS H) AS [StageRows]
        FROM  (SELECT 1 AS [One]) AS O
               LEFT JOIN [contract].[AllotmentHistoryProgress] AS P
                      ON P.[ProgressID] = O.[One];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF APPLOCK_MODE('public', N'contract.history', 'Session') <> 'NoLock'
            EXECUTE sys.sp_releaseapplock @Resource = N'contract.history', @LockOwner = 'Session';
        THROW;
    END CATCH
END
GO
