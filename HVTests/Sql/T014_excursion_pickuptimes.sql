/* ============================================================================
   HappyVerse - SQL kabul testi T014: Otel Alış Zamanları ([excursion].[PickUpTimes], Sql\066)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T014_excursion_pickuptimes.sql
   Kapsam:
     - [system].[EntityFormID]            : PickUpTimes = 10205
     - [excursion].[CrudPickUpTimes]      : geçersiz Request 400, geçersiz tür 400, eksik tur 400, hatalı saat 400,
                                            eksi sıra 400, alt bölge / bölge / kaynak tur olmadan 101 400,
                                            otelsiz 103 400, yetkisiz kullanıcı 403, olmayan kayıtta UPDATE 404
     - [system].[GetEntityTypeCounts]     : 'PickUpTimes' toplamı = aktif kayıt; 101 + 103 = toplam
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
SELECT N'EntityFormID(PickUpTimes, 0)', N'10205',
       CONVERT(nvarchar(20), [system].[EntityFormID]('PickUpTimes', 0)),
       IIF([system].[EntityFormID]('PickUpTimes', 0) = 10205, 1, 0);

/* ---------- CrudPickUpTimes ---------- */
BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @ExcursionID = 1, @SubRegionID = 1, @UserId = -1, @UserTerminal = N'T014',
        @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @Types = 102, @ExcursionID = 1, @SubRegionID = 1, @UserId = -1, @UserTerminal = N'T014',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid type -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @Types = 101, @ExcursionID = 0, @SubRegionID = 1, @UserId = -1, @UserTerminal = N'T014',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE without tour -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @Types = 101, @ExcursionID = 1, @SubRegionID = 1, @Time = '24:61',
        @UserId = -1, @UserTerminal = N'T014', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @Types = 101, @ExcursionID = 1, @SubRegionID = 1, @Order = -1,
        @UserId = -1, @UserTerminal = N'T014', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE negative order -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @Types = 101, @ExcursionID = 1, @UserId = -1, @UserTerminal = N'T014',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE 101 without sub region / region / source -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @Types = 103, @ExcursionID = 1, @SubRegionID = 1, @UserId = -1, @UserTerminal = N'T014',
        @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE 103 without hotel -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = 0, @Types = 101, @ExcursionID = 1, @SubRegionID = 1, @Time = '09:30',
        @UserId = -1, @UserTerminal = N'T014', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudPickUpTimes] @PickUpsID = -1, @Order = 1, @UserId = -1, @UserTerminal = N'T014', @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- Sayılar ---------- */
INSERT @Counts ([Type], [RecordCount])
EXECUTE [system].[GetEntityTypeCounts] @Entity = 'PickUpTimes', @UserId = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(PickUpTimes) total',
       CONVERT(nvarchar(20), (SELECT COUNT_BIG(*) FROM [excursion].[PickUpTimes] WHERE [Active] = 1)),
       CONVERT(nvarchar(20), ISNULL(SUM(C.[RecordCount]), -1)),
       IIF(ISNULL(SUM(C.[RecordCount]), -1) = (SELECT COUNT_BIG(*) FROM [excursion].[PickUpTimes] WHERE [Active] = 1),
           1, 0)
FROM   @Counts AS C
WHERE  C.[Type] = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(PickUpTimes) 101 + 103 = total',
       CONVERT(nvarchar(20), ISNULL(SUM(IIF(C.[Type] = 0, C.[RecordCount], 0)), -1)),
       CONVERT(nvarchar(20), ISNULL(SUM(IIF(C.[Type] IN (101, 103), C.[RecordCount], 0)), -1)),
       IIF(SUM(IIF(C.[Type] = 0, C.[RecordCount], 0)) = SUM(IIF(C.[Type] IN (101, 103), C.[RecordCount], 0)), 1, 0)
FROM   @Counts AS C;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T014: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T014: all ', @Total, N' tests passed.');
GO
