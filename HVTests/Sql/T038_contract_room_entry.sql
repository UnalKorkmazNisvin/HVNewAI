/* ============================================================================
   HappyVerse - SQL kabul testi T038: Kontrat odalarının girişi (Sql\096, 099, 121)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T038_contract_room_entry.sql
   Kapsam:
     - Metinler : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Yetki    : bilinmeyen kullanıcı oda listesini okuyamaz (403)
     - Oda      : çıkarılan oda listeye gelir, yeniden eklenir; kapasite, çarpan, çocuk yaşları, baz oda ve formül
     - Kombinasyon ve operatör payı: bayraklar, kod, kontenjan ve havuz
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
FROM  (VALUES (N'Open / Close'), (N'Edit Operator Share'))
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
                                 WHERE  G.[Form] IN (10240, 10241)
                                 AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @Error int = 0;

INSERT @Results VALUES (N'A user can delete contracts and rooms', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

BEGIN TRY
    EXECUTE [contract].[GetContractRoomCardsList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the rooms', N'50403', @Error, IIF(@Error = 50403, 1, 0));

/* ---------- Kayıt ---------- */
DECLARE @Cards      TABLE ([RoomID] int, [RoomName] nvarchar(max), [RoomCode] varchar(40), [Order] int,
                           [HasCapacity] int);
DECLARE @Saved      TABLE ([ItemID] int, [RequestResult] int);
DECLARE @ContractID int;
DECLARE @RevisionID int;
DECLARE @Revisions  int;
DECLARE @RoomID     int;
DECLARE @OtherID    int;
DECLARE @RowID      int;
DECLARE @PaxID      int;
DECLARE @ShareID    int;
DECLARE @PoolID     int;
DECLARE @OldVersion bigint;
DECLARE @Count      int;
DECLARE @Details    varchar(4000) = '{"childAges":[{"Ord":10,"Age":0,"Disc":0},{"Ord":11,"Age":5.99,"Disc":100},'
                                  + '{"Ord":12,"Age":11.99,"Disc":50}],"Adults":[{"Adult":1,"Multi":1.4},'
                                  + '{"Adult":2,"Multi":2},{"Adult":3,"Multi":2.5}],"Options":["T038"]}';

-- Kaynak: başka odanın fiyatına ya da kontenjanına bağlı olunmayan, kartı açık bir odası olan en yeni kontrat.
SELECT TOP (1) @ContractID = R.[ContractID], @RevisionID = R.[RevisionID], @RoomID = X.[RoomID],
       @OtherID = O.[RoomID]
FROM   [contract].[ContractRevisions] AS R
       INNER JOIN [contract].[Contracts] AS C
               ON  C.[ContractID] = R.[ContractID]
               AND C.[Active] = 1
       INNER JOIN [contract].[ContractRooms] AS X
               ON  X.[RevisionID] = R.[RevisionID]
               AND X.[Active] = 1
       INNER JOIN [common].[Rooms] AS K
               ON  K.[RoomID] = X.[RoomID]
               AND K.[HotelID] = C.[HotelID]
               AND K.[Active] = 1
               AND K.[Status] = 1
               AND K.[AdultMax] >= 1
               AND K.[AdultMin] <= K.[AdultMax]
       CROSS APPLY (SELECT TOP (1) Y.[RoomID]
                    FROM   [contract].[ContractRooms] AS Y
                    WHERE  Y.[RevisionID] = X.[RevisionID]
                    AND    Y.[RoomID] <> X.[RoomID]
                    AND    Y.[Active] = 1
                    AND    Y.[BaseRoomID] IS NULL
                    ORDER BY Y.[ContractRoomID]) AS O
WHERE  R.[Active] = 1
AND    NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H
                   WHERE H.[HotelID] = C.[HotelID]
                   AND   JSON_VALUE(IIF(ISJSON(H.[Details]) = 1, H.[Details], '{}'), '$.Operationals.AdultOnly') = '1')
AND    EXISTS (SELECT 1 FROM [contract].[ContractRoomShares] AS S
               WHERE S.[ContractID] = C.[ContractID] AND S.[RoomID] = X.[RoomID] AND S.[Active] = 1)
AND    NOT EXISTS (SELECT 1
                   FROM   [contract].[ContractRevisions] AS Z
                          INNER JOIN [contract].[ContractRooms] AS Y
                                  ON  Y.[RevisionID] = Z.[RevisionID]
                                  AND Y.[Active] = 1
                   WHERE  Z.[ContractID] = C.[ContractID]
                   AND    Z.[Active] = 1
                   AND    (Y.[BaseRoomID] = X.[RoomID] OR Y.[SellingRoomID] = X.[RoomID]))
ORDER BY C.[ContractID] DESC, R.[RevisionNo], X.[ContractRoomID];

SELECT @Revisions = COUNT(*) FROM [contract].[ContractRevisions] AS R
WHERE R.[ContractID] = @ContractID AND R.[Active] = 1;

INSERT @Results VALUES (N'There is a contract room to try', N'yes', IIF(@RoomID IS NULL, N'no', N'yes'),
                        IIF(@RoomID IS NULL, 0, 1));

INSERT @Cards
EXECUTE [contract].[GetContractRoomCardsList] @UserId = @User, @ContractID = @ContractID;
SELECT @Count = COUNT(*) FROM @Cards AS K WHERE K.[RoomID] IN (@RoomID, @OtherID);
INSERT @Results VALUES (N'The rooms of the contract are not offered', N'0', @Count, IIF(@Count = 0, 1, 0));

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    SELECT @RowID = X.[ContractRoomID] FROM [contract].[ContractRooms] AS X
    WHERE  X.[RevisionID] = @RevisionID AND X.[RoomID] = @RoomID AND X.[Active] = 1;
    EXECUTE [contract].[CrudContractRooms] @ContractRoomID = @RowID, @UserId = @User, @UserTerminal = 'T038',
            @Request = 'DELETE';
    DELETE FROM @Cards;
    INSERT @Cards
    EXECUTE [contract].[GetContractRoomCardsList] @UserId = @User, @ContractID = @ContractID;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A deleted room is offered again, once, with its capacity', N'1 | 1',
           CONCAT(COUNT(*), N' | ', MAX(K.[HasCapacity])), IIF(COUNT(*) = 1 AND MAX(K.[HasCapacity]) = 1, 1, 0)
    FROM   @Cards AS K
    WHERE  K.[RoomID] = @RoomID;

    DELETE FROM @Saved;
    INSERT @Saved
    EXECUTE [contract].[CrudContractRooms] @ContractRoomID = 0, @ContractID = @ContractID, @RoomID = @RoomID,
            @UserId = @User, @UserTerminal = 'T038', @Request = 'CREATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'It is added to all revisions with its combinations', CONCAT(@Revisions, N' | yes'),
           CONCAT(COUNT(DISTINCT X.[ContractRoomID]), N' | ', IIF(COUNT(P.[ContractPaxID]) > 0, N'yes', N'no')),
           IIF(COUNT(DISTINCT X.[ContractRoomID]) = @Revisions AND COUNT(P.[ContractPaxID]) > 0, 1, 0)
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[ContractRooms] AS X
                   ON  X.[RevisionID] = R.[RevisionID]
                   AND X.[RoomID] = @RoomID
                   AND X.[Active] = 1
           LEFT JOIN [contract].[ContractRoomPaxes] AS P
                  ON  P.[ContractRoomID] = X.[ContractRoomID]
                  AND P.[Active] = 1
    WHERE  R.[ContractID] = @ContractID AND R.[Active] = 1;

    SELECT @RowID = X.[ContractRoomID], @OldVersion = CONVERT(bigint, X.[Version])
    FROM   [contract].[ContractRooms] AS X
    WHERE  X.[RevisionID] = @RevisionID AND X.[RoomID] = @RoomID AND X.[Active] = 1;
    EXECUTE [contract].[CrudContractRooms] @ContractRoomID = @RowID, @ContractCode = 'T038X', @BaseRoomID = @OtherID,
            @BaseFormula = '*1.25', @SellingRoomID = 0, @Guaranteed = 1, @StandardBeds = 2, @AdultMin = 1,
            @AdultMax = 3, @ChildMin = 0, @ChildMax = 1, @InfantMin = 0, @InfantMax = 1, @MaxPax = 3, @ExtraInfant = 1,
            @InfantAge = 2, @Details = @Details, @RowVersion = @OldVersion, @UserId = @User,
            @UserTerminal = 'T038', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Code, base room, formula and capacity are saved; other keys of the details stay',
           CONCAT(N'T038X | ', @OtherID, N' | *1.25 | 3 | T038'),
           CONCAT(X.[ContractCode], N' | ', X.[BaseRoomID], N' | ', X.[BaseFormula], N' | ', X.[AdultMax], N' | ',
                  JSON_VALUE(X.[Details], '$.Options[0]')),
           IIF(X.[ContractCode] = 'T038X' AND X.[BaseRoomID] = @OtherID AND X.[BaseFormula] = '*1.25'
               AND X.[AdultMax] = 3 AND JSON_VALUE(X.[Details], '$.Options[0]') = 'T038', 1, 0)
    FROM   [contract].[ContractRooms] AS X
    WHERE  X.[ContractRoomID] = @RowID;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The combinations follow the multipliers and the child ages', N'3 | 1.400 | 1',
           CONCAT(COUNT(DISTINCT P.[Adult]), N' | ', MAX(IIF(P.[Adult] = 1, P.[AdultMultiply], NULL)), N' | ',
                  MAX(P.[Child])),
           IIF(COUNT(DISTINCT P.[Adult]) = 3 AND MAX(IIF(P.[Adult] = 1, P.[AdultMultiply], NULL)) = 1.4
               AND MAX(P.[Child]) = 1 AND MAX(IIF(P.[Child] = 1, P.[Child1To], 0)) = 11.99, 1, 0)
    FROM   [contract].[ContractRoomPaxes] AS P
    WHERE  P.[ContractRoomID] = @RowID AND P.[Active] = 1;

    -- Bu transaction içinde satır değişti: eski RowVersion ile kayıt 409 olur. Hata transaction'ı bitirdiği için
    -- karşılaştırma burada elle yapılır.
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The row version changes with the room', N'changed',
           IIF(CONVERT(bigint, X.[Version]) <> @OldVersion, N'changed', N'same'),
           IIF(CONVERT(bigint, X.[Version]) <> @OldVersion, 1, 0)
    FROM   [contract].[ContractRooms] AS X
    WHERE  X.[ContractRoomID] = @RowID;

    SELECT @PaxID = MIN(P.[ContractPaxID]) FROM [contract].[ContractRoomPaxes] AS P
    WHERE  P.[ContractRoomID] = @RowID AND P.[Active] = 1 AND P.[Adult] = 1 AND P.[Child] = 0;
    EXECUTE [contract].[CrudContractRoomPaxes] @ContractPaxID = @PaxID, @IsOpen = 0, @UserId = @User,
            @UserTerminal = 'T038', @Request = 'UPDATE';
    EXECUTE [contract].[CrudContractRoomPaxes] @ContractPaxID = @PaxID, @IsVisible = 0, @UserId = @User,
            @UserTerminal = 'T038', @Request = 'UPDATE';
    -- Çarpan değişince kombinasyonlar yeniden yazılır, kapatılan kapalı kalır.
    SET @Details = REPLACE(@Details, '"Multi":1.4', '"Multi":1.3');
    EXECUTE [contract].[CrudContractRooms] @ContractRoomID = @RowID, @Details = @Details, @UserId = @User,
            @UserTerminal = 'T038', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A closed combination stays closed when the multiplier changes', N'0 | 0 | 1.300',
           CONCAT(P.[IsOpen], N' | ', P.[IsVisible], N' | ', P.[AdultMultiply]),
           IIF(P.[Active] = 1 AND P.[IsOpen] = 0 AND P.[IsVisible] = 0 AND P.[AdultMultiply] = 1.3, 1, 0)
    FROM   [contract].[ContractRoomPaxes] AS P
    WHERE  P.[ContractPaxID] = @PaxID;

    SELECT @ShareID = MIN(S.[RoomShareID]) FROM [contract].[ContractRoomShares] AS S
    WHERE  S.[ContractID] = @ContractID AND S.[RoomID] = @RoomID AND S.[Active] = 1;
    SELECT @PoolID = MIN(O.[OperatorID])
    FROM   [common].[Operators] AS O
    WHERE  O.[Active] = 1
    AND    O.[OperatorID] <> (SELECT S.[OperatorID] FROM [contract].[ContractRoomShares] AS S
                              WHERE S.[RoomShareID] = @ShareID);
    EXECUTE [contract].[CrudContractRoomShares] @RoomShareID = @ShareID, @RoomCode = 'T038S', @IsOpen = 1,
            @IsExporting = 0, @Allotment = 5, @Guaranteed = 2, @SingleUse = 1, @PoolOperatorID = @PoolID,
            @UserId = @User, @UserTerminal = 'T038', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The share of an operator is updated', CONCAT(N'T038S | 5 | 2 | 1 | ', @PoolID),
           CONCAT(S.[RoomCode], N' | ', S.[Allotment], N' | ', S.[Guaranteed], N' | ', S.[SingleUse], N' | ',
                  S.[PoolOperatorID]),
           IIF(S.[RoomCode] = 'T038S' AND S.[Allotment] = 5 AND S.[Guaranteed] = 2 AND S.[SingleUse] = 1
               AND S.[IsExporting] = 0 AND S.[PoolOperatorID] = @PoolID, 1, 0)
    FROM   [contract].[ContractRoomShares] AS S
    WHERE  S.[RoomShareID] = @ShareID;

    EXECUTE [contract].[CrudContractRoomShares] @RoomShareID = @ShareID, @RoomCode = '', @PoolOperatorID = 0,
            @UserId = @User, @UserTerminal = 'T038', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'An empty code and no pool clear the share', N'none | none',
           CONCAT(ISNULL(S.[RoomCode], N'none'), N' | ', ISNULL(CONVERT(varchar(20), S.[PoolOperatorID]), 'none')),
           IIF(S.[RoomCode] IS NULL AND S.[PoolOperatorID] IS NULL AND S.[Allotment] = 5, 1, 0)
    FROM   [contract].[ContractRoomShares] AS S
    WHERE  S.[RoomShareID] = @ShareID;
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
    SET @Message = CONCAT(N'T038: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T038: all ', @Total, N' tests passed.');
GO
