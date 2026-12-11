/* ============================================================================
   HappyVerse - Sequence'lerin tablodaki en büyük numaranın ilerisine alınması
   Veri eski sistemden numaralarıyla aktarıldığı için bazı sequence'ler başlangıç değerinde kalmıştır; o tabloda
   ekrandan yeni kayıt açmak anahtar çakışması (2627) verir. Bu script listedeki her sequence'i, vereceği sıradaki
   numara tablodaki en büyük numarayı geçmiyorsa en büyük numaranın bir fazlasından yeniden başlatır; ilerideyse
   dokunmaz. Sıradaki numara: sequence hiç kullanılmadıysa [current_value], kullanıldıysa bir fazlası.
   04.12.2026 ölçümünde geride olanlar: common.CompaniaID, common.ExcursionID, operation.PersonID,
   system.FinancialID, system.GeographicID.
   Tekrar çalıştırılabilir. Yeni tablo için @List'e bir satır eklenir (adlar sabittir; dinamik SQL yalnızca tablo
   adı ve RESTART WITH sayı sabiti için kullanılır).
   ============================================================================ */
SET NOCOUNT ON;
GO

DECLARE @List TABLE ([Seq] nvarchar(128) NOT NULL, [Tbl] nvarchar(128) NOT NULL, [KeyCol] sysname NOT NULL);
INSERT INTO @List ([Seq], [Tbl], [KeyCol])
VALUES (N'[system].[CommonID]',     N'[system].[Commons]',     N'CommonID'),
       (N'[system].[SystemID]',     N'[system].[System]',      N'SystemID'),
       (N'[system].[CaptionID]',    N'[system].[Captions]',    N'CaptionID'),
       (N'[system].[GeographicID]', N'[system].[Geographics]', N'GeographicID'),
       (N'[system].[FinancialID]',  N'[system].[Financials]',  N'FinancialID'),
       (N'[system].[UserID]',       N'[system].[Users]',       N'UsersID'),
       (N'[common].[CompanyID]',    N'[common].[Company]',     N'CompanyID'),
       (N'[common].[CompaniaID]',   N'[common].[Compania]',    N'CompanyID'),
       (N'[common].[HotelID]',      N'[common].[Hotels]',      N'HotelID'),
       (N'[common].[OperatorID]',   N'[common].[Operators]',   N'OperatorID'),
       (N'[common].[ExcursionID]',  N'[common].[Excursions]',  N'ExcursionID'),
       (N'[operation].[PersonID]',  N'[operation].[Persons]',  N'PersonID');

CREATE TABLE #Max ([Seq] nvarchar(128) NOT NULL PRIMARY KEY, [MaxID] bigint NOT NULL);

-- 1) Her tablonun en büyük numarası.
DECLARE @Sql nvarchar(max);

SELECT @Sql = STRING_AGG(CAST(N'INSERT INTO #Max ([Seq], [MaxID]) SELECT N''' + L.[Seq] + N''', ISNULL(MAX('
                              + QUOTENAME(L.[KeyCol]) + N'), 0) FROM ' + L.[Tbl] + N';' AS nvarchar(max)),
                         NCHAR(13) + NCHAR(10))
FROM   @List AS L
WHERE  OBJECT_ID(L.[Seq]) IS NOT NULL
AND    OBJECT_ID(L.[Tbl]) IS NOT NULL;

EXECUTE sys.sp_executesql @Sql;

-- 2) Sıradaki numarası en büyük numarayı geçmeyen sequence'ler yeniden başlatılır.
SET @Sql = NULL;

SELECT @Sql = STRING_AGG(CAST(N'ALTER SEQUENCE ' + M.[Seq] + N' RESTART WITH '
                              + CAST(M.[MaxID] + 1 AS nvarchar(20)) + N';' AS nvarchar(max)),
                         NCHAR(13) + NCHAR(10))
FROM   #Max AS M
       INNER JOIN sys.sequences AS S
               ON S.[object_id] = OBJECT_ID(M.[Seq])
WHERE  CAST(S.[current_value] AS bigint) + IIF(S.[last_used_value] IS NULL, 0, 1) <= M.[MaxID];

IF @Sql IS NULL
    PRINT N'All sequences are ahead of their tables; nothing was changed.';
ELSE
BEGIN
    PRINT @Sql;
    EXECUTE sys.sp_executesql @Sql;
END;

-- Denetim: sıradaki numara en büyük numaradan büyük olmalı (Durum = 'ok').
SELECT M.[Seq], M.[MaxID],
       CAST(S.[current_value] AS bigint) + IIF(S.[last_used_value] IS NULL, 0, 1) AS [NextValue],
       IIF(CAST(S.[current_value] AS bigint) + IIF(S.[last_used_value] IS NULL, 0, 1) > M.[MaxID], 'ok', 'BEHIND')
           AS [Durum]
FROM   #Max AS M
       INNER JOIN sys.sequences AS S
               ON S.[object_id] = OBJECT_ID(M.[Seq])
ORDER BY [Durum], M.[Seq];

DROP TABLE #Max;
GO
