/* ============================================================================
   HappyVerse - SQL kabul testi T016: Satış Parametreleri ([excursion].[Stops], Sql\068)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T016_excursion_stops.sql
   Kapsam:
     - [system].[EntityFormID]   : Stops = 10208
     - [excursion].[CrudStops]   : geçersiz Request 400, tursuz 400, gün / hafta günleri olmadan 400, hatalı hafta
                                   günleri 400, hatalı durum 400, yetkisiz kullanıcı 403, olmayan kayıtta UPDATE 404
     - [excursion].[GetStopsList]: yetkisiz kullanıcı 403
     - [system].[GetEntityTypeCounts]: 'Stops' toplamı = aktif kayıt; açık + durdurulmuş = toplam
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
DECLARE @Counts  TABLE ([Type] int, [RecordCount] bigint);

/* ---------- EntityFormID ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(Stops, 0)', N'10208',
       CONVERT(nvarchar(20), [system].[EntityFormID]('Stops', 0)),
       IIF([system].[EntityFormID]('Stops', 0) = 10208, 1, 0);

/* ---------- CrudStops ---------- */
BEGIN TRY
    EXECUTE [excursion].[CrudStops] @StopsID = 0, @ExcursionID = 1, @Date = '20260101', @UserId = -1, @UserTerminal = N'T016', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudStops] @StopsID = 0, @ExcursionID = 0, @Date = '20260101', @UserId = -1, @UserTerminal = N'T016',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE without tour -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudStops] @StopsID = 0, @ExcursionID = 1, @UserId = -1, @UserTerminal = N'T016', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE without date / week days -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudStops] @StopsID = 0, @ExcursionID = 1, @WeekDays = '012', @UserId = -1, @UserTerminal = N'T016',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid week days -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudStops] @StopsID = 0, @ExcursionID = 1, @Date = '20260101', @Status = 5,
        @UserId = -1, @UserTerminal = N'T016', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid status -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudStops] @StopsID = 0, @ExcursionID = 1, @Date = '20260101', @UserId = -1, @UserTerminal = N'T016',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudStops] @StopsID = -1, @Status = 0, @UserId = -1, @UserTerminal = N'T016', @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[GetStopsList] @UserId = -1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetStopsList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- Sayılar ---------- */
INSERT @Counts ([Type], [RecordCount])
EXECUTE [system].[GetEntityTypeCounts] @Entity = 'Stops', @UserId = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Stops) total',
       CONVERT(nvarchar(20), (SELECT COUNT_BIG(*) FROM [excursion].[Stops] WHERE [Active] = 1)),
       CONVERT(nvarchar(20), ISNULL(SUM(C.[RecordCount]), -1)),
       IIF(ISNULL(SUM(C.[RecordCount]), -1) = (SELECT COUNT_BIG(*) FROM [excursion].[Stops] WHERE [Active] = 1), 1, 0)
FROM   @Counts AS C
WHERE  C.[Type] = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Stops) open + stopped = total',
       CONVERT(nvarchar(20), ISNULL(SUM(IIF(C.[Type] = 0, C.[RecordCount], 0)), -1)),
       CONVERT(nvarchar(20), ISNULL(SUM(IIF(C.[Type] IN (1, 2), C.[RecordCount], 0)), -1)),
       IIF(SUM(IIF(C.[Type] = 0, C.[RecordCount], 0)) = SUM(IIF(C.[Type] IN (1, 2), C.[RecordCount], 0)), 1, 0)
FROM   @Counts AS C;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T016: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T016: all ', @Total, N' tests passed.');
GO
