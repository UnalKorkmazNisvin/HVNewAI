/* ============================================================================
   HappyVerse - SQL kabul testi T012: Bölge Kombinasyonları ekranı (Regions / SubRegions, Sql\062)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T012_operation_region_combinations.sql
   Kapsam:
     - [system].[EntityFormID]       : Regions = 12248, SubRegions = 12248
     - CrudRegions / CrudSubRegions  : olmayan kayıtta UPDATE 404 (kısmi güncelleme: yalnızca değişen alan gönderilir)
     - Veri: alt bölge kombinasyonlarının çıkış / varış bölgesi için bölge kombinasyonu var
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

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(SubRegions, 0)', N'12248', CONVERT(nvarchar(20), [system].[EntityFormID]('SubRegions', 0)),
       IIF([system].[EntityFormID]('SubRegions', 0) = 12248, 1, 0);

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'SubRegions: region pair exists in Regions', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [operation].[SubRegions] AS S
WHERE  S.[Active] = 1
AND    NOT EXISTS (SELECT 1
                   FROM   [operation].[Regions] AS R
                   WHERE  R.[Active]     = 1
                   AND    R.[CityID]     = S.[CityID]
                   AND    R.[RegionID]   = S.[RegionID]
                   AND    R.[RegionToID] = S.[RegionToID]);

/* ---------- Kısmi güncelleme ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudRegions] @RegionsID = -1, @Order = 1, @UserId = -1, @UserTerminal = N'T012',
        @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRegions UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudSubRegions] @SubRegionsID = -1, @Order = 1, @UserId = -1, @UserTerminal = N'T012',
        @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudSubRegions UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T012: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T012: all ', @Total, N' tests passed.');
GO
