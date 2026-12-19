/* ============================================================================
   HappyVerse - SQL kabul testi T018: Otel dosyaları ([common].[HotelFiles], [common].[HotelFileContents],
   Sql\049, Sql\081 - İ5)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca tabloları okur ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T018_common_hotelfiles.sql
   Kapsam:
     - Şema: [HotelFiles].[File] kolonu yok (ana ve tarihçe tablosu), [HotelFiles] hâlâ temporal
     - Taşıma: her dosya satırının içeriği var; [FileSize] = DATALENGTH, [Sha256] = HASHBYTES
     - [common].[CrudHotelFiles]    : geçersiz Request 400; yetkisiz kullanıcı 403
     - [common].[GetHotelFileContent], [common].[GetHotelFilesList]: yetkisiz kullanıcı 403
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
DECLARE @Count   int;

/* ---------- Şema ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'HotelFiles.File column removed', N'NULL',
       ISNULL(CONVERT(nvarchar(20), COL_LENGTH(N'common.HotelFiles', N'File')), N'NULL'),
       IIF(COL_LENGTH(N'common.HotelFiles', N'File') IS NULL, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'HotelFilesHistory.File column removed', N'NULL',
       ISNULL(CONVERT(nvarchar(20), COL_LENGTH(N'common.HotelFilesHistory', N'File')), N'NULL'),
       IIF(COL_LENGTH(N'common.HotelFilesHistory', N'File') IS NULL, 1, 0);

SELECT @Count = T.[temporal_type] FROM sys.tables AS T WHERE T.[object_id] = OBJECT_ID(N'[common].[HotelFiles]');
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'HotelFiles is system-versioned', N'2', CONVERT(nvarchar(20), @Count), IIF(@Count = 2, 1, 0));

/* ---------- Taşıma ve içerik bütünlüğü ---------- */
SELECT @Count = COUNT(*)
FROM   [common].[HotelFiles] AS F
WHERE  NOT EXISTS (SELECT 1 FROM [common].[HotelFileContents] AS C WHERE C.[FileID] = F.[FileID]);
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Every hotel file has content', N'0 missing', CONCAT(@Count, N' missing'), IIF(@Count = 0, 1, 0));

SELECT @Count = COUNT(*)
FROM   [common].[HotelFileContents] AS C
WHERE  C.[FileSize] <> DATALENGTH(C.[Content])
OR     C.[Sha256] <> HASHBYTES('SHA2_256', C.[Content]);
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'FileSize and Sha256 match content', N'0 mismatched', CONCAT(@Count, N' mismatched'), IIF(@Count = 0, 1, 0));

/* ---------- CrudHotelFiles ---------- */
BEGIN TRY
    EXECUTE [common].[CrudHotelFiles] @FileID = 0, @UserId = -1, @UserTerminal = N'T018', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFiles] @FileID = 0, @HotelID = 1, @FilePath = 'a.txt', @FileData = 0x41,
        @UserId = -1, @UserTerminal = N'T018', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- Okuma yordamları ---------- */
BEGIN TRY
    EXECUTE [common].[GetHotelFileContent] @UserId = -1, @FileID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFileContent unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFilesList] @UserId = -1, @HotelID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFilesList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T018: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T018: all ', @Total, N' tests passed.');
GO
