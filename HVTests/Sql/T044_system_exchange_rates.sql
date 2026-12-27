/* ============================================================================
   HappyVerse - SQL kabul testi T044: Merkez Bankası kurları (Sql\126)
   Kalıcı değişiklik bırakmaz: denemeler transaction içinde yapılır ve ROLLBACK ile geri alınır. İnternet gerekmez;
   bültenler testin içindedir. Birkaç saniye sürer.
     sqlcmd -S . -d HAPPYCORES -E -b -I -f 65001 -i T044_system_exchange_rates.sql
   Kapsam:
     - Bülten   : kur yazılır, 100 birimlik döviz 1 birime çevrilir, yalnızca aktif dövizler, yineleme çoğaltmaz
     - Dövizler : sonradan açılan dövizin okunmuş günleri yeniden istenir, kurları iner; eksik gün sayısı değişmez
     - Geçerli  : bir günün kuru önceki son iş gününün bültenidir; pazartesi cumayı, TL 1'i kullanır
     - Eksikler : okunan ve yayımlanmayan gün bir daha sorulmaz, kur kesinleşen gün ilerler
     - Kurallar : başka günün bülteni, bozuk metin ve euro'suz bülten reddedilir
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
DECLARE @Saved    TABLE ([Currencies] int);
DECLARE @Asked    TABLE ([RateDate] date, [IsToday] bit);
DECLARE @Message  nvarchar(4000);
DECLARE @Bulletin nvarchar(max) = N'<?xml version="1.0" encoding="UTF-8"?>
<Tarih_Date Tarih="02.01.2004" Date="01/02/2004" Bulten_No="2004/1">
<Currency CurrencyCode="EUR"><Unit>1</Unit>
  <ForexBuying>1.7500</ForexBuying><ForexSelling>1.7600</ForexSelling></Currency>
<Currency CurrencyCode="USD"><Unit>1</Unit>
  <ForexBuying>1.4000</ForexBuying><ForexSelling>1.4100</ForexSelling></Currency>
<Currency CurrencyCode="JPY"><Unit>100</Unit>
  <ForexBuying>1.3000</ForexBuying><ForexSelling>1.3100</ForexSelling></Currency>
<Currency CurrencyCode="ZZZ"><Unit>1</Unit>
  <ForexBuying>9.0000</ForexBuying><ForexSelling>9.1000</ForexSelling></Currency>
<Currency CurrencyCode="GBP"><Unit>1</Unit>
  <ForexBuying></ForexBuying><ForexSelling></ForexSelling></Currency>
</Tarih_Date>';
DECLARE @Case     int = 1;

/* ---------- Kurallar: hata transaction'ı da geri alır, bu yüzden her biri kendi transaction'ındadır ---------- */
WHILE @Case <= 4
BEGIN
    DECLARE @CaseDate date          = IIF(@Case = 1, '20040105', '20040102');
    DECLARE @CaseText nvarchar(max) = CHOOSE(@Case, @Bulletin, N'<html>Not found</html>',
                                             REPLACE(@Bulletin, N'"EUR"', N'"ZZY"'), NULL);
    IF @Case = 4
        SET @CaseDate = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    SET @Message = NULL;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXECUTE [system].[SaveExchangeRateBulletin] @RateDate = @CaseDate, @Bulletin = @CaseText;
    END TRY
    BEGIN CATCH
        SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

    INSERT @Results
    SELECT CHOOSE(@Case, N'A bulletin of another day is refused', N'A text that is not a bulletin is refused',
                  N'A bulletin without euro is refused', N'Today cannot be marked as not published'),
           N'50400', ISNULL(LEFT(@Message, 400), N'saved'), IIF(@Message LIKE N'50400%', 1, 0);
    SET @Case += 1;
END;

/* ---------- Kayıt ve geçerli kur: 02.01.2004 cumadır ---------- */
SET @Message = NULL;
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE [system].[SystemParameters] SET [IntValue] = 20040101 WHERE [Code] = 'ExchangeRatesFrom';

    -- Denemenin aktif dövizleri: USD açık, JPY kapalı (JPY aşağıda açılır).
    UPDATE [system].[Financials] SET [Active] = 1, [Status] = 1, [IsSpecial] = IIF([FinancialCode] = N'USD', 1, 0)
    WHERE  [FinancialType] = 1132
    AND    [FinancialCode] IN (N'USD', N'JPY');
    DELETE FROM [system].[ExchangeRateCurrencies];
    INSERT INTO [system].[ExchangeRateCurrencies] ([CurrencyID], [AddedAt])
    SELECT C.[CurrencyID], '19000101' FROM [system].[RateCurrencies]() AS C;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Before loading, no day after the first one is final', N'2004-01-01', CONVERT(char(10), D.[Ready], 126),
           IIF(D.[Ready] = '20040101', 1, 0)
    FROM  (SELECT [system].[ExchangeRatesReadyTo]() AS [Ready]) AS D;

    EXECUTE [system].[SaveExchangeRateBulletin] @RateDate = '20040101';
    INSERT @Saved EXECUTE [system].[SaveExchangeRateBulletin] @RateDate = '20040102', @Bulletin = @Bulletin;
    INSERT @Saved EXECUTE [system].[SaveExchangeRateBulletin] @RateDate = '20040102', @Bulletin = @Bulletin;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Only the active currencies are saved, once', N'EUR, USD',
           ISNULL(STRING_AGG(F.[FinancialCode], N', ') WITHIN GROUP (ORDER BY F.[FinancialCode]), N'none'),
           IIF(STRING_AGG(F.[FinancialCode], N', ') WITHIN GROUP (ORDER BY F.[FinancialCode]) = N'EUR, USD', 1, 0)
    FROM   [system].[ExchangeRates] AS R
           INNER JOIN [system].[Financials] AS F
                   ON F.[FinancialID] = R.[CurrencyID]
    WHERE  R.[RateDate] = '20040102';

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT V.[Test], V.[Expected], ISNULL(CONVERT(nvarchar(30), CONVERT(float, X.[Buying])), N'none'),
           IIF(ISNULL(CONVERT(nvarchar(30), CONVERT(float, X.[Buying])), N'none') = V.[Expected], 1, 0)
    FROM  (VALUES (N'Monday uses the bulletin of Friday',        CONVERT(date, '20040105'), 30059, N'1.75'),
                  (N'Friday does not use its own bulletin',      CONVERT(date, '20040102'), 30059, N'none'),
                  (N'The Turkish lira is always 1',              CONVERT(date, '20040105'), 30154, N'1'),
                  (N'A bulletin older than 15 days is not used', CONVERT(date, '20040120'), 30059, N'none'))
                  AS V ([Test], [RateDate], [CurrencyID], [Expected])
           OUTER APPLY [system].[ExchangeRateOn](V.[RateDate], V.[CurrencyID]) AS X;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Loaded days and weekends are not asked again', N'2004-01-05', CONVERT(char(10), MIN(M.[RateDate]), 126),
           IIF(MIN(M.[RateDate]) = '20040105', 1, 0)
    FROM   [system].[MissingExchangeRateDays]() AS M;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Rates are final up to the first missing day', N'2004-01-05', CONVERT(char(10), D.[Ready], 126),
           IIF(D.[Ready] = '20040105', 1, 0)
    FROM  (SELECT [system].[ExchangeRatesReadyTo]() AS [Ready]) AS D;

    /* ---------- Döviz sonradan açılır ---------- */
    INSERT @Asked EXECUTE [system].[GetMissingExchangeRateDays] @MaxDays = 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'With the same currencies no loaded day is asked again', N'2004-01-05',
           CONVERT(char(10), MIN(A.[RateDate]), 126), IIF(MIN(A.[RateDate]) = '20040105', 1, 0)
    FROM   @Asked AS A;

    UPDATE [system].[Financials] SET [IsSpecial] = 1 WHERE [FinancialType] = 1132 AND [FinancialCode] = N'JPY';
    DELETE FROM @Asked;
    INSERT @Asked EXECUTE [system].[GetMissingExchangeRateDays] @MaxDays = 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A new active currency asks for the loaded days', N'2004-01-02',
           CONVERT(char(10), MIN(A.[RateDate]), 126), IIF(MIN(A.[RateDate]) = '20040102', 1, 0)
    FROM   @Asked AS A;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A new active currency does not make days missing', N'2004-01-05', CONVERT(char(10), D.[Ready], 126),
           IIF(D.[Ready] = '20040105', 1, 0)
    FROM  (SELECT [system].[ExchangeRatesReadyTo]() AS [Ready]) AS D;

    -- Bülten geçici olarak bulunamazsa kurlar durur.
    EXECUTE [system].[SaveExchangeRateBulletin] @RateDate = '20040102';
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'A loaded day keeps its rates without a bulletin', N'2', CONVERT(nvarchar(10), COUNT(*)),
           IIF(COUNT(*) = 2, 1, 0)
    FROM   [system].[ExchangeRates] AS R
    WHERE  R.[RateDate] = '20040102';

    INSERT @Saved EXECUTE [system].[SaveExchangeRateBulletin] @RateDate = '20040102', @Bulletin = @Bulletin;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'The new currency is loaded, 100 units kept per unit', N'0.013',
           ISNULL(CONVERT(nvarchar(30), CONVERT(float, MAX(R.[Buying]))), N'none'),
           IIF(MAX(R.[Buying]) = 0.013, 1, 0)
    FROM   [system].[ExchangeRates] AS R
           INNER JOIN [system].[Financials] AS F
                   ON F.[FinancialID] = R.[CurrencyID]
    WHERE  R.[RateDate] = '20040102'
    AND    F.[FinancialType] = 1132
    AND    F.[FinancialCode] = N'JPY';

    -- Dövizin açılması ile okuma aynı saniyeye düşerse gün bir kez daha istenir; deneme o anı geriye alır.
    UPDATE [system].[ExchangeRateCurrencies] SET [AddedAt] = DATEADD(MINUTE, -1, [AddedAt])
    WHERE  [AddedAt] > '19000101';
    DELETE FROM @Asked;
    INSERT @Asked EXECUTE [system].[GetMissingExchangeRateDays] @MaxDays = 1;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'After loading, the day is not asked again', N'2004-01-05',
           CONVERT(char(10), MIN(A.[RateDate]), 126), IIF(MIN(A.[RateDate]) = '20040105', 1, 0)
    FROM   @Asked AS A;
END TRY
BEGIN CATCH
    SET @Message = CONCAT(ERROR_NUMBER(), N': ', ERROR_MESSAGE());
END CATCH;

IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT @Results VALUES (N'Saving finished without an error', N'none', ISNULL(LEFT(@Message, 400), N'none'),
                        IIF(@Message IS NULL, 1, 0));

SELECT R.[TestNo], IIF(R.[Passed] = 1, 'OK', 'FAILED') AS [Result], R.[Test], R.[Expected], R.[Actual]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T044: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T044: all ', @Total, N' tests passed.');
GO
