/* ============================================================================
   HappyVerse - Kontrat dönemleri ve odalarının eski sistemden aktarımı (HAPPYCONTRACTS.tscontract; 25.12.2026)
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 096 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldContracts] @Apply = 1;       -- önce kontratlar (094)
              EXECUTE [contract].[ImportOldContractRooms];              -- deneme: her şeyi yapar, sonunda geri alır
              EXECUTE [contract].[ImportOldContractRooms] @Apply = 1;   -- aktarır
   Yön      : tek yön, istendiği kadar yinelenir. Yalnızca değişen satır yazılır; eskide kalkan dönem, oda,
              kombinasyon ve operatör payı burada da Active = 9 olur. Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : bu sisteme aktarılmış kontrat ve revizyonlar. Odalardan yalnızca kontratta açık olanlar (Rooms.Status 1),
              kombinasyonlardan geçerli olanlar (Level 1), operatör paylarından paylaşımdaki operatörlerinki.
   Koruma   : 'ContractEntryOpen' = 1 ise çalışmaz (422); kapsamda hiç dönem ya da oda yoksa durur. Yalnızca eski
              numaralı kayıtlara dokunur.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) aktarılmayan kayıtlar, nedeniyle
              3) gözden geçirilecek kayıtlar (aktarılmıştır); [ContractID] 0 olan satırlar sayım özetidir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Eski fiyat formülü. Eski hesap (tspBaseValues) işaretsiz sayının yalnızca ilk rakamını ekler ('97' = +9);
   burada aynı sonucu veren formül yazılır. Hesabın tanımadığı metin ('SAP', '+') boş sayılır. */
CREATE OR ALTER FUNCTION [contract].[OldFormula]
(
    @Formula varchar(30)
)
RETURNS TABLE
AS
RETURN
    SELECT CASE
               WHEN F.[IsValid] = 1 THEN F.[Clean]
               WHEN F.[Clean] LIKE '[1-9]%' AND F.[Clean] NOT LIKE '%[^0-9.]%' THEN '+' + LEFT(F.[Clean], 1)
               ELSE ''
           END AS [Formula],
           F.[Clean] AS [Text]
    FROM   [contract].[FormulaParts](@Formula) AS F;
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldContractRooms]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID    int         = 1000001;    -- dönem ve oda (096, sequence'ler)
    DECLARE @FirstNewBigID int         = 10000001;   -- kombinasyon ve operatör payı
    DECLARE @Terminal      varchar(60) = 'IMPORT';
    DECLARE @Result        int;

    DECLARE @Counts   TABLE ([Table] varchar(40) NOT NULL, [Action] varchar(10) NOT NULL, [Rows] int NOT NULL);
    DECLARE @Skipped  TABLE ([Kind] varchar(20) NOT NULL, [OldID] int NOT NULL, [RevisionID] int NOT NULL,
                             [Reason] varchar(40) NOT NULL, [Detail] nvarchar(200) NOT NULL);
    DECLARE @Warnings TABLE ([Kind] varchar(40) NOT NULL, [ContractID] int NOT NULL, [Detail] nvarchar(300) NOT NULL);

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are entered in this system now; the import is closed.';

    BEGIN TRY
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        SELECT R.[RevisionID], R.[ContractID], R.[RevisionNo], R.[DateFrom], R.[DateTo], C.[HotelID], C.[OperatorID],
               C.[ChildrenID], C.[DurationID]
        INTO   #Revisions
        FROM   [contract].[Contracts] AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[Active] = 1
        WHERE  C.[Active] = 1
        AND    C.[ContractID] < @FirstNewID
        AND    R.[RevisionID] < @FirstNewID;

        CREATE UNIQUE CLUSTERED INDEX [IX_Revisions] ON #Revisions ([RevisionID]);

        /* ---------- Dönemler ---------- */
        SELECT O.[PeriodID], O.[ContractID] AS [RevisionID],
               IIF(O.[Period] <> O.[Shared] AND O.[MainID] <> O.[PeriodID], O.[MainID], NULL) AS [MainPeriodID],
               O.[DateFrom], O.[DateTo], CONVERT(smallint, O.[MinimumStay]) AS [MinStay],
               CONVERT(smallint, O.[ReleaseDay]) AS [ReleaseDays], O.[ChangeID],
               CONVERT(varchar(40), CASE
                   WHEN O.[PeriodID] >= @FirstNewID THEN 'NumberTooBig'
                   WHEN O.[DateFrom] > O.[DateTo]   THEN 'DatesReversed'
                   WHEN O.[ChangeID] NOT IN (14312, 14313, 14314) THEN 'OptionUnknown'
               END) AS [Reason]
        INTO   #Periods
        FROM   [HAPPYCONTRACTS].[tscontract].[Periods] AS O
               INNER JOIN #Revisions AS R
                       ON R.[RevisionID] = O.[ContractID]
        WHERE  O.[IsActive] = 1
        AND    O.[Status] = 1
        AND    O.[Type] = 101
        AND    O.[PromoID] = 0;

        CREATE UNIQUE CLUSTERED INDEX [IX_Periods] ON #Periods ([PeriodID]);

        IF NOT EXISTS (SELECT 1 FROM #Periods AS S WHERE S.[Reason] IS NULL)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The old system has no contract period in scope. Nothing was imported.';

        -- Aynı gün başlayan iki dönemden kendi fiyatı olan, sonra uzun olan kalır.
        UPDATE S
        SET    [Reason] = 'PeriodRepeated'
        FROM   #Periods AS S
        WHERE  S.[Reason] IS NULL
        AND    EXISTS (SELECT 1
                       FROM   #Periods AS X
                       WHERE  X.[RevisionID] = S.[RevisionID]
                       AND    X.[DateFrom] = S.[DateFrom]
                       AND    X.[PeriodID] <> S.[PeriodID]
                       AND    X.[Reason] IS NULL
                       AND    (IIF(X.[MainPeriodID] IS NULL, 0, 1) < IIF(S.[MainPeriodID] IS NULL, 0, 1)
                               OR (IIF(X.[MainPeriodID] IS NULL, 0, 1) = IIF(S.[MainPeriodID] IS NULL, 0, 1)
                                   AND (X.[DateTo] > S.[DateTo]
                                        OR (X.[DateTo] = S.[DateTo] AND X.[PeriodID] < S.[PeriodID])))));

        -- Fiyatı alınan dönem aktarılmıyorsa ya da kendi fiyatı yoksa dönem kendi fiyatıyla kalır.
        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'PeriodMainMissing', R.[ContractID],
               CONCAT(N'Period ', S.[PeriodID], N' used the prices of period ', S.[MainPeriodID],
                      N', which is not imported; it now has its own prices.')
        FROM   #Periods AS S
               INNER JOIN #Revisions AS R
                       ON R.[RevisionID] = S.[RevisionID]
        WHERE  S.[Reason] IS NULL
        AND    S.[MainPeriodID] IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM #Periods AS M
                           WHERE M.[PeriodID] = S.[MainPeriodID] AND M.[RevisionID] = S.[RevisionID]
                           AND   M.[Reason] IS NULL AND M.[MainPeriodID] IS NULL);

        UPDATE S
        SET    [MainPeriodID] = NULL
        FROM   #Periods AS S
        WHERE  S.[MainPeriodID] IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM #Periods AS M
                           WHERE M.[PeriodID] = S.[MainPeriodID] AND M.[RevisionID] = S.[RevisionID]
                           AND   M.[Reason] IS NULL AND M.[MainPeriodID] IS NULL);

        INSERT INTO @Skipped ([Kind], [OldID], [RevisionID], [Reason], [Detail])
        SELECT 'Period', S.[PeriodID], S.[RevisionID], S.[Reason],
               CONCAT(CONVERT(char(10), S.[DateFrom], 23), N' - ', CONVERT(char(10), S.[DateTo], 23))
        FROM   #Periods AS S
        WHERE  S.[Reason] IS NOT NULL;

        /* ---------- Odalar ---------- */
        SELECT O.[RoomsID] AS [ContractRoomID], O.[ContractID] AS [RevisionID], O.[RoomID], O.[Order],
               ISNULL(NULLIF(LTRIM(RTRIM(O.[ContractCode])), ''), ISNULL(K.[AlterCode], '')) COLLATE DATABASE_DEFAULT
                   AS [ContractCode],
               LTRIM(RTRIM(ISNULL(O.[BaseCode], ''))) COLLATE DATABASE_DEFAULT AS [BaseCode],
               CONVERT(int, NULL) AS [BaseRoomID],
               CONVERT(varchar(20), B.[Formula]) COLLATE DATABASE_DEFAULT AS [BaseFormula],
               B.[Text] COLLATE DATABASE_DEFAULT AS [OldFormula],
               NULLIF(NULLIF(O.[SellingID], 0), O.[RoomID]) AS [SellingRoomID], O.[Allotment],
               O.[Guarantied] AS [Guaranteed], O.[SingleUse], O.[StandartBed] AS [StandardBeds], O.[AdultMin],
               O.[AdultMax], IIF(O.[ChildMin] > O.[ChildMax], O.[ChildMax], O.[ChildMin]) AS [ChildMin], O.[ChildMax],
               IIF(O.[InfantMin] > O.[InfantMax], O.[InfantMax], O.[InfantMin]) AS [InfantMin], O.[InfantMax],
               CONVERT(tinyint, IIF(O.[TotalBed] > 0, O.[TotalBed], O.[AdultMax] + O.[ChildMax])) AS [MaxPax],
               O.[BedRooms], CONVERT(tinyint, IIF(O.[InfantSts] > 0, 1, 0)) AS [ExtraInfant],
               CONVERT(numeric(6, 2), ISNULL(O.[InfantAge], 0)) AS [InfantAge],
               CONVERT(varchar(4000), CONCAT('{"childAges":', ISNULL(JSON_QUERY(J.[Json], '$.childAges'), '[]'),
                                             ',"Adults":', ISNULL(JSON_QUERY(J.[Json], '$.Adults'), '[]'), '}'))
                   COLLATE DATABASE_DEFAULT AS [Details],
               ISNULL(K.[AlterCode], '') COLLATE DATABASE_DEFAULT AS [CardCode],
               R.[ContractID], IIF(K.[Active] = 1, 1, 0) AS [CardActive],
               IIF(O.[PricingID] <> 13950 OR O.[DurationID] <> R.[DurationID] OR O.[ChildrenID] <> R.[ChildrenID],
                   1, 0) AS [TypesDiffer],
               CONVERT(varchar(40), CASE
                   WHEN O.[RoomsID] >= @FirstNewID THEN 'NumberTooBig'
                   WHEN K.[RoomID] IS NULL         THEN 'RoomMissing'
                   WHEN K.[HotelID] <> R.[HotelID] THEN 'RoomOfAnotherHotel'
                   WHEN O.[AdultMax] = 0           THEN 'CapacityMissing'
                   WHEN O.[AdultMin] > O.[AdultMax] OR O.[Allotment] < 0 OR O.[Guarantied] < 0 OR O.[SingleUse] < 0
                        OR O.[InfantAge] NOT BETWEEN 0 AND 18 THEN 'ValueOutOfRange'
                   WHEN ROW_NUMBER() OVER (PARTITION BY O.[ContractID], O.[RoomID] ORDER BY O.[RoomsID] DESC) > 1
                       THEN 'RoomRepeated'
               END) AS [Reason]
        INTO   #Rooms
        FROM   [HAPPYCONTRACTS].[tscontract].[Rooms] AS O
               INNER JOIN #Revisions AS R
                       ON R.[RevisionID] = O.[ContractID]
               LEFT JOIN [common].[Rooms] AS K
                      ON K.[RoomID] = O.[RoomID]
               CROSS APPLY (SELECT IIF(ISJSON(O.[Details]) = 1, O.[Details], '{}') AS [Json]) AS J
               CROSS APPLY [contract].[OldFormula](O.[BaseValues]) AS B
        WHERE  O.[IsActive] = 1
        AND    O.[Status] = 1
        AND    O.[PromoID] = 0;

        CREATE UNIQUE CLUSTERED INDEX [IX_Rooms] ON #Rooms ([ContractRoomID]);
        CREATE INDEX [IX_Rooms_Revision] ON #Rooms ([RevisionID], [RoomID]) INCLUDE ([ContractCode], [Order], [Reason]);

        IF NOT EXISTS (SELECT 1 FROM #Rooms AS S WHERE S.[Reason] IS NULL)
            EXECUTE [system].[RaiseError] 422, 0,
                N'The old system has no contract room in scope. Nothing was imported.';

        INSERT INTO @Skipped ([Kind], [OldID], [RevisionID], [Reason], [Detail])
        SELECT 'Room', S.[ContractRoomID], S.[RevisionID], S.[Reason],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N')')
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NOT NULL;

        -- Eskide fiyatın türediği oda koduyla yazılıdır: aynı revizyonda o kodu taşıyan oda;
        -- yoksa oda kartında o kodu taşıyan oda (kontratta odaya başka kod verilmiş, baz kodu karttaki gibi kalmıştır).
        UPDATE S
        SET    [BaseRoomID]    = NULLIF(B.[RoomID], S.[RoomID]),
               [SellingRoomID] = (SELECT X.[RoomID] FROM #Rooms AS X
                                  WHERE X.[RevisionID] = S.[RevisionID] AND X.[RoomID] = S.[SellingRoomID]
                                  AND   X.[Reason] IS NULL)
        FROM   #Rooms AS S
               OUTER APPLY (SELECT TOP (1) X.[RoomID]
                            FROM   #Rooms AS X
                            WHERE  X.[RevisionID] = S.[RevisionID]
                            AND    S.[BaseCode] IN (X.[ContractCode], X.[CardCode])
                            AND    S.[BaseCode] <> ''
                            AND    X.[Reason] IS NULL
                            ORDER BY IIF(X.[ContractCode] = S.[BaseCode], 0, 1),
                                     IIF(X.[ContractRoomID] = S.[ContractRoomID], 0, 1), X.[Order],
                                     X.[ContractRoomID]) AS B
        WHERE  S.[Reason] IS NULL;

        /* ---------- Kişi kombinasyonları ---------- */
        SELECT O.[ContractPaxID], S.[ContractRoomID], O.[PaxOrder], O.[Adult], O.[Child],
               O.[Child1From], O.[Child1To], O.[Child1Disc], O.[Child2From], O.[Child2To], O.[Child2Disc],
               O.[Child3From], O.[Child3To], O.[Child3Disc], O.[Child4From], O.[Child4To], O.[Child4Disc],
               O.[Child5From], O.[Child5To], O.[Child5Disc],
               CONVERT(numeric(8, 3), O.[AdultMultiply]) AS [AdultMultiply],
               CONVERT(numeric(7, 3), O.[ChildMultiply]) AS [ChildMultiply],
               CONVERT(tinyint, IIF(O.[Status] = 0, 0, 1)) AS [IsOpen],
               CONVERT(tinyint, IIF(O.[Category] = 0, 0, 1)) AS [IsVisible],
               CONVERT(varchar(40), CASE
                   WHEN O.[ContractPaxID] >= @FirstNewBigID THEN 'NumberTooBig'
                   WHEN O.[Adult] < 0 OR O.[Child] NOT BETWEEN 0 AND 5 OR O.[Adult] + O.[Child] < 1 THEN 'PaxEmpty'
                   WHEN ROW_NUMBER() OVER (PARTITION BY S.[ContractRoomID], O.[PaxOrder]
                                           ORDER BY O.[ContractPaxID] DESC) > 1 THEN 'PaxOrderRepeated'
               END) AS [Reason]
        INTO   #Paxes
        FROM   [HAPPYCONTRACTS].[tscontract].[RoomPaxes] AS O
               INNER JOIN #Rooms AS S
                       ON  S.[RevisionID] = O.[ContractID]
                       AND S.[RoomID] = O.[RoomID]
                       AND S.[Reason] IS NULL
        WHERE  O.[IsActive] = 1
        AND    O.[Type] = 101
        AND    O.[Level] = 1
        AND    O.[PromoID] = 0;

        CREATE UNIQUE CLUSTERED INDEX [IX_Paxes] ON #Paxes ([ContractPaxID]);

        INSERT INTO @Skipped ([Kind], [OldID], [RevisionID], [Reason], [Detail])
        SELECT 'Pax', S.[ContractPaxID], R.[RevisionID], S.[Reason],
               CONCAT(N'Room ', R.[RoomID], N' (', R.[ContractCode], N'), ', S.[Adult], N'+', S.[Child])
        FROM   #Paxes AS S
               INNER JOIN #Rooms AS R
                       ON R.[ContractRoomID] = S.[ContractRoomID]
        WHERE  S.[Reason] IS NOT NULL;

        /* ---------- Operatör payları ----------
           Eskide yalnızca ana kontrattadır. Kontratın kendi operatörü yazılmaz: kontenjanı odadadır. */
        WITH ContractRooms AS
        (
            SELECT S.[ContractID], S.[RoomID], S.[ContractCode],
                   ROW_NUMBER() OVER (PARTITION BY S.[ContractID], S.[RoomID] ORDER BY R.[RevisionNo]) AS [No]
            FROM   #Rooms AS S
                   INNER JOIN #Revisions AS R
                           ON R.[RevisionID] = S.[RevisionID]
            WHERE  S.[Reason] IS NULL
        )
        SELECT O.[RoomShareID], O.[ContractID], O.[RoomID], O.[OperatorID],
               NULLIF(NULLIF(LTRIM(RTRIM(O.[RoomCode])) COLLATE DATABASE_DEFAULT, ''), S.[ContractCode]) AS [RoomCode],
               CONVERT(tinyint, IIF(O.[Status] = 1 AND O.[Sharing] = 1, 1, 0)) AS [IsOpen],
               CONVERT(tinyint, IIF(O.[Exporting] = 1, 1, 0)) AS [IsExporting], O.[Allotment],
               O.[Guarantied] AS [Guaranteed], O.[SingleUse],
               NULLIF(P.[OperatorID], O.[OperatorID]) AS [PoolOperatorID],
               IIF(ISNULL(O.[ShareCode], '') <> '' AND P.[OperatorID] IS NULL, O.[ShareCode], '')
                   COLLATE DATABASE_DEFAULT AS [UnknownPool],
               IIF(O.[Sharing] <> O.[Status], 1, 0) AS [FlagsDiffer],
               CONVERT(varchar(40), CASE
                   WHEN O.[RoomShareID] >= @FirstNewBigID THEN 'NumberTooBig'
                   WHEN O.[Allotment] < 0 OR O.[Guarantied] < 0 OR O.[SingleUse] < 0 THEN 'ValueOutOfRange'
                   WHEN ROW_NUMBER() OVER (PARTITION BY O.[ContractID], O.[RoomID], O.[OperatorID]
                                           ORDER BY O.[RoomShareID] DESC) > 1 THEN 'ShareRepeated'
               END) AS [Reason]
        INTO   #RoomShares
        FROM   [HAPPYCONTRACTS].[tscontract].[RoomShares] AS O
               INNER JOIN ContractRooms AS S
                       ON  S.[ContractID] = O.[ContractID]
                       AND S.[RoomID] = O.[RoomID]
                       AND S.[No] = 1
               INNER JOIN [contract].[ContractShares] AS X
                       ON  X.[ContractID] = O.[ContractID]
                       AND X.[OperatorID] = O.[OperatorID]
                       AND X.[Active] = 1
               LEFT JOIN [common].[Operators] AS P
                      ON  P.[OperatorCode] = O.[ShareCode] COLLATE DATABASE_DEFAULT
                      AND P.[Active] = 1
                      AND O.[ShareCode] <> ''
        WHERE  O.[IsActive] = 1
        AND    O.[PromoID] = 0;

        CREATE UNIQUE CLUSTERED INDEX [IX_RoomShares] ON #RoomShares ([RoomShareID]);

        INSERT INTO @Skipped ([Kind], [OldID], [RevisionID], [Reason], [Detail])
        SELECT 'RoomShare', S.[RoomShareID], S.[ContractID], S.[Reason],
               CONCAT(N'Room ', S.[RoomID], N', operator ', S.[OperatorID])
        FROM   #RoomShares AS S
        WHERE  S.[Reason] IS NOT NULL;

        /* ---------- Eskide kalkanlar ----------
           Önce alt tablolar. Aktarılamayan (@Skipped) kaydın buradaki eski hali silinmez. */
        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRoomShares] AS T
        WHERE  T.[Active] = 1
        AND    T.[RoomShareID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #RoomShares AS S WHERE S.[RoomShareID] = T.[RoomShareID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRoomShares', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRoomPaxes] AS T
        WHERE  T.[Active] = 1
        AND    T.[ContractPaxID] < @FirstNewBigID
        AND    NOT EXISTS (SELECT 1 FROM #Paxes AS S WHERE S.[ContractPaxID] = T.[ContractPaxID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRoomPaxes', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRooms] AS T
        WHERE  T.[Active] = 1
        AND    T.[ContractRoomID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Rooms AS S WHERE S.[ContractRoomID] = T.[ContractRoomID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRooms', 'Deleted', @@ROWCOUNT);

        UPDATE T
        SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractPeriods] AS T
        WHERE  T.[Active] = 1
        AND    T.[PeriodID] < @FirstNewID
        AND    NOT EXISTS (SELECT 1 FROM #Periods AS S WHERE S.[PeriodID] = T.[PeriodID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractPeriods', 'Deleted', @@ROWCOUNT);

        /* ---------- Yazma: önce değişen, sonra yeni satırlar ---------- */
        -- Var olan dönemin fiyatını alacağı dönem yeniyse, bağ kurulabilsin diye kapalı eklenir; UPDATE açar.
        INSERT INTO [contract].[ContractPeriods] ([PeriodID], [RevisionID], [DateFrom], [DateTo], [Active],
                                                  [CreatedTerminal])
        SELECT S.[PeriodID], S.[RevisionID], S.[DateFrom], S.[DateTo], 9, @Terminal
        FROM   #Periods AS S
        WHERE  S.[Reason] IS NULL
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS T WHERE T.[PeriodID] = S.[PeriodID])
        AND    EXISTS (SELECT 1
                       FROM   #Periods AS X
                              INNER JOIN [contract].[ContractPeriods] AS T
                                      ON T.[PeriodID] = X.[PeriodID]
                       WHERE  X.[MainPeriodID] = S.[PeriodID]
                       AND    X.[Reason] IS NULL);

        UPDATE T
        SET    [RevisionID] = S.[RevisionID], [MainPeriodID] = S.[MainPeriodID], [DateFrom] = S.[DateFrom],
               [DateTo] = S.[DateTo], [MinStay] = S.[MinStay], [ReleaseDays] = S.[ReleaseDays],
               [ChangeID] = S.[ChangeID],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractPeriods] AS T
               INNER JOIN #Periods AS S
                       ON  S.[PeriodID] = T.[PeriodID]
                       AND S.[Reason] IS NULL
        WHERE  NOT EXISTS (SELECT T.[RevisionID], T.[MainPeriodID], T.[DateFrom], T.[DateTo], T.[MinStay],
                                  T.[ReleaseDays], T.[ChangeID], T.[Active]
                           INTERSECT
                           SELECT S.[RevisionID], S.[MainPeriodID], S.[DateFrom], S.[DateTo], S.[MinStay],
                                  S.[ReleaseDays], S.[ChangeID], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractPeriods', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractPeriods]
               ([PeriodID], [RevisionID], [MainPeriodID], [DateFrom], [DateTo], [MinStay], [ReleaseDays],
                [ChangeID], [CreatedTerminal])
        SELECT S.[PeriodID], S.[RevisionID], S.[MainPeriodID], S.[DateFrom], S.[DateTo], S.[MinStay],
               S.[ReleaseDays], S.[ChangeID], @Terminal
        FROM   #Periods AS S
        WHERE  S.[Reason] IS NULL
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS T
                           WHERE T.[PeriodID] = S.[PeriodID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractPeriods', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [RevisionID] = S.[RevisionID], [RoomID] = S.[RoomID], [Order] = S.[Order],
               [ContractCode] = S.[ContractCode], [BaseRoomID] = S.[BaseRoomID], [BaseFormula] = S.[BaseFormula],
               [SellingRoomID] = S.[SellingRoomID], [Allotment] = S.[Allotment], [Guaranteed] = S.[Guaranteed],
               [SingleUse] = S.[SingleUse], [StandardBeds] = S.[StandardBeds], [AdultMin] = S.[AdultMin],
               [AdultMax] = S.[AdultMax], [ChildMin] = S.[ChildMin], [ChildMax] = S.[ChildMax],
               [InfantMin] = S.[InfantMin], [InfantMax] = S.[InfantMax], [MaxPax] = S.[MaxPax],
               [BedRooms] = S.[BedRooms], [ExtraInfant] = S.[ExtraInfant], [InfantAge] = S.[InfantAge],
               [Details] = S.[Details],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRooms] AS T
               INNER JOIN #Rooms AS S
                       ON  S.[ContractRoomID] = T.[ContractRoomID]
                       AND S.[Reason] IS NULL
        WHERE  NOT EXISTS (SELECT T.[RevisionID], T.[RoomID], T.[Order],
                                  T.[ContractCode] COLLATE Latin1_General_BIN2, T.[BaseRoomID],
                                  T.[BaseFormula] COLLATE Latin1_General_BIN2, T.[SellingRoomID], T.[Allotment],
                                  T.[Guaranteed], T.[SingleUse], T.[StandardBeds], T.[AdultMin], T.[AdultMax],
                                  T.[ChildMin], T.[ChildMax], T.[InfantMin], T.[InfantMax], T.[MaxPax],
                                  T.[BedRooms], T.[ExtraInfant], T.[InfantAge],
                                  T.[Details] COLLATE Latin1_General_BIN2, T.[Active]
                           INTERSECT
                           SELECT S.[RevisionID], S.[RoomID], S.[Order],
                                  S.[ContractCode] COLLATE Latin1_General_BIN2, S.[BaseRoomID],
                                  S.[BaseFormula] COLLATE Latin1_General_BIN2, S.[SellingRoomID], S.[Allotment],
                                  S.[Guaranteed], S.[SingleUse], S.[StandardBeds], S.[AdultMin], S.[AdultMax],
                                  S.[ChildMin], S.[ChildMax], S.[InfantMin], S.[InfantMax], S.[MaxPax],
                                  S.[BedRooms], S.[ExtraInfant], S.[InfantAge],
                                  S.[Details] COLLATE Latin1_General_BIN2, 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRooms', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractRooms]
               ([ContractRoomID], [RevisionID], [RoomID], [Order], [ContractCode], [BaseRoomID], [BaseFormula],
                [SellingRoomID], [Allotment], [Guaranteed], [SingleUse], [StandardBeds], [AdultMin], [AdultMax],
                [ChildMin], [ChildMax], [InfantMin], [InfantMax], [MaxPax], [BedRooms], [ExtraInfant], [InfantAge],
                [Details], [CreatedTerminal])
        SELECT S.[ContractRoomID], S.[RevisionID], S.[RoomID], S.[Order], S.[ContractCode], S.[BaseRoomID],
               S.[BaseFormula], S.[SellingRoomID], S.[Allotment], S.[Guaranteed], S.[SingleUse], S.[StandardBeds],
               S.[AdultMin], S.[AdultMax], S.[ChildMin], S.[ChildMax], S.[InfantMin], S.[InfantMax], S.[MaxPax],
               S.[BedRooms], S.[ExtraInfant], S.[InfantAge], S.[Details], @Terminal
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NULL
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS T
                           WHERE T.[ContractRoomID] = S.[ContractRoomID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRooms', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ContractRoomID] = S.[ContractRoomID], [PaxOrder] = S.[PaxOrder], [Adult] = S.[Adult],
               [Child] = S.[Child], [Child1From] = S.[Child1From], [Child1To] = S.[Child1To],
               [Child1Disc] = S.[Child1Disc], [Child2From] = S.[Child2From], [Child2To] = S.[Child2To],
               [Child2Disc] = S.[Child2Disc], [Child3From] = S.[Child3From], [Child3To] = S.[Child3To],
               [Child3Disc] = S.[Child3Disc], [Child4From] = S.[Child4From], [Child4To] = S.[Child4To],
               [Child4Disc] = S.[Child4Disc], [Child5From] = S.[Child5From], [Child5To] = S.[Child5To],
               [Child5Disc] = S.[Child5Disc], [AdultMultiply] = S.[AdultMultiply],
               [ChildMultiply] = S.[ChildMultiply], [IsOpen] = S.[IsOpen], [IsVisible] = S.[IsVisible],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRoomPaxes] AS T
               INNER JOIN #Paxes AS S
                       ON  S.[ContractPaxID] = T.[ContractPaxID]
                       AND S.[Reason] IS NULL
        WHERE  NOT EXISTS (SELECT T.[ContractRoomID], T.[PaxOrder], T.[Adult], T.[Child], T.[Child1From],
                                  T.[Child1To], T.[Child1Disc], T.[Child2From], T.[Child2To], T.[Child2Disc],
                                  T.[Child3From], T.[Child3To], T.[Child3Disc], T.[Child4From], T.[Child4To],
                                  T.[Child4Disc], T.[Child5From], T.[Child5To], T.[Child5Disc], T.[AdultMultiply],
                                  T.[ChildMultiply], T.[IsOpen], T.[IsVisible], T.[Active]
                           INTERSECT
                           SELECT S.[ContractRoomID], S.[PaxOrder], S.[Adult], S.[Child], S.[Child1From],
                                  S.[Child1To], S.[Child1Disc], S.[Child2From], S.[Child2To], S.[Child2Disc],
                                  S.[Child3From], S.[Child3To], S.[Child3Disc], S.[Child4From], S.[Child4To],
                                  S.[Child4Disc], S.[Child5From], S.[Child5To], S.[Child5Disc], S.[AdultMultiply],
                                  S.[ChildMultiply], S.[IsOpen], S.[IsVisible], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRoomPaxes', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractRoomPaxes]
               ([ContractPaxID], [ContractRoomID], [PaxOrder], [Adult], [Child], [Child1From], [Child1To],
                [Child1Disc], [Child2From], [Child2To], [Child2Disc], [Child3From], [Child3To], [Child3Disc],
                [Child4From], [Child4To], [Child4Disc], [Child5From], [Child5To], [Child5Disc], [AdultMultiply],
                [ChildMultiply], [IsOpen], [IsVisible], [CreatedTerminal])
        SELECT S.[ContractPaxID], S.[ContractRoomID], S.[PaxOrder], S.[Adult], S.[Child], S.[Child1From],
               S.[Child1To], S.[Child1Disc], S.[Child2From], S.[Child2To], S.[Child2Disc], S.[Child3From],
               S.[Child3To], S.[Child3Disc], S.[Child4From], S.[Child4To], S.[Child4Disc], S.[Child5From],
               S.[Child5To], S.[Child5Disc], S.[AdultMultiply], S.[ChildMultiply], S.[IsOpen], S.[IsVisible], @Terminal
        FROM   #Paxes AS S
        WHERE  S.[Reason] IS NULL
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRoomPaxes] AS T
                           WHERE T.[ContractPaxID] = S.[ContractPaxID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRoomPaxes', 'Inserted', @@ROWCOUNT);

        UPDATE T
        SET    [ContractID] = S.[ContractID], [RoomID] = S.[RoomID], [OperatorID] = S.[OperatorID],
               [RoomCode] = S.[RoomCode], [IsOpen] = S.[IsOpen], [IsExporting] = S.[IsExporting],
               [Allotment] = S.[Allotment], [Guaranteed] = S.[Guaranteed], [SingleUse] = S.[SingleUse],
               [PoolOperatorID] = S.[PoolOperatorID],
               [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
        FROM   [contract].[ContractRoomShares] AS T
               INNER JOIN #RoomShares AS S
                       ON  S.[RoomShareID] = T.[RoomShareID]
                       AND S.[Reason] IS NULL
        WHERE  NOT EXISTS (SELECT T.[ContractID], T.[RoomID], T.[OperatorID],
                                  T.[RoomCode] COLLATE Latin1_General_BIN2, T.[IsOpen], T.[IsExporting],
                                  T.[Allotment], T.[Guaranteed], T.[SingleUse], T.[PoolOperatorID], T.[Active]
                           INTERSECT
                           SELECT S.[ContractID], S.[RoomID], S.[OperatorID],
                                  S.[RoomCode] COLLATE Latin1_General_BIN2, S.[IsOpen], S.[IsExporting],
                                  S.[Allotment], S.[Guaranteed], S.[SingleUse], S.[PoolOperatorID], 1);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRoomShares', 'Updated', @@ROWCOUNT);

        INSERT INTO [contract].[ContractRoomShares]
               ([RoomShareID], [ContractID], [RoomID], [OperatorID], [RoomCode], [IsOpen], [IsExporting],
                [Allotment], [Guaranteed], [SingleUse], [PoolOperatorID], [CreatedTerminal])
        SELECT S.[RoomShareID], S.[ContractID], S.[RoomID], S.[OperatorID], S.[RoomCode], S.[IsOpen],
               S.[IsExporting], S.[Allotment], S.[Guaranteed], S.[SingleUse], S.[PoolOperatorID], @Terminal
        FROM   #RoomShares AS S
        WHERE  S.[Reason] IS NULL
        AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRoomShares] AS T
                           WHERE T.[RoomShareID] = S.[RoomShareID]);
        INSERT INTO @Counts ([Table], [Action], [Rows]) VALUES ('ContractRoomShares', 'Inserted', @@ROWCOUNT);

        /* ---------- Gözden geçirilecekler ---------- */
        WITH Ordered AS
        (
            SELECT S.[PeriodID], S.[RevisionID], S.[DateFrom], S.[DateTo],
                   LEAD(S.[DateFrom]) OVER (PARTITION BY S.[RevisionID] ORDER BY S.[DateFrom]) AS [NextFrom],
                   ROW_NUMBER() OVER (PARTITION BY S.[RevisionID] ORDER BY S.[DateFrom]) AS [No]
            FROM   #Periods AS S
            WHERE  S.[Reason] IS NULL
        )
        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT V.[Kind], R.[ContractID],
               CONCAT(N'Revision ', R.[RevisionNo], N', period ', S.[PeriodID], N' (',
                      CONVERT(char(10), S.[DateFrom], 23), N' - ', CONVERT(char(10), S.[DateTo], 23), N')')
        FROM   Ordered AS S
               INNER JOIN #Revisions AS R
                       ON R.[RevisionID] = S.[RevisionID]
               CROSS APPLY (VALUES
                   ('PeriodOverlap', IIF(S.[NextFrom] <= S.[DateTo], 1, 0)),
                   ('PeriodGap', IIF(S.[NextFrom] > DATEADD(DAY, 1, S.[DateTo]), 1, 0)),
                   ('PeriodEndsDiffer', IIF((S.[No] = 1 AND S.[DateFrom] <> R.[DateFrom])
                                            OR (S.[NextFrom] IS NULL AND S.[DateTo] <> R.[DateTo]), 1, 0)))
                   AS V ([Kind], [Found])
        WHERE  V.[Found] = 1;

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'NoPeriod', R.[ContractID], CONCAT(N'Revision ', R.[RevisionNo], N' has no period.')
        FROM   #Revisions AS R
        WHERE  NOT EXISTS (SELECT 1 FROM #Periods AS S WHERE S.[RevisionID] = R.[RevisionID] AND S.[Reason] IS NULL)
        UNION ALL
        SELECT 'NoRoom', R.[ContractID], CONCAT(N'Revision ', R.[RevisionNo], N' has no room.')
        FROM   #Revisions AS R
        WHERE  NOT EXISTS (SELECT 1 FROM #Rooms AS S WHERE S.[RevisionID] = R.[RevisionID] AND S.[Reason] IS NULL)
        UNION ALL
        SELECT 'NoPax', S.[ContractID], CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') of revision ',
                                              S.[RevisionID], N' has no pax combination.')
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NULL
        AND    NOT EXISTS (SELECT 1 FROM #Paxes AS P
                           WHERE P.[ContractRoomID] = S.[ContractRoomID] AND P.[Reason] IS NULL)
        UNION ALL
        SELECT 'RoomCardDeleted', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') is deleted in the hotel card.')
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NULL
        AND    S.[CardActive] = 0
        UNION ALL
        SELECT 'RoomCodeRepeated', S.[ContractID],
               CONCAT(N'Code ', S.[ContractCode], N' is used by ', COUNT(*), N' rooms of revision ', S.[RevisionID],
                      N'.')
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NULL
        GROUP BY S.[ContractID], S.[RevisionID], S.[ContractCode]
        HAVING COUNT(*) > 1
        UNION ALL
        SELECT 'BaseRoomMissing', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N') of revision ', S.[RevisionID],
                      N': base code ', S.[BaseCode], N' ', S.[BaseFormula], N' matches no open room.')
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NULL
        AND    S.[BaseCode] <> ''
        AND    S.[BaseRoomID] IS NULL
        AND    S.[BaseCode] NOT IN (S.[ContractCode], S.[CardCode])
        UNION ALL
        SELECT 'FormulaUnusual', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode], N'): "', S.[OldFormula],
                      N'" was imported as "', S.[BaseFormula], N'".')
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NULL
        AND    S.[OldFormula] <> S.[BaseFormula]
        UNION ALL
        SELECT 'RoomTypesDropped', S.[ContractID],
               CONCAT(N'Room ', S.[RoomID], N' (', S.[ContractCode],
                      N') has its own pricing, duration or child calculation type; that of the contract is used.')
        FROM   #Rooms AS S
        WHERE  S.[Reason] IS NULL
        AND    S.[TypesDiffer] = 1
        UNION ALL
        SELECT 'PoolOperatorUnknown', 0,
               CONCAT(S.[UnknownPool], N': ', COUNT(*), N' rows; the operator uses its own allotment.')
        FROM   #RoomShares AS S
        WHERE  S.[UnknownPool] <> ''
        GROUP BY S.[UnknownPool]
        UNION ALL
        SELECT 'RoomShareFlags', 0,
               CONCAT(COUNT(*), N' rows with different Sharing and Status were imported as closed.')
        FROM   #RoomShares AS S
        WHERE  S.[FlagsDiffer] = 1
        HAVING COUNT(*) > 0;

        IF @Apply = 1
            COMMIT TRANSACTION;
        ELSE
            ROLLBACK TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial (rolled back)') AS [Mode], C.[Table], C.[Action], C.[Rows]
        FROM   @Counts AS C
        ORDER BY C.[Table], C.[Action];

        SELECT S.[Kind], S.[Reason], S.[OldID], S.[RevisionID], S.[Detail]
        FROM   @Skipped AS S
        ORDER BY S.[Kind], S.[Reason], S.[RevisionID], S.[OldID];

        SELECT W.[Kind], W.[ContractID], W.[Detail]
        FROM   @Warnings AS W
        ORDER BY W.[Kind], W.[ContractID], W.[Detail];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
