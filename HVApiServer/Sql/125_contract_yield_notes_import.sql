/* ============================================================================
   HappyVerse - Yield notlarının eski sistemden aktarımı (27.12.2026)
   Kaynak: HAPPYCONTRACTS.yields.Notes, yields.NotesItems. Bu script yalnızca yordamı oluşturur, veri taşımaz.
   Tekrar çalıştırılabilir. Önce 124 çalışmış olmalıdır.

   Kullanım : EXECUTE [contract].[ImportOldYieldNotes];              -- deneme: farkı sayar, hiçbir şey değiştirmez
              EXECUTE [contract].[ImportOldYieldNotes] @Apply = 1;   -- aktarır
   Yön      : tek yön, istendiği kadar yinelenir; yalnızca değişen satır yazılır, eskide silinen burada da silinir.
              Eski sisteme hiçbir şey yazılmaz.
   Kapsam   : aktarılmış kontratların etkin not satırları ve bu satırların notları; numaralar korunur. Notların eski
              değişiklik geçmişi alınmaz.
   Çeviri   : ApplicationType 2 giriş (14128), diğerleri konaklama (14129); Status 1 onaylı, 0 taslak (3).
              NewSoldDate yalnızca ChangeSoldDate = 1 olan nottan gelir. Saatler UTC'ye çevrilir.
   Koruma   : 'ContractEntryOpen' = 1 ise çalışmaz (422); kapsamda hiç not yoksa durur.
   Sonuçlar : 1) tablo başına eklenen / güncellenen / silinen satır   2) gözden geçirilecek kayıtlar
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [contract].[ImportOldYieldNotes]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID int          = 1000001;    -- kontrat ve not (093, 124)
    DECLARE @Terminal   varchar(60)  = 'IMPORT';
    DECLARE @Zone       varchar(40)  = 'Turkey Standard Time';
    DECLARE @Result     int;

    DECLARE @Counts   TABLE ([Table] varchar(40) NOT NULL, [Action] varchar(10) NOT NULL, [Rows] bigint NOT NULL);
    DECLARE @Warnings TABLE ([Kind] varchar(40) NOT NULL, [ContractID] int NOT NULL, [Detail] nvarchar(300) NOT NULL);

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are entered in this system now; the import is closed.';

    EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                        @LockOwner = 'Session', @LockTimeout = 0;
    IF @Result < 0
        EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

    BEGIN TRY
        /* ---------- Kaynak ----------
           Eski sistemde aynı oda ve operatör bir notta birden çok satırda olabilir; bir kez alınır. */
        SELECT DISTINCT I.[NotesID] AS [YieldNoteID], I.[ContractID], I.[RoomID], I.[OperatorID]
        INTO   #Items
        FROM   [HAPPYCONTRACTS].[yields].[Notes] AS N
               INNER JOIN [HAPPYCONTRACTS].[yields].[NotesItems] AS I
                       ON  I.[NotesID] = N.[NotesID]
                       AND I.[IsActive] = 1
               INNER JOIN [contract].[Contracts] AS C
                       ON  C.[ContractID] = I.[ContractID]
                       AND C.[Active] = 1
        WHERE  N.[IsActive] = 1
        AND    N.[NotesID] < @FirstNewID
        AND    C.[ContractID] < @FirstNewID
        AND    N.[DateFrom] <= N.[DateTo]
        AND    N.[SalesFrom] <= N.[SalesTo];
        CREATE UNIQUE CLUSTERED INDEX [IX_Items] ON #Items ([YieldNoteID], [ContractID], [RoomID], [OperatorID]);

        IF NOT EXISTS (SELECT 1 FROM #Items)
            EXECUTE [system].[RaiseError] 422, 0, N'The old system has no yield note in scope. Nothing was imported.';

        SELECT N.[NotesID] AS [YieldNoteID], N.[NotesDate] AS [NoteDate], N.[DateFrom], N.[DateTo], N.[SalesFrom],
               N.[SalesTo], IIF(N.[ApplicationType] = 2, 14128, 14129) AS [ApplicationID],
               CONVERT(tinyint, IIF(N.[PriceViews] = 1, 1, 0)) AS [IsPriced],
               CONVERT(tinyint, IIF(N.[Status] = 1, 1, 3)) AS [Status],
               IIF(N.[ChangeSoldDate] = 1 AND N.[NewSoldDate] >= '20000101', N.[NewSoldDate], NULL) AS [NewSoldDate],
               N.[Notes] COLLATE DATABASE_DEFAULT AS [Notes], N.[UserID] AS [CreatedBy],
               N.[UserTerminal] COLLATE DATABASE_DEFAULT AS [CreatedTerminal],
               CONVERT(datetime2(0), N.[UserDate] AT TIME ZONE @Zone AT TIME ZONE 'UTC') AS [CreatedAt]
        INTO   #Notes
        FROM   [HAPPYCONTRACTS].[yields].[Notes] AS N
        WHERE  EXISTS (SELECT 1 FROM #Items AS I WHERE I.[YieldNoteID] = N.[NotesID]);
        CREATE UNIQUE CLUSTERED INDEX [IX_Notes] ON #Notes ([YieldNoteID]);

        INSERT INTO @Warnings ([Kind], [ContractID], [Detail])
        SELECT 'NoteEmpty', MIN(I.[ContractID]),
               CONCAT(N'Note ', N.[YieldNoteID], N' has no text, no price and no new sold date.')
        FROM   #Notes AS N
               INNER JOIN #Items AS I
                       ON I.[YieldNoteID] = N.[YieldNoteID]
        WHERE  N.[Notes] = N'' AND N.[IsPriced] = 0 AND N.[NewSoldDate] IS NULL
        GROUP BY N.[YieldNoteID]
        UNION ALL
        SELECT 'NoteOutsideContract', X.[ContractID],
               CONCAT(COUNT(*), N' notes have days outside the contract, e.g. note ', MAX(X.[YieldNoteID]), N'.')
        FROM  (SELECT DISTINCT I.[ContractID], I.[YieldNoteID] FROM #Items AS I) AS X
               INNER JOIN #Notes AS N
                       ON N.[YieldNoteID] = X.[YieldNoteID]
               INNER JOIN (SELECT R.[ContractID], MIN(R.[DateFrom]) AS [DateFrom], MAX(R.[DateTo]) AS [DateTo]
                           FROM   [contract].[ContractRevisions] AS R
                           WHERE  R.[Active] = 1
                           GROUP BY R.[ContractID]) AS R
                       ON R.[ContractID] = X.[ContractID]
        WHERE  N.[DateFrom] < R.[DateFrom] OR N.[DateTo] > R.[DateTo]
        GROUP BY X.[ContractID];

        /* ---------- Fark: önce sayılır, @Apply = 1 ise aynı satırlar yazılır ---------- */
        SELECT ISNULL(S.[YieldNoteID], T.[YieldNoteID]) AS [YieldNoteID],
               CONVERT(char(1), CASE WHEN T.[YieldNoteID] IS NULL THEN 'I' WHEN S.[YieldNoteID] IS NULL THEN 'D'
                                     ELSE 'U' END) AS [Change]
        INTO   #NoteDiff
        FROM   #Notes AS S
               FULL OUTER JOIN (SELECT X.* FROM [contract].[YieldNotes] AS X WHERE X.[YieldNoteID] < @FirstNewID) AS T
                            ON T.[YieldNoteID] = S.[YieldNoteID]
        WHERE  T.[YieldNoteID] IS NULL
        OR     (S.[YieldNoteID] IS NULL AND T.[Active] = 1)
        OR     (S.[YieldNoteID] IS NOT NULL
                AND NOT EXISTS (SELECT T.[NoteDate], T.[DateFrom], T.[DateTo], T.[SalesFrom], T.[SalesTo],
                                       T.[ApplicationID], T.[IsPriced], T.[Status], T.[NewSoldDate], T.[Notes],
                                       T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[Active]
                                INTERSECT
                                SELECT S.[NoteDate], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo],
                                       S.[ApplicationID], S.[IsPriced], S.[Status], S.[NewSoldDate], S.[Notes],
                                       S.[CreatedBy], S.[CreatedTerminal], S.[CreatedAt], 1));

        SELECT ISNULL(S.[YieldNoteID], T.[YieldNoteID]) AS [YieldNoteID],
               ISNULL(S.[ContractID], T.[ContractID]) AS [ContractID], ISNULL(S.[RoomID], T.[RoomID]) AS [RoomID],
               ISNULL(S.[OperatorID], T.[OperatorID]) AS [OperatorID],
               CONVERT(char(1), CASE WHEN T.[YieldNoteID] IS NULL THEN 'I' WHEN S.[YieldNoteID] IS NULL THEN 'D'
                                     ELSE 'U' END) AS [Change]
        INTO   #ItemDiff
        FROM   #Items AS S
               FULL OUTER JOIN (SELECT X.* FROM [contract].[YieldNoteItems] AS X
                                WHERE X.[YieldNoteID] < @FirstNewID) AS T
                            ON  T.[YieldNoteID] = S.[YieldNoteID]
                            AND T.[ContractID] = S.[ContractID]
                            AND T.[RoomID] = S.[RoomID]
                            AND T.[OperatorID] = S.[OperatorID]
        WHERE  T.[YieldNoteID] IS NULL
        OR     (S.[YieldNoteID] IS NULL AND T.[Active] = 1)
        OR     (S.[YieldNoteID] IS NOT NULL AND T.[Active] <> 1);

        INSERT INTO @Counts ([Table], [Action], [Rows])
        SELECT 'YieldNotes', V.[Action], (SELECT COUNT_BIG(*) FROM #NoteDiff AS D WHERE D.[Change] = V.[Change])
        FROM  (VALUES ('I', 'Inserted'), ('U', 'Updated'), ('D', 'Deleted')) AS V ([Change], [Action])
        UNION ALL
        SELECT 'YieldNoteItems', V.[Action], (SELECT COUNT_BIG(*) FROM #ItemDiff AS D WHERE D.[Change] = V.[Change])
        FROM  (VALUES ('I', 'Inserted'), ('U', 'Updated'), ('D', 'Deleted')) AS V ([Change], [Action]);

        IF @Apply = 1
        BEGIN
            BEGIN TRANSACTION;

            UPDATE T
            SET    [Active] = 9, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal, [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[YieldNotes] AS T
                   INNER JOIN #NoteDiff AS D
                           ON  D.[YieldNoteID] = T.[YieldNoteID]
                           AND D.[Change] = 'D';

            UPDATE T
            SET    [NoteDate] = S.[NoteDate], [DateFrom] = S.[DateFrom], [DateTo] = S.[DateTo],
                   [SalesFrom] = S.[SalesFrom], [SalesTo] = S.[SalesTo], [ApplicationID] = S.[ApplicationID],
                   [IsPriced] = S.[IsPriced], [Status] = S.[Status], [NewSoldDate] = S.[NewSoldDate],
                   [Notes] = S.[Notes], [CreatedBy] = S.[CreatedBy], [CreatedTerminal] = S.[CreatedTerminal],
                   [CreatedAt] = S.[CreatedAt], [Active] = 1, [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[YieldNotes] AS T
                   INNER JOIN #NoteDiff AS D
                           ON  D.[YieldNoteID] = T.[YieldNoteID]
                           AND D.[Change] = 'U'
                   INNER JOIN #Notes AS S
                           ON S.[YieldNoteID] = D.[YieldNoteID];

            INSERT INTO [contract].[YieldNotes]
                   ([YieldNoteID], [NoteDate], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [ApplicationID],
                    [IsPriced], [Status], [NewSoldDate], [Notes], [CreatedBy], [CreatedTerminal], [CreatedAt],
                    [UpdatedTerminal])
            SELECT S.[YieldNoteID], S.[NoteDate], S.[DateFrom], S.[DateTo], S.[SalesFrom], S.[SalesTo],
                   S.[ApplicationID], S.[IsPriced], S.[Status], S.[NewSoldDate], S.[Notes], S.[CreatedBy],
                   S.[CreatedTerminal], S.[CreatedAt], @Terminal
            FROM   #Notes AS S
                   INNER JOIN #NoteDiff AS D
                           ON  D.[YieldNoteID] = S.[YieldNoteID]
                           AND D.[Change] = 'I';

            UPDATE T
            SET    [Active] = IIF(D.[Change] = 'D', 9, 1), [UpdatedBy] = 0, [UpdatedTerminal] = @Terminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[YieldNoteItems] AS T
                   INNER JOIN #ItemDiff AS D
                           ON  D.[YieldNoteID] = T.[YieldNoteID]
                           AND D.[ContractID] = T.[ContractID]
                           AND D.[RoomID] = T.[RoomID]
                           AND D.[OperatorID] = T.[OperatorID]
                           AND D.[Change] IN ('D', 'U');

            INSERT INTO [contract].[YieldNoteItems]
                   ([YieldNoteID], [ContractID], [RoomID], [OperatorID], [UpdatedTerminal])
            SELECT D.[YieldNoteID], D.[ContractID], D.[RoomID], D.[OperatorID], @Terminal
            FROM   #ItemDiff AS D
            WHERE  D.[Change] = 'I';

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
