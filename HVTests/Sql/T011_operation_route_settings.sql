/* ============================================================================
   HappyVerse - SQL kabul testi T011: Havaalanı Bölge ve Rota Ayarları (türe göre yetki, Sql\059, 060)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T011_operation_route_settings.sql
   Kapsam:
     - [system].[EntityFormID]       : üç tablonun Type 103 satırı = 12260, Type 101 satırı = 10224 (Rota Ayarları,
                                       Sql\060)
     - Crud<X> Type 103              : yetkisiz kullanıcı 403; olmayan kayıtta UPDATE 404 (kısmi güncelleme)
     - Veri: güzergah kayıtlarının türü yalnızca 101 ya da 103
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
SELECT N'EntityFormID(RouteRegions, 103)', N'12260', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteRegions', 103)),
       IIF([system].[EntityFormID]('RouteRegions', 103) = 12260, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteSubRegions, 103)', N'12260', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteSubRegions', 103)),
       IIF([system].[EntityFormID]('RouteSubRegions', 103) = 12260, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteHotels, 103)', N'12260', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteHotels', 103)),
       IIF([system].[EntityFormID]('RouteHotels', 103) = 12260, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteRegions, 101)', N'10224', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteRegions', 101)),
       IIF([system].[EntityFormID]('RouteRegions', 101) = 10224, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteSubRegions, 101)', N'10224', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteSubRegions', 101)),
       IIF([system].[EntityFormID]('RouteSubRegions', 101) = 10224, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteHotels, 101)', N'10224', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteHotels', 101)),
       IIF([system].[EntityFormID]('RouteHotels', 101) = 10224, 1, 0);

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'RouteRegions: type is 101 or 103', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[RouteRegions] AS X
WHERE  X.[Active] = 1
AND    X.[Type] NOT IN (101, 103);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'RouteSubRegions: type is 101 or 103', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[RouteSubRegions] AS X
WHERE  X.[Active] = 1
AND    X.[Type] NOT IN (101, 103);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'RouteHotels: type is 101 or 103', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[RouteHotels] AS X
WHERE  X.[Active] = 1
AND    X.[Type] NOT IN (101, 103);

/* ---------- Örnek kayıtlar (geçerli havalimanı, bölge, alt bölge ve otel) ---------- */
DECLARE @Airport int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                        WHERE G.[GeographicType] = 1116 AND G.[Level] = 1 AND G.[Active] = 1 ORDER BY G.[GeographicID]);
DECLARE @Region  int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                        WHERE G.[GeographicType] = 1114 AND G.[Active] = 1 ORDER BY G.[GeographicID]);
DECLARE @Sub     int = (SELECT TOP (1) G.[GeographicID]
                        FROM   [system].[Geographics] AS G
                               INNER JOIN [system].[Geographics] AS R
                                       ON  R.[GeographicID]   = G.[UpperID]
                                       AND R.[GeographicType] = 1114
                        WHERE  G.[GeographicType] = 1115 AND G.[Active] = 1
                        ORDER BY G.[GeographicID]);
DECLARE @Hotel   int = (SELECT TOP (1) H.[HotelID] FROM [common].[Hotels] AS H
                        WHERE H.[Active] = 1 ORDER BY H.[HotelID]);

/* ---------- CrudRouteRegions (Type 103) ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRouteRegions] @RouteRegionsID = 0, @Type = 103, @AirportID = @Airport, @RouteID = 0,
        @RegionID = @Region, @Time = '01:00', @UserId = -1, @UserTerminal = N'T011', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteRegions 103 unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteRegions] @RouteRegionsID = -1, @Order = 1, @UserId = -1, @UserTerminal = N'T011',
        @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteRegions UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- CrudRouteSubRegions (Type 103) ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRouteSubRegions] @RouteSubRegionsID = 0, @Type = 103, @AirportID = @Airport, @RouteID = 0,
        @SubRegionID = @Sub, @Time = '01:00', @UserId = -1, @UserTerminal = N'T011', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteSubRegions 103 unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteSubRegions] @RouteSubRegionsID = -1, @Order = 1, @UserId = -1, @UserTerminal = N'T011',
        @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteSubRegions UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- CrudRouteHotels (Type 103) ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRouteHotels] @RouteHotelsID = 0, @Type = 103, @AirportID = @Airport, @RouteID = 0,
        @HotelID = @Hotel, @Time = '01:00', @UserId = -1, @UserTerminal = N'T011', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteHotels 103 unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudRouteHotels] @RouteHotelsID = -1, @Order = 1, @UserId = -1, @UserTerminal = N'T011',
        @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRouteHotels UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T011: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T011: all ', @Total, N' tests passed.');
GO
