/* ============================================================================
   HappyVerse - SQL kabul testi T033: Revizyon ve silineni geri alma (Sql\093, 116)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T033_contract_restore.sql
   Kapsam:
     - Metinler : ekranların metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Yetki    : bilinmeyen kullanıcı 403, UPDATE dışındaki istek 400 alır; giriş kapalıyken 422 döner
     - Revizyon : seçilen fiyattan açılan revizyon taslaktır; dönem ve odaları kaynağınkilerle aynı, fiyatları %10
                  fazladır
     - Geri alma: silinen revizyon ve kontrat listede görünür; geri alınınca satırları ve durumu önceki gibidir
     - Çakışma  : silinen kontratın yerine kopyası yayına alınmışsa geri alma 409 döner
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
FROM  (VALUES (N'New Revision'), (N'Source Revision'), (N'Deleted Contracts'), (N'Restore'), (N'Deleted By'),
              (N'Deleted At')) AS V ([NameEN])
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
                                 AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @Error int;

INSERT @Results VALUES (N'A user can delete contracts and actions', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[CrudDeletedContracts] @ContractID = 0, @UserId = @User, @UserTerminal = 'T033',
            @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Only UPDATE is accepted', N'50400', @Error, IIF(@Error = 50400, 1, 0));

SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[CrudDeletedContracts] @ContractID = 0, @UserId = -1, @UserTerminal = 'T033',
            @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot restore', N'50403', @Error, IIF(@Error = 50403, 1, 0));

-- Kontrat numarası 0 olduğu için giriş açıkken de bir şey değişmez (404).
SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[CrudDeletedContracts] @ContractID = 0, @UserId = @User, @UserTerminal = 'T033',
            @Request = 'UPDATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Restoring is refused while the entry is closed', IIF(@WasOpen = 1, N'50404', N'50422'),
                        @Error, IIF(@Error = IIF(@WasOpen = 1, 50404, 50422), 1, 0));

/* ---------- Revizyon ve geri alma ---------- */
DECLARE @Sources TABLE ([No] int IDENTITY(1, 1) NOT NULL, [ContractID] int NOT NULL, [RevisionID] int NOT NULL,
                        [NewID] int NULL, [Before] nvarchar(400) NULL, [After] nvarchar(400) NULL);
DECLARE @Deleted TABLE ([ContractID] int, [RevisionID] int, [RevisionNo] smallint, [HotelName] nvarchar(400),
                        [OperatorCode] nvarchar(100), [SeasonCode] nvarchar(100), [BoardCode] nvarchar(100),
                        [CurrencyCode] nvarchar(100), [UsageID] int, [DateFrom] date, [DateTo] date,
                        [SalesFrom] date, [SalesTo] date, [Status] tinyint, [DeletedByName] nvarchar(400),
                        [DeletedAt] datetime2(7), [EntryOpen] int, [TotalCount] int);
DECLARE @No         int = 1;
DECLARE @ContractID int;
DECLARE @RevisionID int;
DECLARE @SourceID   int;
DECLARE @Listed     int;
DECLARE @From       date;
DECLARE @To         date;
DECLARE @SaleFrom   date;
DECLARE @SaleTo     date;
DECLARE @Text       nvarchar(100);

DECLARE @Overlaps   TABLE ([ContractID] int NOT NULL PRIMARY KEY);

INSERT @Overlaps ([ContractID])
SELECT DISTINCT O.[ContractID] FROM [contract].[OverlappingContracts](NULL) AS O;

-- Fiyatı olan, yayında, çakışması ve bağlı satış kontratı olmayan kontratlar: en çok revizyonlu üçü.
INSERT @Sources ([ContractID], [RevisionID])
SELECT TOP (3) C.[ContractID], R.[RevisionID]
FROM   [contract].[Contracts] AS C
       INNER JOIN [contract].[ContractRevisions] AS R
               ON  R.[ContractID] = C.[ContractID]
               AND R.[RevisionNo] = 0
               AND R.[Active] = 1
       CROSS APPLY (SELECT COUNT(*) AS [Revisions] FROM [contract].[ContractRevisions] AS X
                    WHERE X.[ContractID] = C.[ContractID] AND X.[Active] = 1) AS N
WHERE  C.[Active] = 1
AND    R.[Status] = 1
AND    R.[SalesFrom] <= R.[DateFrom]
AND    R.[SalesTo] <= R.[DateTo]
AND    ISNULL(R.[Signed], R.[DateFrom]) <= R.[DateFrom]
AND    EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = C.[HotelID] AND H.[Active] = 1)
AND    NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS X
                   WHERE X.[BuyingContractID] = C.[ContractID] AND X.[Active] = 1)
AND    NOT EXISTS (SELECT 1 FROM @Overlaps AS O WHERE O.[ContractID] = C.[ContractID])
AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS X
                   WHERE X.[ContractID] = C.[ContractID] AND X.[Active] = 1
                   AND  (X.[DateFrom] < R.[DateFrom] OR X.[DateTo] > R.[DateTo]))
AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS X
                          INNER JOIN [contract].[ContractRevisions] AS Y
                                  ON  Y.[ContractID] = X.[ContractID]
                                  AND Y.[RevisionID] > X.[RevisionID]
                                  AND Y.[RevisionNo] > 0
                                  AND Y.[Active] = 1
                                  AND Y.[Status] = 1
                                  AND Y.[SalesFrom] <= X.[SalesTo]
                                  AND Y.[SalesTo] >= X.[SalesFrom]
                   WHERE X.[ContractID] = C.[ContractID] AND X.[RevisionNo] > 0 AND X.[Active] = 1
                   AND   X.[Status] = 1)
AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                   WHERE P.[RevisionID] = R.[RevisionID] AND P.[Active] = 1
                   AND  (P.[DateFrom] < R.[DateFrom] OR P.[DateTo] > R.[DateTo]))
AND    EXISTS (SELECT 1 FROM [contract].[ContractRooms] AS M
                      INNER JOIN [contract].[ContractRates] AS T
                              ON  T.[ContractRoomID] = M.[ContractRoomID]
                              AND T.[Active] = 1
                              AND T.[UnitRate] > 0
               WHERE M.[RevisionID] = R.[RevisionID] AND M.[Active] = 1)
ORDER BY N.[Revisions] DESC, C.[ContractID];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'There are contracts to try', N'3', COUNT(*), IIF(COUNT(*) = 3, 1, 0) FROM @Sources;

SET @Message = NULL;
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    WHILE @No <= (SELECT MAX(S.[No]) FROM @Sources AS S)
    BEGIN
        SELECT @ContractID = S.[ContractID], @SourceID = S.[RevisionID], @SaleFrom = R.[SalesFrom],
               @SaleTo = R.[SalesTo], @Text = CONVERT(nvarchar(100), S.[ContractID])
        FROM   @Sources AS S
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON R.[RevisionID] = S.[RevisionID]
        WHERE  S.[No] = @No;

        -- İlk fiyattan %10 artışlı revizyon.
        EXECUTE [contract].[CrudContractRevisions] @RevisionID = 0, @ContractID = @ContractID, @SalesFrom = @SaleFrom,
                @SalesTo = @SaleTo, @SourceRevisionID = @SourceID, @PriceRate = 10, @UserId = @User,
                @UserTerminal = 'T033', @Request = 'CREATE';

        SELECT @RevisionID = MAX(R.[RevisionID])
        FROM   [contract].[ContractRevisions] AS R
        WHERE  R.[ContractID] = @ContractID
        AND    R.[CreatedTerminal] = 'T033';
        UPDATE @Sources SET [NewID] = @RevisionID WHERE [No] = @No;

        -- Silinen revizyon listede görünür ve geri gelir.
        EXECUTE [contract].[CrudContractRevisions] @RevisionID = @RevisionID, @UserId = @User, @UserTerminal = 'T033',
                @Request = 'DELETE';
        DELETE FROM @Deleted;
        INSERT @Deleted EXECUTE [contract].[GetDeletedContractsList] @UserId = @User, @Search = @Text;
        SET @Listed = (SELECT COUNT(*) FROM @Deleted AS D
                       WHERE D.[ContractID] = @ContractID AND D.[RevisionID] = @RevisionID);
        EXECUTE [contract].[CrudDeletedContracts] @ContractID = @ContractID, @RevisionID = @RevisionID, @UserId = @User,
                @UserTerminal = 'T033', @Request = 'UPDATE';

        INSERT @Results ([Test], [Expected], [Actual], [Passed])
        SELECT CONCAT(N'Revision of contract ', @ContractID, N' is listed, restored and a draft'), N'1 1 3',
               CONCAT(@Listed, N' ', R.[Active], N' ', R.[Status]),
               IIF(@Listed = 1 AND R.[Active] = 1 AND R.[Status] = 3, 1, 0)
        FROM   [contract].[ContractRevisions] AS R
        WHERE  R.[RevisionID] = @RevisionID;

        -- Kontratın satırları: revizyon, durum, paylaşım, ülke, iptal koşulu, oda payı, günlük kontenjan.
        UPDATE S
        SET    [Before] = N.[Text]
        FROM   @Sources AS S
               CROSS APPLY (SELECT CONCAT(
                   (SELECT COUNT(*) FROM [contract].[ContractRevisions] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT SUM(X.[Status]) FROM [contract].[ContractRevisions] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractShares] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractMarkets] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractCancellations] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractRoomShares] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[Allotments] AS X
                    WHERE X.[HotelID] = C.[HotelID] AND X.[ContractID] = S.[ContractID])) AS [Text]
                            FROM   [contract].[Contracts] AS C
                            WHERE  C.[ContractID] = S.[ContractID]
                            AND    C.[Active] = 1) AS N
        WHERE  S.[No] = @No;

        EXECUTE [contract].[CrudContracts] @ContractID = @ContractID, @UserId = @User, @UserTerminal = 'T033',
                @Request = 'DELETE';
        DELETE FROM @Deleted;
        INSERT @Deleted EXECUTE [contract].[GetDeletedContractsList] @UserId = @User, @Search = @Text;
        SET @Listed = (SELECT COUNT(*) FROM @Deleted AS D WHERE D.[ContractID] = @ContractID);
        INSERT @Results VALUES (CONCAT(N'Deleted contract ', @ContractID, N' is listed once'), N'1', @Listed,
                                IIF(@Listed = 1, 1, 0));

        EXECUTE [contract].[CrudDeletedContracts] @ContractID = @ContractID, @UserId = @User, @UserTerminal = 'T033',
                @Request = 'UPDATE';

        UPDATE S
        SET    [After] = N.[Text]
        FROM   @Sources AS S
               CROSS APPLY (SELECT CONCAT(
                   (SELECT COUNT(*) FROM [contract].[ContractRevisions] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT SUM(X.[Status]) FROM [contract].[ContractRevisions] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractShares] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractMarkets] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractCancellations] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[ContractRoomShares] AS X
                    WHERE X.[ContractID] = S.[ContractID] AND X.[Active] = 1), N' ',
                   (SELECT COUNT(*) FROM [contract].[Allotments] AS X
                    WHERE X.[HotelID] = C.[HotelID] AND X.[ContractID] = S.[ContractID])) AS [Text]
                            FROM   [contract].[Contracts] AS C
                            WHERE  C.[ContractID] = S.[ContractID]
                            AND    C.[Active] = 1) AS N
        WHERE  S.[No] = @No;

        SET @No += 1;
    END;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'Restored contract ', S.[ContractID], N' has its rows back'), S.[Before], S.[After],
           IIF(S.[Before] = S.[After], 1, 0)
    FROM   @Sources AS S;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'Revision of contract ', S.[ContractID], N': ', V.[Name]), V.[Source], V.[Copy],
           IIF(V.[Source] = V.[Copy], 1, 0)
    FROM   @Sources AS S
           CROSS APPLY (VALUES
               (N'periods',
                (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS P
                 WHERE P.[RevisionID] = S.[RevisionID] AND P.[Active] = 1),
                (SELECT COUNT(*) FROM [contract].[ContractPeriods] AS P
                 WHERE P.[RevisionID] = S.[NewID] AND P.[Active] = 1)),
               (N'rooms',
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                 WHERE M.[RevisionID] = S.[RevisionID] AND M.[Active] = 1),
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                 WHERE M.[RevisionID] = S.[NewID] AND M.[Active] = 1)),
               (N'prices',
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                        INNER JOIN [contract].[ContractRates] AS T
                                ON  T.[ContractRoomID] = M.[ContractRoomID]
                                AND T.[Active] = 1
                 WHERE M.[RevisionID] = S.[RevisionID] AND M.[Active] = 1),
                (SELECT COUNT(*) FROM [contract].[ContractRooms] AS M
                        INNER JOIN [contract].[ContractRates] AS T
                                ON  T.[ContractRoomID] = M.[ContractRoomID]
                                AND T.[Active] = 1
                 WHERE M.[RevisionID] = S.[NewID] AND M.[Active] = 1))) AS V ([Name], [Source], [Copy]);

    -- Yalnızca baz odası olmayan odaların fiyatı tam %10 artar (115 ChangeRevisionPrices).
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT CONCAT(N'Revision of contract ', S.[ContractID], N': prices are 10% higher'), N'0 wrong',
           CONCAT(X.[Wrong], N' wrong of ', X.[Rows]), IIF(X.[Rows] > 0 AND X.[Wrong] = 0, 1, 0)
    FROM   @Sources AS S
           CROSS APPLY (SELECT COUNT(*) AS [Rows],
                               SUM(IIF(NT.[BaseRate] = CONVERT(numeric(15, 2), T.[BaseRate] * 1.1), 0, 1)) AS [Wrong]
                        FROM   [contract].[ContractRooms] AS M
                               INNER JOIN [contract].[ContractRates] AS T
                                       ON  T.[ContractRoomID] = M.[ContractRoomID]
                                       AND T.[Active] = 1
                               INNER JOIN [contract].[ContractPeriods] AS P
                                       ON P.[PeriodID] = T.[PeriodID]
                               LEFT JOIN [contract].[ContractRooms] AS NM
                                      ON  NM.[RevisionID] = S.[NewID]
                                      AND NM.[RoomID] = M.[RoomID]
                                      AND NM.[Active] = 1
                               LEFT JOIN [contract].[ContractPeriods] AS NP
                                      ON  NP.[RevisionID] = S.[NewID]
                                      AND NP.[Active] = 1
                                      AND P.[DateFrom] BETWEEN NP.[DateFrom] AND NP.[DateTo]
                               LEFT JOIN [contract].[ContractRates] AS NT
                                      ON  NT.[ContractRoomID] = NM.[ContractRoomID]
                                      AND NT.[PeriodID] = NP.[PeriodID]
                                      AND NT.[Active] = 1
                        WHERE  M.[RevisionID] = S.[RevisionID]
                        AND    M.[Active] = 1
                        AND   (M.[BaseRoomID] IS NULL OR M.[BaseRoomID] IN (0, M.[RoomID]))) AS X
    WHERE  X.[Rows] > 0;

    -- Son deneme: kontratın yerine kopyası yayına alınır. Geri alma 409 döner ve transaction'ı geri sarar.
    SELECT @From = R.[DateFrom], @To = R.[DateTo]
    FROM   [contract].[ContractRevisions] AS R
    WHERE  R.[RevisionID] = @SourceID;
    EXECUTE [contract].[CrudContractCopies] @ContractID = 0, @SourceContractID = @ContractID, @DateFrom = @From,
            @DateTo = @To, @SalesFrom = @SaleFrom, @SalesTo = @SaleTo, @UserId = @User, @UserTerminal = 'T033',
            @Request = 'CREATE';
    EXECUTE [contract].[CrudContracts] @ContractID = @ContractID, @UserId = @User, @UserTerminal = 'T033',
            @Request = 'DELETE';
    SELECT @RevisionID = MAX(R.[RevisionID])
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[ContractID] = R.[ContractID]
                   AND C.[ReferenceID] = @ContractID
    WHERE  R.[CreatedTerminal] = 'T033';
    EXECUTE [contract].[CrudContractRevisions] @RevisionID = @RevisionID, @Status = 1, @UserId = @User,
            @UserTerminal = 'T033', @Request = 'UPDATE';

    SET @Error = 0;
    BEGIN TRY
        EXECUTE [contract].[CrudDeletedContracts] @ContractID = @ContractID, @UserId = @User, @UserTerminal = 'T033',
                @Request = 'UPDATE';
    END TRY
    BEGIN CATCH
        SET @Error = ERROR_NUMBER();
    END CATCH
    INSERT @Results VALUES (N'A replaced contract cannot be restored', N'50409', @Error, IIF(@Error = 50409, 1, 0));
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'Revisions and restores run without an error', N'', ISNULL(@Message, N''),
                        IIF(@Message IS NULL, 1, 0));
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Nothing is left behind', CONCAT(N'0 revisions, entry ', @WasOpen),
       CONCAT(X.[N], N' revisions, entry ', X.[IsOpen]),
       IIF(X.[N] = 0 AND X.[IsOpen] = @WasOpen, 1, 0)
FROM  (SELECT (SELECT COUNT(*) FROM [contract].[ContractRevisions] AS R WHERE R.[CreatedTerminal] = 'T033') AS [N],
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
    SET @Message = CONCAT(N'T033: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T033: all ', @Total, N' tests passed.');
GO
