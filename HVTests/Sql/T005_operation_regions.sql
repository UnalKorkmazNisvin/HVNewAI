/* ============================================================================
   HappyVerse - SQL kabul testi T005: bölge kombinasyonları ([operation].[Regions], Sql\053)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T005_operation_regions.sql
   Kapsam:
     - [system].[EntityFormID]       : Regions = 12248 (tek ekran)
     - [operation].[CrudRegions]     : geçersiz Request 400, eksik şehir / bölge 400, hatalı saat 400,
                                       yetkisiz kullanıcı 403 (kayıt yazılmaz)
     - Veri: aktif kayıtlarda şehir + çıkış + varış tekrarı yok; Time ile Minutes tutarlı
     - [system].[GetEntityTypeCounts]: 'Regions' toplamı = aktif kayıt sayısı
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

/* ---------- EntityFormID ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(Regions, 0)', N'12248', CONVERT(nvarchar(20), [system].[EntityFormID]('Regions', 0)),
       IIF([system].[EntityFormID]('Regions', 0) = 12248, 1, 0);

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Regions: duplicate combinations', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   (SELECT R.[CityID], R.[RegionID], R.[RegionToID]
        FROM   [operation].[Regions] AS R
        WHERE  R.[Active] = 1
        GROUP BY R.[CityID], R.[RegionID], R.[RegionToID]
        HAVING COUNT(*) > 1) AS D;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Regions: Time = Minutes', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[Regions] AS R
WHERE  R.[Active] = 1
AND    ISNULL(DATEDIFF(MINUTE, CAST('00:00' AS time(0)), TRY_CONVERT(time(0), R.[Time])), -1) <> R.[Minutes];

/* ---------- CrudRegions ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRegions] @RegionsID = 0, @CityID = 10259, @RegionID = 10421, @RegionToID = 10421,
        @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00', @ReturnTime = '',
        @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 1, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T005',
        @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRegions invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRegions] @RegionsID = 0, @CityID = 10259, @RegionID = 0, @RegionToID = 10421,
        @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00', @ReturnTime = '',
        @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 1, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T005',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRegions missing region -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRegions] @RegionsID = 0, @CityID = 10259, @RegionID = 10421, @RegionToID = 10421,
        @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '25:99', @ReturnTime = '',
        @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 1, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T005',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRegions bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRegions] @RegionsID = 0, @CityID = 10259, @RegionID = 10421, @RegionToID = 10421,
        @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00', @ReturnTime = '',
        @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 1, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T005',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRegions unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- GetEntityTypeCounts ---------- */
DECLARE @Counts TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @Counts ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'Regions', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(Regions) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Regions) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[Regions] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @Counts) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T005: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T005: all ', @Total, N' tests passed.');
GO
