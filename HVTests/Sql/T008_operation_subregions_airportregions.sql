/* ============================================================================
   HappyVerse - SQL kabul testi T008: alt bölge kombinasyonları ve havalimanı bölge ayarları (Sql\056)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T008_operation_subregions_airportregions.sql
   Kapsam:
     - [system].[EntityFormID]          : SubRegions = 12248 (Sql\062), AirportRegions = 12260
     - [operation].[CrudSubRegions]     : geçersiz Request 400, eksik alt bölge 400, hatalı saat 400,
                                          yetkisiz kullanıcı 403
     - [operation].[CrudAirportRegions] : geçersiz Request 400, eksik bölge 400, hatalı saat 400,
                                          yetkisiz kullanıcı 403
     - Veri: SubRegions'ta alt bölge çifti tekrarı yok, bölgeler alt bölgelerin üst kaydı, Time ile Minutes
       tutarlı
     - [system].[GetEntityTypeCounts]   : 'SubRegions' / 'AirportRegions' toplamı = aktif kayıt sayısı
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
SELECT N'EntityFormID(SubRegions, 0)', N'12248', CONVERT(nvarchar(20), [system].[EntityFormID]('SubRegions', 0)),
       IIF([system].[EntityFormID]('SubRegions', 0) = 12248, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(AirportRegions, 0)', N'12260', CONVERT(nvarchar(20), [system].[EntityFormID]('AirportRegions', 0)),
       IIF([system].[EntityFormID]('AirportRegions', 0) = 12260, 1, 0);

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'SubRegions: duplicate combinations', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   (SELECT S.[SubRegionFrom], S.[SubRegionTo]
        FROM   [operation].[SubRegions] AS S
        WHERE  S.[Active] = 1
        GROUP BY S.[SubRegionFrom], S.[SubRegionTo]
        HAVING COUNT(*) > 1) AS D;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'SubRegions: region = upper of sub-region', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[SubRegions] AS S
       LEFT JOIN [system].[Geographics] AS F
              ON  F.[GeographicID] = S.[SubRegionFrom]
       LEFT JOIN [system].[Geographics] AS T
              ON  T.[GeographicID] = S.[SubRegionTo]
WHERE  S.[Active] = 1
AND    (ISNULL(F.[UpperID], -1) <> S.[RegionID] OR ISNULL(T.[UpperID], -1) <> S.[RegionToID]);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'SubRegions: Time = Minutes', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[SubRegions] AS X
WHERE  X.[Active] = 1
AND    ISNULL(DATEDIFF(MINUTE, CAST('00:00' AS time(0)), TRY_CONVERT(time(0), X.[Time])), -1) <> X.[Minutes];

/* ---------- Örnek kayıtlar (geçerli alt bölge, havalimanı ve bölge) ---------- */
DECLARE @SubFrom int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                        WHERE G.[GeographicType] = 1115 AND G.[Active] = 1 ORDER BY G.[GeographicID]);
DECLARE @SubTo   int = @SubFrom;
DECLARE @Airport int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                        WHERE G.[GeographicType] = 1116 AND G.[Active] = 1 ORDER BY G.[GeographicID]);
DECLARE @Region  int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                        WHERE G.[GeographicType] = 1114 AND G.[Active] = 1 ORDER BY G.[GeographicID]);

/* ---------- CrudSubRegions ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudSubRegions] @SubRegionsID = 0, @SubRegionFrom = @SubFrom, @SubRegionTo = @SubTo, @Order = 0,
        @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00', @ReturnTime = '', @Minutes = 0,
        @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 0, @Notes = N'', @Details = '{}',
        @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudSubRegions invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudSubRegions] @SubRegionsID = 0, @SubRegionFrom = @SubFrom, @SubRegionTo = 0, @Order = 0,
        @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00', @ReturnTime = '', @Minutes = 0,
        @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 0, @Notes = N'', @Details = '{}',
        @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudSubRegions missing sub-region -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudSubRegions] @SubRegionsID = 0, @SubRegionFrom = @SubFrom, @SubRegionTo = @SubTo, @Order = 0,
        @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '25:99', @ReturnTime = '', @Minutes = 0,
        @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 0, @Notes = N'', @Details = '{}',
        @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudSubRegions bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudSubRegions] @SubRegionsID = 0, @SubRegionFrom = @SubFrom, @SubRegionTo = @SubTo, @Order = 0,
        @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00', @ReturnTime = '', @Minutes = 0,
        @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Codes = '', @Option = 0, @Notes = N'', @Details = '{}',
        @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudSubRegions unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- CrudAirportRegions ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudAirportRegions] @AirportRegionsID = 0, @AirportID = @Airport, @RegionID = @Region, @ZoneID = 0,
        @Zone = 0, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudAirportRegions invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudAirportRegions] @AirportRegionsID = 0, @AirportID = @Airport, @RegionID = 0, @ZoneID = 0,
        @Zone = 0, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudAirportRegions missing region -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudAirportRegions] @AirportRegionsID = 0, @AirportID = @Airport, @RegionID = @Region, @ZoneID = 0,
        @Zone = 0, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '7:5', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudAirportRegions bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudAirportRegions] @AirportRegionsID = 0, @AirportID = @Airport, @RegionID = @Region, @ZoneID = 0,
        @Zone = 0, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T008',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudAirportRegions unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- GetEntityTypeCounts ---------- */
DECLARE @CountsSubRegions TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsSubRegions ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'SubRegions', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(SubRegions) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(SubRegions) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[SubRegions] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsSubRegions) AS [Actual]) AS A;

DECLARE @CountsAirportRegions TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsAirportRegions ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'AirportRegions', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(AirportRegions) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(AirportRegions) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[AirportRegions] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsAirportRegions) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T008: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T008: all ', @Total, N' tests passed.');
GO
