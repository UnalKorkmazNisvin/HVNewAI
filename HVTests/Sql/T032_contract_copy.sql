/* ============================================================================
   HappyVerse - SQL kabul testi T032: Kontrat kopyalama (Sql\096, 115)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T032_contract_copy.sql
   Kapsam:
     - Metinler : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Yetki    : bilinmeyen kullanıcı 403, CREATE dışındaki istek 400 alır; giriş kapalıyken 422 döner
     - Öneri    : 300 kontratta sonraki sezonun tarihleri bir yıl sonradır ve sıralıdır
     - Kopya    : her kullanımdan (alış, satış) en çok odalı üç kontratın kopyasında dönem, oda,
                  kombinasyon, fiyat ve aksiyonlar kaynağınkilerle aynıdır
     - Fiyat    : %10 artışta elle yazılan (baz odadan gelmeyen) fiyatlar %10 artar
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
FROM  (VALUES (N'Copy Contract'), (N'Price Change (%)'), (N'Copy Prices'), (N'Copy Allotments'), (N'Copy Actions'))
           AS V ([NameEN])
       OUTER APPLY (SELECT TOP (1) T.TextTR AS [TextTR]
                    FROM   [system].[Captions] AS C
                           CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                    WHERE  C.[CaptionType] = 1003
                    AND    C.[Active] = 1
                    AND    T.TextEN = V.[NameEN]
                    ORDER BY C.[CaptionID]) AS C;

/* ---------- Yetki ---------- */
DECLARE @User int = (SELECT MIN(U.[UsersID])
                     FROM   [system].[Users] AS U
                     WHERE  2 = (SELECT COUNT(DISTINCT G.[Form])
                                 FROM   [system].[UserGrantRows](U.[UsersID]) AS G
                                 WHERE  G.[Form] IN (10240, 10244)
                                 AND    G.[Grants] BETWEEN 10439 AND 10443));
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @Error int;

INSERT @Results VALUES (N'A user can create contracts and actions', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[CrudContractCopies] @ContractID = 0, @UserId = @User, @UserTerminal = 'T032', @Request = 'XX';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Only CREATE is accepted', N'50400', @Error, IIF(@Error = 50400, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[CrudContractCopies] @ContractID = 0, @UserId = -1, @UserTerminal = 'T032',
            @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot copy', N'50403', @Error, IIF(@Error = 50403, 1, 0));

-- Kaynak verilmediği için giriş açıkken de kontrat oluşmaz (400).
SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[CrudContractCopies] @ContractID = 0, @UserId = @User, @UserTerminal = 'T032',
            @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Copying is refused while the entry is closed', IIF(@WasOpen = 1, N'50400', N'50422'), @Error,
                        IIF(@Error = IIF(@WasOpen = 1, 50400, 50422), 1, 0));

/* ---------- Öneri ve kopya ---------- */
DECLARE @Sources TABLE ([No] int IDENTITY(1, 1) NOT NULL, [ContractID] int NOT NULL, [RevisionID] int NOT NULL,
                        [CopyID] int NULL, [CopyRevisionID] int NULL, [PriceRate] numeric(7, 3) NOT NULL);
DECLARE @Offer   TABLE ([ContractID] int, [SeasonID] int, [DateFrom] date, [DateTo] date, [SalesFrom] date,
                        [SalesTo] date, [PeriodCount] int, [RoomCount] int, [ShareCount] int, [ActionCount] int,
                        [EntryOpen] int);
DECLARE @No       int = 1;
DECLARE @SourceID int;
DECLARE @Rate     numeric(7, 3);
DECLARE @Season   int;
DECLARE @From     date;
DECLARE @To       date;
DECLARE @SaleFrom date;
DECLARE @SaleTo   date;

-- Bir yıl sonrasına değen sezonu olan kontratlardan 300'ü (seçim her çalıştırmada aynıdır).
DECLARE @Many TABLE ([No] int NOT NULL PRIMARY KEY, [ContractID] int NOT NULL, [DateFrom] date NOT NULL);

INSERT @Many ([No], [ContractID], [DateFrom])
SELECT TOP (300) ROW_NUMBER() OVER (ORDER BY CHECKSUM(C.[ContractID], 32), C.[ContractID]), C.[ContractID], R.[DateFrom]
FROM   [contract].[Contracts] AS C
       INNER JOIN [contract].[ContractRevisions] AS R
               ON  R.[ContractID] = C.[ContractID]
               AND R.[RevisionNo] = 0
               AND R.[Active] = 1
WHERE  C.[Active] = 1
AND    EXISTS (SELECT 1 FROM [system].[Commons] AS Y
               WHERE  Y.[CommonType] = 1197 AND Y.[Active] = 1 AND Y.[Status] = 1
               AND    DATEDIFF(DAY, Y.[DateFrom], Y.[DateTo]) <= 400
               AND    Y.[DateFrom] <= DATEADD(YEAR, 1, R.[DateTo]) AND Y.[DateTo] >= DATEADD(YEAR, 1, R.[DateFrom]))
ORDER BY 1;

WHILE @User IS NOT NULL AND @No <= (SELECT MAX(M.[No]) FROM @Many AS M)
BEGIN
    SELECT @SourceID = M.[ContractID] FROM @Many AS M WHERE M.[No] = @No;
    INSERT @Offer EXECUTE [contract].[GetContractCopiesList] @UserId = @User, @ContractID = @SourceID;
    SET @No += 1;
END;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Proposals one year later with ordered dates (', COUNT(*), N' contracts)'), N'0 wrong',
       CONCAT(SUM(W.[IsWrong]), N' wrong, first ', MIN(IIF(W.[IsWrong] = 1, M.[ContractID], NULL))),
       IIF(COUNT(*) > 0 AND SUM(W.[IsWrong]) = 0, 1, 0)
FROM   @Many AS M
       LEFT JOIN @Offer AS O
              ON O.[ContractID] = M.[ContractID]
       CROSS APPLY (SELECT IIF(O.[DateFrom] = DATEADD(YEAR, 1, M.[DateFrom]) AND O.[DateFrom] <= O.[DateTo]
                               AND O.[SalesFrom] <= O.[SalesTo] AND O.[SalesFrom] <= O.[DateFrom]
                               AND O.[SalesTo] <= O.[DateTo], 0, 1) AS [IsWrong]) AS W;
DELETE FROM @Offer;
SET @No = 1;

-- Fiyatı ve kontratla alınan aksiyonu olan, tarihleri sezonuna ve dönemleri tarihlerine uyan kontratlar; üçüncüsü
-- %10 artışla kopyalanır.
INSERT @Sources ([ContractID], [RevisionID], [PriceRate])
SELECT S.[ContractID], S.[RevisionID], IIF(S.[RowNo] = 3, 10, 0)
FROM  (SELECT C.[ContractID], R.[RevisionID],
              ROW_NUMBER() OVER (PARTITION BY C.[UsageID] ORDER BY X.[Rooms] DESC, C.[ContractID]) AS [RowNo]
       FROM   [contract].[Contracts] AS C
              INNER JOIN [contract].[ContractRevisions] AS R
                      ON  R.[ContractID] = C.[ContractID]
                      AND R.[RevisionNo] = 0
                      AND R.[Active] = 1
              CROSS APPLY (SELECT COUNT(*) AS [Rooms] FROM [contract].[ContractRooms] AS M
                           WHERE M.[RevisionID] = R.[RevisionID] AND M.[Active] = 1) AS X
              INNER JOIN [system].[Commons] AS Y
                      ON  Y.[CommonID] = C.[SeasonID]
                      AND R.[DateFrom] BETWEEN Y.[DateFrom] AND Y.[DateTo]
       WHERE  C.[Active] = 1
       AND    R.[Status] = 1
       AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                          WHERE P.[RevisionID] = R.[RevisionID] AND P.[Active] = 1
                          AND  (P.[DateFrom] < R.[DateFrom] OR P.[DateTo] > R.[DateTo]))
       AND    EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                      WHERE A.[ContractID] = C.[ContractID] AND A.[Active] = 1 AND A.[TakenID] = 14308)
       AND    EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS M
                             INNER JOIN [contract].[ContractRates] AS T
                                     ON  T.[ContractRoomID] = M.[ContractRoomID]
                                     AND T.[Active] = 1
                                     AND T.[UnitRate] > 0
                      WHERE M.[RevisionID] = R.[RevisionID] AND M.[Active] = 1)) AS S
WHERE  S.[RowNo] <= 3;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'There are contracts to try', N'> 0', COUNT(*), IIF(COUNT(*) > 0, 1, 0) FROM @Sources;

SET @Message = NULL;
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    WHILE @No <= (SELECT MAX(S.[No]) FROM @Sources AS S)
    BEGIN
        SELECT @SourceID = S.[ContractID], @Rate = S.[PriceRate] FROM @Sources AS S WHERE S.[No] = @No;

        INSERT @Offer EXECUTE [contract].[GetContractCopiesList] @UserId = @User, @ContractID = @SourceID;
        SELECT @Season = O.[SeasonID], @From = O.[DateFrom], @To = O.[DateTo], @SaleFrom = O.[SalesFrom],
               @SaleTo = O.[SalesTo]
        FROM   @Offer AS O
        WHERE  O.[ContractID] = @SourceID;

        EXECUTE [contract].[CrudContractCopies] @ContractID = 0, @SourceContractID = @SourceID, @SeasonID = @Season,
                @DateFrom = @From, @DateTo = @To, @SalesFrom = @SaleFrom, @SalesTo = @SaleTo, @PriceRate = @Rate,
                @UserId = @User, @UserTerminal = 'T032', @Request = 'CREATE';

        UPDATE S
        SET    [CopyID]         = N.[ContractID],
               [CopyRevisionID] = N.[RevisionID]
        FROM   @Sources AS S
               CROSS APPLY (SELECT TOP (1) C.[ContractID], R.[RevisionID]
                            FROM   [contract].[Contracts] AS C
                                   INNER JOIN [contract].[ContractRevisions] AS R
                                           ON R.[ContractID] = C.[ContractID]
                            WHERE  C.[ReferenceID] = S.[ContractID]
                            AND    C.[CreatedTerminal] = 'T032'
                            ORDER BY C.[ContractID] DESC) AS N
        WHERE  S.[No] = @No;

        SET @No += 1;
    END;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'Proposal for contract ', O.[ContractID]), N'ordered dates, one year later',
           CONCAT(O.[DateFrom], N' - ', O.[DateTo], N', sales ', O.[SalesFrom], N' - ', O.[SalesTo]),
           IIF(O.[DateFrom] <= O.[DateTo] AND O.[SalesFrom] <= O.[SalesTo] AND O.[SalesFrom] <= O.[DateFrom]
               AND O.[SalesTo] <= O.[DateTo] AND DATEDIFF(YEAR, R.[DateFrom], O.[DateFrom]) = 1, 1, 0)
    FROM   @Offer AS O
           INNER JOIN @Sources AS S
                   ON S.[ContractID] = O.[ContractID]
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON R.[RevisionID] = S.[RevisionID];

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'Copy of contract ', S.[ContractID], N' is a draft'), N'3 3',
           CONCAT(R.[Status], N' ', R.[HotelStatus]),
           IIF(R.[Status] = 3 AND R.[HotelStatus] = 3, 1, 0)
    FROM   @Sources AS S
           LEFT JOIN [contract].[ContractRevisions] AS R
                  ON R.[RevisionID] = S.[CopyRevisionID];

    -- Satır sayıları ve fiyat toplamı. Kombinasyonlar oda başına, fiyatlar oda x dönem başınadır.
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'Copy of contract ', S.[ContractID], N': ', V.[Name]), V.[Source], V.[Copy],
           IIF(V.[Source] = V.[Copy], 1, 0)
    FROM   @Sources AS S
           CROSS APPLY (VALUES
               (N'periods',
                (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS P
                 WHERE P.[RevisionID] = S.[RevisionID] AND P.[Active] = 1),
                (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS P
                 WHERE P.[RevisionID] = S.[CopyRevisionID] AND P.[Active] = 1)),
               (N'rooms',
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                 WHERE M.[RevisionID] = S.[RevisionID] AND M.[Active] = 1),
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                 WHERE M.[RevisionID] = S.[CopyRevisionID] AND M.[Active] = 1)),
               (N'combinations',
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                        INNER JOIN [contract].[ContractRoomPaxes] AS K ON K.[ContractRoomID] = M.[ContractRoomID]
                 WHERE M.[RevisionID] = S.[RevisionID] AND M.[Active] = 1 AND K.[Active] = 1),
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                        INNER JOIN [contract].[ContractRoomPaxes] AS K ON K.[ContractRoomID] = M.[ContractRoomID]
                 WHERE M.[RevisionID] = S.[CopyRevisionID] AND M.[Active] = 1 AND K.[Active] = 1)),
               (N'actions',
                (SELECT COUNT(*) FROM [contract].[ContractActions] AS A
                 WHERE A.[ContractID] = S.[ContractID] AND A.[Active] = 1 AND A.[TakenID] = 14308),
                (SELECT COUNT(*) FROM [contract].[ContractActions] AS A
                 WHERE A.[ContractID] = S.[CopyID] AND A.[Active] = 1 AND A.[Status] = 3))
           ) AS V ([Name], [Source], [Copy]);

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'Copy of contract ', S.[ContractID], N': different prices at ', S.[PriceRate], N' %'), N'0 of > 0',
           CONCAT(X.[Wrong], N' of ', X.[N]), IIF(X.[N] > 0 AND ISNULL(X.[Wrong], 0) = 0, 1, 0)
    FROM   @Sources AS S
           CROSS APPLY (SELECT COUNT(*) AS [N],
                               SUM(W.[IsWrong]) AS [Wrong]
                        FROM   [contract].[ContractRooms] AS M
                               INNER JOIN [contract].[ContractRates] AS T
                                       ON  T.[ContractRoomID] = M.[ContractRoomID]
                                       AND T.[Active] = 1
                               INNER JOIN [contract].[ContractPeriods] AS P
                                       ON  P.[PeriodID] = T.[PeriodID]
                                       AND P.[Active] = 1
                               LEFT JOIN [contract].[ContractRooms] AS NM
                                      ON  NM.[RevisionID] = S.[CopyRevisionID]
                                      AND NM.[RoomID] = M.[RoomID]
                                      AND NM.[Active] = 1
                               -- İlk dönem kontratın başına uzayabilir: dönem, başlangıç gününü içeren dönemle eşlenir.
                               LEFT JOIN [contract].[ContractPeriods] AS NP
                                      ON  NP.[RevisionID] = S.[CopyRevisionID]
                                      AND NP.[Active] = 1
                                      AND DATEADD(YEAR, 1, P.[DateFrom]) BETWEEN NP.[DateFrom] AND NP.[DateTo]
                               LEFT JOIN [contract].[ContractRates] AS NT
                                      ON  NT.[ContractRoomID] = NM.[ContractRoomID]
                                      AND NT.[PeriodID] = NP.[PeriodID]
                                      AND NT.[Active] = 1
                               CROSS APPLY (SELECT IIF((S.[PriceRate] = 0 AND NT.[UnitRate] = T.[UnitRate])
                                                       OR (S.[PriceRate] <> 0
                                                           AND NT.[BaseRate] = CONVERT(numeric(15, 2),
                                                               T.[BaseRate] * (1 + S.[PriceRate] / 100))), 0, 1)
                                                       AS [IsWrong]) AS W
                        WHERE  M.[RevisionID] = S.[RevisionID]
                        AND    M.[Active] = 1
                        -- Yüzdeli kopyada yalnızca baz odanın fiyatından gelmeyen fiyatlar (115 ChangeRevisionPrices).
                        AND   (S.[PriceRate] = 0
                               OR NOT EXISTS (SELECT 1
                                              FROM   [contract].[ContractRooms] AS BM
                                                     INNER JOIN [contract].[ContractRates] AS BT
                                                             ON  BT.[ContractRoomID] = BM.[ContractRoomID]
                                                             AND BT.[PeriodID] = T.[PeriodID]
                                                             AND BT.[Active] = 1
                                              WHERE  BM.[RevisionID] = M.[RevisionID]
                                              AND    BM.[RoomID] = M.[BaseRoomID]
                                              AND    BM.[RoomID] <> M.[RoomID]
                                              AND    BM.[Active] = 1
                                              AND    BT.[UnitRate] = T.[BaseRate]))) AS X;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'The copies are made without an error', N'', ISNULL(@Message, N''),
                        IIF(@Message IS NULL, 1, 0));
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Nothing is left behind', CONCAT(N'0 contracts, entry ', @WasOpen),
       CONCAT(X.[N], N' contracts, entry ', X.[IsOpen]),
       IIF(X.[N] = 0 AND X.[IsOpen] = @WasOpen, 1, 0)
FROM  (SELECT (SELECT COUNT(*) FROM [contract].[Contracts] AS C WHERE C.[CreatedTerminal] = 'T032') AS [N],
              ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                      WHERE P.[Code] = 'ContractEntryOpen'), 0) AS [IsOpen]) AS X;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T032: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T032: all ', @Total, N' tests passed.');
GO
