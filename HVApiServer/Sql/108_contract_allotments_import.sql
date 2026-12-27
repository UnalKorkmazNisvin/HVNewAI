/* ============================================================================
   HappyVerse - Kontenjanın ve kontenjan işlemlerinin eski sistemden aktarımı (26.12.2026)
   Kaynak: HAPPYCONTRACTS.tscontract.RoomCounts, yields.Actions, yields.Items. Bu script yalnızca yordamı oluşturur,
   veri taşımaz. Tekrar çalıştırılabilir. Önce 103 ve 107 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldAllotments];              -- deneme: farkı sayar, hiçbir şey değiştirmez
              EXECUTE [contract].[ImportOldAllotments] @Apply = 1;   -- aktarır
              Tarih sınırı @FirstDate'tir (varsayılan 2026-01-01, konaklama günü). Daha erken bir tarihle yeniden
              çalıştırılırsa eksik günler de gelir.
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca değişen satır yazılır. Eski sisteme hiçbir şey yazılmaz.
              Aktarımdan sonraki deneme 0 fark gösterir (o arada eskide değişen günler dışında).
   Kapsam   : aktarılmış kontratların etkin günleri; işlemlerden bitişi @FirstDate'te ya da sonra olanlar.
   Günler   : eski Type 101 satırı bütün kontratındır (operatör 0), Type 103 satırı operatörünündür. Güncel satırlar
              önce [AllotmentStage]'e okunur, sonra otel grupları halinde yazılır. Her grup ayrı transaction'dır:
              yarıda kalan aktarım yeniden çalıştırılınca tamamlanır.
   İşlemler : numaralar korunur. Sayısı -1 olan işlem "değişmez" demektir, NULL olur. Kontratın kendi operatörüne
              girilen işlem bütün kontratındır (stop sale dışında). İşlem, günlere yeniden uygulanmaz: etkisi
              RoomCounts satırlarındadır. Saatler UTC'ye çevrilir.
   Koruma   : 'ContractEntryOpen' = 1 ya da 'BookingEntryOpen' = 1 ise çalışmaz (422); kapsamda hiç gün yoksa durur.
              Yalnızca eski numaralı kontratlara ve işlemlere dokunur.
   DİKKAT   : satılan oda sayısını (Sold) da eski sistemdekiyle değiştirir. Rezervasyonlardan hesaplanan sayı
              ([booking].[CompareAllotments] @Apply = 1, Sql\130) bu yordamdan SONRA yazılmalıdır; bu yordam yeniden
              çalıştırılırsa o da yeniden çalıştırılır.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) gözden geçirilecek kayıtlar
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldAllotments]
(
    @Apply     bit  = 0,
    @FirstDate date = '20260101'
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID     int           = 1000001;    -- kontrat ve işlem (093, 106)
    DECLARE @FirstNewItemID int           = 100000001;  -- işlemin satırları (106)
    DECLARE @BatchRows      int           = 3000000;
    DECLARE @Terminal       varchar(60)   = 'IMPORT';
    DECLARE @Zone           varchar(40)   = 'Turkey Standard Time';
    DECLARE @Clear          nvarchar(400) = (SELECT CONCAT(N'TRUNCATE TABLE ', S.[base_object_name], N';')
                                             FROM   sys.synonyms AS S
                                             WHERE  S.[object_id] = OBJECT_ID(N'[contract].[AllotmentStage]'));
    DECLARE @IsFirst        bit           = 0;
    DECLARE @BatchNo        int           = 0;
    DECLARE @LastBatch      int;
    DECLARE @Staged         bigint;
    DECLARE @Source         bigint;
    DECLARE @Inserted       bigint        = 0;
    DECLARE @Updated        bigint        = 0;
    DECLARE @Deleted        bigint        = 0;
    DECLARE @Result         int;

    DECLARE @Counts   TABLE ([Table] varchar(40) NOT NULL, [Action] varchar(10) NOT NULL, [Rows] bigint NOT NULL);
    DECLARE @Warnings TABLE ([Kind] varchar(40) NOT NULL, [ContractID] int NOT NULL, [Detail] nvarchar(300) NOT NULL);

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are entered in this system now; the import is closed.';

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'BookingEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0,
            N'Bookings are entered in this system now; the import would overwrite the sold rooms.';

    EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                        @LockOwner = 'Session', @LockTimeout = 0;
    IF @Result < 0
        EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

    BEGIN TRY
        /* ---------- Günler: ara tablo ---------- */
        SELECT C.[ContractID], C.[HotelID], C.[OperatorID]
        INTO   #Contracts
        FROM   [contract].[Contracts] AS C
        WHERE  C.[Active] = 1
        AND    C.[ContractID] < @FirstNewID;
        CREATE UNIQUE CLUSTERED INDEX [IX_Contracts] ON #Contracts ([ContractID]);

        EXECUTE sys.sp_executesql @Clear;

        -- Yinelenen günden en düşük kontenjan kalır: eski satış denetimi de satırlardan birinin yetmemesini yeterli sayar.
        INSERT INTO [contract].[AllotmentStage] WITH (TABLOCK)
               ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Allotment], [SingleUse], [Guaranteed],
                [Sold], [ReleaseDays], [MinStay], [IsStopped])
        SELECT X.[HotelID], X.[OperatorID], X.[StayDate], X.[ContractID], X.[RoomID], X.[Allotment], X.[SingleUse],
               X.[Guaranteed], X.[Sold], X.[ReleaseDays], X.[MinStay], X.[IsStopped]
        FROM  (SELECT C.[HotelID], V.[OperatorID], O.[Date] AS [StayDate], O.[ContractID], O.[RoomID],
                      ISNULL(O.[Allotment], 0) AS [Allotment], ISNULL(O.[SingleUse], 0) AS [SingleUse],
                      ISNULL(O.[Guarantied], 0) AS [Guaranteed], ISNULL(O.[SoldAllotment], 0) AS [Sold],
                      ISNULL(O.[ReleaseDay], 0) AS [ReleaseDays], ISNULL(O.[MinimumStay], 0) AS [MinStay],
                      CONVERT(bit, ISNULL(O.[StopsSale], 0)) AS [IsStopped],
                      ROW_NUMBER() OVER (PARTITION BY C.[HotelID], V.[OperatorID], O.[Date], O.[ContractID],
                                                      O.[RoomID]
                                         ORDER BY ISNULL(O.[Allotment], 0), O.[CountID] DESC) AS [No]
               FROM   #Contracts AS C
                      INNER JOIN [HAPPYCONTRACTS].[tscontract].[RoomCounts] AS O
                              ON  O.[ContractID] = C.[ContractID]
                              AND O.[Type] IN (101, 103)
                              AND O.[IsActive] = 1
                              AND O.[Status] = 1
                              AND O.[PromoID] = 0
                              AND O.[Date] >= @FirstDate
                      CROSS APPLY (SELECT IIF(O.[Type] = 101, 0, O.[OperatorID]) AS [OperatorID]) AS V) AS X
        WHERE  X.[No] = 1
        ORDER BY X.[HotelID], X.[OperatorID], X.[StayDate], X.[ContractID], X.[RoomID]
        OPTION (USE HINT ('DISALLOW_BATCH_MODE'));   -- toplu modda sıralama takılabiliyor (Sql\109)
        SET @Staged = ROWCOUNT_BIG();

        IF @Staged = 0
            EXECUTE [system].[RaiseError] 422, 0,
                N'The old system has no allotment day in scope. Nothing was imported.';

        SELECT @Source = COUNT_BIG(*)
        FROM   #Contracts AS C
               INNER JOIN [HAPPYCONTRACTS].[tscontract].[RoomCounts] AS O
                       ON  O.[ContractID] = C.[ContractID]
                       AND O.[Type] IN (101, 103)
                       AND O.[IsActive] = 1
                       AND O.[Status] = 1
                       AND O.[PromoID] = 0
                       AND O.[Date] >= @FirstDate;

        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('RoomCounts (old)', 'Read', @Source);
        IF @Source <> @Staged
            INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
            VALUES ('DayDuplicate', 0, CONCAT(@Source - @Staged, N' rows of the old system repeat a day (or changed ',
                                              N'during the import); the lowest allotment was used.'));

        /* ---------- Günler: kontratla karşılaştırma ----------
           Beklenen gün sayısı [FitContractAllotments] ile aynı kuraldandır. */
        SELECT X.[ContractID], X.[StayDate], X.[RevisionID]
        INTO   #Days
        FROM  (SELECT R.[ContractID], D.[StayDate], R.[RevisionID],
                      ROW_NUMBER() OVER (PARTITION BY R.[ContractID], D.[StayDate] ORDER BY R.[RevisionNo] DESC) AS [No]
               FROM   #Contracts AS C
                      INNER JOIN [contract].[ContractRevisions] AS R
                              ON  R.[ContractID] = C.[ContractID]
                              AND R.[Active] = 1
                              AND R.[Status] = 1
                      INNER JOIN [contract].[ContractPeriods] AS P
                              ON  P.[RevisionID] = R.[RevisionID]
                              AND P.[Active] = 1
                      CROSS APPLY (SELECT TOP (DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1)
                                          DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1, P.[DateFrom])
                                              AS [StayDate]
                                   FROM   sys.all_columns) AS D
               WHERE  D.[StayDate] >= @FirstDate) AS X
        WHERE  X.[No] = 1;

        WITH Rooms AS
        (
            SELECT D.[ContractID], K.[RoomID], COUNT_BIG(*) AS [Days]
            FROM  (SELECT Y.[ContractID], Y.[RevisionID], COUNT_BIG(*) AS [N]
                   FROM   #Days AS Y
                   GROUP BY Y.[ContractID], Y.[RevisionID]) AS N
                   INNER JOIN #Days AS D
                           ON  D.[ContractID] = N.[ContractID]
                           AND D.[RevisionID] = N.[RevisionID]
                   INNER JOIN [contract].[ContractRooms] AS K
                           ON  K.[RevisionID] = D.[RevisionID]
                           AND K.[Active] = 1
            GROUP BY D.[ContractID], K.[RoomID]
        ),
        Expected AS
        (
            SELECT R.[ContractID], R.[RoomID], 0 AS [OperatorID], R.[Days] FROM Rooms AS R
            UNION ALL
            SELECT R.[ContractID], R.[RoomID], S.[OperatorID], R.[Days]
            FROM   Rooms AS R
                   INNER JOIN [contract].[ContractRoomShares] AS S
                           ON  S.[ContractID] = R.[ContractID]
                           AND S.[RoomID] = R.[RoomID]
                           AND S.[Active] = 1
            UNION ALL
            -- Kontratın kendi operatörü (Sql\107, [AllotmentOperators]).
            SELECT R.[ContractID], R.[RoomID], C.[OperatorID], R.[Days]
            FROM   Rooms AS R
                   INNER JOIN [contract].[Contracts] AS C
                           ON C.[ContractID] = R.[ContractID]
                   INNER JOIN [common].[Operators] AS O
                           ON  O.[OperatorID] = C.[OperatorID]
                           AND O.[CategoryID] <> 21926
        ),
        Actual AS
        (
            SELECT A.[ContractID], A.[RoomID], A.[OperatorID], COUNT_BIG(*) AS [Days]
            FROM   [contract].[AllotmentStage] AS A
            GROUP BY A.[ContractID], A.[RoomID], A.[OperatorID]
        ),
        Diff AS
        (
            SELECT ISNULL(E.[ContractID], A.[ContractID]) AS [ContractID],
                   ISNULL(E.[OperatorID], A.[OperatorID]) AS [OperatorID],
                   ISNULL(A.[Days], 0) - ISNULL(E.[Days], 0) AS [Days]
            FROM   Expected AS E
                   FULL OUTER JOIN Actual AS A
                                ON  A.[ContractID] = E.[ContractID]
                                AND A.[RoomID] = E.[RoomID]
                                AND A.[OperatorID] = E.[OperatorID]
        )
        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT IIF(D.[Days] < 0, 'DaysMissing', 'DaysExtra'), D.[ContractID],
               CONCAT(SUM(ABS(D.[Days])), N' day rows in ', COUNT(*), N' room / operator pairs (',
                      COUNT(DISTINCT D.[OperatorID]), N' operators) ',
                      IIF(D.[Days] < 0, N'of the contract are not in the old allotment.',
                          N'of the old allotment are not in the contract.'))
        FROM   Diff AS D
        WHERE  D.[Days] <> 0
        GROUP BY D.[ContractID], IIF(D.[Days] < 0, 'DaysMissing', 'DaysExtra'),
                 IIF(D.[Days] < 0, N'of the contract are not in the old allotment.',
                     N'of the old allotment are not in the contract.');

        /* ---------- Günler: yazma ---------- */
        IF NOT EXISTS (SELECT 1 FROM [contract].[Allotments])
            SET @IsFirst = 1;

        IF @IsFirst = 1 AND @Apply = 1
        BEGIN
            INSERT INTO [contract].[Allotments] WITH (TABLOCK)
                   ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Allotment], [SingleUse],
                    [Guaranteed], [Sold], [ReleaseDays], [MinStay], [IsStopped])
            SELECT S.[HotelID], S.[OperatorID], S.[StayDate], S.[ContractID], S.[RoomID], S.[Allotment],
                   S.[SingleUse], S.[Guaranteed], S.[Sold], S.[ReleaseDays], S.[MinStay], S.[IsStopped]
            FROM   [contract].[AllotmentStage] AS S
            ORDER BY S.[HotelID], S.[OperatorID], S.[StayDate], S.[ContractID], S.[RoomID];
            SET @Inserted = ROWCOUNT_BIG();
        END
        ELSE IF @IsFirst = 1
            SET @Inserted = @Staged;
        ELSE
        BEGIN
            -- Değişen günler; tablolar aynı anahtarla sıralıdır.
            SELECT ISNULL(S.[HotelID], A.[HotelID]) AS [HotelID],
                   ISNULL(S.[OperatorID], A.[OperatorID]) AS [OperatorID],
                   ISNULL(S.[StayDate], A.[StayDate]) AS [StayDate],
                   ISNULL(S.[ContractID], A.[ContractID]) AS [ContractID], ISNULL(S.[RoomID], A.[RoomID]) AS [RoomID],
                   CONVERT(char(1), CASE WHEN A.[HotelID] IS NULL THEN 'I' WHEN S.[HotelID] IS NULL THEN 'D'
                                         ELSE 'U' END) AS [Change]
            INTO   #Diff
            FROM   [contract].[AllotmentStage] AS S
                   FULL OUTER JOIN (SELECT T.[HotelID], T.[OperatorID], T.[StayDate], T.[ContractID], T.[RoomID],
                                           T.[Allotment], T.[SingleUse], T.[Guaranteed], T.[Sold], T.[ReleaseDays],
                                           T.[MinStay], T.[IsStopped]
                                    FROM   [contract].[Allotments] AS T
                                    WHERE  T.[ContractID] < @FirstNewID
                                    AND    T.[StayDate] >= @FirstDate) AS A
                                ON  A.[HotelID] = S.[HotelID]
                                AND A.[OperatorID] = S.[OperatorID]
                                AND A.[StayDate] = S.[StayDate]
                                AND A.[ContractID] = S.[ContractID]
                                AND A.[RoomID] = S.[RoomID]
            WHERE  A.[HotelID] IS NULL
            OR     S.[HotelID] IS NULL
            OR     A.[Allotment] <> S.[Allotment]
            OR     A.[SingleUse] <> S.[SingleUse]
            OR     A.[Guaranteed] <> S.[Guaranteed]
            OR     A.[Sold] <> S.[Sold]
            OR     A.[ReleaseDays] <> S.[ReleaseDays]
            OR     A.[MinStay] <> S.[MinStay]
            OR     A.[IsStopped] <> S.[IsStopped];

            CREATE UNIQUE CLUSTERED INDEX [IX_Diff] ON #Diff
                ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID]);

            SELECT @Inserted = SUM(IIF(D.[Change] = 'I', CONVERT(bigint, 1), 0)),
                   @Updated  = SUM(IIF(D.[Change] = 'U', CONVERT(bigint, 1), 0)),
                   @Deleted  = SUM(IIF(D.[Change] = 'D', CONVERT(bigint, 1), 0))
            FROM   #Diff AS D;

            -- Otel grupları: her biri yaklaşık @BatchRows satır.
            SELECT H.[HotelID],
                   CONVERT(int, (SUM(H.[Rows]) OVER (ORDER BY H.[HotelID] ROWS UNBOUNDED PRECEDING) - H.[Rows])
                                / @BatchRows) + 1 AS [BatchNo]
            INTO   #Batches
            FROM  (SELECT D.[HotelID], COUNT_BIG(*) AS [Rows] FROM #Diff AS D GROUP BY D.[HotelID]) AS H;

            SELECT @LastBatch = IIF(@Apply = 1, ISNULL(MAX(B.[BatchNo]), 0), 0) FROM #Batches AS B;

            WHILE @BatchNo < @LastBatch
            BEGIN
                SET @BatchNo += 1;

                BEGIN TRANSACTION;

                DELETE A
                FROM   #Batches AS B
                       INNER JOIN #Diff AS D
                               ON  D.[HotelID] = B.[HotelID]
                               AND D.[Change] = 'D'
                       INNER JOIN [contract].[Allotments] AS A
                               ON  A.[HotelID] = D.[HotelID]
                               AND A.[OperatorID] = D.[OperatorID]
                               AND A.[StayDate] = D.[StayDate]
                               AND A.[ContractID] = D.[ContractID]
                               AND A.[RoomID] = D.[RoomID]
                WHERE  B.[BatchNo] = @BatchNo;

                UPDATE A
                SET    [Allotment] = S.[Allotment], [SingleUse] = S.[SingleUse], [Guaranteed] = S.[Guaranteed],
                       [Sold] = S.[Sold], [ReleaseDays] = S.[ReleaseDays], [MinStay] = S.[MinStay],
                       [IsStopped] = S.[IsStopped]
                FROM   #Batches AS B
                       INNER JOIN #Diff AS D
                               ON  D.[HotelID] = B.[HotelID]
                               AND D.[Change] = 'U'
                       INNER JOIN [contract].[AllotmentStage] AS S
                               ON  S.[HotelID] = D.[HotelID]
                               AND S.[OperatorID] = D.[OperatorID]
                               AND S.[StayDate] = D.[StayDate]
                               AND S.[ContractID] = D.[ContractID]
                               AND S.[RoomID] = D.[RoomID]
                       INNER JOIN [contract].[Allotments] AS A
                               ON  A.[HotelID] = D.[HotelID]
                               AND A.[OperatorID] = D.[OperatorID]
                               AND A.[StayDate] = D.[StayDate]
                               AND A.[ContractID] = D.[ContractID]
                               AND A.[RoomID] = D.[RoomID]
                WHERE  B.[BatchNo] = @BatchNo;

                INSERT INTO [contract].[Allotments]
                       ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID], [Allotment], [SingleUse],
                        [Guaranteed], [Sold], [ReleaseDays], [MinStay], [IsStopped])
                SELECT S.[HotelID], S.[OperatorID], S.[StayDate], S.[ContractID], S.[RoomID], S.[Allotment],
                       S.[SingleUse], S.[Guaranteed], S.[Sold], S.[ReleaseDays], S.[MinStay], S.[IsStopped]
                FROM   #Batches AS B
                       INNER JOIN #Diff AS D
                               ON  D.[HotelID] = B.[HotelID]
                               AND D.[Change] = 'I'
                       INNER JOIN [contract].[AllotmentStage] AS S
                               ON  S.[HotelID] = D.[HotelID]
                               AND S.[OperatorID] = D.[OperatorID]
                               AND S.[StayDate] = D.[StayDate]
                               AND S.[ContractID] = D.[ContractID]
                               AND S.[RoomID] = D.[RoomID]
                WHERE  B.[BatchNo] = @BatchNo;

                COMMIT TRANSACTION;
            END;
        END;

        INSERT INTO @Counts ([Table], [Action], [Rows])
        VALUES ('Allotments', 'Inserted', ISNULL(@Inserted, 0)), ('Allotments', 'Updated', ISNULL(@Updated, 0)),
               ('Allotments', 'Deleted', ISNULL(@Deleted, 0));

        EXECUTE sys.sp_executesql @Clear;

        /* ---------- İşlemler ---------- */
        SELECT I.[ItemsID] AS [ItemID], I.[ActionsID] AS [ActionID], I.[ContractID], I.[RoomID],
               IIF(A.[ActionID] <> 14214 AND I.[OperatorID] = C.[OperatorID], 0, I.[OperatorID]) AS [OperatorID],
               IIF(T.[HasQuantity] = 1 AND I.[Count] >= 0, I.[Count], NULL) AS [Quantity],
               IIF(T.[HasQuantity] = 1 AND I.[Single] >= 0, I.[Single], NULL) AS [SingleUse],
               IIF(T.[HasQuantity] = 1 AND I.[Guaranty] >= 0, I.[Guaranty], NULL) AS [Guaranteed],
               CONVERT(tinyint, IIF(I.[Confirmed] IN (0, 1, 3), I.[Confirmed], 0)) AS [Confirmation],
               IIF(I.[Confirmed] IN (1, 3) AND I.[ConfirmedTime] >= '20000101',
                   CONVERT(datetime2(0), I.[ConfirmedTime] AT TIME ZONE @Zone AT TIME ZONE 'UTC'), NULL)
                   AS [ConfirmedAt],
               CONVERT(nvarchar(400), IIF(N.[ItemNotes] = N.[ActionNotes], N'', N.[ItemNotes]))
                   COLLATE DATABASE_DEFAULT AS [Reply],
               I.[UserID] AS [CreatedBy], I.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), I.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt],
               C.[HotelID], IIF(I.[DateFrom] <> A.[DateFrom] OR I.[DateTo] <> A.[DateTo], 1, 0) AS [OtherDates],
               IIF(C.[HotelID] <> A.[HotelID], 1, 0) AS [OtherHotel],
               ROW_NUMBER() OVER (PARTITION BY I.[ActionsID], I.[ContractID], I.[RoomID],
                                               IIF(A.[ActionID] <> 14214 AND I.[OperatorID] = C.[OperatorID], 0,
                                                   I.[OperatorID])
                                  ORDER BY I.[ItemsID] DESC) AS [No]
        INTO   #Items
        FROM   [HAPPYCONTRACTS].[yields].[Actions] AS A
               INNER JOIN (SELECT X.[TypeID], MAX(X.[HasQuantity]) AS [HasQuantity]
                           FROM   [contract].[AllotmentTypes]() AS X
                           GROUP BY X.[TypeID]) AS T
                       ON T.[TypeID] = A.[ActionID]
               INNER JOIN [HAPPYCONTRACTS].[yields].[Items] AS I
                       ON  I.[ActionsID] = A.[ActionsID]
                       AND I.[IsActive] = 1
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = I.[ContractID]
               CROSS APPLY (SELECT ISNULL(IIF(ISJSON(I.[Remarks]) = 1, JSON_VALUE(I.[Remarks], '$.Notes'), I.[Remarks]),
                                          N'') AS [ItemNotes],
                                   ISNULL(IIF(ISJSON(A.[Remarks]) = 1, JSON_VALUE(A.[Remarks], '$.Notes'), A.[Remarks]),
                                          N'') AS [ActionNotes]) AS N
        WHERE  A.[IsActive] = 1
        AND    A.[DateTo] >= @FirstDate
        AND    A.[DateFrom] <= A.[DateTo]
        AND    A.[ActionsID] < @FirstNewID
        AND    I.[ItemsID] < @FirstNewItemID;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'ActionItemRepeated', S.[ContractID],
               CONCAT(COUNT(*), N' action rows repeat the same room and operator; the newest one was used.')
        FROM   #Items AS S
        WHERE  S.[No] > 1
        GROUP BY S.[ContractID]
        UNION ALL
        SELECT 'ActionItemDates', S.[ContractID],
               CONCAT(COUNT(*), N' action rows have other dates than their action, e.g. row ', MIN(S.[ItemID]),
                      N'; the dates of the action are shown.')
        FROM   #Items AS S
        WHERE  S.[No] = 1 AND S.[OtherDates] = 1
        GROUP BY S.[ContractID]
        UNION ALL
        SELECT 'ActionItemHotel', S.[ContractID],
               CONCAT(COUNT(*), N' action rows belong to an action of another hotel, e.g. action ', MIN(S.[ActionID]),
                      N'.')
        FROM   #Items AS S
        WHERE  S.[No] = 1 AND S.[OtherHotel] = 1
        GROUP BY S.[ContractID];

        DELETE FROM #Items WHERE [No] > 1;
        CREATE UNIQUE CLUSTERED INDEX [IX_Items] ON #Items ([ItemID]);
        CREATE INDEX [IX_Items_Action] ON #Items ([ActionID]) INCLUDE ([HotelID]);

        -- İşlemin bütün satırları başka tek bir otelinse işlem o otelin sayılır.
        SELECT A.[ActionsID] AS [ActionID], IIF(I.[First] = I.[Last], I.[First], A.[HotelID]) AS [HotelID],
               A.[ActionID] AS [TypeID], A.[DateFrom], A.[DateTo],
               IIF(T.[HasQuantity] = 1 AND A.[Count] >= 0, A.[Count], NULL) AS [Quantity], A.[ActionDate], A.[StatusID],
               IIF(A.[Sent] = 1 AND A.[SentTime] >= '20000101',
                   CONVERT(datetime2(0), A.[SentTime] AT TIME ZONE @Zone AT TIME ZONE 'UTC'), NULL) AS [SentAt],
               CONVERT(nvarchar(400), ISNULL(IIF(ISJSON(A.[Remarks]) = 1, JSON_VALUE(A.[Remarks], '$.Notes'),
                                                 A.[Remarks]), N'')) COLLATE DATABASE_DEFAULT AS [Notes],
               A.[UserID] AS [CreatedBy], A.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), A.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt]
        INTO   #Actions
        FROM  (SELECT X.[ActionID], MIN(X.[HotelID]) AS [First], MAX(X.[HotelID]) AS [Last]
               FROM   #Items AS X
               GROUP BY X.[ActionID]) AS I
               INNER JOIN [HAPPYCONTRACTS].[yields].[Actions] AS A
                       ON A.[ActionsID] = I.[ActionID]
               INNER JOIN (SELECT X.[TypeID], MAX(X.[HasQuantity]) AS [HasQuantity]
                           FROM   [contract].[AllotmentTypes]() AS X
                           GROUP BY X.[TypeID]) AS T
                       ON T.[TypeID] = A.[ActionID];
        CREATE UNIQUE CLUSTERED INDEX [IX_Actions] ON #Actions ([ActionID]);

        -- Fark: önce sayılır, @Apply = 1 ise aynı satırlar yazılır.
        SELECT ISNULL(S.[ActionID], T.[AllotmentActionID]) AS [ActionID],
               CONVERT(char(1), CASE WHEN T.[AllotmentActionID] IS NULL THEN 'I' WHEN S.[ActionID] IS NULL THEN 'D'
                                     ELSE 'U' END) AS [Change]
        INTO   #ActionDiff
        FROM   #Actions AS S
               FULL OUTER JOIN (SELECT X.*
                                FROM   [contract].[AllotmentActions] AS X
                                WHERE  X.[AllotmentActionID] < @FirstNewID
                                AND    X.[DateTo] >= @FirstDate) AS T
                            ON T.[AllotmentActionID] = S.[ActionID]
        WHERE  T.[AllotmentActionID] IS NULL
        OR     (S.[ActionID] IS NULL AND T.[Active] = 1)
        OR     (S.[ActionID] IS NOT NULL
                AND NOT EXISTS (SELECT T.[HotelID], T.[TypeID], T.[DateFrom], T.[DateTo], T.[Quantity], T.[ActionDate],
                                       T.[StatusID], T.[SentAt], T.[Notes], T.[CreatedBy], T.[CreatedTerminal],
                                       T.[CreatedAt], T.[Active]
                                INTERSECT
                                SELECT S.[HotelID], S.[TypeID], S.[DateFrom], S.[DateTo], S.[Quantity], S.[ActionDate],
                                       S.[StatusID], S.[SentAt], S.[Notes], S.[CreatedBy], S.[CreatedTerminal],
                                       S.[CreatedAt], 1));

        SELECT ISNULL(S.[ItemID], T.[AllotmentActionItemID]) AS [ItemID],
               CONVERT(char(1), CASE WHEN T.[AllotmentActionItemID] IS NULL THEN 'I' WHEN S.[ItemID] IS NULL THEN 'D'
                                     ELSE 'U' END) AS [Change]
        INTO   #ItemDiff
        FROM   #Items AS S
               FULL OUTER JOIN (SELECT X.*
                                FROM   [contract].[AllotmentActionItems] AS X
                                       INNER JOIN [contract].[AllotmentActions] AS Y
                                               ON  Y.[AllotmentActionID] = X.[AllotmentActionID]
                                               AND Y.[DateTo] >= @FirstDate
                                WHERE  X.[AllotmentActionItemID] < @FirstNewItemID) AS T
                            ON T.[AllotmentActionItemID] = S.[ItemID]
        WHERE  T.[AllotmentActionItemID] IS NULL
        OR     (S.[ItemID] IS NULL AND T.[Active] = 1)
        OR     (S.[ItemID] IS NOT NULL
                AND NOT EXISTS (SELECT T.[AllotmentActionID], T.[ContractID], T.[RoomID], T.[OperatorID], T.[Quantity],
                                       T.[SingleUse], T.[Guaranteed], T.[Confirmation], T.[ConfirmedAt], T.[Reply],
                                       T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[Active]
                                INTERSECT
                                SELECT S.[ActionID], S.[ContractID], S.[RoomID], S.[OperatorID], S.[Quantity],
                                       S.[SingleUse], S.[Guaranteed], S.[Confirmation], S.[ConfirmedAt], S.[Reply],
                                       S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], 1));

        INSERT INTO @Counts ([Table], [Action], [Rows])
        SELECT 'AllotmentActions', V.[Action], (SELECT COUNT_BIG(*) FROM #ActionDiff AS D WHERE D.[Change] = V.[Change])
        FROM  (VALUES ('I', 'Inserted'), ('U', 'Updated'), ('D', 'Deleted')) AS V ([Change], [Action])
        UNION ALL
        SELECT 'AllotmentActionItems', V.[Action],
               (SELECT COUNT_BIG(*) FROM #ItemDiff AS D WHERE D.[Change] = V.[Change])
        FROM  (VALUES ('I', 'Inserted'), ('U', 'Updated'), ('D', 'Deleted')) AS V ([Change], [Action]);

        IF @Apply = 1
        BEGIN
            BEGIN TRANSACTION;

            -- Önce kalkan satırlar: tekil index yeni satıra yer açar.
            UPDATE T
            SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[AllotmentActionItems] AS T
                   INNER JOIN #ItemDiff AS D
                           ON  D.[ItemID] = T.[AllotmentActionItemID]
                           AND D.[Change] = 'D';

            UPDATE T
            SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[AllotmentActions] AS T
                   INNER JOIN #ActionDiff AS D
                           ON  D.[ActionID] = T.[AllotmentActionID]
                           AND D.[Change] = 'D';

            UPDATE T
            SET    [HotelID] = S.[HotelID], [TypeID] = S.[TypeID], [DateFrom] = S.[DateFrom], [DateTo] = S.[DateTo],
                   [Quantity] = S.[Quantity], [ActionDate] = S.[ActionDate], [StatusID] = S.[StatusID],
                   [SentAt] = S.[SentAt], [Notes] = S.[Notes], [CreatedBy] = S.[CreatedBy],
                   [CreatedTerminal] = S.[CreatedTerminal], [CreatedAt] = S.[CreatedAt], [Active] = 1,
                   [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[AllotmentActions] AS T
                   INNER JOIN #ActionDiff AS D
                           ON  D.[ActionID] = T.[AllotmentActionID]
                           AND D.[Change] = 'U'
                   INNER JOIN #Actions AS S
                           ON S.[ActionID] = D.[ActionID];

            INSERT INTO [contract].[AllotmentActions]
                   ([AllotmentActionID], [HotelID], [TypeID], [DateFrom], [DateTo], [Quantity], [ActionDate],
                    [StatusID], [SentAt], [Notes], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
            SELECT S.[ActionID], S.[HotelID], S.[TypeID], S.[DateFrom], S.[DateTo], S.[Quantity], S.[ActionDate],
                   S.[StatusID], S.[SentAt], S.[Notes], S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], @Terminal
            FROM   #Actions AS S
                   INNER JOIN #ActionDiff AS D
                           ON  D.[ActionID] = S.[ActionID]
                           AND D.[Change] = 'I';

            UPDATE T
            SET    [AllotmentActionID] = S.[ActionID], [ContractID] = S.[ContractID], [RoomID] = S.[RoomID],
                   [OperatorID] = S.[OperatorID], [Quantity] = S.[Quantity], [SingleUse] = S.[SingleUse],
                   [Guaranteed] = S.[Guaranteed], [Confirmation] = S.[Confirmation],
                   [ConfirmedAt] = S.[ConfirmedAt], [Reply] = S.[Reply], [CreatedBy] = S.[CreatedBy],
                   [CreatedTerminal] = S.[CreatedTerminal], [CreatedAt] = S.[CreatedAt], [Active] = 1,
                   [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[AllotmentActionItems] AS T
                   INNER JOIN #ItemDiff AS D
                           ON  D.[ItemID] = T.[AllotmentActionItemID]
                           AND D.[Change] = 'U'
                   INNER JOIN #Items AS S
                           ON S.[ItemID] = D.[ItemID];

            INSERT INTO [contract].[AllotmentActionItems]
                   ([AllotmentActionItemID], [AllotmentActionID], [ContractID], [RoomID], [OperatorID], [Quantity],
                    [SingleUse], [Guaranteed], [Confirmation], [ConfirmedAt], [Reply], [CreatedBy], [CreatedTerminal],
                    [CreatedAt], [UpdatedTerminal])
            SELECT S.[ItemID], S.[ActionID], S.[ContractID], S.[RoomID], S.[OperatorID], S.[Quantity], S.[SingleUse],
                   S.[Guaranteed], S.[Confirmation], S.[ConfirmedAt], S.[Reply], S.[CreatedBy], S.[CreatedTerminal],
                   S.[CreatedAt], @Terminal
            FROM   #Items AS S
                   INNER JOIN #ItemDiff AS D
                           ON  D.[ItemID] = S.[ItemID]
                           AND D.[Change] = 'I';

            COMMIT TRANSACTION;
        END;

        EXECUTE sys.sp_releaseapplock @Resource = N'contract.import', @LockOwner = 'Session';

        SELECT IIF(@Apply = 1, 'Applied', 'Trial') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT W.[Kind], W.[ContractID], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[ContractID], W.[Detail];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF APPLOCK_MODE('public', N'contract.import', 'Session') <> 'NoLock'
            EXECUTE sys.sp_releaseapplock @Resource = N'contract.import', @LockOwner = 'Session';
        THROW;
    END CATCH
END
GO
