/* ============================================================================
   HappyVerse - SQL kabul testi T043: Eski ekranların üç davranışı (Sql\093, 096, 119)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T043_contract_old_screen_rules.sql
   Kapsam:
     - Seçim listesinde operatörün grubu: ortak operatörler '#JOINT', diğerleri ana kodları
     - Bir operatörün odası satışa ya da export'a açılınca ortak operatörlerinki de açılır; kapatmak tek kalır
     - "Exported Only" süzgeci: kontratın export'u ve seçilen operatörün paylaşımındaki export
     - Yazdırmada fiyat etkisi: her fiyat ayrı hesaplanır ve kuruşa yuvarlanır, çarpanlar değişmez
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
    [Passed]   AS IIF([Expected] = [Actual], 1, 0)
);
DECLARE @Saved   TABLE ([ItemID] int, [RequestResult] int);
DECLARE @Choices TABLE
(
    [Kind] varchar(40), [ID] int, [Code] nvarchar(200), [Name] nvarchar(400), [DateFrom] varchar(10),
    [DateTo] varchar(10), [IconID] int, [IsOperational] int, [CountryIDs] varchar(max), [GroupCode] nvarchar(100)
);
DECLARE @Plain   TABLE ([No] bigint, [Block] varchar(30), [Cells] nvarchar(max), [RowHeight] numeric(9, 2));
DECLARE @Effect  TABLE ([No] bigint, [Block] varchar(30), [Cells] nvarchar(max), [RowHeight] numeric(9, 2));
DECLARE @List    TABLE
(
    [ContractID] int, [CompanyID] int, [HotelID] int, [HotelCode] nvarchar(60), [HotelName] nvarchar(400),
    [OperatorID] int, [OperatorCode] nvarchar(60), [OperatorName] nvarchar(400), [SeasonID] int,
    [SeasonCode] nvarchar(60), [BoardID] int, [BoardCode] nvarchar(60), [CurrencyID] int, [CurrencyCode] nvarchar(60),
    [UsageID] int, [MarketID] int, [MarketCode] nvarchar(60), [BuyingContractID] int, [DateFrom] date, [DateTo] date,
    [SalesFrom] date, [SalesTo] date, [Signed] varchar(10), [Status] int, [HotelStatus] int, [RevisionCount] int,
    [ShareCount] int, [TotalCount] int
);
DECLARE @Found   nvarchar(100) = N'';
DECLARE @HotelID int;
DECLARE @Message nvarchar(4000);
DECLARE @User    int = (SELECT MIN(U.[UsersID])
                        FROM   [system].[Users] AS U
                        WHERE  2 = (SELECT COUNT(DISTINCT G.[Form])
                                    FROM   [system].[UserGrantRows](U.[UsersID]) AS G
                                    WHERE  G.[Form] IN (10240, 10241)
                                    AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @ContractID int, @RoomID int, @ShareID int, @OtherID int, @OperatorID int, @SingleID int, @PrintID int;

-- Fiyatı olan son kontratlardan biri ve onun bir odası.
SELECT TOP (1) @ContractID = C.[ContractID], @HotelID = C.[HotelID], @RoomID = K.[RoomID]
FROM   [contract].[Contracts] AS C
       INNER JOIN [contract].[ContractRevisions] AS R
               ON R.[ContractID] = C.[ContractID] AND R.[RevisionNo] = 0 AND R.[Active] = 1
       INNER JOIN [contract].[ContractRooms] AS K
               ON K.[RevisionID] = R.[RevisionID] AND K.[Active] = 1
WHERE  C.[Active] = 1
AND    EXISTS (SELECT 1 FROM [contract].[ContractRates] AS T
               WHERE T.[ContractRoomID] = K.[ContractRoomID] AND T.[Active] = 1)
ORDER BY C.[ContractID] DESC, K.[RoomID];

BEGIN TRANSACTION;
BEGIN TRY
    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    -- Test veritabanında ortak operatörler olmayabilir.
    INSERT INTO [common].[Operators] ([OperatorID], [OperatorCode], [OperatorName], [AlterCode])
    SELECT J.[OperatorID], CONCAT(N'J', J.[OperatorID]), O.[OperatorName], 'JNT'
    FROM   [contract].[JointOperators]() AS J
           CROSS JOIN (SELECT TOP (1) X.[OperatorName] FROM [common].[Operators] AS X ORDER BY X.[OperatorID]) AS O
    WHERE  NOT EXISTS (SELECT 1 FROM [common].[Operators] AS X WHERE X.[OperatorID] = J.[OperatorID]);

    /* ---------- Operatörün grubu ---------- */
    INSERT INTO @Choices EXECUTE [contract].[GetContractsList] @UserId = @User, @View = 1;

    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Joint operators share one group', (SELECT COUNT(*) FROM [contract].[JointOperators]() AS J
                                                INNER JOIN [common].[Operators] AS O ON O.[OperatorID] = J.[OperatorID]
                                                WHERE O.[Active] = 1 AND O.[Status] = 1),
           (SELECT COUNT(*) FROM @Choices AS C
            INNER JOIN [contract].[JointOperators]() AS J ON J.[OperatorID] = C.[ID]
            WHERE C.[Kind] = 'Operator' AND C.[GroupCode] = N'#JOINT');

    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Other operators are grouped by main code', 0, COUNT(*)
    FROM   @Choices AS C
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[ID]
    WHERE  C.[Kind] = 'Operator'
    AND    NOT EXISTS (SELECT 1 FROM [contract].[JointOperators]() AS J WHERE J.[OperatorID] = C.[ID])
    AND    C.[GroupCode] <> ISNULL(NULLIF(O.[AlterCode], ''), ISNULL(O.[OperatorCode], N''));

    /* ---------- Odanın operatör payları: dört ortak operatör ve ortak olmayan bir operatör, hepsi kapalı ---------- */
    SELECT TOP (1) @SingleID = O.[OperatorID]
    FROM   [common].[Operators] AS O
    WHERE  O.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM [contract].[JointOperators]() AS J WHERE J.[OperatorID] = O.[OperatorID])
    ORDER BY O.[OperatorID];

    INSERT INTO [contract].[ContractRoomShares] ([ContractID], [RoomID], [OperatorID], [IsOpen], [IsExporting],
                                                 [Allotment], [Guaranteed], [SingleUse])
    SELECT @ContractID, @RoomID, V.[OperatorID], 0, 0, 0, 0, 0
    FROM  (SELECT J.[OperatorID] FROM [contract].[JointOperators]() AS J UNION SELECT @SingleID) AS V
    WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractRoomShares] AS X
                       WHERE X.[ContractID] = @ContractID AND X.[RoomID] = @RoomID
                       AND   X.[OperatorID] = V.[OperatorID] AND X.[Active] = 1);

    UPDATE [contract].[ContractRoomShares]
    SET    [IsOpen] = 0, [IsExporting] = 0
    WHERE  [ContractID] = @ContractID AND [RoomID] = @RoomID AND [Active] = 1;

    SELECT @OperatorID = MIN(J.[OperatorID]) FROM [contract].[JointOperators]() AS J;
    SELECT @ShareID = MAX(IIF(X.[OperatorID] = @OperatorID, X.[RoomShareID], NULL)),
           @OtherID = MAX(IIF(X.[OperatorID] <> @OperatorID, X.[RoomShareID], NULL))
    FROM   [contract].[ContractRoomShares] AS X
           INNER JOIN [contract].[JointOperators]() AS J
                   ON J.[OperatorID] = X.[OperatorID]
    WHERE  X.[ContractID] = @ContractID AND X.[RoomID] = @RoomID AND X.[Active] = 1;

    INSERT INTO @Saved EXECUTE [contract].[CrudContractRoomShares] @RoomShareID = @ShareID, @IsOpen = 1,
                               @UserId = @User, @UserTerminal = 'T043', @Request = 'UPDATE';
    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Opening one joint operator opens the other three, export stays', N'4 open, 0 exporting',
           CONCAT(SUM(X.[IsOpen]), N' open, ', SUM(X.[IsExporting]), N' exporting')
    FROM   [contract].[ContractRoomShares] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[RoomID] = @RoomID AND X.[Active] = 1;

    INSERT INTO @Saved EXECUTE [contract].[CrudContractRoomShares] @RoomShareID = @OtherID, @IsOpen = 0,
                               @UserId = @User, @UserTerminal = 'T043', @Request = 'UPDATE';
    INSERT INTO @Saved EXECUTE [contract].[CrudContractRoomShares] @RoomShareID = @ShareID, @IsOpen = 1, @Allotment = 5,
                               @UserId = @User, @UserTerminal = 'T043', @Request = 'UPDATE';
    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Closing is single and saving an open row again does not reopen it', 3, SUM(X.[IsOpen])
    FROM   [contract].[ContractRoomShares] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[RoomID] = @RoomID AND X.[Active] = 1;

    INSERT INTO @Saved EXECUTE [contract].[CrudContractRoomShares] @RoomShareID = @ShareID, @IsExporting = 1,
                               @UserId = @User, @UserTerminal = 'T043', @Request = 'UPDATE';
    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Exporting one joint operator exports the other three', N'3 open, 4 exporting',
           CONCAT(SUM(X.[IsOpen]), N' open, ', SUM(X.[IsExporting]), N' exporting')
    FROM   [contract].[ContractRoomShares] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[RoomID] = @RoomID AND X.[Active] = 1;

    UPDATE [contract].[ContractRoomShares]
    SET    [IsOpen] = 0
    WHERE  [ContractID] = @ContractID AND [RoomID] = @RoomID AND [Active] = 1;
    SELECT @ShareID = X.[RoomShareID]
    FROM   [contract].[ContractRoomShares] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[RoomID] = @RoomID AND X.[OperatorID] = @SingleID AND X.[Active] = 1;
    INSERT INTO @Saved EXECUTE [contract].[CrudContractRoomShares] @RoomShareID = @ShareID, @IsOpen = 1,
                               @UserId = @User, @UserTerminal = 'T043', @Request = 'UPDATE';
    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Another operator opens alone', 1, SUM(X.[IsOpen])
    FROM   [contract].[ContractRoomShares] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[RoomID] = @RoomID AND X.[Active] = 1;

    /* ---------- Export süzgeci: kontratın kendi operatörü @SingleID değildir ---------- */
    UPDATE [contract].[Contracts]
    SET    [IsExporting] = 1, [OperatorID] = @OperatorID
    WHERE  [ContractID] = @ContractID;
    UPDATE [contract].[ContractShares]
    SET    [IsExporting] = 0
    WHERE  [ContractID] = @ContractID AND [OperatorID] = @SingleID AND [Active] = 1;
    IF @@ROWCOUNT = 0
        INSERT INTO [contract].[ContractShares] ([ContractID], [OperatorID], [SharingID], [IsExporting])
        VALUES (@ContractID, @SingleID, 14319, 0);

    DELETE FROM @List;
    INSERT INTO @List
    EXECUTE [contract].[GetContractsList] @UserId = @User, @HotelID = @HotelID, @Exported = 1;
    SET @Found += IIF(EXISTS (SELECT 1 FROM @List AS L WHERE L.[ContractID] = @ContractID), N'yes ', N'no ');
    DELETE FROM @List;
    INSERT INTO @List
    EXECUTE [contract].[GetContractsList] @UserId = @User, @HotelID = @HotelID, @Exported = 1,
            @OperatorID = @OperatorID;
    SET @Found += IIF(EXISTS (SELECT 1 FROM @List AS L WHERE L.[ContractID] = @ContractID), N'yes ', N'no ');
    DELETE FROM @List;
    INSERT INTO @List
    EXECUTE [contract].[GetContractsList] @UserId = @User, @HotelID = @HotelID, @Exported = 1,
            @OperatorID = @SingleID;
    SET @Found += IIF(EXISTS (SELECT 1 FROM @List AS L WHERE L.[ContractID] = @ContractID), N'yes ', N'no ');

    UPDATE [contract].[ContractShares]
    SET    [IsExporting] = 1
    WHERE  [ContractID] = @ContractID AND [OperatorID] = @SingleID AND [Active] = 1;
    DELETE FROM @List;
    INSERT INTO @List
    EXECUTE [contract].[GetContractsList] @UserId = @User, @HotelID = @HotelID, @Exported = 1,
            @OperatorID = @SingleID;
    SET @Found += IIF(EXISTS (SELECT 1 FROM @List AS L WHERE L.[ContractID] = @ContractID), N'yes ', N'no ');

    UPDATE [contract].[Contracts] SET [IsExporting] = 0 WHERE [ContractID] = @ContractID;
    DELETE FROM @List;
    INSERT INTO @List
    EXECUTE [contract].[GetContractsList] @UserId = @User, @HotelID = @HotelID, @Exported = 1;
    SET @Found += IIF(EXISTS (SELECT 1 FROM @List AS L WHERE L.[ContractID] = @ContractID), N'yes ', N'no ');
    DELETE FROM @List;
    INSERT INTO @List
    EXECUTE [contract].[GetContractsList] @UserId = @User, @HotelID = @HotelID, @Exported = 1,
            @OperatorID = @SingleID;
    SET @Found += IIF(EXISTS (SELECT 1 FROM @List AS L WHERE L.[ContractID] = @ContractID), N'yes ', N'no ');
    INSERT INTO @Results ([Test], [Expected], [Actual])
    VALUES (N'Exported: all, own operator, closed share, open share; then the contract is closed',
            N'yes yes no yes no no', RTRIM(@Found));
    /* ---------- Fiyat etkisi ---------- */
    INSERT INTO @Plain EXECUTE [contract].[GetContractPrintsList] @UserId = @User, @ContractID = @ContractID;
    INSERT INTO @Effect EXECUTE [contract].[GetContractPrintsList] @UserId = @User, @ContractID = @ContractID,
                                @PriceEffect = -7.5;

    -- Belgedeki fiyat iki hanelidir; kayıttaki üçüncü hane sonucu en çok bir kuruş değiştirir.
    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Every printed price has the effect', N'yes, 0 wrong',
           CONCAT(IIF(COUNT(*) > 0, N'yes', N'no'), N', ', ISNULL(SUM(IIF(ABS(TRY_CONVERT(numeric(15, 2), E.[value])
                  - FLOOR(TRY_CONVERT(numeric(15, 2), V.[value]) * 92.5 + 0.5) / 100) <= 0.01, 0, 1)), 0), N' wrong')
    FROM   @Plain AS P
           INNER JOIN @Effect AS X
                   ON X.[No] = P.[No]
           CROSS APPLY OPENJSON(P.[Cells]) AS V
           INNER JOIN (SELECT Y.[No], J.[key], J.[value] FROM @Effect AS Y CROSS APPLY OPENJSON(Y.[Cells]) AS J) AS E
                   ON E.[No] = X.[No] AND E.[key] = V.[key]
    WHERE  P.[Block] IN ('RateRoom', 'RatePax')
    AND    V.[key] LIKE 'P[0-9]%'
    AND    TRY_CONVERT(numeric(15, 2), V.[value]) IS NOT NULL;

    INSERT INTO @Results ([Test], [Expected], [Actual])
    SELECT N'Other rows and the formulas do not change', 0, COUNT(*)
    FROM   @Plain AS P
           FULL JOIN @Effect AS X
                  ON X.[No] = P.[No]
    WHERE  ISNULL(P.[Block], '') <> ISNULL(X.[Block], '')
    OR     (P.[Block] NOT IN ('RateRoom', 'RatePax') AND ISNULL(P.[Cells], N'') <> ISNULL(X.[Cells], N''));

    BEGIN TRY
        SET @Message = N'accepted';
        INSERT INTO @Effect EXECUTE [contract].[GetContractPrintsList] @UserId = @User, @ContractID = @ContractID,
                                    @PriceEffect = -100;
    END TRY
    BEGIN CATCH
        SET @Message = IIF(ERROR_MESSAGE() LIKE N'%price effect%', N'rejected', ERROR_MESSAGE());
    END CATCH;
    INSERT INTO @Results ([Test], [Expected], [Actual]) VALUES (N'-100 % is rejected', N'rejected', @Message);
END TRY
BEGIN CATCH
    INSERT INTO @Results ([Test], [Expected], [Actual])
    VALUES (N'No unexpected error', N'none', CONCAT(ERROR_PROCEDURE(), N' ', ERROR_LINE(), N': ', ERROR_MESSAGE()));
END CATCH;

IF @@TRANCOUNT > 0
    ROLLBACK TRANSACTION;

SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0 OR @Total < 10
BEGIN
    SET @Message = CONCAT(N'T043: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T043: all ', @Total, N' tests passed.');
GO
