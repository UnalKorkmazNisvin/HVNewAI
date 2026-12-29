/* ============================================================================
   HappyVerse - [shares].[GetCommonCaptions], [GetCommonItems], [GetHVItems] (29.12.2026)
   Kaldırılan [tscommon] / [tssystem] şemalarını okuyan üç eski yordam 29.12.2026'da canlıda elle düzeltildi ([common],
   [system] ve [contract] tablolarına yönlendirildi). Bu script o tanımları depoya alır; gövdeler canlıdakiyle aynıdır,
   davranış değişmez. Bu depoda çağıran yoktur.
   [GetCommonCaptions] ve [GetHVItems] tanımları 144'tedir.
   Önkoşul: [common], [contract] ve [system] tabloları, [system].[GetLabelSets], [system].[ErrorLoger].
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF SCHEMA_ID(N'shares') IS NULL
    EXECUTE (N'CREATE SCHEMA [shares];');
GO

/* [shares].[GetCommonCaptions]: tanımı 144_legacy_list_error_log.sql dosyasındadır. Aynı nesne iki numaralı script'te tanımlanamaz
   (TestSqlScriptsContract); yordam 144'te değiştiği için tanım oraya taşındı (29.12.2026). */

/* @Request = CommonItems: ortak listelerin numara, TruvaID ve kodları. @Request = ContractItems: otel odalarının
   sözleşme bilgileri. @CommonType, @Date ve @Language kullanılmaz. Hata [core].[ErrorLogs]'a yazılır. */
CREATE OR ALTER PROCEDURE [shares].[GetCommonItems]
  (
    @CommonType  [smallint],
    @Date  [date],
    @Request  [varchar] (40),
    @Language  [varchar] (3)
  )
WITH EXECUTE AS CALLER
AS
BEGIN
  SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
  BEGIN TRY
------------
    DECLARE @tblCHotels AS TABLE
		(
			[ItemType] [smallint],
			[ItemID] [int],
			[TruvaID] [int],
			[ItemCode] [varchar] (120)
		)

    DECLARE @tblHHotels AS TABLE
		(
			[ItemType] [smallint],
			[ItemID] [int],
			[TruvaID] [int],
			[ItemCode] [varchar] (120)
		)
    INSERT INTO @tblHHotels
      SELECT   2030,
               [HotelID], 
               [TruvaID], 
               [HotelCode]
               FROM [common].[Hotels]
      WHERE    [Status]     >= 0
      AND      [Active]    = 1

    DECLARE @tblHVRooms AS TABLE
		(
           [Order] [smallint],
           [BaseCode] [varchar] (12),
           [BaseValues] [varchar] (20),
           [Details] [varchar] (8000),
           [Features] [varchar] (4000),
           [HotelID] [int],
           [RoomID] [int],
           [TruvaID] [int]
		)
      IF @Request = 'CommonItems'
      BEGIN
------------------ Operators
        SELECT   2010 AS [ItemType],
	             [OperatorID] AS [ItemID], 
                 [TruvaID] AS [TruvaID], 
                 [MainOperatorID] AS [MainID], 
                 [OperatorCode] AS [ItemCode], 
                 [GiataCode] AS [AlterCode]
                 FROM [common].[Operators]
        WHERE    [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Hotels
        UNION ALL  
        SELECT   2030,
                 [HotelID], 
                 [TruvaID], 
                 [GroupID], 
                 [HotelCode],
                 [GiataCode]
                 FROM [common].[Hotels]
        WHERE    [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]    IN (SELECT [TruvaID] FROM @tblHHotels)
------------------ Hotel Rooms
        UNION ALL  
        SELECT   2050,
                 [RoomID], 
                 [TruvaID], 
                 [GroupID], 
                 [RoomCode],
                 [AlterCode]
                 FROM [common].[Rooms]
        WHERE    [Status]     >= 0
        AND      [Active]    = 1
        AND      [TruvaID]    >= 0
        AND      [HotelID]    IN (SELECT [ItemID] FROM @tblHHotels)
------------------ Contracts
/*
        UNION ALL  
        SELECT DISTINCT
	             2100, 
                 [ContractID],
                 [OperatorID],
                 [HotelID],
			     ''
                 FROM [HAPPYCONTRACTS].[tscontract].[Contracts]
        WHERE    [Status]      = 1
        AND      [Active]    = 1
        AND      [HotelID]    >= 1
        AND      [OperatorID] >= 1
        AND      [SeasonID]   >= 1
	    AND      [DateTo]     >= @Date
*/
------------------ SubRegions
        UNION ALL  
        SELECT   1115,
                 [GeographicID], 
                 [TruvaID], 
                 [UpperID], 
                 [GeographicCode],
                 [AlterCode]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1115
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Regions
        UNION ALL  
        SELECT   1114,
                 [GeographicID], 
                 [TruvaID], 
                 [UpperID], 
                 [GeographicCode],
                 [AlterCode]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1114
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Cities
        UNION ALL  
        SELECT   1113,
                 [GeographicID], 
                 [TruvaID], 
                 [UpperID], 
                 [GeographicCode],
                 [AlterCode]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1113
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Countries
        UNION ALL  
        SELECT   1112,
                 [GeographicID], 
                 [TruvaID], 
                 [UpperID], 
                 [GeographicCode],
                 [AlterCode]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1112
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Languages
        UNION ALL  
        SELECT   1118,
                 [GeographicID], 
                 [TruvaID], 
                 [UpperID], 
                 [GeographicCode],
                 [AlterCode]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1118
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Markets
        UNION ALL  
        SELECT   1123,
                 [GeographicID], 
                 [TruvaID], 
                 [UpperID], 
                 [GeographicCode],
                 [AlterCode]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1123
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Seasons
        UNION ALL  
        SELECT   1197,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1197
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Boards
        UNION ALL  
        SELECT   1151,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1151
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Room Main Types
        UNION ALL  
        SELECT   1152,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1152
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Markets
        UNION ALL  
        SELECT   1153,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1153
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Service Types
        UNION ALL  
        SELECT   1156,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1156
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Hotel Classes
        UNION ALL  
        SELECT   1171,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1171
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Hotel Categories
        UNION ALL  
        SELECT   1172,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1172
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Room Categories
        UNION ALL  
        SELECT   1176,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1176
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Room Views
        UNION ALL  
        SELECT   1177,
                 [CommonID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CommonCode],
                 [AlterCode]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1177
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Currencies
        UNION ALL  
        SELECT   1132,
                 [FinancialID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [FinancialCode],
                 [AlterCode]
                 FROM [system].[Financials]
        WHERE    [FinancialType] = 1132
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
------------------ Captions
        UNION ALL  
        SELECT   1003,
                 [CaptionID], 
                 [TruvaID], 
                 [ReferenceID], 
                 [CaptionCode],
                 [GroupCode]
                 FROM [system].[Captions]
        WHERE    [CaptionType] = 1003
        AND    ( [Group]      IN (1105, 2100, 2150) OR ([TruvaID] IN (1001120, 1001121)))
        AND      [Status]   >= 0
        AND      [Active]  = 1
        AND      [TruvaID]  >= 0
    END ELSE IF @Request = 'ContractItems'
	BEGIN
      SELECT DISTINCT
               [Order],
--               [AlterCode],
--               [HotelCode],
               [BaseCode],
               [BaseValues],
               [Details],
               [Features],
               [HotelID],
               [RoomID],
               [TruvaID]
               FROM [common].[Rooms]
      WHERE    [Status]    = 1
      AND      [Active]  = 1
      AND      [Order]    <= 99
      AND      [HotelID]    IN (SELECT [ItemID] FROM @tblHHotels)
    END
  END TRY
  BEGIN CATCH
    EXECUTE [system].[ErrorLoger]
  END CATCH
END
GO

/* [shares].[GetHVItems]: tanımı 144_legacy_list_error_log.sql dosyasındadır. Aynı nesne iki numaralı script'te tanımlanamaz
   (TestSqlScriptsContract); yordam 144'te değiştiği için tanım oraya taşındı (29.12.2026). */

PRINT N'143: [shares].[GetCommonItems] tanımlandı.';
GO
