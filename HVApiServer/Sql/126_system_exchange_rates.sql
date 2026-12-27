/* ============================================================================
   HappyVerse - Tarihli döviz kurları (Merkez Bankası bültenleri; form 10368 Exchange Rates; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 000 ve 079 çalışmış olmalıdır.

   Tablolar: [system].[ExchangeRates]     bülten günü x banka x döviz: 1 birimin TL karşılığı (alış, satış)
             [system].[ExchangeRateDays]  bakılmış iş günleri; 1 bülten okundu, 2 bülten yayımlanmadı (tatil)
             [system].[ExchangeRateCurrencies]  kuru alınan dövizler ve alımın başladığı an
   Dövizler: yalnızca operasyonel dövizler (Financials.IsSpecial; kontrat penceresindeki liste) ve EUR alınır, bkz.
             [RateCurrencies]. Sonradan açılan dövizin geçmiş kurlarını servis kendisi indirir: okunmuş bültenleri
             yeniden okur. O sürede günler eksik sayılmaz, [ExchangeRatesReadyTo] geri gitmez.
   Kural   : bir günün kuru, o günden ÖNCEKİ son bültendir. Bülten 15:30'da çıkar ve ertesi günden geçerlidir; hafta
             sonu ve tatilde son iş gününün bülteni sürer. Eski sistemin faturaları da böyledir: 01.09.2026 girişine
             31.08 bülteni, 29 - 31.08 girişlerine 28.08 bülteni yazılmıştır. Fatura gibi döviz alış kullanılır.
   Alım    : servis (uExchangeRateLoader.pas) [GetMissingExchangeRateDays] ile eksik iş günlerini sorar, bülteni
             tcmb.gov.tr'den indirir, metni [SaveExchangeRateBulletin]'e verir. Bülteni yordam çözer.
   Başlangıç: [system].[SystemParameters] 'ExchangeRatesFrom' (yyyymmdd). 0 yapılırsa alım durur.
   Yeniden okutma: günün [ExchangeRateDays] satırı silinir, servis bir sonraki turda yeniden okur.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[system].[ExchangeRates]', N'U') IS NULL
    CREATE TABLE [system].[ExchangeRates]
    (
        [BankID]           int            NOT NULL,
        [CurrencyID]       int            NOT NULL,
        [RateDate]         date           NOT NULL,   -- bültenin günü
        [Buying]           decimal(18, 8) NOT NULL,   -- döviz alış, 1 birim için TL
        [Selling]          decimal(18, 8) NOT NULL,
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_system_ExchangeRates] PRIMARY KEY CLUSTERED ([BankID], [CurrencyID], [RateDate]),
        CONSTRAINT [FK_system_ExchangeRates_Bank] FOREIGN KEY ([BankID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [FK_system_ExchangeRates_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [CK_system_ExchangeRates_Values] CHECK ([Buying] > 0 AND [Selling] > 0)
    );
GO

IF OBJECT_ID(N'[system].[ExchangeRateDays]', N'U') IS NULL
    CREATE TABLE [system].[ExchangeRateDays]
    (
        [BankID]           int            NOT NULL,
        [RateDate]         date           NOT NULL,
        [State]            tinyint        NOT NULL,   -- 1 okundu, 2 yayımlanmadı
        [BulletinNo]       varchar(20)    NOT NULL DEFAULT (''),
        [CheckedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_system_ExchangeRateDays] PRIMARY KEY CLUSTERED ([BankID], [RateDate]),
        CONSTRAINT [FK_system_ExchangeRateDays_Bank] FOREIGN KEY ([BankID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [CK_system_ExchangeRateDays_State] CHECK ([State] IN (1, 2))
    );
GO

/* Kuru alınan dövizler: kontrat penceresinde IsOperational = 1 görünenler ([contract].[GetContractsList] @View = 1).
   EUR her zaman alınır, kârlılık onunla hesaplanır. TL'nin kuru yoktur. */
CREATE OR ALTER FUNCTION [system].[RateCurrencies] ()
RETURNS TABLE
AS
RETURN
    SELECT F.[FinancialCode] AS [CurrencyCode], MIN(F.[FinancialID]) AS [CurrencyID]
    FROM   [system].[Financials] AS F
    WHERE  F.[FinancialType] = 1132
    AND    F.[FinancialID] <> 30154
    AND   (F.[FinancialID] = 30059 OR (F.[Active] = 1 AND F.[Status] = 1 AND F.[IsSpecial] = 1))
    GROUP BY F.[FinancialCode];
GO

IF OBJECT_ID(N'[system].[ExchangeRateCurrencies]', N'U') IS NULL
BEGIN
    CREATE TABLE [system].[ExchangeRateCurrencies]
    (
        [CurrencyID]       int            NOT NULL,
        [AddedAt]          datetime2(0)   NOT NULL,   -- bundan önce okunan bültenler bu döviz için yeniden okunur
        CONSTRAINT [PK_system_ExchangeRateCurrencies] PRIMARY KEY CLUSTERED ([CurrencyID]),
        CONSTRAINT [FK_system_ExchangeRateCurrencies_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID])
    );

    -- Script'in önceki hâli bütün dövizleri yazıyordu: bugünkü dövizler için yeniden okunacak gün yoktur.
    INSERT INTO [system].[ExchangeRateCurrencies] ([CurrencyID], [AddedAt])
    SELECT C.[CurrencyID], '19000101'
    FROM   [system].[RateCurrencies]() AS C;
END;
GO

-- Rezervasyon aktarımı girişi 2025 ve sonrası olanları kapsar (128); en eski satış 19.12.2023 tarihlidir.
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'ExchangeRatesFrom', 20231201, N'First day of the central bank rates (yyyymmdd); 0: rates are not downloaded'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'ExchangeRatesFrom');

-- Script'in ilk hâli 01.11.2024'ten başlatıyordu; servis aradaki günleri bir sonraki turda okur.
UPDATE [system].[SystemParameters]
SET    [IntValue] = 20231201
WHERE  [Code] = 'ExchangeRatesFrom'
AND    [IntValue] = 20241101;
GO

/* Henüz bakılmamış iş günleri, bugün dahil (Türkiye saati). */
CREATE OR ALTER FUNCTION [system].[MissingExchangeRateDays] ()
RETURNS TABLE
AS
RETURN
    WITH [Period] AS
    (
        SELECT TRY_CONVERT(date, CONVERT(char(8), P.[IntValue]), 112) AS [FirstDate],
               CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time') AS [Today]
        FROM   [system].[SystemParameters] AS P
        WHERE  P.[Code] = 'ExchangeRatesFrom'
        AND    P.[IntValue] > 0
    ),
    [Digits] AS
    (
        SELECT V.[N] FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS V ([N])
    )
    SELECT D.[RateDate], P.[Today]
    FROM   [Period] AS P
           CROSS JOIN [Digits] AS A
           CROSS JOIN [Digits] AS B
           CROSS JOIN [Digits] AS C
           CROSS JOIN [Digits] AS E
           CROSS APPLY (SELECT DATEADD(DAY, A.[N] + 10 * B.[N] + 100 * C.[N] + 1000 * E.[N], P.[FirstDate])
                                   AS [RateDate]) AS D
    WHERE  D.[RateDate] <= P.[Today]
    AND    DATEDIFF(DAY, '19000101', D.[RateDate]) % 7 < 5      -- 01.01.1900 pazartesidir
    AND    NOT EXISTS (SELECT 1 FROM [system].[ExchangeRateDays] AS X
                       WHERE X.[BankID] = 30001 AND X.[RateDate] = D.[RateDate]);
GO

/* Kuru kesinleşmiş son gün: bu günden önceki bütün iş günlerine bakılmıştır. Alım kapalıysa NULL. */
CREATE OR ALTER FUNCTION [system].[ExchangeRatesReadyTo] ()
RETURNS date
AS
BEGIN
    RETURN (SELECT ISNULL((SELECT MIN(M.[RateDate]) FROM [system].[MissingExchangeRateDays]() AS M),
                          DATEADD(DAY, 1, CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC'
                                                                         AT TIME ZONE 'Turkey Standard Time')))
            FROM   [system].[SystemParameters] AS P
            WHERE  P.[Code] = 'ExchangeRatesFrom'
            AND    P.[IntValue] > 0);
END
GO

/* Bir günde geçerli kur: önceki son bülten. TL için 1. 15 günden eski bülten kullanılmaz (en uzun bayram kapanışı
   bundan kısadır); o zaman satır dönmez. Aradaki günün tatil mi, henüz alınmamış mı olduğunu ayırt etmez: kayda kur
   yazan yordam önce @Date <= [ExchangeRatesReadyTo]() koşuluna bakar. */
CREATE OR ALTER FUNCTION [system].[ExchangeRateOn]
(
    @Date       date,
    @CurrencyID int
)
RETURNS TABLE
AS
RETURN
    SELECT T.[RateDate], T.[Buying], T.[Selling]
    FROM  (SELECT TOP (1) R.[RateDate], R.[Buying], R.[Selling]
           FROM   [system].[ExchangeRates] AS R
           WHERE  R.[BankID] = 30001
           AND    R.[CurrencyID] = @CurrencyID
           AND    @CurrencyID <> 30154
           AND    R.[RateDate] < @Date
           AND    R.[RateDate] >= DATEADD(DAY, -15, @Date)
           ORDER BY R.[RateDate] DESC) AS T
    UNION ALL
    SELECT DATEADD(DAY, -1, @Date), CONVERT(decimal(18, 8), 1), CONVERT(decimal(18, 8), 1)
    WHERE  @CurrencyID = 30154
    AND    @Date IS NOT NULL;
GO

/* Servisin okuyacağı günler, eskiden yeniye: hiç bakılmamış günler ve yeni açılan bir döviz için yeniden okunacak
   günler. Döviz listesindeki değişikliği de bu yordam işler. */
CREATE OR ALTER PROCEDURE [system].[GetMissingExchangeRateDays]
(
    @MaxDays int = 50
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Today date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');

    -- Kapatılan dövizin satırı silinir; yeniden açılırsa aradaki günler okunur. İnmiş kurlarına dokunulmaz.
    DELETE X
    FROM   [system].[ExchangeRateCurrencies] AS X
    WHERE  NOT EXISTS (SELECT 1 FROM [system].[RateCurrencies]() AS C WHERE C.[CurrencyID] = X.[CurrencyID]);

    INSERT INTO [system].[ExchangeRateCurrencies] ([CurrencyID], [AddedAt])
    SELECT C.[CurrencyID], SYSUTCDATETIME()
    FROM   [system].[RateCurrencies]() AS C
    WHERE  NOT EXISTS (SELECT 1 FROM [system].[ExchangeRateCurrencies] AS X WITH (UPDLOCK, HOLDLOCK)
                       WHERE X.[CurrencyID] = C.[CurrencyID]);

    SELECT TOP (@MaxDays) D.[RateDate], CONVERT(bit, IIF(D.[RateDate] = @Today, 1, 0)) AS [IsToday]
    FROM  (SELECT M.[RateDate]
           FROM   [system].[MissingExchangeRateDays]() AS M
           UNION ALL
           SELECT X.[RateDate]
           FROM   [system].[ExchangeRateDays] AS X
                  INNER JOIN [system].[SystemParameters] AS P
                          ON  P.[Code] = 'ExchangeRatesFrom'
                          AND P.[IntValue] > 0
           WHERE  X.[BankID] = 30001
           AND    X.[State] = 1
           AND    X.[RateDate] >= TRY_CONVERT(date, CONVERT(char(8), P.[IntValue]), 112)
           AND    X.[CheckedAt] <= (SELECT MAX(C.[AddedAt]) FROM [system].[ExchangeRateCurrencies] AS C)) AS D
    ORDER BY D.[RateDate];
END
GO

/* Bir günün bültenini yazar. @Bulletin tcmb.gov.tr'nin XML metnidir; NULL ise o gün bülten yayımlanmamıştır (yalnızca
   geçmiş gün için); okunmuş günün kurlarını NULL silmez. Aynı gün yeniden gönderilirse yenisi geçerlidir.
   [RateCurrencies] dışındaki dövizler atlanır. Kurlar 1 birime çevrilir (JPY gibi 100'lük birimler). */
CREATE OR ALTER PROCEDURE [system].[SaveExchangeRateBulletin]
(
    @RateDate date,
    @Bulletin nvarchar(max) = NULL
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @BankID     int  = 30001;    -- T.C. Merkez Bankası
    DECLARE @Today      date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    DECLARE @Start      int;
    DECLARE @Xml        xml;
    DECLARE @BulletinNo varchar(20)      = '';
    DECLARE @Rows       int              = 0;

    DECLARE @Rates TABLE ([CurrencyID] int NOT NULL PRIMARY KEY, [Buying] decimal(18, 8) NOT NULL,
                          [Selling] decimal(18, 8) NOT NULL);

    IF @RateDate IS NULL OR @RateDate > @Today OR (@Bulletin IS NULL AND @RateDate = @Today)
        EXECUTE [system].[RaiseError] 400, 0, N'The day of the bulletin is not valid.';

    IF @Bulletin IS NOT NULL
    BEGIN
        -- Baştaki bildirim (encoding) atılır: metin buraya nvarchar olarak gelir.
        SET @Start = CHARINDEX(N'<Tarih_Date', @Bulletin);
        IF @Start > 0
            SET @Xml = TRY_CONVERT(xml, SUBSTRING(@Bulletin, @Start, LEN(@Bulletin)));

        IF @Xml IS NULL
            EXECUTE [system].[RaiseError] 400, 0, N'The bulletin cannot be read.';

        IF ISNULL(TRY_CONVERT(date, @Xml.value('(/Tarih_Date/@Tarih)[1]', 'varchar(20)'), 104), '19000101') <> @RateDate
            EXECUTE [system].[RaiseError] 400, 0, N'The bulletin belongs to another day.';

        SET @BulletinNo = ISNULL(@Xml.value('(/Tarih_Date/@Bulten_No)[1]', 'varchar(20)'), '');

        INSERT INTO @Rates ([CurrencyID], [Buying], [Selling])
        SELECT F.[CurrencyID], MAX(X.[Buying] / X.[Unit]), MAX(X.[Selling] / X.[Unit])
        FROM   @Xml.nodes('/Tarih_Date/Currency') AS T (N)
               CROSS APPLY (SELECT T.N.value('@CurrencyCode', 'varchar(10)') AS [Code],
                                   TRY_CONVERT(decimal(9, 0), T.N.value('(Unit/text())[1]', 'varchar(20)')) AS [Unit],
                                   TRY_CONVERT(decimal(18, 8), T.N.value('(ForexBuying/text())[1]', 'varchar(30)'))
                                       AS [Buying],
                                   TRY_CONVERT(decimal(18, 8), T.N.value('(ForexSelling/text())[1]', 'varchar(30)'))
                                       AS [Selling]) AS X
               INNER JOIN [system].[RateCurrencies]() AS F
                       ON F.[CurrencyCode] = X.[Code]
        WHERE  X.[Unit] > 0 AND X.[Buying] > 0 AND X.[Selling] > 0
        GROUP BY F.[CurrencyID];

        -- Euro'suz bülten yarım okunmuş demektir; gün okunmamış kalır.
        IF NOT EXISTS (SELECT 1 FROM @Rates AS R WHERE R.[CurrencyID] = 30059)
            EXECUTE [system].[RaiseError] 400, 0, N'The bulletin has no euro rate.';
    END;

    -- Yeniden okunan günün bülteni geçici olarak bulunamadı: kurlar durur, gün sonraki turda yine sorulur.
    IF @Bulletin IS NULL
       AND EXISTS (SELECT 1 FROM [system].[ExchangeRateDays] AS D
                   WHERE D.[BankID] = @BankID AND D.[RateDate] = @RateDate AND D.[State] = 1)
    BEGIN
        SELECT 0 AS [Currencies];
        RETURN;
    END;

    BEGIN TRANSACTION;

    DELETE R
    FROM   [system].[ExchangeRates] AS R
    WHERE  R.[BankID] = @BankID
    AND    R.[RateDate] = @RateDate
    AND    EXISTS (SELECT 1 FROM [system].[RateCurrencies]() AS C WHERE C.[CurrencyID] = R.[CurrencyID]);

    INSERT INTO [system].[ExchangeRates] ([BankID], [CurrencyID], [RateDate], [Buying], [Selling])
    SELECT @BankID, R.[CurrencyID], @RateDate, R.[Buying], R.[Selling]
    FROM   @Rates AS R;
    SET @Rows = @@ROWCOUNT;

    DELETE FROM [system].[ExchangeRateDays]
    WHERE  [BankID] = @BankID
    AND    [RateDate] = @RateDate;

    INSERT INTO [system].[ExchangeRateDays] ([BankID], [RateDate], [State], [BulletinNo])
    VALUES (@BankID, @RateDate, IIF(@Bulletin IS NULL, 2, 1), @BulletinNo);

    COMMIT TRANSACTION;

    SELECT @Rows AS [Currencies];
END
GO

/* Kuru alınmayan dövizlerin önceden inmiş kurları silinir. Rezervasyon tutarında ya da gecesinde kullanılan döviz
   silinmez, 2. sonuçta listelenir (127'den önce rezervasyon tablosu yoktur). */
CREATE TABLE #UsedCurrencies ([CurrencyID] int NOT NULL PRIMARY KEY);

IF OBJECT_ID(N'[booking].[BookingAmounts]', N'U') IS NOT NULL
    INSERT INTO #UsedCurrencies ([CurrencyID])
    SELECT A.[CurrencyID]
    FROM   [booking].[BookingAmounts] AS A
    UNION
    SELECT V.[CurrencyID]
    FROM   [booking].[BookingRoomNights] AS N
           CROSS APPLY (VALUES (N.[BuyingCurrencyID]), (N.[SellingCurrencyID])) AS V ([CurrencyID])
    WHERE  V.[CurrencyID] IS NOT NULL;

DELETE R
FROM   [system].[ExchangeRates] AS R
WHERE  NOT EXISTS (SELECT 1 FROM [system].[RateCurrencies]() AS C WHERE C.[CurrencyID] = R.[CurrencyID])
AND    NOT EXISTS (SELECT 1 FROM #UsedCurrencies AS U WHERE U.[CurrencyID] = R.[CurrencyID]);

SELECT @@ROWCOUNT AS [DeletedRates];

SELECT U.[CurrencyID], F.[FinancialCode] AS [UsedButNotActive]
FROM   #UsedCurrencies AS U
       INNER JOIN [system].[Financials] AS F
               ON F.[FinancialID] = U.[CurrencyID]
WHERE  U.[CurrencyID] <> 30154
AND    NOT EXISTS (SELECT 1 FROM [system].[RateCurrencies]() AS C WHERE C.[CurrencyID] = U.[CurrencyID]);

DROP TABLE #UsedCurrencies;
GO
