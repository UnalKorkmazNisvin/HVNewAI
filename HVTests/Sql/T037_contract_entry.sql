/* ============================================================================
   HappyVerse - SQL kabul testi T037: Kontrat girişi (Sql\093, 096, 120)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır (yalnızca sequence'lar
   ilerler). Kontrat girişi yalnızca o transaction'ın içinde açılır, dışarıdan görünmez. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T037_contract_entry.sql
   Kapsam:
     - Metinler : ekranın metinleri label'larda (1003) İngilizce ve Türkçe olarak vardır
     - Yetki    : bilinmeyen kullanıcı öneri okuyamaz (403); giriş kapalıyken kayıt 422 döner
     - Öneriler : sezonun tarihleri, pazarın dövizi, operatörün pazarı kartlarındakiyle aynıdır
     - Pazar    : pazar listesinin operasyonel ülkeleri ve grupların ülkeleri
     - Pencere  : kontratla birlikte kaydedilen paylaşımlar ve iptal koşulları
     - Kayıt    : önerilerle açılan kontrat; güncelleme, revizyon, dönem, paylaşım, iptal koşulu ve silme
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
FROM  (VALUES (N'Shared Allotment'), (N'Prices Taken From'), (N'Own Prices'), (N'Second Signer or E-mail'))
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
                                 WHERE  G.[Form] IN (10240, 10242)
                                 AND    G.[Grants] BETWEEN 10439 AND 10441));
DECLARE @WasOpen int = ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                               WHERE P.[Code] = 'ContractEntryOpen'), 0);
DECLARE @Error int = 0;

INSERT @Results VALUES (N'A user can delete contracts and periods', N'yes', IIF(@User IS NULL, N'no', N'yes'),
                        IIF(@User IS NULL, 0, 1));

BEGIN TRY
    EXECUTE [contract].[GetContractDefaultsList] @UserId = -1;
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'An unknown user cannot read the defaults', N'50403', @Error, IIF(@Error = 50403, 1, 0));

-- Alan verilmediği için giriş açıkken de bir şey kaydedilmez (400).
SET @Error = 0;
BEGIN TRY
    EXECUTE [contract].[CrudContracts] @ContractID = 0, @UserId = @User, @UserTerminal = 'T037', @Request = 'CREATE';
END TRY
BEGIN CATCH
    SET @Error = ERROR_NUMBER();
END CATCH
INSERT @Results VALUES (N'Saving is refused while the entry is closed', IIF(@WasOpen = 1, N'50400', N'50422'), @Error,
                        IIF(@Error = IIF(@WasOpen = 1, 50400, 50422), 1, 0));

/* ---------- Öneriler ---------- */
DECLARE @Defaults TABLE ([DateFrom] date, [DateTo] date, [MarketID] int, [CurrencyID] int, [CountryIDs] varchar(max),
                         [ApplicationID] int, [PaymentID] int, [PaymentDayID] int, [PaymentDay] int, [UsageID] int,
                         [SignedBy] nvarchar(80), [HotelSignedBy] nvarchar(80), [HotelSignedByEx] nvarchar(80),
                         [InfantAge] numeric(5, 2), [RoomCount] int, [TotalRooms] int,
                         [ShareOperatorIDs] varchar(max), [EntryOpen] int);
DECLARE @SeasonID   int;
DECLARE @OperatorID int;
DECLARE @HotelID    int;
DECLARE @MarketID   int;
DECLARE @CurrencyID int;
DECLARE @BoardID    int;
DECLARE @CompanyID  int;
DECLARE @Countries  varchar(4000);
DECLARE @From       date;
DECLARE @To         date;
DECLARE @Today      date;

-- Kaynak: tarihli sezonu ve dövizli pazarı olan en yeni kontrat.
SELECT TOP (1) @SeasonID = C.[SeasonID], @OperatorID = C.[OperatorID], @HotelID = C.[HotelID],
       @MarketID = C.[MarketID], @BoardID = C.[BoardID], @CompanyID = C.[CompanyID], @CurrencyID = F.[FinancialID],
       @From = S.[DateFrom], @To = S.[DateTo]
FROM   [contract].[Contracts] AS C
       INNER JOIN [system].[Commons] AS S
               ON  S.[CommonID] = C.[SeasonID]
               AND S.[CommonType] = 1197
               AND S.[Active] = 1
               AND S.[DateFrom] < S.[DateTo]
       INNER JOIN [system].[Geographics] AS M
               ON  M.[GeographicID] = C.[MarketID]
               AND M.[GeographicType] IN (1112, 1123)
               AND M.[Active] = 1
       INNER JOIN [system].[Financials] AS F
               ON  F.[FinancialID] = M.[AlterID]
               AND F.[FinancialType] = 1132
               AND F.[Active] = 1
       INNER JOIN [common].[Operators] AS O
               ON  O.[OperatorID] = C.[OperatorID]
               AND O.[Active] = 1
WHERE  C.[Active] = 1
AND    EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = C.[HotelID] AND H.[Active] = 1)
AND    EXISTS (SELECT 1 FROM [common].[Company] AS X WHERE X.[CompanyID] = C.[CompanyID] AND X.[Active] = 1)
AND    EXISTS (SELECT 1 FROM [system].[Commons] AS X WHERE X.[CommonID] = C.[BoardID] AND X.[Active] = 1)
AND    EXISTS (SELECT 1 FROM [common].[Rooms] AS R
               WHERE R.[HotelID] = C.[HotelID] AND R.[Active] = 1 AND R.[Status] = 1 AND R.[Order] <> 99)
ORDER BY C.[ContractID] DESC;

INSERT @Results VALUES (N'There is a contract to try', N'yes', IIF(@HotelID IS NULL, N'no', N'yes'),
                        IIF(@HotelID IS NULL, 0, 1));

INSERT @Defaults
EXECUTE [contract].[GetContractDefaultsList] @UserId = @User, @SeasonID = @SeasonID, @OperatorID = @OperatorID,
        @HotelID = @HotelID, @MarketID = @MarketID;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The defaults are one row and tell if the entry is open', CONCAT(N'1 | ', @WasOpen),
       CONCAT(COUNT(*), N' | ', MAX(D.[EntryOpen])), IIF(COUNT(*) = 1 AND MAX(D.[EntryOpen]) = @WasOpen, 1, 0)
FROM   @Defaults AS D;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The dates are those of the season', CONCAT(@From, N' - ', @To), CONCAT(D.[DateFrom], N' - ', D.[DateTo]),
       IIF(D.[DateFrom] = @From AND D.[DateTo] = @To, 1, 0)
FROM   @Defaults AS D;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'The currency is that of the market', @CurrencyID, D.[CurrencyID],
       IIF(D.[MarketID] = @MarketID AND D.[CurrencyID] = @CurrencyID, 1, 0)
FROM   @Defaults AS D;

SELECT @Countries = NULLIF(LEFT(D.[CountryIDs], 4000), '') FROM @Defaults AS D;

-- Pazar listesi: operasyonel ülkeler ve pazar grupları; grubun ülkeleri önerilenlerle aynıdır.
DECLARE @Choices TABLE ([Kind] varchar(30), [ID] int, [Code] nvarchar(50), [Name] nvarchar(max), [DateFrom] varchar(10),
                        [DateTo] varchar(10), [IconID] int, [IsOperational] int, [CountryIDs] varchar(max),
                        [GroupCode] nvarchar(50));
INSERT @Choices
EXECUTE [contract].[GetContractsList] @UserId = @User, @View = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'New contract: the suggested company is the parameter', V.[Expected], V.[Actual],
       IIF(V.[Expected] = V.[Actual], 1, 0)
FROM  (SELECT ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                      WHERE  P.[Code] = 'ContractCompanyID'), -1) AS [Expected],
              ISNULL((SELECT MAX(C.[ID]) FROM @Choices AS C WHERE C.[Kind] = 'ContractCompany'), 0) AS [Actual]) AS V;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Markets: groups and operational countries only are operational', V.[Expected], V.[Actual],
       IIF(V.[Expected] = V.[Actual] AND V.[Actual] > 0 AND V.[Wrong] = 0, 1, 0)
FROM  (SELECT (SELECT COUNT(*) FROM [system].[Geographics] AS G
               WHERE  G.[Active] = 1 AND G.[Status] = 1
               AND   (G.[GeographicType] = 1123 OR (G.[GeographicType] = 1112 AND G.[IsSpecial] = 1))) AS [Expected],
              (SELECT COUNT(*) FROM @Choices AS C WHERE C.[Kind] = 'Market' AND C.[IsOperational] = 1) AS [Actual],
              (SELECT COUNT(*) FROM @Choices AS C
                      INNER JOIN [system].[Geographics] AS G ON G.[GeographicID] = C.[ID]
               WHERE  C.[Kind] = 'Country' AND C.[IsOperational] <> G.[IsSpecial]) AS [Wrong]) AS V;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Currencies: only the operational ones are marked', V.[Expected], V.[Actual],
       IIF(V.[Expected] = V.[Actual] AND V.[Actual] > 0 AND V.[Wrong] = 0, 1, 0)
FROM  (SELECT (SELECT COUNT(*) FROM [system].[Financials] AS F
               WHERE  F.[FinancialType] = 1132 AND F.[Active] = 1 AND F.[Status] = 1
               AND    F.[IsSpecial] = 1) AS [Expected],
              (SELECT COUNT(*) FROM @Choices AS C WHERE C.[Kind] = 'Currency' AND C.[IsOperational] = 1) AS [Actual],
              (SELECT COUNT(*) FROM @Choices AS C
                      INNER JOIN [system].[Financials] AS F ON F.[FinancialID] = C.[ID]
               WHERE  C.[Kind] = 'Currency' AND C.[IsOperational] <> IIF(F.[IsSpecial] = 1, 1, 0)) AS [Wrong]) AS V;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Markets: the countries of the market are the proposed ones', LEFT(@Countries, 400), LEFT(V.[IDs], 400),
       IIF(V.[IDs] = @Countries, 1, 0)
FROM  (SELECT MAX(IIF(C.[CountryIDs] = '', CONVERT(varchar(max), C.[ID]), C.[CountryIDs])) AS [IDs]
       FROM   @Choices AS C
       WHERE  C.[Kind] = 'Market'
       AND    C.[ID] = @MarketID) AS V;
SELECT @Countries = ISNULL(@Countries, CONVERT(varchar(20), MIN(G.[GeographicID])))
FROM   [system].[Geographics] AS G
WHERE  G.[GeographicType] = 1112
AND    G.[Active] = 1;

DELETE FROM @Defaults;
INSERT @Defaults
EXECUTE [contract].[GetContractDefaultsList] @UserId = @User, @OperatorID = @OperatorID;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Without a season and a market: no dates, the market of the operator', V.[MarketID], D.[MarketID],
       IIF(D.[DateFrom] = '19000101' AND D.[MarketID] = V.[MarketID], 1, 0)
FROM   @Defaults AS D
       CROSS JOIN (SELECT ISNULL(MAX(G.[GeographicID]), 0) AS [MarketID]
                   FROM   [common].[Operators] AS O
                          INNER JOIN [system].[Geographics] AS G
                                  ON  G.[GeographicID] = TRY_CONVERT(int, JSON_VALUE(IIF(ISJSON(O.[Details]) = 1,
                                                             O.[Details], NULL), '$.operationals.market'))
                                  AND G.[GeographicType] IN (1112, 1123)
                                  AND G.[Active] = 1
                   WHERE  O.[OperatorID] = @OperatorID) AS V;

/* ---------- Kayıt ---------- */
DECLARE @Saved      TABLE ([ItemID] int, [RequestResult] int);
DECLARE @ContractID int;
DECLARE @RevisionID int;
DECLARE @PeriodID   int;
DECLARE @SecondID   int;
DECLARE @ShareID    int;
DECLARE @ShareWith  int;
DECLARE @TermID     int;
DECLARE @Kept       int;
DECLARE @Json       nvarchar(max);
DECLARE @SplitDate  date = DATEADD(DAY, DATEDIFF(DAY, @From, @To) / 2, @From);

SET @Today = IIF(CONVERT(date, SYSUTCDATETIME()) < @From, CONVERT(date, SYSUTCDATETIME()), @From);

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 1 WHERE [Code] = 'ContractEntryOpen';

    INSERT @Saved
    EXECUTE [contract].[CrudContracts] @ContractID = 0, @CompanyID = @CompanyID, @HotelID = @HotelID,
            @OperatorID = @OperatorID, @SeasonID = @SeasonID, @BoardID = @BoardID, @CurrencyID = @CurrencyID,
            @UsageID = 13806, @MarketID = @MarketID, @BuyingContractID = 0, @CountryIDs = @Countries,
            @DateFrom = @From, @DateTo = @To, @SalesFrom = @Today, @SalesTo = @To, @Signed = @Today, @Status = 3,
            @HotelStatus = 3, @Notes = N'T037', @UserId = @User, @UserTerminal = 'T037', @Request = 'CREATE';
    SELECT @ContractID = S.[ItemID] FROM @Saved AS S;
    SELECT @RevisionID = R.[RevisionID]
    FROM   [contract].[ContractRevisions] AS R
    WHERE  R.[ContractID] = @ContractID AND R.[RevisionNo] = 0 AND R.[Active] = 1;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The new contract is a waiting draft with the dates of the season', CONCAT(@From, N' - ', @To, N' | 3'),
           CONCAT(R.[DateFrom], N' - ', R.[DateTo], N' | ', R.[Status]),
           IIF(R.[DateFrom] = @From AND R.[DateTo] = @To AND R.[Status] = 3, 1, 0)
    FROM  (VALUES (@RevisionID)) AS V ([RevisionID])
           LEFT JOIN [contract].[ContractRevisions] AS R
                  ON R.[RevisionID] = V.[RevisionID];

    EXECUTE [contract].[CrudContracts] @ContractID = @ContractID, @MinStay = 3, @SignedBy = N'T037',
            @UserId = @User, @UserTerminal = 'T037', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The contract card is updated, the other fields stay', N'3 | T037',
           CONCAT(C.[MinStay], N' | ', C.[SignedBy]),
           IIF(C.[MinStay] = 3 AND C.[SignedBy] = N'T037' AND C.[BoardID] = @BoardID, 1, 0)
    FROM   [contract].[Contracts] AS C
    WHERE  C.[ContractID] = @ContractID;

    EXECUTE [contract].[CrudContractRevisions] @RevisionID = @RevisionID, @Status = 2, @Remarks = N'T037',
            @UserId = @User, @UserTerminal = 'T037', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Status and notes are updated on the revision', N'2 | T037', CONCAT(R.[Status], N' | ', R.[Remarks]),
           IIF(R.[Status] = 2 AND R.[Remarks] = N'T037' AND R.[DateTo] = @To, 1, 0)
    FROM   [contract].[ContractRevisions] AS R
    WHERE  R.[RevisionID] = @RevisionID;

    -- İlk dönem revizyonun bütün tarihleridir, ikincisi onu böler.
    DELETE FROM @Saved;
    INSERT @Saved
    EXECUTE [contract].[CrudContractPeriods] @PeriodID = 0, @RevisionID = @RevisionID, @MinStay = 2,
            @UserId = @User, @UserTerminal = 'T037', @Request = 'CREATE';
    SELECT @PeriodID = S.[ItemID] FROM @Saved AS S;
    DELETE FROM @Saved;
    INSERT @Saved
    EXECUTE [contract].[CrudContractPeriods] @PeriodID = 0, @RevisionID = @RevisionID, @DateFrom = @SplitDate,
            @MainPeriodID = @PeriodID, @UserId = @User, @UserTerminal = 'T037', @Request = 'CREATE';
    SELECT @SecondID = S.[ItemID] FROM @Saved AS S;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A new period splits the first one and takes its values', N'2 periods', CONCAT(COUNT(*), N' periods'),
           IIF(COUNT(*) = 2 AND MIN(P.[DateFrom]) = @From AND MAX(P.[DateTo]) = @To AND MIN(P.[MinStay]) = 2
               AND MAX(IIF(P.[PeriodID] = @SecondID, P.[MainPeriodID], 0)) = @PeriodID
               AND MAX(IIF(P.[PeriodID] = @PeriodID, P.[DateTo], NULL)) = DATEADD(DAY, -1, @SplitDate), 1, 0)
    FROM   [contract].[ContractPeriods] AS P
    WHERE  P.[RevisionID] = @RevisionID AND P.[Active] = 1;

    EXECUTE [contract].[CrudContractPeriods] @PeriodID = @SecondID, @UserId = @User, @UserTerminal = 'T037',
            @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Deleting it gives the days back', CONCAT(N'1 | ', @To), CONCAT(COUNT(*), N' | ', MAX(P.[DateTo])),
           IIF(COUNT(*) = 1 AND MAX(P.[DateTo]) = @To, 1, 0)
    FROM   [contract].[ContractPeriods] AS P
    WHERE  P.[RevisionID] = @RevisionID AND P.[Active] = 1;

    -- Kontrat penceresi: kontratla birlikte kaydedilen paylaşımlar ve iptal koşulları.
    SELECT @ShareWith = MIN(O.[OperatorID])
    FROM   [common].[Operators] AS O
    WHERE  O.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractOperators]() AS X
                       WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = O.[OperatorID]);
    SELECT @Kept = COUNT(*) FROM [contract].[ContractShares] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[Active] = 1;
    SET @Json = CONCAT(N'[{"OperatorID":', @ShareWith, N',"IsShared":1,"SharingID":14321,"IsExporting":0,"DateFrom":"',
                       CONVERT(varchar(10), @From, 23), N'","DateTo":null,"Remarks":"T037"}]');
    EXECUTE [contract].[CrudContracts] @ContractID = @ContractID, @Shares = @Json,
            @Cancellations = N'[{"DaysBefore":0,"Nights":3},{"DaysBefore":3,"Nights":1},{"DaysBefore":0,"Nights":0}]',
            @UserId = @User, @UserTerminal = 'T037', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The contract window adds an operator and keeps the others', CONCAT(@Kept + 1, N' | 14321 | T037'),
           CONCAT(COUNT(*), N' | ', MAX(IIF(X.[OperatorID] = @ShareWith, X.[SharingID], NULL)), N' | ',
                  MAX(X.[Remarks])),
           IIF(COUNT(*) = @Kept + 1 AND MAX(IIF(X.[OperatorID] = @ShareWith, X.[SharingID], NULL)) = 14321
               AND MAX(IIF(X.[OperatorID] = @ShareWith, X.[DateFrom], NULL)) = @From
               AND MAX(IIF(X.[OperatorID] = @ShareWith, X.[IsExporting], NULL)) = 0, 1, 0)
    FROM   [contract].[ContractShares] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[Active] = 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'It saves the cancellation rules, empty lines are left out', N'0:3, 3:1',
           STRING_AGG(CONCAT(X.[DaysBefore], N':', X.[Nights]), N', ') WITHIN GROUP (ORDER BY X.[LineNo]),
           IIF(STRING_AGG(CONCAT(X.[DaysBefore], N':', X.[Nights]), N', ') WITHIN GROUP (ORDER BY X.[LineNo])
               = N'0:3, 3:1', 1, 0)
    FROM   [contract].[ContractCancellations] AS X
    WHERE  X.[ContractID] = @ContractID AND X.[Active] = 1;

    SET @Json = CONCAT(N'[{"OperatorID":', @ShareWith, N',"IsShared":0,"RowVersion":',
                       (SELECT CONVERT(bigint, X.[Version]) FROM [contract].[ContractShares] AS X
                        WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = @ShareWith AND X.[Active] = 1),
                       N'}]');
    EXECUTE [contract].[CrudContracts] @ContractID = @ContractID, @Shares = @Json,
            @Cancellations = N'[{"DaysBefore":3,"Nights":2},{"DaysBefore":10,"Nights":1}]',
            @UserId = @User, @UserTerminal = 'T037', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'It removes the operator and rewrites the rules', CONCAT(@Kept, N' | 3:2, 10:1'),
           CONCAT(V.[Shares], N' | ', V.[Rules]), IIF(V.[Shares] = @Kept AND V.[Rules] = N'3:2, 10:1', 1, 0)
    FROM  (SELECT (SELECT COUNT(*) FROM [contract].[ContractShares] AS X
                   WHERE X.[ContractID] = @ContractID AND X.[Active] = 1) AS [Shares],
                  (SELECT STRING_AGG(CONCAT(X.[DaysBefore], N':', X.[Nights]), N', ')
                              WITHIN GROUP (ORDER BY X.[LineNo])
                   FROM   [contract].[ContractCancellations] AS X
                   WHERE  X.[ContractID] = @ContractID AND X.[Active] = 1) AS [Rules]) AS V;
    EXECUTE [contract].[CrudContracts] @ContractID = @ContractID, @Cancellations = N'[]',
            @UserId = @User, @UserTerminal = 'T037', @Request = 'UPDATE';

    SELECT @ShareWith = MIN(O.[OperatorID])
    FROM   [common].[Operators] AS O
    WHERE  O.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractOperators]() AS X
                       WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = O.[OperatorID]);
    DELETE FROM @Saved;
    INSERT @Saved
    EXECUTE [contract].[CrudContractShares] @ShareID = 0, @ContractID = @ContractID, @OperatorID = @ShareWith,
            @SharingID = 14319, @IsExporting = 0, @DateFrom = @From, @DateTo = @To, @UserId = @User,
            @UserTerminal = 'T037', @Request = 'CREATE';
    SELECT @ShareID = S.[ItemID] FROM @Saved AS S;
    EXECUTE [contract].[CrudContractShares] @ShareID = @ShareID, @IsExporting = 1, @DateFrom = @From,
            @Remarks = N'T037', @UserId = @User, @UserTerminal = 'T037', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A sharing row is added and updated; an empty date is cleared', N'1 | T037',
           CONCAT(X.[IsExporting], N' | ', X.[Remarks]),
           IIF(X.[IsExporting] = 1 AND X.[Remarks] = N'T037' AND X.[DateFrom] = @From AND X.[DateTo] IS NULL, 1, 0)
    FROM   [contract].[ContractShares] AS X
    WHERE  X.[ShareID] = @ShareID AND X.[Active] = 1;

    DELETE FROM @Saved;
    INSERT @Saved
    EXECUTE [contract].[CrudContractCancellations] @CancellationID = 0, @ContractID = @ContractID, @DaysBefore = 7,
            @Nights = 1, @UserId = @User, @UserTerminal = 'T037', @Request = 'CREATE';
    SELECT @TermID = S.[ItemID] FROM @Saved AS S;
    EXECUTE [contract].[CrudContractCancellations] @CancellationID = @TermID, @DaysBefore = 7, @Nights = 2,
            @UserId = @User, @UserTerminal = 'T037', @Request = 'UPDATE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A cancellation term is added and updated', N'7 | 2', CONCAT(X.[DaysBefore], N' | ', X.[Nights]),
           IIF(X.[DaysBefore] = 7 AND X.[Nights] = 2, 1, 0)
    FROM   [contract].[ContractCancellations] AS X
    WHERE  X.[CancellationID] = @TermID AND X.[Active] = 1;

    EXECUTE [contract].[CrudContracts] @ContractID = @ContractID, @UserId = @User, @UserTerminal = 'T037',
            @Request = 'DELETE';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Deleting the contract closes its rows', N'0', COUNT(*), IIF(COUNT(*) = 0, 1, 0)
    FROM  (SELECT C.[ContractID] FROM [contract].[Contracts] AS C
           WHERE C.[ContractID] = @ContractID AND C.[Active] = 1
           UNION ALL
           SELECT R.[ContractID] FROM [contract].[ContractRevisions] AS R
           WHERE R.[ContractID] = @ContractID AND R.[Active] = 1
           UNION ALL
           SELECT S.[ContractID] FROM [contract].[ContractShares] AS S
           WHERE S.[ContractID] = @ContractID AND S.[Active] = 1
           UNION ALL
           SELECT L.[ContractID] FROM [contract].[ContractCancellations] AS L
           WHERE L.[ContractID] = @ContractID AND L.[Active] = 1) AS A;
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
    SET @Message = CONCAT(N'T037: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T037: all ', @Total, N' tests passed.');
GO
