/* ============================================================================
   HappyVerse - SQL kabul testi T009: güzergah ayarları (RouteRegions / RouteSubRegions / RouteHotels, Sql\057)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T009_operation_routes.sql
   Kapsam:
     - [system].[EntityFormID]       : RouteRegions = 10224, RouteSubRegions = 12295 (Sql\058), RouteHotels = 10225
     - Crud<X> (üç tablo)            : geçersiz Request 400, geçersiz tür 400, eksik bağlı kayıt 400, hatalı saat 400,
                                       yetkisiz kullanıcı 403 (kayıt yazılmaz, cascade çalışmaz)
     - Veri: güzergah bölgelerinde tekrar yok; güzergahlı kayıtlarda havalimanı güzergahın üst kaydı
     - [system].[GetEntityTypeCounts]: üç tablonun toplam satırı (Type 0, Sql\059) = aktif kayıt sayısı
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
SELECT N'EntityFormID(RouteRegions, 0)', N'10224', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteRegions', 0)),
       IIF([system].[EntityFormID]('RouteRegions', 0) = 10224, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteSubRegions, 0)', N'12295', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteSubRegions', 0)),
       IIF([system].[EntityFormID]('RouteSubRegions', 0) = 12295, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteHotels, 0)', N'10225', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteHotels', 0)),
       IIF([system].[EntityFormID]('RouteHotels', 0) = 10225, 1, 0);

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'RouteRegions: duplicate rows', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   (SELECT X.[Type], X.[AirportID], X.[RouteID], X.[RegionID]
        FROM   [operation].[RouteRegions] AS X
        WHERE  X.[Active] = 1
        GROUP BY X.[Type], X.[AirportID], X.[RouteID], X.[RegionID]
        HAVING COUNT(*) > 1) AS D;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'RouteRegions: airport = upper of route', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[RouteRegions] AS X
       LEFT JOIN [system].[Geographics] AS O
              ON  O.[GeographicID] = X.[RouteID]
WHERE  X.[Active] = 1
AND    X.[Type]   = 101
AND    ISNULL(O.[UpperID], -1) <> X.[AirportID];

/* ---------- Örnek kayıtlar (geçerli güzergah, bölge, alt bölge ve otel) ---------- */
DECLARE @Route  int = (SELECT TOP (1) G.[GeographicID]
                       FROM   [system].[Geographics] AS G
                              INNER JOIN [system].[Geographics] AS A
                                      ON  A.[GeographicID]   = G.[UpperID]
                                      AND A.[GeographicType] = 1116
                                      AND A.[Active]         = 1
                       WHERE  G.[GeographicType] = 1117 AND G.[Active] = 1
                       ORDER BY G.[GeographicID]);
DECLARE @Region int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                       WHERE G.[GeographicType] = 1114 AND G.[Active] = 1 ORDER BY G.[GeographicID]);
DECLARE @Sub    int = (SELECT TOP (1) G.[GeographicID]
                       FROM   [system].[Geographics] AS G
                              INNER JOIN [system].[Geographics] AS R
                                      ON  R.[GeographicID]   = G.[UpperID]
                                      AND R.[GeographicType] = 1114
                       WHERE  G.[GeographicType] = 1115 AND G.[Active] = 1
                       ORDER BY G.[GeographicID]);
DECLARE @Hotel  int = (SELECT TOP (1) H.[HotelID] FROM [common].[Hotels] AS H
                       WHERE H.[Active] = 1 ORDER BY H.[HotelID]);

/* ---------- CrudRouteRegions ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRouteRegions] @RouteRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @RegionID = @Region, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteRegions invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteRegions] @RouteRegionsID = 0, @Type = 5, @AirportID = 0, @RouteID = @Route,
        @RegionID = @Region, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteRegions invalid type -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteRegions] @RouteRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @RegionID = 0, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteRegions missing RegionID -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteRegions] @RouteRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @RegionID = @Region, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '24:61',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteRegions bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteRegions] @RouteRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @RegionID = @Region, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteRegions unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- CrudRouteSubRegions ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRouteSubRegions] @RouteSubRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @SubRegionID = @Sub, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteSubRegions invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteSubRegions] @RouteSubRegionsID = 0, @Type = 5, @AirportID = 0, @RouteID = @Route,
        @SubRegionID = @Sub, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteSubRegions invalid type -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteSubRegions] @RouteSubRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @SubRegionID = 0, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteSubRegions missing SubRegionID -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteSubRegions] @RouteSubRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @SubRegionID = @Sub, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '24:61',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteSubRegions bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteSubRegions] @RouteSubRegionsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @SubRegionID = @Sub, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteSubRegions unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- CrudRouteHotels ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRouteHotels] @RouteHotelsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @HotelID = @Hotel, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteHotels invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteHotels] @RouteHotelsID = 0, @Type = 5, @AirportID = 0, @RouteID = @Route,
        @HotelID = @Hotel, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteHotels invalid type -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteHotels] @RouteHotelsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route, @HotelID = 0,
        @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00', @ReturnTime = '',
        @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'', @Details = '{}',
        @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteHotels missing HotelID -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteHotels] @RouteHotelsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @HotelID = @Hotel, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '24:61',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteHotels bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteHotels] @RouteHotelsID = 0, @Type = 101, @AirportID = 0, @RouteID = @Route,
        @HotelID = @Hotel, @Order = 0, @ReturnOrder = 0, @Kilometer = 0, @ReturnKilometer = 0, @Time = '01:00',
        @ReturnTime = '', @Minutes = 0, @ReturnMinutes = 0, @Multiply = 0, @Amount = 0, @Option = 0, @Notes = N'',
        @Details = '{}', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T009',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteHotels unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- GetEntityTypeCounts (Sql\059: tür başına + toplam) ---------- */
DECLARE @CountsRouteRegions TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsRouteRegions ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'RouteRegions', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(RouteRegions) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(RouteRegions) Type 0 = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[RouteRegions] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsRouteRegions WHERE [Type] = 0) AS [Actual]) AS A;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(RouteRegions) types = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[RouteRegions] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsRouteRegions WHERE [Type] <> 0) AS [Actual]) AS A;

DECLARE @CountsRouteSubRegions TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsRouteSubRegions ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'RouteSubRegions', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(RouteSubRegions) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(RouteSubRegions) Type 0 = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[RouteSubRegions] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsRouteSubRegions WHERE [Type] = 0) AS [Actual]) AS A;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(RouteSubRegions) types = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[RouteSubRegions] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsRouteSubRegions WHERE [Type] <> 0) AS [Actual]) AS A;

DECLARE @CountsRouteHotels TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsRouteHotels ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'RouteHotels', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(RouteHotels) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(RouteHotels) Type 0 = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[RouteHotels] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsRouteHotels WHERE [Type] = 0) AS [Actual]) AS A;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(RouteHotels) types = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[RouteHotels] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsRouteHotels WHERE [Type] <> 0) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T009: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T009: all ', @Total, N' tests passed.');
GO
