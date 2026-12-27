/* ============================================================================
   HappyVerse - SQL kabul testi T042: İki kontratı kapsayan stop sale'in yanıtı (Sql\107)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi ve silme süresi yalnızca o transaction'ın içinde değişir. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T042_contract_stop_sale_answer.sql
   Kapsam:
     - "Bütün bekleyenler" yanıtı yalnızca seçili satırın kontratına işler, öteki kontrat beklemede kalır
     - Onaylanan kontratın günü kapanır; öteki kontrat sonra ayrı yanıtlanır, ilk yanıt değişmez
     - Kurallar: yanıtlanmış ve yeni gönderilmiş stop sale yanıtlanamaz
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
DECLARE @Message nvarchar(4000);
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @User    int = (SELECT MIN(U.[UsersID])
                        FROM   [system].[Users] AS U
                        WHERE  EXISTS (SELECT 1
                                       FROM   [system].[UserGrantRows](U.[UsersID]) AS G
                                       WHERE  G.[Form] = 10247
                                       AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @HotelID     int;
DECLARE @Day         date;
DECLARE @ContractA   int;
DECLARE @RoomA       int;
DECLARE @OperatorA   int;
DECLARE @ContractB   int;
DECLARE @RoomB       int;
DECLARE @OperatorB   int;
DECLARE @ActionID    int;
DECLARE @ItemA       int;
DECLARE @ItemB       int;
DECLARE @ItemsJson   nvarchar(max);

INSERT @Results VALUES (N'A user can answer stop sales', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

/* ---------- Aynı otelin, aynı gün yayında olan iki kontratı; her birinden kendi satırı olan bir oda ve operatör.
              Ortak odaya bağlı odalar alınmaz: işlem onların satırına değil ortak odanınkine yazılır. ---------- */
SELECT C.[HotelID], C.[ContractID], MAX(R.[DateFrom]) AS [DateFrom], MAX(R.[DateTo]) AS [DateTo],
       MAX(R.[RevisionID]) AS [RevisionID]
INTO   #Contracts
FROM   [contract].[Contracts] AS C
       INNER JOIN [contract].[ContractRevisions] AS R
               ON  R.[ContractID] = C.[ContractID]
               AND R.[Active] = 1
               AND R.[Status] = 1
WHERE  C.[Active] = 1
GROUP BY C.[HotelID], C.[ContractID]
HAVING COUNT(*) = 1;

SELECT TOP (1) @HotelID = A.[HotelID], @ContractA = A.[ContractID], @RoomA = X.[RoomID], @OperatorA = X.[OperatorID],
               @ContractB = B.[ContractID], @RoomB = Y.[RoomID], @OperatorB = Y.[OperatorID], @Day = D.[Day]
FROM   #Contracts AS A
       INNER JOIN #Contracts AS B
               ON  B.[HotelID] = A.[HotelID]
               AND B.[ContractID] > A.[ContractID]
               AND B.[DateFrom] <= A.[DateTo]
               AND B.[DateTo] >= A.[DateFrom]
       CROSS APPLY (SELECT IIF(A.[DateTo] < B.[DateTo], A.[DateTo], B.[DateTo]) AS [Day]) AS D
       CROSS APPLY (SELECT TOP (1) S.[RoomID], S.[OperatorID]
                    FROM   [contract].[ContractRoomShares] AS S
                           INNER JOIN [contract].[ContractRooms] AS K
                                   ON  K.[RevisionID] = A.[RevisionID]
                                   AND K.[RoomID] = S.[RoomID]
                                   AND K.[Active] = 1
                           INNER JOIN [common].[Rooms] AS O
                                   ON  O.[RoomID] = S.[RoomID]
                                   AND ISNULL(O.[CommonID], 0) IN (0, O.[RoomID])
                    WHERE  S.[ContractID] = A.[ContractID]
                    AND    S.[Active] = 1
                    AND    NOT EXISTS (SELECT 1 FROM [contract].[Allotments] AS L
                                       WHERE  L.[HotelID] = A.[HotelID]
                                       AND    L.[OperatorID] = S.[OperatorID]
                                       AND    L.[StayDate] = D.[Day]
                                       AND    L.[ContractID] = A.[ContractID]
                                       AND    L.[RoomID] = S.[RoomID]
                                       AND    L.[IsStopped] = 1)
                    ORDER BY S.[RoomID], S.[OperatorID]) AS X
       CROSS APPLY (SELECT TOP (1) S.[RoomID], S.[OperatorID]
                    FROM   [contract].[ContractRoomShares] AS S
                           INNER JOIN [contract].[ContractRooms] AS K
                                   ON  K.[RevisionID] = B.[RevisionID]
                                   AND K.[RoomID] = S.[RoomID]
                                   AND K.[Active] = 1
                    WHERE  S.[ContractID] = B.[ContractID]
                    AND    S.[Active] = 1
                    ORDER BY S.[RoomID], S.[OperatorID]) AS Y
ORDER BY D.[Day] DESC, A.[ContractID], B.[ContractID];

INSERT @Results VALUES (N'There are two contracts of a hotel to try', N'yes', IIF(@ContractA IS NULL, N'no', N'yes'),
                        IIF(@ContractA IS NULL, 0, 1));
SET @ItemsJson = CONCAT(N'[{"contractID":', @ContractA, N',"roomID":', @RoomA, N',"operatorID":', @OperatorA,
                        N'},{"contractID":', @ContractB, N',"roomID":', @RoomB, N',"operatorID":', @OperatorB, N'}]');

/* ---------- Kurallar: hata transaction'ı da geri alır, bu yüzden her biri kendi transaction'ındadır ---------- */
DECLARE @Case int = 1;
WHILE @Case <= 2
BEGIN
    SET @Message = NULL;
    DELETE FROM @Saved;
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';
        UPDATE [system].[SystemParameters] SET [IntValue] = IIF(@Case = 1, 15, 0)
        WHERE  [Code] = 'AllotmentUndoMinutes';
        INSERT @Saved
        EXECUTE [contract].[CrudAllotmentActions] @AllotmentActionID = 0, @HotelID = @HotelID, @TypeID = 14214,
                @DateFrom = @Day, @DateTo = @Day, @ItemsJson = @ItemsJson, @UserId = @User, @UserTerminal = 'T042',
                @Request = 'CREATE';
        SELECT @ActionID = MAX(S.[ItemID]) FROM @Saved AS S;
        SELECT @ItemA = MIN(I.[AllotmentActionItemID])
        FROM   [contract].[AllotmentActionItems] AS I
        WHERE  I.[AllotmentActionID] = @ActionID
        AND    I.[ContractID] = @ContractA;
        IF @Case = 2
            EXECUTE [contract].[CrudAllotmentActionItems] @AllotmentActionItemID = @ItemA, @Confirmation = 1,
                    @UserId = @User, @UserTerminal = 'T042', @Request = 'UPDATE';
        EXECUTE [contract].[CrudAllotmentActionItems] @AllotmentActionItemID = @ItemA, @Confirmation = 3,
                @UserId = @User, @UserTerminal = 'T042', @Request = 'UPDATE';
    END TRY
    BEGIN CATCH
        SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT @Results
    SELECT CHOOSE(@Case, N'A stop sale that was just sent cannot be answered', N'An answer cannot be changed'),
           CHOOSE(@Case, N'50422', N'50409'), ISNULL(LEFT(@Message, 400), N'saved'),
           IIF(@Message LIKE CHOOSE(@Case, N'50422%', N'50409%'), 1, 0);
    SET @Case += 1;
END;

/* ---------- Yanıt ---------- */
SET @Message = NULL;
DELETE FROM @Saved;
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';
    UPDATE [system].[SystemParameters] SET [IntValue] = 0 WHERE [Code] = 'AllotmentUndoMinutes';

    INSERT @Saved
    EXECUTE [contract].[CrudAllotmentActions] @AllotmentActionID = 0, @HotelID = @HotelID, @TypeID = 14214,
            @DateFrom = @Day, @DateTo = @Day, @ItemsJson = @ItemsJson, @UserId = @User, @UserTerminal = 'T042',
            @Request = 'CREATE';
    SELECT @ActionID = MAX(S.[ItemID]) FROM @Saved AS S;
    SELECT @ItemA = MIN(IIF(I.[ContractID] = @ContractA, I.[AllotmentActionItemID], NULL)),
           @ItemB = MIN(IIF(I.[ContractID] = @ContractB, I.[AllotmentActionItemID], NULL))
    FROM   [contract].[AllotmentActionItems] AS I
    WHERE  I.[AllotmentActionID] = @ActionID;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The stop sale waits in both contracts and closes nothing yet', N'2 contracts, 0 answered, open',
           CONCAT(I.[Contracts], N' contracts, ', I.[Answered], N' answered, ',
                  IIF(L.[Stopped] = 1, N'closed', N'open')),
           IIF(I.[Contracts] = 2 AND I.[Answered] = 0 AND L.[Stopped] = 0, 1, 0)
    FROM  (SELECT COUNT(DISTINCT X.[ContractID]) AS [Contracts], COUNT(NULLIF(X.[Confirmation], 0)) AS [Answered]
           FROM   [contract].[AllotmentActionItems] AS X
           WHERE  X.[AllotmentActionID] = @ActionID) AS I
           CROSS JOIN (SELECT ISNULL(MAX(CONVERT(int, X.[IsStopped])), 0) AS [Stopped]
                       FROM   [contract].[Allotments] AS X
                       WHERE  X.[HotelID] = @HotelID AND X.[OperatorID] = @OperatorA AND X.[StayDate] = @Day
                       AND    X.[ContractID] = @ContractA AND X.[RoomID] = @RoomA) AS L;

    EXECUTE [contract].[CrudAllotmentActionItems] @AllotmentActionItemID = @ItemA, @AllotmentActionID = @ActionID,
            @AllItems = 1, @Confirmation = 1, @UserId = @User, @UserTerminal = 'T042', @Request = 'UPDATE';

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'All waiting rows: only the contract of the selected row is answered', N'confirmed | waiting',
           CONCAT(IIF(V.[A] = 1 AND V.[LastA] = 1, N'confirmed', N'other'), N' | ',
                  IIF(V.[LastB] = 0, N'waiting', N'other')),
           IIF(V.[A] = 1 AND V.[LastA] = 1 AND V.[LastB] = 0, 1, 0)
    FROM  (SELECT MIN(IIF(I.[ContractID] = @ContractA, I.[Confirmation], NULL)) AS [A],
                  MAX(IIF(I.[ContractID] = @ContractA, I.[Confirmation], NULL)) AS [LastA],
                  MAX(IIF(I.[ContractID] = @ContractB, I.[Confirmation], NULL)) AS [LastB]
           FROM   [contract].[AllotmentActionItems] AS I
           WHERE  I.[AllotmentActionID] = @ActionID) AS V;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The day of the confirmed contract is closed', N'closed',
           IIF(ISNULL(MAX(CONVERT(int, L.[IsStopped])), 0) = 1, N'closed', N'open'),
           ISNULL(MAX(CONVERT(int, L.[IsStopped])), 0)
    FROM   [contract].[Allotments] AS L
    WHERE  L.[HotelID] = @HotelID
    AND    L.[OperatorID] = @OperatorA
    AND    L.[StayDate] = @Day
    AND    L.[ContractID] = @ContractA
    AND    L.[RoomID] = @RoomA;

    EXECUTE [contract].[CrudAllotmentActionItems] @AllotmentActionItemID = @ItemB, @AllotmentActionID = @ActionID,
            @AllItems = 1, @Confirmation = 3, @UserId = @User, @UserTerminal = 'T042', @Request = 'UPDATE';

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The other contract gets its own answer', N'0 different', CONCAT(COUNT(*), N' different'),
           IIF(COUNT(*) = 0, 1, 0)
    FROM   [contract].[AllotmentActionItems] AS I
    WHERE  I.[AllotmentActionID] = @ActionID
    AND    I.[Confirmation] <> IIF(I.[ContractID] = @ContractA, 1, 3);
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
    SET @Message = CONCAT(N'T042: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T042: all ', @Total, N' tests passed.');
GO
