/* ============================================================================
   HappyVerse - SQL kabul testi T002: yapay zekâ asistanının veri araçları (HAPPYCORES)
   Salt okunur: hiçbir tabloya yazmaz. Önce HVApiServer\Sql\050_ai_assistant_tools.sql çalışmış olmalıdır.
     sqlcmd -S . -d HAPPYCORES -E -b -i T002_ai_assistant_tools.sql
   Kapsam:
     - Yetki   : bilinmeyen kullanıcı -> 403 (otel ve operatör araçları)
     - Girdi   : Stars aralık dışı -> 400
     - Süzgeç  : bölge + yıldız süzgeci yalnızca uyan otelleri döndürür; LIKE joker karakteri düz metin sayılır
     - Sınır   : @Top 50'den büyükse 25 satır; TotalCount döndürülen satır sayısından küçük olamaz
   Süzgeç testleri tam yetkili profildeki ilk aktif kullanıcıyla çalışır (yalnızca numarası okunur).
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

CREATE TABLE #Hotels
(
    TotalCount    int           NOT NULL,
    HotelID       int           NOT NULL,
    HotelCode     varchar(20)   NULL,
    HotelName     nvarchar(max) NULL,
    Kind          tinyint       NULL,
    ClassCode     varchar(10)   NULL,
    ClassName     nvarchar(max) NULL,
    HotelCategory nvarchar(max) NULL,
    SubRegion     nvarchar(200) NULL,
    Region        nvarchar(200) NULL,
    City          nvarchar(200) NULL,
    TotalRooms    smallint      NULL,
    [Status]      tinyint       NULL
);

DECLARE @Number  int;
DECLARE @Message nvarchar(4000);
DECLARE @Super   int = (SELECT TOP (1) U.[UsersID]
                        FROM   [system].[Users] AS U
                        WHERE  U.[ProfileID] = [system].[SuperProfileID]()
                        AND    U.[Active] = 1
                        AND    U.[Status] = 1
                        ORDER BY U.[UsersID]);

/* ---------- Yetki ---------- */
BEGIN TRY
    EXECUTE [common].[AiSearchHotels] @UserId = -1, @Language = 'EN';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'AiSearchHotels unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[AiSearchOperators] @UserId = -1, @Language = 'EN';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'AiSearchOperators unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message),
        IIF(@Number = 50403, 1, 0));

IF @Super IS NULL
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'Super user for filter tests', N'an active user in profile 11133', N'(none)', 0);
ELSE
BEGIN
    /* ---------- Girdi ---------- */
    BEGIN TRY
        EXECUTE [common].[AiSearchHotels] @UserId = @Super, @Language = 'EN', @Stars = 6;
        SELECT @Number = 0, @Message = N'(no error)';
    END TRY
    BEGIN CATCH
        SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
    END CATCH;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'AiSearchHotels stars 6 -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

    /* ---------- Bölge + yıldız ---------- */
    INSERT INTO #Hotels
    EXECUTE [common].[AiSearchHotels] @UserId = @Super, @Language = 'EN', @Region = N'Side', @Stars = 4, @Top = 50;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Side 4*: rows in Side (sub-region, region or city)', N'0 rows outside',
           CONCAT(COUNT(*), N' rows outside'), IIF(COUNT(*) = 0, 1, 0)
    FROM   #Hotels
    WHERE  CONCAT(SubRegion, N'|', Region, N'|', City) NOT LIKE N'%Side%';

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Side 4*: class 4* or 4*+', N'0 other classes', CONCAT(COUNT(*), N' other classes'),
           IIF(COUNT(*) = 0, 1, 0)
    FROM   #Hotels
    WHERE  ISNULL(ClassCode, '') NOT IN ('4*', '4*+');

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Side 4*: TotalCount >= rows', N'TotalCount >= rows',
           CONCAT(ISNULL(MAX(TotalCount), 0), N' / ', COUNT(*)), IIF(ISNULL(MAX(TotalCount), 0) >= COUNT(*), 1, 0)
    FROM   #Hotels;

    /* ---------- Joker karakter düz metin ---------- */
    TRUNCATE TABLE #Hotels;
    INSERT INTO #Hotels
    EXECUTE [common].[AiSearchHotels] @UserId = @Super, @Language = 'EN', @Name = N'%', @Status = -1;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Name ''%'' is literal', N'only names / codes containing %', CONCAT(COUNT(*), N' rows without %'),
           IIF(COUNT(*) = 0, 1, 0)
    FROM   #Hotels
    WHERE  CHARINDEX(N'%', CONCAT(HotelName, N'|', HotelCode)) = 0;

    /* ---------- Sınır ---------- */
    TRUNCATE TABLE #Hotels;
    INSERT INTO #Hotels
    EXECUTE [common].[AiSearchHotels] @UserId = @Super, @Language = 'EN', @Status = -1, @Top = 500;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'Top 500 -> at most 25 rows', N'<= 25', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) <= 25, 1, 0)
    FROM   #Hotels;
END;

DROP TABLE #Hotels;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T002: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T002: all ', @Total, N' tests passed.');
GO
