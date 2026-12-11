/* ============================================================================
   HappyVerse - SQL kabul testi T017: Kokteyl Saatleri ([excursion].[Cocktails], Sql\069)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T017_excursion_cocktails.sql
   Kapsam:
     - [system].[EntityFormID]       : Cocktails = 10210, Cocktails tür 1 = 10323 (Cocktail Hours)
     - [excursion].[CrudCocktails]   : geçersiz Request 400; rehbersiz, otelsiz, tarihsiz 400; JSON olmayan, yalnızca boş
                                       satırlı, aynı dili iki kez içeren, hatalı saat ve hatalı info tarihi 400;
                                       yetkisiz kullanıcı 403; olmayan kayıtta UPDATE 404
     - [excursion].[GetCocktailsList]: yetkisiz kullanıcı 403
     - [system].[GetEntityTypeCounts]: 'Cocktails' toplamı = aktif kayıt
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
SELECT N'EntityFormID(Cocktails, 0)', N'10210',
       CONVERT(nvarchar(20), [system].[EntityFormID]('Cocktails', 0)),
       IIF([system].[EntityFormID]('Cocktails', 0) = 10210, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(Cocktails, 1)', N'10323',
       CONVERT(nvarchar(20), [system].[EntityFormID]('Cocktails', 1)),
       IIF([system].[EntityFormID]('Cocktails', 1) = 10323, 1, 0);

/* ---------- CrudCocktails ---------- */
BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1, @Date = '20260101', @UserId = -1, @UserTerminal = N'T017', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud invalid Request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 0, @HotelID = 1, @Date = '20260101',
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"Lobby","Date":"","Time":"10:30"}]}', @UserId = -1,
        @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE without guide -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 0, @Date = '20260101',
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"Lobby","Date":"","Time":"10:30"}]}', @UserId = -1,
        @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE without hotel -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1,
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"Lobby","Date":"","Time":"10:30"}]}', @UserId = -1,
        @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE without date -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1, @Date = '20260101',
        @Details = N'Lobby 10:30', @UserId = -1, @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE details not JSON -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1, @Date = '20260101',
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"","Date":"","Time":""}]}', @UserId = -1,
        @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE only empty lines -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1, @Date = '20260101',
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"Lobby","Time":"10:30"},{"Code":"de","Point":"Bar","Time":"11:00"}]}',
        @UserId = -1, @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE same language twice -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1, @Date = '20260101',
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"Lobby","Time":"24:61"}]}', @UserId = -1,
        @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1, @Date = '20260101',
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"Lobby","Date":"04.12.2026","Time":"10:30"}]}', @UserId = -1,
        @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE invalid info date -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = 0, @GuideID = 1, @HotelID = 1, @Date = '20260101',
        @Details = N'{"Cocktails":[{"Code":"DE","Point":"Lobby","Date":"2026-01-02","Time":"10:30"}]}', @UserId = -1,
        @UserTerminal = N'T017', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud CREATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [excursion].[CrudCocktails] @CocktailsID = -1, @Status = 0, @UserId = -1, @UserTerminal = N'T017', @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'Crud UPDATE missing record -> 404', N'50404', CONCAT(@Number, N' ', @Message), IIF(@Number = 50404, 1, 0));


BEGIN TRY
    EXECUTE [excursion].[GetCocktailsList] @UserId = -1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetCocktailsList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- Sayılar ---------- */
INSERT @Counts ([Type], [RecordCount])
EXECUTE [system].[GetEntityTypeCounts] @Entity = 'Cocktails', @UserId = 0;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Cocktails) total',
       CONVERT(nvarchar(20), (SELECT COUNT_BIG(*) FROM [excursion].[Cocktails] WHERE [Active] = 1)),
       CONVERT(nvarchar(20), ISNULL(SUM(C.[RecordCount]), -1)),
       IIF(ISNULL(SUM(C.[RecordCount]), -1) = (SELECT COUNT_BIG(*) FROM [excursion].[Cocktails] WHERE [Active] = 1), 1, 0)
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
    SET @Message = CONCAT(N'T017: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T017: all ', @Total, N' tests passed.');
GO
