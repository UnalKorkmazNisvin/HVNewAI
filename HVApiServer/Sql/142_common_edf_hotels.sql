/* ============================================================================
   HappyVerse - EDF otelleri: [common].[GetEDFHotels], [common].[SaveEDFHotels] (29.12.2026)
   Kaldırılan [tscommon] şemasını okuyan iki eski yordam 29.12.2026'da canlıda elle düzeltildi ([common] ve [contract]
   tablolarına yönlendirildi). Bu script o tanımları depoya alır; gövdeler canlıdakiyle aynıdır, davranış değişmez.
   Önkoşul: [common].[Hotels], [common].[EDFHotels] (tablonun kendisi bu script'lerde tanımlı değildir), 093,
   [system].[ErrorLoger]. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/* @Parameters (JSON): Request = VTOHPLHotels (belirli operatörlere aktarılan sözleşmesi olan oteller) ya da
   EDFHotels (kayıtlı EDF otelleri). Hata olursa sonuç dönmez, hata günlüğe de yazılmaz. */
CREATE OR ALTER PROCEDURE [common].[GetEDFHotels]
  (
    @Parameters  [varchar] (800)
  )
WITH EXECUTE AS CALLER
AS
BEGIN
  SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
  BEGIN TRY
------------
    DECLARE @ParametersID [int] = 0
    DECLARE @Type [int] = 0
    DECLARE @CompanyID [int] = 0
    DECLARE @AirportID [int] = 0
    DECLARE @Code  [varchar] (10) = ''
    DECLARE @Language  [varchar] (3) = 'EN'
    DECLARE @Request  [varchar] (40) = ''
	  IF  ISJSON(@Parameters) <> 1
	  BEGIN
	    SELECT  @Parameters  = '{"Request":"ParametersItem"}'
	  END
	  SELECT 
	         @Request         = ISNULL([Request],    'ParametersItem')
	         FROM OPENJSON(@Parameters, N'$') WITH ([Request] [varchar](80)) 
      IF @Request = 'VTOHPLHotels'  
      BEGIN
        SELECT   DISTINCT
	            CH.[HotelID]
             ,CH.[HotelCode]
			       ,ISNULL((SELECT [name] FROM OPENJSON(CH.[HotelName], N'$.names') WITH ([name] [nvarchar] (80), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [HotelName]
			       ,CH.[GiataCode]
             ,CH.[TruvaID]
             FROM [common].[Hotels] CH
        LEFT OUTER JOIN [contract].[Contracts] CC   ON CC.[HotelID] = CH.[HotelID]
        LEFT OUTER JOIN [contract].[ContractShares] CS ON CS.[ContractID] = CC.[ContractID] AND CS.[Active] = 1
        WHERE    CH.[Active]     = 1
        AND      CH.[Status]       = 1
        AND      CH.[Category]     = 1
        AND      CH.[HotelID]     >= 1
        AND      CC.[Active]     = 1
        AND   ( (CC.[OperatorID]  IN (1127, 1126, 1144, 1125, 1085) AND CC.[IsExporting] = 1 ) OR (CC.[OperatorID] NOT IN (1127, 1126, 1144, 1125, 1085) AND (CS.[OperatorID] IN (1127, 1126, 1144, 1125, 1085) AND CS.[IsExporting] = 1 )))
        ORDER BY [HotelName], [HotelCode], [HotelID]  
      END ELSE IF @Request = 'EDFHotels'  --HPLVTO
      BEGIN
        SELECT   DISTINCT
	           [HotelID],
             [HotelCode],
			       [HotelName],
			       [GiataCode],
             [TruvaID],
             [UserID],
             [UserTerminal],
             [UserDate]
        FROM [common].[EDFHotels] 
        WHERE  [IsActive]     = 1
        ORDER BY [HotelName], [HotelCode], [HotelID]  
    END
    
  END TRY
  BEGIN CATCH
  END CATCH
END
GO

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

PRINT N'142: [common].[GetEDFHotels] ve [common].[SaveEDFHotels] tanımlandı.';
GO
