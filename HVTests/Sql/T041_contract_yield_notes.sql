/* ============================================================================
   HappyVerse - SQL kabul testi T041: Yield notları (Sql\124, 125)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T041_contract_yield_notes.sql
   Kapsam:
     - Aktarım  : notlar gelmiştir; etkin her notun etkin satırı vardır
     - Kayıt    : kontratın operatörü eklenir, seçim değişince yalnızca fark yazılır, silinen not listeden çıkar
     - Kurallar : metinsiz not, kontrat dışı tarih, kontratta olmayan oda ve kapalı giriş reddedilir
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET LOCK_TIMEOUT 5000;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);
DECLARE @Saved   TABLE ([ItemID] int, [RequestResult] int);
DECLARE @List    TABLE ([YieldNoteID] int, [ContractID] int, [NoteDate] date, [DateFrom] date, [DateTo] date,
                        [SalesFrom] date, [SalesTo] date, [ApplicationID] int, [ApplicationName] nvarchar(max),
                        [IsPriced] tinyint, [Status] tinyint, [NewSoldDate] date, [Notes] nvarchar(480),
                        [RoomIDs] varchar(max), [Rooms] nvarchar(max), [OperatorIDs] varchar(max),
                        [Operators] nvarchar(max), [Contracts] int, [UpdatedByName] nvarchar(200),
                        [UpdatedAt] datetime2(0), [RowVersion] bigint);
DECLARE @Message nvarchar(4000);
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @User    int = (SELECT MIN(U.[UsersID])
                        FROM   [system].[Users] AS U
                        WHERE  EXISTS (SELECT 1
                                       FROM   [system].[UserGrantRows](U.[UsersID]) AS G
                                       WHERE  G.[Form] = 10247
                                       AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @ContractID  int;
DECLARE @OwnerID     int;
DECLARE @OperatorIDs varchar(max);
DECLARE @OperatorID  int;
DECLARE @RoomIDs     varchar(max);
DECLARE @RoomID      int;
DECLARE @OtherRoom   varchar(20);
DECLARE @DateFrom    date;
DECLARE @OutsideDate date;
DECLARE @NoteID      int;

INSERT @Results VALUES (N'A user can change yield notes', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

/* ---------- Aktarım ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Notes of the old system were imported', N'> 0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) > 0, 1, 0)
FROM   [contract].[YieldNotes] AS N
WHERE  N.[YieldNoteID] < 1000001
AND    N.[Active] = 1;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Every active note has active rows', N'0 without', CONCAT(COUNT(*), N' without'), IIF(COUNT(*) = 0, 1, 0)
FROM   [contract].[YieldNotes] AS N
WHERE  N.[Active] = 1
AND    NOT EXISTS (SELECT 1 FROM [contract].[YieldNoteItems] AS I
                   WHERE I.[YieldNoteID] = N.[YieldNoteID] AND I.[Active] = 1);

/* ---------- Denenecek kontrat: en az iki odası ve paylaşımda başka bir operatörü olan en yenisi ---------- */
SELECT TOP (1) @ContractID = C.[ContractID], @OwnerID = C.[OperatorID], @OperatorID = S.[OperatorID],
               @DateFrom = R.[DateFrom], @OutsideDate = DATEADD(DAY, -1, R.[DateFrom]), @RoomIDs = K.[RoomIDs],
               @RoomID = K.[RoomID]
FROM   [contract].[Contracts] AS C
       INNER JOIN [contract].[ContractShares] AS S
               ON  S.[ContractID] = C.[ContractID]
               AND S.[Active] = 1
               AND S.[OperatorID] <> C.[OperatorID]
       CROSS APPLY (SELECT MIN(X.[DateFrom]) AS [DateFrom]
                    FROM   [contract].[ContractRevisions] AS X
                    WHERE  X.[ContractID] = C.[ContractID]
                    AND    X.[Active] = 1) AS R
       CROSS APPLY (SELECT STRING_AGG(CONVERT(varchar(max), X.[RoomID]), ',') AS [RoomIDs], COUNT(*) AS [Rooms],
                           MIN(X.[RoomID]) AS [RoomID]
                    FROM  (SELECT DISTINCT Y.[RoomID]
                           FROM   [contract].[ContractRevisions] AS V
                                  INNER JOIN [contract].[ContractRooms] AS Y
                                          ON  Y.[RevisionID] = V.[RevisionID]
                                          AND Y.[Active] = 1
                           WHERE  V.[ContractID] = C.[ContractID]
                           AND    V.[Active] = 1) AS X) AS K
WHERE  C.[Active] = 1
AND    K.[Rooms] >= 2
AND    EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS V
               WHERE V.[ContractID] = C.[ContractID] AND V.[Active] = 1 AND V.[DateFrom] = R.[DateFrom]
               AND   V.[Status] = 1)
ORDER BY C.[ContractID] DESC, S.[OperatorID];
SET @OperatorIDs = CONVERT(varchar(20), @OperatorID);
SELECT @OtherRoom = CONVERT(varchar(20), MAX(K.[RoomID]) + 1) FROM [common].[Rooms] AS K;

INSERT @Results VALUES (N'There is a contract to try', N'yes', IIF(@ContractID IS NULL, N'no', N'yes'),
                        IIF(@ContractID IS NULL, 0, 1));

/* ---------- Kurallar: hata transaction'ı da geri alır, bu yüzden her biri kendi transaction'ındadır ---------- */
DECLARE @Case int = 1;
WHILE @Case <= 4
BEGIN
    DECLARE @CaseText  nvarchar(480) = IIF(@Case = 1, N'', N'T041');
    DECLARE @CaseFrom  date          = IIF(@Case = 2, @OutsideDate, @DateFrom);
    DECLARE @CaseRooms varchar(max)  = IIF(@Case = 3, @OtherRoom, @RoomIDs);
    SET @Message = NULL;
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE [system].[SystemParameters] SET [IntValue] = IIF(@Case = 4, 0, 1) WHERE [Code] = 'ContractEntryOpen';
        EXECUTE [contract].[CrudYieldNotes] @YieldNoteID = 0, @ContractID = @ContractID, @DateFrom = @CaseFrom,
                @DateTo = @DateFrom, @SalesFrom = @DateFrom, @SalesTo = @DateFrom, @Notes = @CaseText,
                @RoomIDs = @CaseRooms, @UserId = @User, @UserTerminal = 'T041', @Request = 'CREATE';
    END TRY
    BEGIN CATCH
        SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT @Results
    SELECT CHOOSE(@Case, N'A note without text is refused', N'A day outside the contract is refused',
                  N'A room of another contract is refused', N'Nothing is saved while the entry is closed'),
           IIF(@Case = 4, N'50422', N'50400'), ISNULL(LEFT(@Message, 400), N'saved'),
           IIF(@Message LIKE IIF(@Case = 4, N'50422%', N'50400%'), 1, 0);
    SET @Case += 1;
END;

/* ---------- Kayıt ---------- */
SET @Message = NULL;
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    INSERT @Saved
    EXECUTE [contract].[CrudYieldNotes] @YieldNoteID = 0, @ContractID = @ContractID, @DateFrom = @DateFrom,
            @DateTo = @DateFrom, @SalesFrom = @DateFrom, @SalesTo = @DateFrom, @Notes = N'T041', @RoomIDs = @RoomIDs,
            @OperatorIDs = @OperatorIDs, @UserId = @User, @UserTerminal = 'T041', @Request = 'CREATE';
    SELECT @NoteID = MAX(S.[ItemID]) FROM @Saved AS S;

    INSERT @List EXECUTE [contract].[GetYieldNotesList] @UserId = @User, @ContractID = @ContractID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The operator of the contract is added to the note', N'2 operators, stay, with user',
           CONCAT(MAX(X.[N]), N' operators, ', MAX(IIF(L.[ApplicationID] = 14129, N'stay', N'arrival')),
                  IIF(MAX(L.[UpdatedByName]) <> N'', N', with user', N'')),
           IIF(MAX(X.[N]) = 2 AND MAX(X.[Own]) = 1 AND MAX(L.[ApplicationID]) = 14129
               AND MAX(L.[UpdatedByName]) <> N'', 1, 0)
    FROM   @List AS L
           CROSS APPLY (SELECT COUNT(*) AS [N], MAX(IIF(S.[value] = CONVERT(varchar(20), @OwnerID), 1, 0)) AS [Own]
                        FROM   STRING_SPLIT(L.[OperatorIDs], ',') AS S) AS X
    WHERE  L.[YieldNoteID] = @NoteID;

    DECLARE @OneRoom varchar(20) = CONVERT(varchar(20), @RoomID);
    EXECUTE [contract].[CrudYieldNotes] @YieldNoteID = @NoteID, @ContractID = @ContractID, @Notes = N'T041 changed',
            @RoomIDs = @OneRoom, @OperatorIDs = '', @UserId = @User, @UserTerminal = 'T041', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A smaller selection closes the other rows', N'1 active',
           CONCAT(SUM(IIF(I.[Active] = 1, 1, 0)), N' active'),
           IIF(SUM(IIF(I.[Active] = 1, 1, 0)) = 1, 1, 0)
    FROM   [contract].[YieldNoteItems] AS I
    WHERE  I.[YieldNoteID] = @NoteID;

    EXECUTE [contract].[CrudYieldNotes] @YieldNoteID = @NoteID, @ContractID = @ContractID, @RoomIDs = @RoomIDs,
            @UserId = @User, @UserTerminal = 'T041', @Request = 'UPDATE';
    DELETE FROM @List;
    INSERT @List EXECUTE [contract].[GetYieldNotesList] @UserId = @User, @ContractID = @ContractID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A field that is not sent does not change', N'T041 changed, all rooms',
           CONCAT(MAX(L.[Notes]), IIF(MAX(LEN(L.[RoomIDs])) = LEN(@RoomIDs), N', all rooms', N', other rooms')),
           IIF(MAX(L.[Notes]) = N'T041 changed' AND MAX(LEN(L.[RoomIDs])) = LEN(@RoomIDs), 1, 0)
    FROM   @List AS L
    WHERE  L.[YieldNoteID] = @NoteID;

    EXECUTE [contract].[CrudYieldNotes] @YieldNoteID = @NoteID, @UserId = @User, @UserTerminal = 'T041',
            @Request = 'DELETE';
    DELETE FROM @List;
    INSERT @List EXECUTE [contract].[GetYieldNotesList] @UserId = @User, @ContractID = @ContractID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A deleted note is not listed', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
    FROM   @List AS L
    WHERE  L.[YieldNoteID] = @NoteID;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH;

IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'Saving finished without an error', N'none', ISNULL(LEFT(@Message, 400), N'none'),
                        IIF(@Message IS NULL, 1, 0));
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The entry is as it was before the test', @WasOpen, ISNULL(MAX(P.[IntValue]), 0),
       IIF(ISNULL(MAX(P.[IntValue]), 0) = @WasOpen, 1, 0)
FROM   [system].[SystemParameters] AS P
WHERE  P.[Code] = 'ContractEntryOpen';

SELECT R.[TestNo], IIF(R.[Passed] = 1, 'OK', 'FAILED') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T041: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T041: all ', @Total, N' tests passed.');
GO
