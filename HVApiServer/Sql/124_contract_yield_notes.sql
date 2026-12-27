/* ============================================================================
   HappyVerse - Yield notları (form 10247 Yield; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 093 ve R001 (YieldNotes satırı olan hali) çalışmış olmalıdır.

   Eski Yield Notes penceresi (yields.Notes / NotesItems). Not, kontratın seçilen odaları ve operatörleri için
   konaklama ve satış tarihleriyle yazılan bilgidir; hiçbir fiyat ya da satış hesabı bu nota bakmaz.
     - Kontratın kendi operatörü her notta vardır, sunucu ekler; diğerleri kontratın paylaşımlarındandır.
     - Metin zorunludur; yalnızca "Send With Prices" ([IsPriced] = 1) işaretli not metinsiz olabilir.
     - [ApplicationID] 14129 Stay (konaklama), 14128 Arrival (giriş).
     - [NewSoldDate] eskiden aktarılan notlarda görünür, buradan girilmez: eski sistemde de ayrı bir ekrana taşındı.
     - Notun satırları birden çok kontratta olabilir (eskiden aktarılanlar). Değişiklik oda ve operatörlerde yalnızca
       açık kontratın satırlarına işler; tarih ve metin notun bütünündedir. Silme notun bütününü siler.
   Yetki     : yazma 10247; okuma kontrat formlarından biri. 'ContractEntryOpen' = 0 iken yazma 422 döner (093).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

-- Eski numaralar korunur (en büyüğü 14 bin); bu sistemin notları 1000001'den başlar.
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[YieldNoteID]'))
    CREATE SEQUENCE [contract].[YieldNoteID] AS int START WITH 1000001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[contract].[YieldNotes]', N'U') IS NULL
    CREATE TABLE [contract].[YieldNotes]
    (
        [YieldNoteID]      int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[YieldNoteID]),
        [NoteDate]         date           NOT NULL,      -- Date Issued
        [DateFrom]         date           NOT NULL,
        [DateTo]           date           NOT NULL,
        [SalesFrom]        date           NOT NULL,
        [SalesTo]          date           NOT NULL,
        [ApplicationID]    int            NOT NULL DEFAULT ((14129)),   -- 14129 konaklama, 14128 giriş
        [IsPriced]         tinyint        NOT NULL DEFAULT ((0)),       -- Send With Prices
        [Status]           tinyint        NOT NULL DEFAULT ((1)),       -- 1 onaylı, 3 taslak
        [NewSoldDate]      date           NULL,
        [Notes]            nvarchar(480)  NOT NULL DEFAULT (N''),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_YieldNotes] PRIMARY KEY CLUSTERED ([YieldNoteID]),
        CONSTRAINT [CK_contract_YieldNotes_Dates] CHECK ([DateFrom] <= [DateTo] AND [SalesFrom] <= [SalesTo]),
        CONSTRAINT [CK_contract_YieldNotes_Flags]
            CHECK ([ApplicationID] IN (14128, 14129) AND [IsPriced] <= 1 AND [Status] IN (1, 3)),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[YieldNotesHistory]));
GO

-- Notun geçerli olduğu kontrat x oda x operatör satırları.
IF OBJECT_ID(N'[contract].[YieldNoteItems]', N'U') IS NULL
    CREATE TABLE [contract].[YieldNoteItems]
    (
        [YieldNoteID]      int            NOT NULL,
        [ContractID]       int            NOT NULL,
        [RoomID]           int            NOT NULL,
        [OperatorID]       int            NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_YieldNoteItems]
            PRIMARY KEY CLUSTERED ([YieldNoteID], [ContractID], [RoomID], [OperatorID]) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_contract_YieldNoteItems_Notes] FOREIGN KEY ([YieldNoteID])
            REFERENCES [contract].[YieldNotes] ([YieldNoteID]),
        CONSTRAINT [FK_contract_YieldNoteItems_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        INDEX [IX_contract_YieldNoteItems_Contract] ([ContractID], [YieldNoteID])
            WHERE [Active] = 1 WITH (DATA_COMPRESSION = PAGE),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[YieldNoteItemsHistory]));
GO

/* Kontratın notları, yenisi önce. RoomIDs ve OperatorIDs bu kontratın seçimidir (virgülle), Rooms ve Operators aynı
   seçimin kodlarıdır. Contracts > 1 ise not başka kontratlarda da geçerlidir. */
CREATE OR ALTER PROCEDURE [contract].[GetYieldNotesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT I.[YieldNoteID], I.[RoomID], I.[OperatorID]
    INTO   #Items
    FROM   [contract].[YieldNoteItems] AS I
    WHERE  I.[ContractID] = @ContractID
    AND    I.[Active] = 1;
    CREATE UNIQUE CLUSTERED INDEX [IX_Items] ON #Items ([YieldNoteID], [RoomID], [OperatorID]);

    SELECT N.[YieldNoteID], @ContractID AS [ContractID], N.[NoteDate], N.[DateFrom], N.[DateTo], N.[SalesFrom],
           N.[SalesTo], N.[ApplicationID], ISNULL(NULLIF(A.TextUser, N''), ISNULL(A.TextEN, N'')) AS [ApplicationName],
           N.[IsPriced], N.[Status], N.[NewSoldDate], N.[Notes], R.[RoomIDs], R.[Rooms], O.[OperatorIDs],
           O.[Operators], C.[Contracts], ISNULL(NULLIF(U.[FullName], N''), W.[Terminal]) AS [UpdatedByName],
           W.[UpdatedAt], CONVERT(bigint, N.[Version]) AS [RowVersion]
    FROM   [contract].[YieldNotes] AS N
           INNER JOIN (SELECT X.[YieldNoteID],
                              STRING_AGG(CONVERT(varchar(max), X.[RoomID]), ',')
                                  WITHIN GROUP (ORDER BY K.[Order], X.[RoomID]) AS [RoomIDs],
                              STRING_AGG(CONVERT(nvarchar(max), ISNULL(NULLIF(K.[HotelCode], ''), K.[RoomCode])), N', ')
                                  WITHIN GROUP (ORDER BY K.[Order], X.[RoomID]) AS [Rooms]
                       FROM  (SELECT DISTINCT I.[YieldNoteID], I.[RoomID] FROM #Items AS I) AS X
                              LEFT JOIN [common].[Rooms] AS K
                                     ON K.[RoomID] = X.[RoomID]
                       GROUP BY X.[YieldNoteID]) AS R
                   ON R.[YieldNoteID] = N.[YieldNoteID]
           INNER JOIN (SELECT X.[YieldNoteID],
                              STRING_AGG(CONVERT(varchar(max), X.[OperatorID]), ',')
                                  WITHIN GROUP (ORDER BY K.[Order], X.[OperatorID]) AS [OperatorIDs],
                              STRING_AGG(CONVERT(nvarchar(max), K.[OperatorCode]), N', ')
                                  WITHIN GROUP (ORDER BY K.[Order], X.[OperatorID]) AS [Operators]
                       FROM  (SELECT DISTINCT I.[YieldNoteID], I.[OperatorID] FROM #Items AS I) AS X
                              LEFT JOIN [common].[Operators] AS K
                                     ON K.[OperatorID] = X.[OperatorID]
                       GROUP BY X.[YieldNoteID]) AS O
                   ON O.[YieldNoteID] = N.[YieldNoteID]
           OUTER APPLY (SELECT COUNT(DISTINCT I.[ContractID]) AS [Contracts]
                        FROM   [contract].[YieldNoteItems] AS I
                        WHERE  I.[YieldNoteID] = N.[YieldNoteID]
                        AND    I.[Active] = 1) AS C
           -- Eklenmiş ya da aktarılmış, sonra değişmemiş notta kaydı girendir.
           CROSS APPLY (SELECT IIF(N.[UpdatedTerminal] IN ('', 'IMPORT'), N.[CreatedBy], N.[UpdatedBy]) AS [UserID],
                               IIF(N.[UpdatedTerminal] IN ('', 'IMPORT'), N.[CreatedTerminal], N.[UpdatedTerminal])
                                   AS [Terminal],
                               IIF(N.[UpdatedTerminal] IN ('', 'IMPORT'), N.[CreatedAt], N.[UpdatedAt])
                                   AS [UpdatedAt]) AS W
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = W.[UserID]
           LEFT JOIN [system].[Captions] AS T
                  ON T.[CaptionID] = N.[ApplicationID]
           OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS A
    WHERE  N.[Active] = 1
    ORDER BY N.[NoteDate] DESC, N.[YieldNoteID] DESC;
END
GO

/* Notu yazar. @RoomIDs ve @OperatorIDs @ContractID kontratının seçimidir, virgülle; CREATE'te @RoomIDs zorunludur.
   UPDATE'te NULL gelen alan değişmez. Kontratın kendi operatörü her zaman eklenir. */
CREATE OR ALTER PROCEDURE [contract].[CrudYieldNotes]
(
    @YieldNoteID   int,
    @ContractID    int           = NULL,
    @NoteDate      date          = NULL,
    @DateFrom      date          = NULL,
    @DateTo        date          = NULL,
    @SalesFrom     date          = NULL,
    @SalesTo       date          = NULL,
    @ApplicationID int           = NULL,
    @IsPriced      tinyint       = NULL,
    @Status        tinyint       = NULL,
    @Notes         nvarchar(480) = NULL,
    @RoomIDs       varchar(max)  = NULL,
    @OperatorIDs   varchar(max)  = NULL,
    @RowVersion    bigint        = NULL,
    @UserId        int,
    @UserTerminal  varchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int = [system].[EntityFormID]('YieldNotes', 0);   -- 10247
    DECLARE @RowVer     bigint;
    DECLARE @FirstDay   date;
    DECLARE @LastDay    date;
    DECLARE @Message    nvarchar(400);

    DECLARE @Rooms     TABLE ([RoomID] int NOT NULL PRIMARY KEY);
    DECLARE @Operators TABLE ([OperatorID] int NOT NULL PRIMARY KEY);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
    EXECUTE [contract].[RequireEntryOpen];

    IF @Request = 'CREATE'
       AND (@ContractID IS NULL OR @DateFrom IS NULL OR @DateTo IS NULL OR @SalesFrom IS NULL OR @SalesTo IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'The contract, the dates and the sales dates are required.';

    IF @ApplicationID NOT IN (14128, 14129) OR @IsPriced > 1 OR @Status NOT IN (1, 3)
        EXECUTE [system].[RaiseError] 400, 0, N'One of the values is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Kontrat verilmediyse kilit, notun ilk kontratının oteli içindir; oda ve operatör değişmez.
        IF @Request <> 'CREATE'
        BEGIN
            IF @Request = 'DELETE' OR ISNULL(@ContractID, 0) = 0
                SELECT @ContractID = MIN(I.[ContractID]), @RoomIDs = NULL, @OperatorIDs = NULL
                FROM   [contract].[YieldNoteItems] AS I
                WHERE  I.[YieldNoteID] = @YieldNoteID
                AND    I.[Active] = 1;

            IF @ContractID IS NULL
               OR NOT EXISTS (SELECT 1 FROM [contract].[YieldNoteItems] AS I
                              WHERE  I.[YieldNoteID] = @YieldNoteID
                              AND    I.[ContractID] = @ContractID
                              AND    I.[Active] = 1)
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowVer        = CONVERT(bigint, N.[Version]),
                   @NoteDate      = ISNULL(@NoteDate, N.[NoteDate]),
                   @DateFrom      = ISNULL(@DateFrom, N.[DateFrom]),
                   @DateTo        = ISNULL(@DateTo, N.[DateTo]),
                   @SalesFrom     = ISNULL(@SalesFrom, N.[SalesFrom]),
                   @SalesTo       = ISNULL(@SalesTo, N.[SalesTo]),
                   @ApplicationID = ISNULL(@ApplicationID, N.[ApplicationID]),
                   @IsPriced      = ISNULL(@IsPriced, N.[IsPriced]),
                   @Status        = ISNULL(@Status, N.[Status]),
                   @Notes         = ISNULL(@Notes, N.[Notes])
            FROM   [contract].[YieldNotes] AS N WITH (UPDLOCK, HOLDLOCK)
            WHERE  N.[YieldNoteID] = @YieldNoteID
            AND    N.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request = 'DELETE'
        BEGIN
            UPDATE [contract].[YieldNoteItems]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [YieldNoteID] = @YieldNoteID
            AND    [Active] = 1;

            UPDATE [contract].[YieldNotes]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [YieldNoteID] = @YieldNoteID;
        END
        ELSE
        BEGIN
            SET @Notes = TRIM(NCHAR(9) + NCHAR(10) + NCHAR(13) + N' ' FROM ISNULL(@Notes, N''));

            IF @DateFrom > @DateTo
                EXECUTE [system].[RaiseError] 400, 21051, N'The start date cannot be later than the end date.';

            IF @SalesFrom > @SalesTo
                EXECUTE [system].[RaiseError] 400, 21085,
                    N'The sales start date cannot be later than the sales end date.';

            -- Metin yalnızca fiyatlı notta ve eskiden gelen yeni satış tarihli notta boş olabilir.
            IF @Notes = N'' AND ISNULL(@IsPriced, 0) = 0
               AND NOT EXISTS (SELECT 1 FROM [contract].[YieldNotes] AS N
                               WHERE N.[YieldNoteID] = @YieldNoteID AND N.[NewSoldDate] IS NOT NULL
                               AND   @Request = 'UPDATE')
                EXECUTE [system].[RaiseError] 400, 22860, N'The note is empty.';

            -- Yayında revizyon varsa kontratın dönemi onlarınkidir.
            SELECT TOP (1) @FirstDay = MIN(R.[DateFrom]), @LastDay = MAX(R.[DateTo])
            FROM   [contract].[ContractRevisions] AS R
            WHERE  R.[ContractID] = @ContractID
            AND    R.[Active] = 1
            GROUP BY IIF(R.[Status] = 1, 0, 1)
            ORDER BY IIF(R.[Status] = 1, 0, 1);

            IF @FirstDay IS NULL OR @DateFrom < @FirstDay OR @DateTo > @LastDay
                EXECUTE [system].[RaiseError] 400, 22862, N'The dates must be within the contract dates.';

            /* ---------- Seçim ---------- */
            IF @RoomIDs IS NULL
                INSERT INTO @Rooms ([RoomID])
                SELECT DISTINCT I.[RoomID]
                FROM   [contract].[YieldNoteItems] AS I
                WHERE  I.[YieldNoteID] = @YieldNoteID
                AND    I.[ContractID] = @ContractID
                AND    I.[Active] = 1
                AND    @Request = 'UPDATE';
            ELSE
                INSERT INTO @Rooms ([RoomID])
                SELECT DISTINCT ISNULL(TRY_CONVERT(int, S.[value]), 0)
                FROM   STRING_SPLIT(@RoomIDs, ',') AS S
                WHERE  S.[value] <> '';

            IF @OperatorIDs IS NULL
                INSERT INTO @Operators ([OperatorID])
                SELECT DISTINCT I.[OperatorID]
                FROM   [contract].[YieldNoteItems] AS I
                WHERE  I.[YieldNoteID] = @YieldNoteID
                AND    I.[ContractID] = @ContractID
                AND    I.[Active] = 1
                AND    @Request = 'UPDATE';
            ELSE
                INSERT INTO @Operators ([OperatorID])
                SELECT DISTINCT ISNULL(TRY_CONVERT(int, S.[value]), 0)
                FROM   STRING_SPLIT(@OperatorIDs, ',') AS S
                WHERE  S.[value] <> '';

            IF NOT EXISTS (SELECT 1 FROM @Rooms)
                EXECUTE [system].[RaiseError] 400, 22861, N'Select at least one room.';

            INSERT INTO @Operators ([OperatorID])
            SELECT C.[OperatorID]
            FROM   [contract].[Contracts] AS C
            WHERE  C.[ContractID] = @ContractID
            AND    C.[OperatorID] NOT IN (SELECT O.[OperatorID] FROM @Operators AS O);

            -- Değişmeyen seçim denetlenmez: eski notun odası ya da operatörü kontrattan çıkmış olabilir.
            IF @RoomIDs IS NOT NULL
                SELECT TOP (1) @Message = CONCAT(N'This room is not in the contract: ',
                                                 ISNULL(NULLIF(K.[HotelCode], ''), K.[RoomCode]), N' (', X.[RoomID],
                                                 N').')
                FROM   @Rooms AS X
                       LEFT JOIN [common].[Rooms] AS K
                              ON K.[RoomID] = X.[RoomID]
                WHERE  NOT EXISTS (SELECT 1
                                   FROM   [contract].[ContractRevisions] AS R
                                          INNER JOIN [contract].[ContractRooms] AS Y
                                                  ON  Y.[RevisionID] = R.[RevisionID]
                                                  AND Y.[RoomID] = X.[RoomID]
                                                  AND Y.[Active] = 1
                                   WHERE  R.[ContractID] = @ContractID
                                   AND    R.[Active] = 1)
                ORDER BY X.[RoomID];

            IF @Message IS NULL AND @OperatorIDs IS NOT NULL
                SELECT TOP (1) @Message = CONCAT(N'This tour operator does not share the contract: ', K.[OperatorCode],
                                                 N' (', X.[OperatorID], N').')
                FROM   @Operators AS X
                       LEFT JOIN [common].[Operators] AS K
                              ON K.[OperatorID] = X.[OperatorID]
                WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractOperators]() AS S
                                   WHERE  S.[ContractID] = @ContractID
                                   AND    S.[OperatorID] = X.[OperatorID])
                ORDER BY X.[OperatorID];

            IF @Message IS NOT NULL
                EXECUTE [system].[RaiseError] 400, 0, @Message;

            /* ---------- Kayıt ---------- */
            IF @Request = 'CREATE'
            BEGIN
                SET @YieldNoteID = NEXT VALUE FOR [contract].[YieldNoteID];

                INSERT INTO [contract].[YieldNotes]
                       ([YieldNoteID], [NoteDate], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [ApplicationID],
                        [IsPriced], [Status], [Notes], [CreatedBy], [CreatedTerminal])
                VALUES (@YieldNoteID, ISNULL(@NoteDate, CONVERT(date, SYSUTCDATETIME())), @DateFrom, @DateTo,
                        @SalesFrom, @SalesTo, ISNULL(@ApplicationID, 14129), ISNULL(@IsPriced, 0), ISNULL(@Status, 1),
                        @Notes, @UserId, @UserTerminal);
            END
            ELSE
                UPDATE [contract].[YieldNotes]
                SET    [NoteDate]        = @NoteDate,
                       [DateFrom]        = @DateFrom,
                       [DateTo]          = @DateTo,
                       [SalesFrom]       = @SalesFrom,
                       [SalesTo]         = @SalesTo,
                       [ApplicationID]   = @ApplicationID,
                       [IsPriced]        = @IsPriced,
                       [Status]          = @Status,
                       [Notes]           = @Notes,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [YieldNoteID] = @YieldNoteID;

            -- Seçimin satırları: değişmeyen satıra dokunulmaz.
            UPDATE I
            SET    [Active] = IIF(I.[Active] = 1, 9, 1), [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt] = SYSUTCDATETIME()
            FROM   [contract].[YieldNoteItems] AS I
                   LEFT JOIN @Rooms AS R
                          ON R.[RoomID] = I.[RoomID]
                   LEFT JOIN @Operators AS O
                          ON O.[OperatorID] = I.[OperatorID]
            WHERE  I.[YieldNoteID] = @YieldNoteID
            AND    I.[ContractID] = @ContractID
            AND    I.[Active] <> IIF(R.[RoomID] IS NULL OR O.[OperatorID] IS NULL, 9, 1);

            INSERT INTO [contract].[YieldNoteItems]
                   ([YieldNoteID], [ContractID], [RoomID], [OperatorID], [UpdatedBy], [UpdatedTerminal])
            SELECT @YieldNoteID, @ContractID, R.[RoomID], O.[OperatorID], @UserId, @UserTerminal
            FROM   @Rooms AS R
                   CROSS JOIN @Operators AS O
            WHERE  NOT EXISTS (SELECT 1 FROM [contract].[YieldNoteItems] AS I
                               WHERE  I.[YieldNoteID] = @YieldNoteID
                               AND    I.[ContractID] = @ContractID
                               AND    I.[RoomID] = R.[RoomID]
                               AND    I.[OperatorID] = O.[OperatorID]);
        END;

        COMMIT TRANSACTION;

        SELECT @YieldNoteID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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
