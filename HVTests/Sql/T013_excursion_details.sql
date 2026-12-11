/* ============================================================================
   HappyVerse - SQL kabul testi T013: Tur Detayları ([excursion].[ExcursionDetails], Sql\065)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T013_excursion_details.sql
   Kapsam:
     - [system].[EntityFormID]              : ExcursionDetails = 10204
     - [excursion].[CrudExcursionDetails]   : geçersiz Request 400, eksik tur / hizmet 400, hatalı saat 400,
                                              eksi sıra 400, olmayan kayıtta UPDATE 404, yetkisiz kullanıcı 403
     - [excursion].[ServiceCategories]      : üç kategori
     - [system].[GetEntityTypeCounts]       : 'ExcursionDetails' toplamı = aktif kayıt sayısı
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
SELECT N'EntityFormID(ExcursionDetails, 0)', N'10204',
       CONVERT(nvarchar(20), [system].[EntityFormID]('ExcursionDetails', 0)),
       IIF([system].[EntityFormID]('ExcursionDetails', 0) = 10204, 1, 0);

/* ---------- Kategoriler ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'ServiceCategories: 10403, 10404, 10409', N'3', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 3, 1, 0)
FROM   [excursion].[ServiceCategories]() AS C
WHERE  C.[CategoryID] IN (10403, 10404, 10409);

/* ---------- CrudExcursionDetails ---------- */
BEGIN TRY
    EXECUTE [excursion].[CrudExcursionDetails] @DetailsID = 0, @ExcursionID = 1, @ServiceID = 1, @UserId = -1,
        @UserTerminal = N'T013', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudExcursionDetails] @DetailsID = 0, @ExcursionID = 0, @ServiceID = 0, @UserId = -1,
        @UserTerminal = N'T013', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE without tour / service -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudExcursionDetails] @DetailsID = 0, @ExcursionID = 1, @ServiceID = 1, @Time = '25:00',
        @UserId = -1, @UserTerminal = N'T013', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudExcursionDetails] @DetailsID = 0, @ExcursionID = 1, @ServiceID = 1, @Order = -1,
        @UserId = -1, @UserTerminal = N'T013', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE negative order -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudExcursionDetails] @DetailsID = 0, @ExcursionID = 1, @ServiceID = 1, @Time = '10:00',
        @UserId = -1, @UserTerminal = N'T013', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudExcursionDetails] @DetailsID = -1, @Order = 1, @UserId = -1, @UserTerminal = N'T013',
        @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- Sayılar ---------- */
INSERT @Counts ([Type], [RecordCount])
EXECUTE [system].[GetEntityTypeCounts] @Entity = 'ExcursionDetails', @UserId = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(ExcursionDetails)',
       CONVERT(nvarchar(20), (SELECT COUNT_BIG(*) FROM [excursion].[ExcursionDetails] WHERE [Active] = 1)),
       CONVERT(nvarchar(20), ISNULL(SUM(C.[RecordCount]), -1)),
       IIF(ISNULL(SUM(C.[RecordCount]), -1) = (SELECT COUNT_BIG(*) FROM [excursion].[ExcursionDetails] WHERE [Active] = 1),
           1, 0)
FROM   @Counts AS C
WHERE  C.[Type] = 0;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T013: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T013: all ', @Total, N' tests passed.');
GO
