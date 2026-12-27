/* ============================================================================
   HappyVerse - Yeni sistemde kartı olmayan operatörler (27.12.2026)
   Kaynak: HAPPYCORESSUN2.tscommon.Operators (eski veritabanının güncel yedeği). Kullanıcı kararı 27.12.2026: eksik
   operatörler elle açılmaz, buradan taşınır. Rezervasyon aktarımı (128) bu kartlara bağlıdır.
   Bu script yalnızca yordamı oluşturur, veri taşımaz. Tekrar çalıştırılabilir. Önce 014 ve 017 çalışmış olmalıdır.

   Kullanım : EXECUTE [common].[ImportMissingOperatorCards];               -- eklenecekleri gösterir, yazmaz
              EXECUTE [common].[ImportMissingOperatorCards] @Apply = 1;
   Kapsam   : @OperatorIDs listesi. Varsayılan üç kart, girişi 2026 ve sonrası olan rezervasyonların kullandıklarıdır.
              Numara korunur: eski rezervasyonlar o numaraya bağlıdır.
   Koruma   : numarası burada olan karta dokunulmaz. Kodu burada etkin başka bir kartta olan kart eklenmez ve
              uyarılır. Adı aynı olan kart eklenir ve uyarılır (ekrandan kaydedilirken ad değiştirilmelidir).
              Eskide etkin olmayan kart silinmiş işaretiyle gelir ve uyarılır.
   Bağlantı : ülke, pazar, döviz, tür, ödeme, şirket ve bağlı operatörlerden burada olmayanlar listelenir; değer
              eskideki gibi yazılır. Bağlı operatör eksikse numarası @OperatorIDs'e eklenip yeniden çalıştırılır.
   Sonuçlar : 1) kart başına durum (Added / ToAdd / AlreadyHere / CodeInUse / NotInOldSystem)   2) uyarılar
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [common].[ImportMissingOperatorCards]
(
    @Apply       bit          = 0,
    @OperatorIDs varchar(max) = '1006,1361,1381'
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @MaxID bigint;
    DECLARE @Sql   nvarchar(200);

    DECLARE @Cards    TABLE ([OperatorID] int NOT NULL PRIMARY KEY, [State] varchar(20) NOT NULL);
    DECLARE @Links    TABLE ([OperatorID] int NOT NULL, [Field] varchar(20) NOT NULL, [LinkedID] int NOT NULL,
                             [Kind] varchar(12) NOT NULL);
    DECLARE @Warnings TABLE ([OperatorID] int NOT NULL, [Warning] nvarchar(300) NOT NULL);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı kodu ekleyemez.
        INSERT INTO @Cards ([OperatorID], [State])
        SELECT L.[OperatorID],
               CASE WHEN EXISTS (SELECT 1 FROM [common].[Operators] AS C WITH (UPDLOCK, HOLDLOCK)
                                 WHERE C.[OperatorID] = L.[OperatorID]) THEN 'AlreadyHere'
                    WHEN O.[OperatorID] IS NULL THEN 'NotInOldSystem'
                    WHEN O.[OperatorCode] <> N''
                         AND EXISTS (SELECT 1 FROM [common].[Operators] AS C WITH (UPDLOCK, HOLDLOCK)
                                     WHERE  C.[Active] = 1
                                     AND    C.[OperatorCode] = O.[OperatorCode] COLLATE DATABASE_DEFAULT)
                         THEN 'CodeInUse'
                    ELSE 'ToAdd' END
        FROM  (SELECT DISTINCT TRY_CONVERT(int, S.[value]) AS [OperatorID]
               FROM   STRING_SPLIT(@OperatorIDs, ',') AS S
               WHERE  TRY_CONVERT(int, S.[value]) > 0) AS L
               LEFT JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS O
                      ON O.[OperatorID] = L.[OperatorID];

        IF NOT EXISTS (SELECT 1 FROM @Cards)
            EXECUTE [system].[RaiseError] 400, 0, N'The list of operators is empty.';

        /* ---------- Kartın gösterdiği kayıtlar ---------- */
        INSERT INTO @Links ([OperatorID], [Field], [LinkedID], [Kind])
        SELECT O.[OperatorID], V.[Field], V.[LinkedID], V.[Kind]
        FROM   @Cards AS N
               INNER JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS O
                       ON O.[OperatorID] = N.[OperatorID]
               CROSS APPLY (SELECT IIF(ISJSON(O.[Details]) = 1, O.[Details], '{}') AS [Json]) AS D
               CROSS APPLY (VALUES
                   ('CountryID',      O.[CountryID],      'Geographic'),
                   ('MarketID',       O.[MarketID],       'Geographic'),
                   ('CategoryID',     O.[CategoryID],     'Caption'),
                   ('PaymentID',      O.[PaymentID],      'Caption'),
                   ('LocationID',     O.[LocationID],     'Caption'),
                   ('GroupID',        O.[GroupID],        'Operator'),
                   ('InvoicingID',    O.[InvoicingID],    'Operator'),
                   ('OperationID',    O.[OperationID],    'Operator'),
                   ('MainOperatorID', O.[MainOperatorID], 'Operator'),
                   ('AccountingID',   O.[AccountingID],   'Company'),
                   ('currency',       TRY_CONVERT(int, JSON_VALUE(D.[Json], '$.operationals.currency')), 'Financial'),
                   ('clientCountry',  TRY_CONVERT(int, JSON_VALUE(D.[Json], '$.operationals.clientCountry')),
                                      'Geographic'),
                   ('serviceType',    TRY_CONVERT(int, JSON_VALUE(D.[Json], '$.operationals.serviceType')), 'Common'))
                   AS V ([Field], [LinkedID], [Kind])
        WHERE  N.[State] IN ('ToAdd', 'CodeInUse')
        AND    V.[LinkedID] > 0;

        INSERT INTO @Warnings ([OperatorID], [Warning])
        SELECT L.[OperatorID],
               CONCAT(L.[Field], N' ', L.[LinkedID], N' (', LOWER(L.[Kind]), N') is not in this system.')
        FROM   @Links AS L
        WHERE  NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                           WHERE L.[Kind] = 'Geographic' AND G.[GeographicID] = L.[LinkedID])
        AND    NOT EXISTS (SELECT 1 FROM [system].[Captions] AS C
                           WHERE L.[Kind] = 'Caption' AND C.[CaptionID] = L.[LinkedID])
        AND    NOT EXISTS (SELECT 1 FROM [system].[Financials] AS F
                           WHERE L.[Kind] = 'Financial' AND F.[FinancialID] = L.[LinkedID])
        AND    NOT EXISTS (SELECT 1 FROM [system].[Commons] AS M
                           WHERE L.[Kind] = 'Common' AND M.[CommonID] = L.[LinkedID])
        AND    NOT EXISTS (SELECT 1 FROM [common].[Compania] AS P
                           WHERE L.[Kind] = 'Company' AND P.[CompanyID] = L.[LinkedID])
        AND    NOT EXISTS (SELECT 1 FROM [common].[Operators] AS X
                           WHERE L.[Kind] = 'Operator' AND X.[OperatorID] = L.[LinkedID])
        AND    NOT EXISTS (SELECT 1 FROM @Cards AS N
                           WHERE L.[Kind] = 'Operator' AND N.[OperatorID] = L.[LinkedID] AND N.[State] = 'ToAdd');

        INSERT INTO @Warnings ([OperatorID], [Warning])
        SELECT O.[OperatorID], CONCAT(N'The code ', O.[OperatorCode], N' belongs to operator ', C.[OperatorID],
                                      N' here; the card was not added.')
        FROM   @Cards AS N
               INNER JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS O
                       ON O.[OperatorID] = N.[OperatorID]
               INNER JOIN [common].[Operators] AS C
                       ON  C.[OperatorCode] = O.[OperatorCode] COLLATE DATABASE_DEFAULT
                       AND C.[Active] = 1
        WHERE  N.[State] = 'CodeInUse'
        UNION ALL
        SELECT O.[OperatorID], CONCAT(N'Operator ', C.[OperatorID], N' has the same name; rename one of them.')
        FROM   @Cards AS N
               INNER JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS O
                       ON O.[OperatorID] = N.[OperatorID]
               CROSS APPLY [system].[CaptionTexts](O.[OperatorName], 'EN') AS T
               INNER JOIN [common].[Operators] AS C
                       ON C.[Active] = 1
               CROSS APPLY [system].[CaptionTexts](C.[OperatorName], 'EN') AS H
        WHERE  N.[State] = 'ToAdd'
        AND    T.[TextEN] <> N''
        AND    H.[TextEN] = T.[TextEN] COLLATE DATABASE_DEFAULT
        UNION ALL
        SELECT O.[OperatorID], N'The card is not active in the old system; it comes as deleted.'
        FROM   @Cards AS N
               INNER JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS O
                       ON O.[OperatorID] = N.[OperatorID]
        WHERE  N.[State] = 'ToAdd'
        AND    O.[IsActive] <> 1
        UNION ALL
        SELECT A.[OperatorID], CONCAT(N'The code is also on card ', B.[OperatorID], N' of this list.')
        FROM   @Cards AS NA
               INNER JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS A
                       ON A.[OperatorID] = NA.[OperatorID]
               INNER JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS B
                       ON  B.[OperatorCode] = A.[OperatorCode]
                       AND B.[OperatorID] < A.[OperatorID]
               INNER JOIN @Cards AS NB
                       ON NB.[OperatorID] = B.[OperatorID]
        WHERE  A.[OperatorCode] <> N''
        AND    NA.[State] = 'ToAdd'
        AND    NB.[State] = 'ToAdd';

        IF @Apply = 1
        BEGIN
            INSERT INTO [common].[Operators]
                   ([OperatorID], [OperatorCode], [OperatorName], [OperatorHint], [Commons], [Details], [CategoryID],
                    [CountryID], [MarketID], [InvoicingID], [PaymentID], [GroupID], [OperationID], [AccountingID],
                    [LocationID], [MainOperatorID], [Order], [GiataCode], [AlterCode], [GroupCode], [TaxCode],
                    [TaxName], [AcctCode], [EInvoice], [EInvMail], [TruvaID], [ReferenceID], [RateMin], [RateMax],
                    [StayMin], [StayMax], [DateFrom], [DateTo], [Category], [Level], [Status], [IsCommon],
                    [IsUnderMain], [IsVisibleToWeb], [IsContracting], [IsPermitable], [IsBuyingtoMain],
                    [IsSellingtoMain], [IsOperational], [IsIntegrated], [IsDefault], [IsSpecial], [IconID], [Active],
                    [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal], [UpdatedAt])
            SELECT O.[OperatorID], O.[OperatorCode], O.[OperatorName], O.[OperatorHint], O.[Commons], O.[Details],
                   O.[CategoryID], O.[CountryID], O.[MarketID], O.[InvoicingID], O.[PaymentID], O.[GroupID],
                   O.[OperationID], O.[AccountingID], O.[LocationID], O.[MainOperatorID], O.[Order], O.[GiataCode],
                   O.[AlterCode], O.[GroupCode], O.[TaxCode], O.[TaxName], O.[AcctCode], O.[EInvoice], O.[EInvMail],
                   O.[TruvaID], O.[ReferenceID], O.[RateMin], O.[RateMax], O.[StayMin], O.[StayMax], O.[DateFrom],
                   O.[DateTo], O.[Category], O.[Level], O.[Status], O.[IsCommon], O.[IsUnderMain], O.[IsVisibleToWeb],
                   O.[IsContracting], O.[IsPermitable], O.[IsBuyingtoMain], O.[IsSellingtoMain], O.[IsOperational],
                   O.[IsIntegrated], O.[IsDefault], O.[IsSpecial], O.[IconID], IIF(O.[IsActive] = 1, 1, 9),
                   O.[UserID], O.[UserTerminal], U.[At], O.[UserID], O.[UserTerminal], U.[At]
            FROM   [HAPPYCORESSUN2].[tscommon].[Operators] AS O
                   INNER JOIN @Cards AS N
                           ON N.[OperatorID] = O.[OperatorID]
                   CROSS APPLY (SELECT CONVERT(datetime2(0), O.[UserDate] AT TIME ZONE 'Turkey Standard Time'
                                                             AT TIME ZONE 'UTC') AS [At]) AS U
            WHERE  N.[State] = 'ToAdd';

            UPDATE @Cards SET [State] = 'Added' WHERE [State] = 'ToAdd';

            -- Yeni kartın numarası taşınanlarla çakışmasın.
            SELECT @MaxID = MAX(CONVERT(bigint, C.[OperatorID])) FROM [common].[Operators] AS C;
            IF EXISTS (SELECT 1 FROM sys.sequences AS S
                       WHERE  S.[object_id] = OBJECT_ID(N'[common].[OperatorID]')
                       AND    CONVERT(bigint, S.[current_value]) <= @MaxID)
            BEGIN
                SET @Sql = CONCAT(N'ALTER SEQUENCE [common].[OperatorID] RESTART WITH ', @MaxID + 1, N';');
                EXECUTE sys.sp_executesql @Sql;
            END;

            -- Bütün operatörler: zaten eşit olan rehber satırı değişmez.
            EXECUTE [workspace].[SyncContacts] 3, 0, 0, N'SCRIPT 129';
        END;

        COMMIT TRANSACTION;

        SELECT IIF(@Apply = 1, 'Applied', 'Trial') AS [Mode], N.[OperatorID], N.[State], O.[OperatorCode],
               T.[TextEN] AS [OperatorName]
        FROM   @Cards AS N
               LEFT JOIN [HAPPYCORESSUN2].[tscommon].[Operators] AS O
                      ON O.[OperatorID] = N.[OperatorID]
               OUTER APPLY [system].[CaptionTexts](O.[OperatorName], 'EN') AS T
        ORDER BY N.[OperatorID];

        SELECT W.[OperatorID], W.[Warning]
        FROM   @Warnings AS W
        ORDER BY W.[OperatorID], W.[Warning];
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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
