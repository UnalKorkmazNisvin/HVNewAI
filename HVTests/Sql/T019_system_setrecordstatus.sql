/* ============================================================================
   HappyVerse - SQL kabul testi T019: Toplu durum değişikliği ([system].[SetRecordStatus], Sql\082 - İ7b)
   Salt okunur: hiçbir tabloya yazmaz; yordamı yalnızca hata fırlatacağı ya da hiçbir kaydı
   bulamayacağı değerlerle çağırır. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T019_system_setrecordstatus.sql
   Kapsam:
     - Desteklenen her tabloda Status, Active, UpdatedBy, UpdatedTerminal, UpdatedAt ve anahtar kolonu var,
       tablo temporal (eski hâl tarihçeye yazılır)
     - Desteklenmeyen liste 400; geçersiz Status 400; boş seçim 400; 500'den fazla kayıt 400
     - Yetkisiz kullanıcı 403 (kayıt değişmez)
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);

DECLARE @Number  int;
DECLARE @Message nvarchar(4000);
DECLARE @Count   int;
DECLARE @Ids     nvarchar(max);

/* ---------- Şema: 082'deki tablo listesiyle aynı ---------- */
DECLARE @Tables TABLE ([SchemaName] sysname, [TableName] sysname, [KeyColumn] sysname);
INSERT @Tables VALUES
    ('system', 'System', 'SystemID'), ('system', 'Commons', 'CommonID'),
    ('system', 'Geographics', 'GeographicID'), ('system', 'Financials', 'FinancialID'),
    ('common', 'Hotels', 'HotelID'), ('common', 'Operators', 'OperatorID'), ('common', 'Rooms', 'RoomID'),
    ('common', 'Compania', 'CompanyID'), ('common', 'Company', 'CompanyID'), ('common', 'Excursions', 'ExcursionID'),
    ('operation', 'Operations', 'OperationID'), ('operation', 'Persons', 'PersonID'),
    ('operation', 'Vehicles', 'VehiclesID');

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(T.[SchemaName], N'.', T.[TableName], N' columns and versioning'), N'6 columns, temporal 2',
       CONCAT(COUNT(C.[name]), N' columns, temporal ', MAX(CAST(S.[temporal_type] AS int))),
       IIF(COUNT(C.[name]) = 6 AND MAX(CAST(S.[temporal_type] AS int)) = 2, 1, 0)
FROM   @Tables AS T
       LEFT JOIN sys.tables AS S
              ON S.[object_id] = OBJECT_ID(QUOTENAME(T.[SchemaName]) + N'.' + QUOTENAME(T.[TableName]))
       LEFT JOIN sys.columns AS C
              ON C.[object_id] = S.[object_id]
             AND C.[name] IN (N'Status', N'Active', N'UpdatedBy', N'UpdatedTerminal', N'UpdatedAt', T.[KeyColumn])
GROUP BY T.[SchemaName], T.[TableName];

/* ---------- Doğrulamalar ---------- */
BEGIN TRY
    EXECUTE [system].[SetRecordStatus] @Entity = 'Users', @IdsJson = N'[1]', @Status = 0, @UserId = -1,
        @UserTerminal = N'T019';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Unsupported list (Users) -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [system].[SetRecordStatus] @Entity = 'Hotels', @IdsJson = N'[1]', @Status = 9, @UserId = -1,
        @UserTerminal = N'T019';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Status 9 -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [system].[SetRecordStatus] @Entity = 'Hotels', @IdsJson = N'[]', @Status = 0, @UserId = -1,
        @UserTerminal = N'T019';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Empty selection -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

SELECT @Ids = N'[' + STRING_AGG(CONVERT(nvarchar(max), V.[n]), N',') + N']'
FROM  (SELECT TOP (501) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [n] FROM sys.all_objects) AS V;
BEGIN TRY
    EXECUTE [system].[SetRecordStatus] @Entity = 'Hotels', @IdsJson = @Ids, @Status = 0, @UserId = -1,
        @UserTerminal = N'T019';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'501 records -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

/* Yetkisiz kullanıcı: var olan bir otelle çağrılır; yetki denetimi yazmadan önce düşer ve işlem geri alınır. */
SELECT @Ids = CONCAT(N'[', MIN(H.[HotelID]), N']') FROM [common].[Hotels] AS H WHERE H.[Active] = 1;
BEGIN TRY
    EXECUTE [system].[SetRecordStatus] @Entity = 'Hotels', @IdsJson = @Ids, @Status = 0, @UserId = -1,
        @UserTerminal = N'T019';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

SELECT @Count = @@TRANCOUNT;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'No open transaction left', N'0', CONVERT(nvarchar(20), @Count), IIF(@Count = 0, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T019: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T019: all ', @Total, N' tests passed.');
GO
