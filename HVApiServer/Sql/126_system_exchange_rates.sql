/* ============================================================================
   HappyVerse - Tarihli döviz kurları (Merkez Bankası bültenleri; form 10368 Exchange Rates; 27.12.2026)
   Tekrar çalıştırılabilir. Önce 000 ve 079 çalışmış olmalıdır.

   Tablolar: [system].[ExchangeRates]     bülten günü x banka x döviz: 1 birimin TL karşılığı (alış, satış)
             [system].[ExchangeRateDays]  bakılmış iş günleri; 1 bülten okundu, 2 bülten yayımlanmadı (tatil)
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

/* Servisin okuyacağı günler, eskiden yeniye. */
CREATE OR ALTER PROCEDURE [system].[GetMissingExchangeRateDays]
(
    @MaxDays int = 50
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@MaxDays) M.[RateDate], CONVERT(bit, IIF(M.[RateDate] = M.[Today], 1, 0)) AS [IsToday]
    FROM   [system].[MissingExchangeRateDays]() AS M
    ORDER BY M.[RateDate];
END
GO

/* Bir günün bültenini yazar. @Bulletin tcmb.gov.tr'nin XML metnidir; NULL ise o gün bülten yayımlanmamıştır (yalnızca
   geçmiş gün için). Aynı gün yeniden gönderilirse yenisi geçerlidir. Tanımlı olmayan dövizler atlanır. Kurlar 1 birime
   çevrilir (JPY gibi 100'lük birimler). */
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
               INNER JOIN (SELECT K.[FinancialCode], MIN(K.[FinancialID]) AS [CurrencyID]
                           FROM   [system].[Financials] AS K
                           WHERE  K.[FinancialType] = 1132
                           AND    K.[Active] = 1
                           GROUP BY K.[FinancialCode]) AS F
                       ON F.[FinancialCode] = X.[Code]
        WHERE  X.[Unit] > 0 AND X.[Buying] > 0 AND X.[Selling] > 0
        GROUP BY F.[CurrencyID];

        -- Euro'suz bülten yarım okunmuş demektir; gün okunmamış kalır.
        IF NOT EXISTS (SELECT 1 FROM @Rates AS R WHERE R.[CurrencyID] = 30059)
            EXECUTE [system].[RaiseError] 400, 0, N'The bulletin has no euro rate.';
    END;

    BEGIN TRANSACTION;

    DELETE FROM [system].[ExchangeRates]
    WHERE  [BankID] = @BankID
    AND    [RateDate] = @RateDate;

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
