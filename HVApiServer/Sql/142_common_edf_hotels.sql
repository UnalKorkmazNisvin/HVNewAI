/* ============================================================================
   HappyVerse - EDF otelleri: [common].[GetEDFHotels], [common].[SaveEDFHotels] (29.12.2026)
   Kaldırılan [tscommon] şemasını okuyan iki eski yordam 29.12.2026'da canlıda elle düzeltildi ([common] ve [contract]
   tablolarına yönlendirildi). Bu script o tanımları depoya alır; gövdeler canlıdakiyle aynıdır, davranış değişmez.
   [GetEDFHotels] tanımı 144'tedir.
   Önkoşul: [common].[Hotels], [common].[EDFHotels] (tablonun kendisi bu script'lerde tanımlı değildir), 093,
   [system].[ErrorLoger]. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/* [common].[GetEDFHotels]: tanımı 144_legacy_list_error_log.sql dosyasındadır. Aynı nesne iki numaralı script'te tanımlanamaz
   (TestSqlScriptsContract); yordam 144'te değiştiği için tanım oraya taşındı (29.12.2026). */

/* @Parameters (JSON): Request = SaveEDFHotels, Hotels = TruvaID dizisi, UserID, UserTerminal. Kayıtlı olmayan oteller
   [common].[EDFHotels]'e eklenir. Sonuç: ItemID (son TruvaID), RequestResult (1); hatada ikisi de -1. */
CREATE OR ALTER PROCEDURE [common].[SaveEDFHotels] 
  (
    @Parameters [nvarchar] (max)
  )
WITH EXECUTE AS CALLER
AS
BEGIN
  SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
  BEGIN TRY
    BEGIN TRAN
    DECLARE @ItemID [int] = 0
    DECLARE @Result [tinyint] = 1
    DECLARE @UserID [int] = 0
    DECLARE @Type [int] = 0
    DECLARE @CompanyID [int] = 0
    DECLARE @AirportID [int] = 0
    DECLARE @Code  [varchar] (10) = ''
    DECLARE @UserTerminal  [varchar] (50) = 'EN'
    DECLARE @Request  [varchar] (40) = 'ParametersItem'

    DECLARE @HotelsMin [int] = 0
    DECLARE @HotelsMax [int] = 0
    DECLARE @CurrentTruvaID [int] = 0

    DECLARE @tblHotels AS TABLE
    (
      [Recs] [int] IDENTITY(1,1),
      [TruvaID] [int]
    )
	  IF  ISJSON(@Parameters) <> 1
	  BEGIN
	    SELECT  @Parameters  = '{"Hotels":[],"UserID":0,"UserTerminal":"","Request":"SaveEDFHotels"}'
	  END

    IF EXISTS (SELECT 1 FROM OPENJSON(@Parameters, '$.Hotels'))
    BEGIN
      INSERT INTO @tblHotels (TruvaID)
      SELECT ISNULL(OJ.value, '') AS ItemID
      FROM OPENJSON(@Parameters, '$.Hotels') AS OJ;
    END

	SELECT 
	       @UserID          = ISNULL([UserID],  0),
         @UserTerminal    = ISNULL([UserTerminal],    'HVADMIN'),
	       @Request         = ISNULL([Request],    'ParametersItem')
	       FROM OPENJSON(@Parameters, N'$') WITH ([UserID] [int], [UserTerminal] [varchar](50), [Request] [varchar](80)) 
    IF @Request = 'SaveEDFHotels'
    BEGIN
      SELECT @HotelsMin = MIN([Recs]) FROM @tblHotels
      SELECT @HotelsMax = MAX([Recs]) FROM @tblHotels

      WHILE @HotelsMin <= @HotelsMax
      BEGIN
        SELECT 
              @CurrentTruvaID = [TruvaID]
              FROM @tblHotels
        WHERE [Recs] = @HotelsMin        

        IF @CurrentTruvaID <> 0 
          BEGIN
            IF NOT EXISTS
            (
              SELECT [TruvaID] FROM [common].[EDFHotels] WHERE [TruvaID] = @CurrentTruvaID
            )
            BEGIN
              INSERT INTO [common].[EDFHotels]
              (
                  [HotelID],
                  [HotelCode],
                  [GiataCode],
                  [HotelName],
                  [TruvaID],
                  [Category],
                  [Level],
                  [Status],
                  [IsActive],
                  [UserID],
                  [UserTerminal],
                  [UserDate]
              )
              SELECT DISTINCT
                  [HotelID],
                  [HotelCode],
                  [GiataCode],
                  ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (240), [code] [varchar] (3)) WHERE [code] = 'EN'), '') AS [HotelName],
                  [TruvaID],
                  1,                -- Category
                  1,                -- Level
                  1,                -- Status
                  1,                -- IsActive
                  @UserID,            -- UserID
                  @UserTerminal,        -- UserTerminal
                  GETDATE()         -- UserDate
              FROM [common].[Hotels]
              WHERE [TruvaID] = @CurrentTruvaID
                AND [Active] = 1
                AND [Status]   = 1
            END
          END 
          SELECT @HotelsMin = @HotelsMin + 1
        END
      SELECT @ItemID = @CurrentTruvaID
    END
    IF (@@TRANCOUNT > 0) COMMIT TRANSACTION
    SELECT @ItemID AS ItemID, @Result AS RequestResult
  END TRY
  BEGIN CATCH
    IF @@TRANCOUNT > 0
    BEGIN
      ROLLBACK TRANSACTION
    END
    EXECUTE [system].[ErrorLoger]
    SELECT -1 AS ItemID, -1 AS RequestResult
  END CATCH
END
GO

PRINT N'142: [common].[SaveEDFHotels] tanımlandı.';
GO
