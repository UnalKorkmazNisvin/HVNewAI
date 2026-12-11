/* ============================================================================
   HappyVerse - SQL kabul testi T007: operasyon ayarları ([operation].[Parameters], Sql\055)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T007_operation_parameters.sql
   Kapsam:
     - [system].[EntityFormID]       : Parameters = 10226
     - [operation].[CrudParameters]  : geçersiz Request 400, eksik havalimanı 400, süre aralık dışı 400,
                                       yetkisiz kullanıcı 403
     - Veri: aktif kayıtlarda havalimanı + şirket tekrarı yok
     - [system].[GetEntityTypeCounts]: 'Parameters' toplamı = aktif kayıt sayısı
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
SELECT N'EntityFormID(Parameters, 0)', N'10226', CONVERT(nvarchar(20), [system].[EntityFormID]('Parameters', 0)),
       IIF([system].[EntityFormID]('Parameters', 0) = 10226, 1, 0);

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Parameters: duplicate airport + company', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   (SELECT P.[AirportID], P.[CompanyID]
        FROM   [operation].[Parameters] AS P
        WHERE  P.[Active] = 1
        GROUP BY P.[AirportID], P.[CompanyID]
        HAVING COUNT(*) > 1) AS D;

/* ---------- CrudParameters ---------- */
DECLARE @Airport int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                        WHERE G.[GeographicType] = 1116 AND G.[Active] = 1 ORDER BY G.[GeographicID]);

BEGIN TRY
    EXECUTE [operation].[CrudParameters] @ParametersID = 0, @CompanyID = 0, @AirportID = @Airport, @MeetMinuteArrival = 0,
        @MeetMinuteDeparture = 0, @DayChangeMinuteArrival = 0, @DayChangeMinuteDeparture = 0, @FlightMinuteArrival = 0,
        @FlightMinuteDeparture = 0, @HotelMinuteArrival = 0, @HotelMinuteDeparture = 0, @HotelCountArrival = 0,
        @HotelCountDeparture = 0, @FlightCountArrival = 0, @FlightCountDeparture = 0, @Notes = N'', @Category = 1,
        @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T007', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudParameters invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudParameters] @ParametersID = 0, @CompanyID = 0, @AirportID = 0, @MeetMinuteArrival = 0,
        @MeetMinuteDeparture = 0, @DayChangeMinuteArrival = 0, @DayChangeMinuteDeparture = 0, @FlightMinuteArrival = 0,
        @FlightMinuteDeparture = 0, @HotelMinuteArrival = 0, @HotelMinuteDeparture = 0, @HotelCountArrival = 0,
        @HotelCountDeparture = 0, @FlightCountArrival = 0, @FlightCountDeparture = 0, @Notes = N'', @Category = 1,
        @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T007', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudParameters missing airport -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudParameters] @ParametersID = 0, @CompanyID = 0, @AirportID = @Airport,
        @MeetMinuteArrival = 1440, @MeetMinuteDeparture = 0, @DayChangeMinuteArrival = 0, @DayChangeMinuteDeparture = 0,
        @FlightMinuteArrival = 0, @FlightMinuteDeparture = 0, @HotelMinuteArrival = 0, @HotelMinuteDeparture = 0,
        @HotelCountArrival = 0, @HotelCountDeparture = 0, @FlightCountArrival = 0, @FlightCountDeparture = 0,
        @Notes = N'', @Category = 1, @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T007', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudParameters minutes out of range -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudParameters] @ParametersID = 0, @CompanyID = 0, @AirportID = @Airport, @MeetMinuteArrival = 0,
        @MeetMinuteDeparture = 0, @DayChangeMinuteArrival = 0, @DayChangeMinuteDeparture = 0, @FlightMinuteArrival = 0,
        @FlightMinuteDeparture = 0, @HotelMinuteArrival = 0, @HotelMinuteDeparture = 0, @HotelCountArrival = 0,
        @HotelCountDeparture = 0, @FlightCountArrival = 0, @FlightCountDeparture = 0, @Notes = N'', @Category = 1,
        @Level = 1, @Status = 1, @UserId = -1, @UserTerminal = N'T007', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudParameters unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- GetEntityTypeCounts ---------- */
DECLARE @CountsParameters TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsParameters ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'Parameters', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(Parameters) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Parameters) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[Parameters] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsParameters) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T007: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T007: all ', @Total, N' tests passed.');
GO
