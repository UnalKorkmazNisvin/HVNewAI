/* ============================================================================
   HappyVerse - SQL kabul testi T040: Fiyat geçmişi ve ortalama fiyatlar (Sql\122, 123)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T040_contract_rate_history.sql
   Kapsam:
     - Metinler : pencerelerin metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Ortalama : toplamlar hücrelerden yeniden hesaplananla aynıdır; ortak fiyatlı dönemlerin günleri de sayılır
     - Geçmiş   : ilk satır ekrandaki fiyattır; değeri değişmeyen kayıt gelmez; değişikliği yapan görünür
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
SELECT CONCAT(N'Caption: ', V.[NameEN]), N'EN and TR', ISNULL(C.[TextTR], N'missing'),
       IIF(ISNULL(C.[TextTR], N'') NOT IN (N'', V.[NameEN]), 1, 0)
FROM  (VALUES (N'Price History'), (N'Average Rates'), (N'Sales per Period'), (N'Turnover per Day'),
              (N'Turnover per Person'), (N'Total Turnover'), (N'Average Price')) AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Kullanıcı ve kontrat ---------- */
DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  EXISTS (SELECT 1
                                    FROM   [system].[UserGrantRows](U.[UsersID]) AS G
                                    WHERE  G.[Form] = 10243
                                    AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @WasOpen  int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                                WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @Averages TABLE ([ContractRoomID] int, [ContractCode] varchar(20), [RoomName] nvarchar(max), [Allotment] int,
                         [StandardBeds] int, [Beds] int, [PeriodID] int, [Code] varchar(10), [DateFrom] date,
                         [DateTo] date, [Days] int, [UnitRate] numeric(15, 2), [DayTurnover] numeric(19, 2),
                         [PeriodTurnover] numeric(19, 2), [RoomPersonTurnover] numeric(19, 2),
                         [RoomAverage] numeric(19, 2), [RoomTurnover] numeric(19, 2), [TotalDays] int,
                         [TotalTurnover] numeric(19, 2), [TotalRooms] int, [TotalBeds] int,
                         [AverageRate] numeric(19, 2), [PersonTurnover] numeric(19, 2));
DECLARE @History  TABLE ([HistoryNo] int, [ChangedAt] datetime2(7), [IsOld] int, [UserName] nvarchar(200),
                         [UserTerminal] varchar(60), [BaseRate] numeric(15, 2), [BaseFormula] varchar(20),
                         [UnitRate] numeric(15, 2), [AdultMultiply] numeric(8, 3), [ChildMultiply] numeric(7, 3),
                         [AdultRate] numeric(15, 3), [ChildRate] numeric(15, 3), [TotalRate] numeric(15, 3));
DECLARE @ContractID int;
DECLARE @RevisionID int;
DECLARE @RoomID     int;
DECLARE @PeriodID   int;
DECLARE @PaxID      int;
DECLARE @RateID     int;
DECLARE @OldPrice   numeric(15, 2);
DECLARE @NewPrice   numeric(15, 2);
DECLARE @OldTotal   numeric(15, 3);

INSERT @Results VALUES (N'A user can change prices', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

-- Fiyatı ortak dönemi, kontenjanı ve formülsüz fiyatlı odası olan en yeni revizyon.
SELECT TOP (1) @RevisionID = R.[RevisionID], @ContractID = R.[ContractID]
FROM   [contract].[ContractRevisions] AS R
       INNER JOIN [contract].[Contracts] AS C
               ON  C.[ContractID] = R.[ContractID]
               AND C.[Active] = 1
WHERE  R.[Active] = 1
AND    EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
               WHERE P.[RevisionID] = R.[RevisionID] AND P.[Active] = 1 AND P.[MainPeriodID] IS NOT NULL)
AND    EXISTS (SELECT 1
               FROM   [contract].[ContractRooms] AS X
                      INNER JOIN [contract].[ContractRates] AS T
                              ON  T.[ContractRoomID] = X.[ContractRoomID]
                              AND T.[Active] = 1
                              AND T.[UnitRate] > 0
                              AND T.[BaseFormula] IS NULL
               WHERE  X.[RevisionID] = R.[RevisionID]
               AND    X.[Active] = 1
               AND    X.[BaseRoomID] IS NULL
               AND    X.[BaseFormula] = ''
               AND    X.[Allotment] > 0
               AND    X.[StandardBeds] > 0
               AND    EXISTS (SELECT 1 FROM [contract].[ContractRoomPaxes] AS K
                              WHERE  K.[ContractRoomID] = X.[ContractRoomID] AND K.[Active] = 1
                              AND    K.[AdultMultiply] > 0))
ORDER BY R.[RevisionID] DESC;

SELECT TOP (1) @RoomID = X.[ContractRoomID], @PeriodID = T.[PeriodID], @RateID = T.[RateID], @OldPrice = T.[UnitRate],
               @PaxID = K.[ContractPaxID]
FROM   [contract].[ContractRooms] AS X
       INNER JOIN [contract].[ContractRates] AS T
               ON  T.[ContractRoomID] = X.[ContractRoomID]
               AND T.[Active] = 1
       INNER JOIN [contract].[ContractRoomPaxes] AS K
               ON  K.[ContractRoomID] = X.[ContractRoomID]
               AND K.[Active] = 1
               AND K.[AdultMultiply] > 0
WHERE  X.[RevisionID] = @RevisionID
AND    X.[Active] = 1
AND    X.[BaseRoomID] IS NULL
AND    X.[BaseFormula] = ''
AND    T.[UnitRate] > 0
AND    T.[BaseFormula] IS NULL
ORDER BY X.[Order], T.[PeriodID], K.[PaxOrder];
SET @NewPrice = @OldPrice + 7;

INSERT @Results VALUES (N'There is a contract to try', N'yes', IIF(@RoomID IS NULL, N'no', N'yes'),
                        IIF(@RoomID IS NULL, 0, 1));
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Price changes of the old system were imported', N'> 0', CONVERT(nvarchar(20), H.[N]), IIF(H.[N] > 0, 1, 0)
FROM  (SELECT COUNT_BIG(*) AS [N] FROM [contract].[RateHistory]) AS H;

BEGIN TRY
    /* ---------- Ortalama ---------- */
    INSERT @Averages
    EXECUTE [contract].[GetContractAverageRatesList] @UserId = @User, @ContractID = @ContractID,
            @RevisionID = @RevisionID;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'All periods of the revision are counted, shared prices included', CONVERT(nvarchar(20), P.[Days]),
           CONVERT(nvarchar(20), A.[Days]), IIF(P.[Days] = A.[Days], 1, 0)
    FROM  (SELECT SUM(DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1) AS [Days]
           FROM   [contract].[ContractPeriods] AS P
           WHERE  P.[RevisionID] = @RevisionID
           AND    P.[Active] = 1) AS P
           CROSS JOIN (SELECT MAX(A.[TotalDays]) AS [Days] FROM @Averages AS A) AS A;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The turnover of the periods, of the rooms and the total are equal', CONVERT(nvarchar(40), T.[Total]),
           CONCAT(T.[Periods], N' | ', T.[Rooms]), IIF(T.[Total] = T.[Periods] AND T.[Total] = T.[Rooms], 1, 0)
    FROM  (SELECT (SELECT SUM(A.[UnitRate] * A.[Beds] * A.[Days]) FROM @Averages AS A) AS [Total],
                  (SELECT SUM(P.[V]) FROM (SELECT MAX(A.[PeriodTurnover]) AS [V] FROM @Averages AS A
                                           GROUP BY A.[PeriodID]) AS P) AS [Periods],
                  (SELECT SUM(R.[V]) FROM (SELECT MAX(A.[RoomTurnover]) AS [V] FROM @Averages AS A
                                           GROUP BY A.[ContractRoomID]) AS R) AS [Rooms]) AS T;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The average is weighted by beds and days', CONVERT(nvarchar(40), T.[Expected]),
           CONVERT(nvarchar(40), T.[Actual]), IIF(T.[Expected] = T.[Actual], 1, 0)
    FROM  (SELECT CONVERT(numeric(19, 2), SUM(A.[UnitRate] * A.[Beds] * A.[Days]) / SUM(A.[Beds] * A.[Days]))
                      AS [Expected], MAX(A.[AverageRate]) AS [Actual]
           FROM   @Averages AS A) AS T;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A period that shares a price shows that price', N'0 different', CONCAT(COUNT(*), N' different'),
           IIF(COUNT(*) = 0, 1, 0)
    FROM   @Averages AS A
           INNER JOIN [contract].[ContractPeriods] AS P
                   ON P.[PeriodID] = A.[PeriodID]
           INNER JOIN @Averages AS M
                   ON  M.[PeriodID] = P.[MainPeriodID]
                   AND M.[ContractRoomID] = A.[ContractRoomID]
    WHERE  M.[UnitRate] <> A.[UnitRate];

    /* ---------- Geçmiş ---------- */
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    DELETE FROM [contract].[RateHistory]
    WHERE  [ContractRoomID] = @RoomID AND [PeriodID] = @PeriodID AND [ContractPaxID] = 0;
    INSERT INTO [contract].[RateHistory]
           ([ContractRoomID], [PeriodID], [ContractPaxID], [ChangedAt], [UserID], [UserTerminal], [BaseRate],
            [BaseFormula], [UnitRate], [AdultMultiply], [ChildMultiply], [AdultRate], [ChildRate])
    VALUES (@RoomID, @PeriodID, 0, '2020-01-01', @User, 'T040', 0, '', 0, 0, 0, 0, 0),
           (@RoomID, @PeriodID, 0, '2020-01-02', @User, 'T040', 10, '', 10, 0, 0, 0, 0),
           (@RoomID, @PeriodID, 0, '2020-01-03', @User, 'T040', 10, '', 10, 0, 0, 0, 0),
           (@RoomID, @PeriodID, 0, '2020-01-04', @User, 'T040', 10, '*1.2', 12, 0, 0, 0, 0);

    INSERT @History
    EXECUTE [contract].[GetContractRateHistoryList] @UserId = @User, @ContractRoomID = @RoomID, @PeriodID = @PeriodID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The first row is the price on the screen', CONVERT(nvarchar(20), @OldPrice),
           CONVERT(nvarchar(20), MAX(IIF(H.[HistoryNo] = 1, H.[UnitRate], NULL))),
           IIF(MAX(IIF(H.[HistoryNo] = 1, H.[UnitRate], NULL)) = @OldPrice, 1, 0)
    FROM   @History AS H;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Empty and repeated old versions are not listed', N'2 old, 10.00 | 12.00',
           CONCAT(COUNT(*), N' old, ', MIN(H.[UnitRate]), N' | ', MAX(H.[UnitRate])),
           IIF(COUNT(*) = 2 AND MIN(H.[UnitRate]) = 10 AND MAX(H.[UnitRate]) = 12, 1, 0)
    FROM   @History AS H
    WHERE  H.[IsOld] = 1;

    SELECT @OldTotal = V.[TotalRate]
    FROM   [contract].[RoomPrices](@RevisionID) AS V
    WHERE  V.[ContractPaxID] = @PaxID
    AND    V.[PeriodID] = @PeriodID;
    DELETE FROM @History;
    INSERT @History
    EXECUTE [contract].[GetContractRateHistoryList] @UserId = @User, @ContractRoomID = @RoomID, @PeriodID = @PeriodID,
            @ContractPaxID = @PaxID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'So is the first row of a combination', CONVERT(nvarchar(20), @OldTotal),
           CONVERT(nvarchar(20), MAX(H.[TotalRate])), IIF(MAX(H.[TotalRate]) = @OldTotal, 1, 0)
    FROM   @History AS H
    WHERE  H.[HistoryNo] = 1;

    EXECUTE [contract].[CrudContractRates] @RateID = @RateID, @BaseRate = @NewPrice, @UserId = @User,
            @UserTerminal = 'T040', @Request = 'UPDATE';

    DELETE FROM @History;
    INSERT @History
    EXECUTE [contract].[GetContractRateHistoryList] @UserId = @User, @ContractRoomID = @RoomID, @PeriodID = @PeriodID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A new price is on top with its user', CONCAT(@NewPrice, N' T040 with name'),
           CONCAT(MAX(H.[UnitRate]), N' ', MAX(H.[UserTerminal]), IIF(MAX(H.[UserName]) <> N'', N' with name', N'')),
           IIF(MAX(H.[UnitRate]) = @NewPrice AND MAX(H.[UserTerminal]) = 'T040' AND MAX(H.[UserName]) <> N'', 1, 0)
    FROM   @History AS H
    WHERE  H.[HistoryNo] = 1;

    SELECT @OldTotal = V.[TotalRate]
    FROM   [contract].[RoomPrices](@RevisionID) AS V
    WHERE  V.[ContractPaxID] = @PaxID
    AND    V.[PeriodID] = @PeriodID;
    DELETE FROM @History;
    INSERT @History
    EXECUTE [contract].[GetContractRateHistoryList] @UserId = @User, @ContractRoomID = @RoomID, @PeriodID = @PeriodID,
            @ContractPaxID = @PaxID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The room price also changes the history of the combination', CONCAT(@OldTotal, N' T040'),
           CONCAT(MAX(H.[TotalRate]), N' ', MAX(H.[UserTerminal])),
           IIF(MAX(H.[TotalRate]) = @OldTotal AND MAX(H.[UserTerminal]) = 'T040', 1, 0)
    FROM   @History AS H
    WHERE  H.[HistoryNo] = 1;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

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
    SET @Message = CONCAT(N'T040: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T040: all ', @Total, N' tests passed.');
GO
