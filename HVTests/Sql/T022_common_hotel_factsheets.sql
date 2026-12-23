/* ============================================================================
   HappyVerse - SQL kabul testi T022: Otel FactSheet'leri ([common].[HotelFactsheets], Sql\091)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T022_common_hotel_factsheets.sql
   Kapsam:
     - [system].[EntityFormID]       : HotelFactsheets, HotelFactsheetItems, HotelFactsheetRooms, HotelFactsheetFiles = 10190
     - Crud yordamları               : geçersiz Request 400; yetkisiz kullanıcı 403
     - Get yordamları                : yetkisiz kullanıcı 403
     - [common].[RequireDraftFactsheet]: olmayan factsheet 404
     - [system].[GetEntityTypeCounts]: 'HotelFactsheets' toplamı = aktif kayıt
     - Veri                          : 10190 menü kaydı ekranı açar; standart özelliklerin bölümü 1..7;
                                       aynı otelin onaylı factsheet dönemleri çakışmaz
   Yetki alan denetiminden önce yapılır: alan hataları (400) yetkisiz test kullanıcısıyla denenemez.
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
SELECT CONCAT(N'EntityFormID(', E.[Entity], N', 0)'), N'10190', CONVERT(nvarchar(20), F.[FormID]),
       IIF(F.[FormID] = 10190, 1, 0)
FROM  (VALUES ('HotelFactsheets'), ('HotelFactsheetItems'), ('HotelFactsheetRooms'), ('HotelFactsheetFiles')) AS E ([Entity])
      CROSS APPLY (SELECT [system].[EntityFormID](E.[Entity], 0) AS [FormID]) AS F;

/* ---------- Crud ---------- */
BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheets] @FactsheetID = 0, @UserId = -1, @UserTerminal = N'T022', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheets invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetItems] @FactsheetItemID = 0, @UserId = -1, @UserTerminal = N'T022', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetItems invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetRooms] @FactsheetRoomID = 0, @UserId = -1, @UserTerminal = N'T022', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetRooms invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetFiles] @FactsheetFileID = 0, @UserId = -1, @UserTerminal = N'T022', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetFiles invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheets] @FactsheetID = 0, @UserId = -1, @UserTerminal = N'T022', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheets CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetItems] @FactsheetItemID = 0, @FactsheetID = 0, @Section = 1, @ItemName = N'Lobby bar', @UserId = -1, @UserTerminal = N'T022', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetItems CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetRooms] @FactsheetRoomID = 0, @FactsheetID = 0, @RoomName = N'Standard Room', @UserId = -1, @UserTerminal = N'T022', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetRooms CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetFiles] @FactsheetFileID = 0, @FactsheetID = 0, @FileID = 0, @UserId = -1, @UserTerminal = N'T022', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetFiles CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- Get ---------- */
BEGIN TRY
    EXECUTE [common].[GetHotelFactsheetsList] @UserId = -1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFactsheetsList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFactsheetsItem] @FactsheetID = 1, @UserId = -1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFactsheetsItem unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFactsheetItemsList] @UserId = -1, @FactsheetID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFactsheetItemsList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFactsheetRoomsList] @UserId = -1, @FactsheetID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFactsheetRoomsList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFactsheetFilesList] @UserId = -1, @FactsheetID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFactsheetFilesList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[RequireDraftFactsheet] @FactsheetID = -1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'RequireDraftFactsheet missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));

/* ---------- Sayılar ---------- */
INSERT @Counts ([Type], [RecordCount])
EXECUTE [system].[GetEntityTypeCounts] @Entity = 'HotelFactsheets', @UserId = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(HotelFactsheets) total',
       CONVERT(nvarchar(20), (SELECT COUNT_BIG(*) FROM [common].[HotelFactsheets] WHERE [Active] = 1)),
       CONVERT(nvarchar(20), ISNULL(SUM(C.[RecordCount]), -1)),
       IIF(ISNULL(SUM(C.[RecordCount]), -1) = (SELECT COUNT_BIG(*) FROM [common].[HotelFactsheets] WHERE [Active] = 1), 1, 0)
FROM   @Counts AS C
WHERE  C.[Type] = 0;

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Menu 10190 opens hotelfactsheets', N'hotelfactsheets', M.[Entity],
       IIF(M.[Entity] = N'hotelfactsheets', 1, 0)
FROM  (SELECT MAX(JSON_VALUE(IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}'), '$.screen.entity')) AS [Entity]
       FROM   [system].[System] AS S
       WHERE  S.[SystemID] = 10190) AS M;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Standard features have a section 1..7', N'0 without section',
       CONCAT(COUNT(CASE WHEN ISNULL(C.[Lines], 0) NOT BETWEEN 1 AND 7 THEN 1 END), N' without section of ', COUNT(*)),
       IIF(COUNT(*) > 0 AND COUNT(CASE WHEN ISNULL(C.[Lines], 0) NOT BETWEEN 1 AND 7 THEN 1 END) = 0, 1, 0)
FROM   [system].[Commons] AS C
WHERE  C.[CommonType] IN (1173, 1174)
AND    C.[Active] = 1
AND    C.[Status] = 1;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Approved factsheets of a hotel do not overlap', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   [common].[HotelFactsheets] AS A
       INNER JOIN [common].[HotelFactsheets] AS B
               ON  B.[HotelID] = A.[HotelID]
               AND B.[FactsheetID] > A.[FactsheetID]
               AND B.[Active] = 1
               AND B.[Status] = 2
               AND B.[DateFrom] <= A.[DateTo]
               AND B.[DateTo] >= A.[DateFrom]
WHERE  A.[Active] = 1
AND    A.[Status] = 2;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T022: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T022: all ', @Total, N' tests passed.');
GO
