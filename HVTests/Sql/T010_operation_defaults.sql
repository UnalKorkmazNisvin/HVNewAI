/* ============================================================================
   HappyVerse - SQL kabul testi T010: operasyon varsayılanları ([operation].[Defaults], Sql\058)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T010_operation_defaults.sql
   Kapsam:
     - [system].[EntityFormID]       : Defaults = 12293; SubRegions = 12248 (062), RouteSubRegions = 12295
     - [operation].[CrudDefaults]    : geçersiz Request 400, eksik havalimanı 400, hatalı saat 400, eksi sıra 400,
                                       yetkisiz kullanıcı 403
     - [system].[GetEntityTypeCounts]: 'Defaults' toplamı = aktif kayıt sayısı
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
SELECT N'EntityFormID(Defaults, 0)', N'12293', CONVERT(nvarchar(20), [system].[EntityFormID]('Defaults', 0)),
       IIF([system].[EntityFormID]('Defaults', 0) = 12293, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(SubRegions, 0)', N'12248', CONVERT(nvarchar(20), [system].[EntityFormID]('SubRegions', 0)),
       IIF([system].[EntityFormID]('SubRegions', 0) = 12248, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(RouteSubRegions, 0)', N'12295', CONVERT(nvarchar(20), [system].[EntityFormID]('RouteSubRegions', 0)),
       IIF([system].[EntityFormID]('RouteSubRegions', 0) = 12295, 1, 0);

/* ---------- CrudDefaults ---------- */
DECLARE @Airport int = (SELECT TOP (1) G.[GeographicID] FROM [system].[Geographics] AS G
                        WHERE G.[GeographicType] = 1116 AND G.[Active] = 1 ORDER BY G.[GeographicID]);

BEGIN TRY
    EXECUTE [operation].[CrudDefaults] @DefaultID = 0, @AirportID = @Airport, @CompanyID = 0, @ParamID = 0, @Order = 1,
        @TimeArrival = '00:30', @TimeDeparture = '02:30', @MinuteArrival = 0, @MinuteDeparture = 0, @CodeArrival = N'A',
        @CodeDeparture = N'D', @StatusArrival = 0, @StatusDeparture = 0, @Notes = N'', @Category = 1, @Level = 1,
        @Status = 1, @UserId = -1, @UserTerminal = N'T010', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudDefaults invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudDefaults] @DefaultID = 0, @AirportID = 0, @CompanyID = 0, @ParamID = 0, @Order = 1,
        @TimeArrival = '00:30', @TimeDeparture = '02:30', @MinuteArrival = 0, @MinuteDeparture = 0, @CodeArrival = N'A',
        @CodeDeparture = N'D', @StatusArrival = 0, @StatusDeparture = 0, @Notes = N'', @Category = 1, @Level = 1,
        @Status = 1, @UserId = -1, @UserTerminal = N'T010', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudDefaults missing airport -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudDefaults] @DefaultID = 0, @AirportID = @Airport, @CompanyID = 0, @ParamID = 0, @Order = 1,
        @TimeArrival = '00:30', @TimeDeparture = '2:30', @MinuteArrival = 0, @MinuteDeparture = 0, @CodeArrival = N'A',
        @CodeDeparture = N'D', @StatusArrival = 0, @StatusDeparture = 0, @Notes = N'', @Category = 1, @Level = 1,
        @Status = 1, @UserId = -1, @UserTerminal = N'T010', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudDefaults bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudDefaults] @DefaultID = 0, @AirportID = @Airport, @CompanyID = 0, @ParamID = 0, @Order = -1,
        @TimeArrival = '00:30', @TimeDeparture = '02:30', @MinuteArrival = 0, @MinuteDeparture = 0, @CodeArrival = N'A',
        @CodeDeparture = N'D', @StatusArrival = 0, @StatusDeparture = 0, @Notes = N'', @Category = 1, @Level = 1,
        @Status = 1, @UserId = -1, @UserTerminal = N'T010', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudDefaults negative order -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudDefaults] @DefaultID = 0, @AirportID = @Airport, @CompanyID = 0, @ParamID = 0, @Order = 1,
        @TimeArrival = '00:30', @TimeDeparture = '02:30', @MinuteArrival = 0, @MinuteDeparture = 0, @CodeArrival = N'A',
        @CodeDeparture = N'D', @StatusArrival = 0, @StatusDeparture = 0, @Notes = N'', @Category = 1, @Level = 1,
        @Status = 1, @UserId = -1, @UserTerminal = N'T010', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudDefaults unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- GetEntityTypeCounts ---------- */
DECLARE @CountsDefaults TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsDefaults ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'Defaults', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(Defaults) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Defaults) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[Defaults] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsDefaults) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T010: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T010: all ', @Total, N' tests passed.');
GO
