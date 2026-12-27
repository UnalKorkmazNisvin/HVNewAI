/* ============================================================================
   HappyVerse - SQL kabul testi T039: Kontrat aksiyonlarının girişi (Sql\102)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T039_contract_action_entry.sql
   Kapsam:
     - Metinler   : pencerenin metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Öneri      : yeni aksiyonda kontratın bütün odaları ve operatörleri işaretli gelir
     - Kayıt      : kart, odalar, operatörler, ödemeler ve birleşmeyen aksiyonlar tek kayıtta yazılır
     - Bağlılık   : karttakiyle aynı değer operatöre yazılmaz; kart değişince operatör de değişir
     - Kurallar   : başka kontratın odası ve aksiyonu 400, EB dışında ödeme 422, onaylı çakışma 409, eski sürüm 409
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
DECLARE @Message nvarchar(4000);

/* ---------- Metinler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Caption ', V.[CaptionID]), V.[NameEN], ISNULL(N.TextEN, N'missing'),
       IIF(N.TextEN = V.[NameEN] AND N.TextUser <> N'', 1, 0)
FROM  (VALUES (14091, N'Stay Starts'), (14092, N'Stay Ends'), (10939, N'Payment Rate'), (22350, N'Payment Date'),
              (22079, N'Taken Method'), (22227, N'Export Order'), (23333, N'Overlapping'))
       AS V ([CaptionID], [NameEN])
       LEFT JOIN [system].[Captions] AS C
              ON  C.[CaptionID] = V.[CaptionID]
              AND C.[CaptionType] = 1003
              AND C.[Active] = 1
       OUTER APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS N;

/* ---------- Kullanıcı ve kontrat ---------- */
DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  EXISTS (SELECT 1
                                    FROM   [system].[UserGrantRows](U.[UsersID]) AS G
                                    WHERE  G.[Form] = 10244
                                    AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @WasOpen    int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                  WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @Rooms      TABLE ([ActionRoomID] int, [ActionID] int, [RoomID] int, [ContractCode] varchar(40),
                           [RoomName] nvarchar(max), [IsApplied] int, [RowVersion] bigint);
DECLARE @Operators  TABLE ([ActionOperatorID] int, [ActionID] int, [OperatorID] int, [OperatorCode] nvarchar(100),
                           [OperatorName] nvarchar(max), [IsBuying] int, [IsSelling] int, [IsExporting] int,
                           [Amount] numeric(15, 2), [Calculation] int, [CalculationEx] int, [DateFrom] date,
                           [DateTo] date, [SalesFrom] date, [SalesTo] date, [IsOwn] int, [RowVersion] bigint);
DECLARE @Saved      TABLE ([ItemID] int, [RequestResult] int);
DECLARE @ContractID int;
DECLARE @OtherID    int;
DECLARE @OperatorID int;
DECLARE @SecondID   int;
DECLARE @RoomID     int;
DECLARE @FirstID    int;
DECLARE @ActionID   int;
DECLARE @OldVersion bigint;
DECLARE @OpJson     nvarchar(max);
DECLARE @PayJson    nvarchar(max);
DECLARE @RoomJson   nvarchar(max);
DECLARE @ComboJson  nvarchar(max);

INSERT @Results VALUES (N'A user can delete actions', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

-- Kaynak: en az iki operatörü, iki odası ve bir aksiyonu olan en yeni kontrat.
SELECT TOP (1) @ContractID = C.[ContractID]
FROM   [contract].[Contracts] AS C
WHERE  C.[Active] = 1
AND    2 <= (SELECT COUNT(*) FROM [contract].[ContractOperators]() AS O WHERE O.[ContractID] = C.[ContractID])
AND    2 <= (SELECT COUNT(DISTINCT X.[RoomID])
             FROM   [contract].[ContractRevisions] AS R
                    INNER JOIN [contract].[ContractRooms] AS X
                            ON  X.[RevisionID] = R.[RevisionID]
                            AND X.[Active] = 1
             WHERE  R.[ContractID] = C.[ContractID]
             AND    R.[Active] = 1)
AND    EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
               WHERE A.[ContractID] = C.[ContractID] AND A.[Active] = 1)
ORDER BY C.[ContractID] DESC;

SELECT @FirstID = MIN(A.[ActionID]) FROM [contract].[ContractActions] AS A
WHERE  A.[ContractID] = @ContractID AND A.[Active] = 1;
SELECT @OtherID = MIN(A.[ActionID]) FROM [contract].[ContractActions] AS A
WHERE  A.[ContractID] <> @ContractID AND A.[Active] = 1;

INSERT @Results VALUES (N'There is a contract to try', N'yes', IIF(@ContractID IS NULL, N'no', N'yes'),
                        IIF(@ContractID IS NULL, 0, 1));

/* ---------- Öneri ---------- */
INSERT @Rooms
EXECUTE [contract].[GetContractActionRoomsList] @UserId = @User, @ContractID = @ContractID;
INSERT @Operators
EXECUTE [contract].[GetContractActionOperatorsList] @UserId = @User, @ContractID = @ContractID;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'A new action starts with all rooms', N'2 or more | all applied',
       CONCAT(COUNT(*), N' | ', SUM(R.[IsApplied])), IIF(COUNT(*) >= 2 AND COUNT(*) = SUM(R.[IsApplied]), 1, 0)
FROM   @Rooms AS R;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'and with all operators on both sides, without own values', N'2 or more | 0 own',
       CONCAT(COUNT(*), N' | ', SUM(O.[IsOwn]), N' own'),
       IIF(COUNT(*) >= 2 AND MIN(O.[IsBuying] + O.[IsSelling] + O.[IsExporting]) = 3 AND SUM(O.[IsOwn]) = 0, 1, 0)
FROM   @Operators AS O;

SELECT @OperatorID = MIN(O.[OperatorID]), @SecondID = MAX(O.[OperatorID]) FROM @Operators AS O;
SELECT @RoomID = MIN(R.[RoomID]) FROM @Rooms AS R;
SET @RoomJson  = CONCAT(N'[', @RoomID, N']');
SET @ComboJson = CONCAT(N'[', @FirstID, N']');
SET @OpJson    = CONCAT(N'[{"OperatorID":', @OperatorID, N',"IsBuying":1,"IsSelling":1,"IsExporting":1,"Amount":12.5,',
                        N'"DateFrom":"2031-05-10","DateTo":"2031-10-31"},{"OperatorID":', @SecondID,
                        N',"IsBuying":0,"IsSelling":1,"IsExporting":0}]');
SET @PayJson   = CONCAT(N'[{"OperatorID":', @OperatorID, N',"IsBuying":1,"PaymentRate":25,',
                        N'"PaymentDate":"2031-02-01"},{"OperatorID":', @SecondID, N',"IsBuying":0,"PaymentRate":50}]');

/* ---------- Kayıt ---------- */
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    INSERT @Saved
    EXECUTE [contract].[CrudContractActions] @ActionID = 0, @ContractID = @ContractID, @CategoryID = 14108,
            @DateFrom = '20310501', @DateTo = '20311031', @SalesFrom = '20310101', @SalesTo = '20310301',
            @PaymentDate = '20310320', @PaymentRate = 50, @Amount = 10, @Notes = N'T039', @Rooms = @RoomJson,
            @Operators = @OpJson, @Payments = @PayJson, @Combos = @ComboJson, @UserId = @User, @UserTerminal = 'T039',
            @Request = 'CREATE';
    SELECT @ActionID = S.[ItemID] FROM @Saved AS S;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Card, rooms, operators, payments and combinations are saved together', N'1 | 2 | 1 | 1',
           CONCAT(V.[Rooms], N' | ', V.[Operators], N' | ', V.[Payments], N' | ', V.[Combos]),
           IIF(V.[Rooms] = 1 AND V.[Operators] = 2 AND V.[Payments] = 1 AND V.[Combos] = 1, 1, 0)
    FROM  (SELECT (SELECT COUNT(*) FROM [contract].[ContractActionRooms] AS X
                   WHERE X.[ActionID] = @ActionID AND X.[RoomID] = @RoomID AND X.[Active] = 1) AS [Rooms],
                  (SELECT COUNT(*) FROM [contract].[ContractActionOperators] AS X
                   WHERE X.[ActionID] = @ActionID AND X.[Active] = 1) AS [Operators],
                  (SELECT COUNT(*) FROM [contract].[ContractActionPayments] AS X
                   WHERE  X.[ActionID] = @ActionID AND X.[OperatorID] = @OperatorID AND X.[IsBuying] = 1
                   AND    X.[PaymentRate] = 25 AND X.[Active] = 1
                   AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractActionPayments] AS Y
                                      WHERE  Y.[ActionID] = @ActionID AND Y.[OperatorID] = @SecondID
                                      AND    Y.[Active] = 1)) AS [Payments],
                  (SELECT COUNT(*) FROM [contract].[ContractActionCombos] AS X
                   WHERE  X.[ActionID] = @FirstID AND X.[OtherActionID] = @ActionID AND X.[Active] = 1) AS [Combos])
           AS V;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Only the values that differ from the card belong to the operator', N'12.50 | 2031-05-10 | card',
           CONCAT(X.[Amount], N' | ', X.[DateFrom], N' | ', ISNULL(CONVERT(varchar(10), X.[DateTo], 23), 'card')),
           IIF(X.[Amount] = 12.5 AND X.[DateFrom] = '20310510' AND X.[DateTo] IS NULL, 1, 0)
    FROM   [contract].[ContractActionOperators] AS X
    WHERE  X.[ActionID] = @ActionID AND X.[OperatorID] = @OperatorID AND X.[Active] = 1;

    -- Kart değişir; işareti kaldırılan operatör ödemesiyle çıkar, verilmeyen parça (birleşme) durur.
    SELECT @OldVersion = CONVERT(bigint, A.[Version]) FROM [contract].[ContractActions] AS A
    WHERE  A.[ActionID] = @ActionID;
    SELECT @RoomJson = CONCAT(N'[', STRING_AGG(CONVERT(nvarchar(max), R.[RoomID]), N','), N']') FROM @Rooms AS R;
    SET @OpJson = CONCAT(N'[{"OperatorID":', @OperatorID, N',"IsBuying":0,"IsSelling":0}]');
    EXECUTE [contract].[CrudContractActions] @ActionID = @ActionID, @DateTo = '20311115', @Amount = 11,
            @Rooms = @RoomJson, @Operators = @OpJson, @RowVersion = @OldVersion, @UserId = @User,
            @UserTerminal = 'T039', @Request = 'UPDATE';

    DELETE FROM @Operators;
    INSERT @Operators
    EXECUTE [contract].[GetContractActionOperatorsList] @UserId = @User, @ActionID = @ActionID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An operator without own values follows the card', N'11.00 | 2031-11-15 | 0',
           CONCAT(O.[Amount], N' | ', O.[DateTo], N' | ', O.[IsOwn]),
           IIF(O.[Amount] = 11 AND O.[DateTo] = '20311115' AND O.[IsOwn] = 0 AND O.[IsBuying] = 0, 1, 0)
    FROM   @Operators AS O
    WHERE  O.[OperatorID] = @SecondID;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An unmarked operator leaves with its payments; the combinations stay',
           CONCAT(V.[AllRooms], N' | 0 | 0 | 1'),
           CONCAT(V.[Rooms], N' | ', V.[Operators], N' | ', V.[Payments], N' | ', V.[Combos]),
           IIF(V.[Rooms] = V.[AllRooms] AND V.[Operators] = 0 AND V.[Payments] = 0 AND V.[Combos] = 1, 1, 0)
    FROM  (SELECT (SELECT COUNT(*) FROM @Rooms) AS [AllRooms],
                  (SELECT COUNT(*) FROM [contract].[ContractActionRooms] AS X
                   WHERE X.[ActionID] = @ActionID AND X.[Active] = 1) AS [Rooms],
                  (SELECT COUNT(*) FROM [contract].[ContractActionOperators] AS X
                   WHERE X.[ActionID] = @ActionID AND X.[OperatorID] = @OperatorID AND X.[Active] = 1) AS [Operators],
                  (SELECT COUNT(*) FROM [contract].[ContractActionPayments] AS X
                   WHERE X.[ActionID] = @ActionID AND X.[Active] = 1) AS [Payments],
                  (SELECT COUNT(*) FROM [contract].[ContractActionCombos] AS X
                   WHERE X.[OtherActionID] = @ActionID AND X.[Active] = 1) AS [Combos]) AS V;

    EXECUTE [contract].[CrudContractActions] @ActionID = @ActionID, @Combos = N'[]', @UserId = @User,
            @UserTerminal = 'T039', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An empty list clears the combinations', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
    FROM   [contract].[ContractActionCombos] AS X
    WHERE  X.[OtherActionID] = @ActionID AND X.[Active] = 1;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'Saving finished without an error', N'none', ISNULL(LEFT(@Message, 400), N'none'),
                        IIF(@Message IS NULL, 1, 0));

/* ---------- Kurallar: her biri ayrı transaction'da; hata transaction'ı bitirir ---------- */
SET @OpJson = CONCAT(N'[{"OperatorID":', @OperatorID, N',"IsBuying":1,"IsSelling":1}]');
DECLARE @Error int;

SET @Error = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';
    EXECUTE [contract].[CrudContractActions] @ActionID = 0, @ContractID = @ContractID, @CategoryID = 14108,
            @DateFrom = '20310501', @DateTo = '20311031', @SalesFrom = '20310101', @SalesTo = '20310301',
            @Rooms = N'[-1]', @UserId = @User, @UserTerminal = 'T039', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'A room of another contract is refused', N'50400', @Error, IIF(@Error = 50400, 1, 0));

SET @Error     = 0;
SET @ComboJson = CONCAT(N'[', @OtherID, N']');
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';
    EXECUTE [contract].[CrudContractActions] @ActionID = 0, @ContractID = @ContractID, @CategoryID = 14108,
            @DateFrom = '20310501', @DateTo = '20311031', @SalesFrom = '20310101', @SalesTo = '20310301',
            @Combos = @ComboJson, @UserId = @User, @UserTerminal = 'T039', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An action of another contract is refused', N'50400', @Error, IIF(@Error = 50400, 1, 0));

SET @Error = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';
    EXECUTE [contract].[CrudContractActions] @ActionID = 0, @ContractID = @ContractID, @CategoryID = 14116,
            @DateFrom = '20310501', @DateTo = '20311031', @SalesFrom = '20310101', @SalesTo = '20310301',
            @Payments = @PayJson, @UserId = @User, @UserTerminal = 'T039', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'Only early booking has payments', N'50422', @Error, IIF(@Error = 50422, 1, 0));

SET @Error = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';
    EXECUTE [contract].[CrudContractActions] @ActionID = 0, @ContractID = @ContractID, @CategoryID = 14108,
            @DateFrom = '20310501', @DateTo = '20311031', @SalesFrom = '20310101', @SalesTo = '20310301',
            @Operators = @OpJson, @Status = 1, @UserId = @User, @UserTerminal = 'T039', @Request = 'CREATE';
    EXECUTE [contract].[CrudContractActions] @ActionID = 0, @ContractID = @ContractID, @CategoryID = 14116,
            @DateFrom = '20310601', @DateTo = '20310630', @SalesFrom = '20310101', @SalesTo = '20310301',
            @Operators = @OpJson, @Status = 1, @UserId = @User, @UserTerminal = 'T039', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An approved action cannot overlap with another one', N'50409', @Error,
                        IIF(@Error = 50409, 1, 0));

SET @Error = 0;
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';
    EXECUTE [contract].[CrudContractActions] @ActionID = @FirstID, @Rooms = N'[]', @RowVersion = 1, @UserId = @User,
            @UserTerminal = 'T039', @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
INSERT @Results VALUES (N'An old row version is refused', N'50409', @Error, IIF(@Error = 50409, 1, 0));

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
    SET @Message = CONCAT(N'T039: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T039: all ', @Total, N' tests passed.');
GO
