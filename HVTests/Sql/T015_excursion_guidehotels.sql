/* ============================================================================
   HappyVerse - SQL kabul testi T015: Rehber Otelleri ([excursion].[GuideHotels], Sql\067)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T015_excursion_guidehotels.sql
   Kapsam:
     - [system].[EntityFormID]            : GuideHotels = 10207
     - [excursion].[CrudGuideHotels]      : geçersiz Request 400, geçersiz Category 400, rehbersiz / tarihsiz dönem 400,
                                            başlama > bitiş 400, dönemsiz otel 400, otelsiz / bölgesiz otel satırı 400,
                                            yetkisiz kullanıcı 403, olmayan kayıtta UPDATE 404
     - [system].[GetEntityTypeCounts]     : 'GuideHotels' toplamı = aktif kayıt; 1 + 2 + 3 = toplam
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
SELECT N'EntityFormID(GuideHotels, 0)', N'10207',
       CONVERT(nvarchar(20), [system].[EntityFormID]('GuideHotels', 0)),
       IIF([system].[EntityFormID]('GuideHotels', 0) = 10207, 1, 0);

/* ---------- CrudGuideHotels ---------- */
BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @GuideID = 1, @DateFrom = '20260101', @DateTo = '20260131', @UserId = -1, @UserTerminal = N'T015',
        @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 4, @GuideID = 1, @DateFrom = '20260101', @DateTo = '20260131',
        @UserId = -1, @UserTerminal = N'T015', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid category -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 1, @GuideID = 0, @DateFrom = '20260101', @DateTo = '20260131',
        @UserId = -1, @UserTerminal = N'T015', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE period without guide -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 1, @GuideID = 1, @UserId = -1, @UserTerminal = N'T015',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE period without dates -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 1, @GuideID = 1, @DateFrom = '20260201',
        @DateTo = '20260101', @UserId = -1, @UserTerminal = N'T015', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE period begin > end -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 3, @HotelID = 1, @MainID = 0, @UserId = -1, @UserTerminal = N'T015',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE hotel without period -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 3, @MainID = 1, @UserId = -1, @UserTerminal = N'T015',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE hotel row without hotel / sub region / region -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 1, @GuideID = 1, @DateFrom = '20260101', @DateTo = '20260131',
        @UserId = -1, @UserTerminal = N'T015', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = -1, @Notes = N'x', @UserId = -1, @UserTerminal = N'T015', @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- Sayılar ---------- */
INSERT @Counts ([Type], [RecordCount])
EXECUTE [system].[GetEntityTypeCounts] @Entity = 'GuideHotels', @UserId = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(GuideHotels) total',
       CONVERT(nvarchar(20), (SELECT COUNT_BIG(*) FROM [excursion].[GuideHotels] WHERE [Active] = 1)),
       CONVERT(nvarchar(20), ISNULL(SUM(C.[RecordCount]), -1)),
       IIF(ISNULL(SUM(C.[RecordCount]), -1) = (SELECT COUNT_BIG(*) FROM [excursion].[GuideHotels] WHERE [Active] = 1),
           1, 0)
FROM   @Counts AS C
WHERE  C.[Type] = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(GuideHotels) 1 + 2 + 3 = total',
       CONVERT(nvarchar(20), ISNULL(SUM(IIF(C.[Type] = 0, C.[RecordCount], 0)), -1)),
       CONVERT(nvarchar(20), ISNULL(SUM(IIF(C.[Type] IN (1, 2, 3), C.[RecordCount], 0)), -1)),
       IIF(SUM(IIF(C.[Type] = 0, C.[RecordCount], 0)) = SUM(IIF(C.[Type] IN (1, 2, 3), C.[RecordCount], 0)), 1, 0)
FROM   @Counts AS C;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T015: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T015: all ', @Total, N' tests passed.');
GO
