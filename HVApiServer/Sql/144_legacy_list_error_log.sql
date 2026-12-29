/* ============================================================================
   HappyVerse - Eski liste yordamları hatayı gizlemez: [common].[GetEDFHotels], [shares].[GetCommonCaptions],
   [shares].[GetHVItems] (29.12.2026)
   - Boş CATCH blokları hatayı [system].[ErrorLoger] ile [core].[ErrorLogs]'a yazar. Çağırana dönen sonuç değişmez:
     hata olursa yine boş ya da eksik sonuç döner.
   - [GetHVItems]: etiket ipucu 220 yerine 400 karakter ([GetLabelSets]'in döndürdüğü uzunluk). Daha uzun bir ipucu
     bütün sonucu boşaltırdı.
   Tanımlar 142 ve 143'ten buraya taşındı. Canlıda uygulama (142 ve 143 yeniden çalışmaz, yalnızca checksum'ları
   yazılır): RunSql.ps1 -Reapply 144_legacy_list_error_log.sql -Accept 142_common_edf_hotels.sql,143_shares_common_items.sql
   Önkoşul: 142, 143, [system].[GetLabelSets], [system].[ErrorLoger]. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/* @Parameters (JSON): Request = VTOHPLHotels (belirli operatörlere aktarılan sözleşmesi olan oteller) ya da
   EDFHotels (kayıtlı EDF otelleri). Hata olursa sonuç dönmez;
   nedeni [core].[ErrorLogs]'a yazılır. */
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
    EXECUTE [system].[ErrorLoger]
  END CATCH
END
GO

/* @Request = CommonCaptions: ortak listeler (operatör, otel, oda, coğrafya, sezon, pansiyon, para birimi, etiket ...)
   İngilizce ve @Language adlarıyla. @Request = HotelRoom: tek oda; oda numarası @CommonType'ta gelir.
   Hata olursa sonuç eksik kalır; nedeni [core].[ErrorLogs]'a yazılır. */
CREATE OR ALTER PROCEDURE [shares].[GetCommonCaptions]
  (
    @CommonType  [int],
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
    DECLARE @tblHHotels AS TABLE
		(
			[ItemType] [smallint],
			[ItemID] [int],
			[TruvaID] [int],
			[ItemCode] [varchar] (120)
		)
    INSERT INTO @tblHHotels
      SELECT   2030,
               CH.[HotelID], 
               CH.[TruvaID], 
               CH.[HotelCode]
               FROM [common].[Hotels] CH
      LEFT OUTER JOIN [contract].[Contracts] CC ON CC.[HotelID] = CH.[HotelID]
      WHERE    CH.[Status]    = 1
      AND      CH.[Active]    = 1
--      AND      CC.[]    = 1
      AND      CC.[Active]    = 1

      IF @Request = 'CommonCaptions'
      BEGIN
------------------ Operators
        SELECT   
                 2010 AS [ItemType]
                ,[OperatorID] AS [ItemID]
                ,[OperatorCode] AS [ItemCode]
                ,[AlterCode] AS [AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([OperatorName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [ItemName]
                ,ISNULL((SELECT [name] FROM OPENJSON([OperatorName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [ItemUser]
                ,[CountryID] AS [UpperID]
                ,[TruvaID] AS [TruvaID]
--                ,[CategoryID] AS [CategoryID]
--                ,[Category] AS [Category]
                ,[IconID] AS [IconID]
                 FROM [common].[Operators]
        WHERE    [Status]     >= 1
        AND      [Active]    = 1
        AND      [TruvaID]    >= 0
------------------ Hotels
        UNION ALL  
        SELECT   
                 2030
                ,[HotelID]
                ,[HotelCode] 
                ,[GiataCode] 
	            ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [HotelName]
                ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [HotelUser]
                ,[SubRegionID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [common].[Hotels]
        WHERE    [Status]     >= 0
        AND      [Active]    = 1
		AND		 [Category]    = 1
        AND      [TruvaID]    IN (SELECT [TruvaID] FROM @tblHHotels)
------------------ Hotel Groups
        UNION ALL  
        SELECT   
                 2031
                ,[HotelID]
                ,[HotelCode] 
                ,[GiataCode] 
	            ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [HotelName]
                ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [HotelUser]
                ,[SubRegionID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [common].[Hotels]
        WHERE    [Status]     >= 0
        AND      [Active]    = 1
        AND      [Category]    = 2

------------------ Hotel Rooms
        UNION ALL  
        SELECT   
                 2050
                ,[RoomID]
                ,[RoomCode]
                ,[AlterCode] 
	            ,ISNULL((SELECT [name] FROM OPENJSON([RoomName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [RoomName]
                ,ISNULL((SELECT [name] FROM OPENJSON([RoomName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [RoomUser]
                ,[HotelID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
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
        SELECT   
		         1115
                ,[GeographicID]
                ,[GeographicCode]
                ,[IsoAlpha3Code]
	            ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName]
                ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser]
                ,[UpperID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1115
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Regions
        UNION ALL  
        SELECT   
		         1114
                ,[GeographicID]
                ,[GeographicCode]
                ,[IsoAlpha3Code]
	            ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName]
                ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser]
                ,[UpperID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1114
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Branches
        UNION ALL  
        SELECT  
                 1122
                ,[GeographicID]
                ,[GeographicCode]
                ,[IsoAlpha3Code]
                ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName]
                ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser]
                ,[UpperID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1122
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Operational Countries
        UNION ALL  
        SELECT   
		         1112
                ,[GeographicID]
                ,[GeographicCode]
                ,[IsoAlpha3Code]
	            ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName]
                ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser]
                ,[UpperID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1112
        AND      [Level]          = 1
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Operational Languages
        UNION ALL  
        SELECT   
		         1118
                ,[GeographicID]
                ,[GeographicCode]
                ,[IsoAlpha2Code]
	            ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName]
                ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser]
                ,[UpperID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] = 1118
        AND      [Level]          = 1
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Markets
        UNION ALL  
        SELECT  DISTINCT
		           1123,
                   GG.[GeographicID],
                   GG.[GeographicCode],
                   GG.[IsoAlpha2Code],
	               ISNULL((SELECT [name] FROM OPENJSON(GG.[GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName],
                   ISNULL((SELECT [name] FROM OPENJSON(GG.[GeographicName], N'$.names') WITH ([name] [nvarchar] (240), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser],
                   GG.[UpperID] AS [UpperID],
                   GG.[TruvaID],
                   GG.[IconID]
                   FROM [system].[Geographics] AS GG
        WHERE      GG.[GeographicType] = 1123
        AND        GG.[Active]       = 1
        AND        GG.[Status]         = 1
        UNION ALL
        SELECT  DISTINCT
		           1123,
                   CC.[GeographicID],
                   CC.[GeographicCode],
                   CC.[IsoAlpha2Code],
	               ISNULL((SELECT [name] FROM OPENJSON(CC.[GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName],
                   ISNULL((SELECT [name] FROM OPENJSON(CC.[GeographicName], N'$.names') WITH ([name] [nvarchar] (240), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser],
                   CC.[UpperID] AS [UpperID],
                   CC.[TruvaID],
                   CC.[IconID]
                   FROM [system].[Geographics] AS GG
        LEFT OUTER JOIN [system].[Geographics] AS CC ON  CC.[GeographicType] = 1112
                                                                    AND CC.[GeographicID]   IN (SELECT GC.[GeographicID] FROM [system].[Geographics] AS GC WHERE GC.[GeographicCode] IN 
	                               (SELECT value FROM OPENJSON ((SELECT [Details] FROM [system].[Geographics] WHERE GG.[GeographicType] = 1123 AND [GeographicID] = GG.[GeographicID] AND [Active] = 1), N'$') ))
        WHERE    GG.[GeographicType] = 1123
        AND      GG.[Active]       = 1
        AND      GG.[Status]         = 1
        AND      CC.[Active]       = 1
        AND      CC.[Status]         = 1
------------------ Seasons
        UNION ALL  
        SELECT
		         1197
                ,[CommonID]
                ,[CommonCode]
                ,[AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CommonName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CommonUser]
                ,[ReferenceID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Commons]
        WHERE    [CommonType] = 1197
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Boards
        UNION ALL  
        SELECT
		         1151
                ,[CommonID]
                ,[CommonCode]
                ,[AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CommonName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CommonUser]
                ,[ReferenceID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Commons]
        WHERE    [CommonType]  = 1151
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Hotel Operational Groups
        UNION ALL  
        SELECT
		         1153
                ,[CommonID]
                ,[CommonCode]
                ,[AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CommonName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CommonUser]
                ,[ReferenceID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Commons]
        WHERE    [CommonType]  = 1153
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Service Types
        UNION ALL  
        SELECT
		         1156
                ,[CommonID]
                ,[CommonCode]
                ,[AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CommonName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CommonUser]
                ,[ReferenceID] AS [UpperID]
                ,[TruvaID]
                ,[IconID] AS [IconID]
                 FROM [system].[Commons]
        WHERE    [CommonType]  = 1156
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Room Views
        UNION ALL  
        SELECT
		         1177
                ,[CommonID]
                ,[CommonCode]
                ,[AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CommonName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CommonUser]
                ,[ReferenceID] AS [UpperID]
                ,[TruvaID]
                ,[IconID]
                 FROM [system].[Commons]
        WHERE    [CommonType]  = 1177
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Operational Currencies
        UNION ALL  
        SELECT
		         1132
                ,[FinancialID]
                ,[FinancialCode]
                ,[AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([FinancialName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [FinancialName]
                ,ISNULL((SELECT [name] FROM OPENJSON([FinancialName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [FinancialUser]
                ,[ReferenceID] AS [UpperID]
                ,[TruvaID]
                ,[IconID]
                 FROM [system].[Financials]
        WHERE    [FinancialType] = 1132
        AND      [Level]         = 1
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
------------------ Captions
        UNION ALL  
        SELECT   1003
                ,[CaptionID]
                ,[CaptionCode]
                ,[CaptionCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CaptionName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CaptionName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CaptionName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CaptionUser]
                ,[ReferenceID] AS [UpperID]
                ,[TruvaID] 
                ,[IconID]
                 FROM [system].[Captions]
        WHERE    [CaptionType] = 1003
        AND    (([Group]      IN (1000, 1105, 2100, 2150)) OR ([TruvaID] IN (1001120, 1001121)))
        AND      [Status]    >= 0
        AND      [Active]   = 1
        AND      [TruvaID]   >= 0
    END ELSE IF @Request = 'HotelRoom'
    BEGIN
      SELECT DISTINCT
                 2050 AS [ItemType]
                ,CR.[RoomID] AS [ItemID]
                ,CR.[RoomCode] AS [ItemCode]
                ,CR.[AlterCode] AS [AlterCode] 
                ,ISNULL((SELECT [name] FROM OPENJSON(CR.[RoomName],   N'$.names') WITH ([name] [nvarchar] (160), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [ItemName]
                ,ISNULL((SELECT [name] FROM OPENJSON(RV.[CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [ItemUser]
                ,CR.[HotelID] AS [UpperID]
                ,CR.[TruvaID]
                ,CR.[IconID]
                 FROM [common].[Rooms] CR
      LEFT OUTER JOIN [system].[Commons] RV ON RV.CommonType = 1177 AND (RV.[TruvaID] = CR.[ViewID] OR RV.[CommonID] = CR.[ViewID]) AND RV.[Active]    = 1
      WHERE    CR.[Status]     >= 0
      AND      CR.[Active]    = 1
      AND      CR.[RoomID]      = @CommonType
    END
  END TRY
  BEGIN CATCH
    EXECUTE [system].[ErrorLoger]
  END CATCH
END
GO

/* @Parameters (JSON): UserID, Terminal, Language, Request = CachedItems. Önbelleğe alınan bütün ortak listeler ve
   etiket kümeleri tek tabloda döner. Hata olursa sonuç dönmez; nedeni [core].[ErrorLogs]'a yazılır. */
CREATE OR ALTER PROCEDURE [shares].[GetHVItems]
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
    DECLARE @UserID [int] = 0
    DECLARE @Terminal  [nvarchar] (60) = ''
    DECLARE @Language  [varchar] (3) = 'EN'
    DECLARE @Request  [varchar] (40) = 'CachedItems'
	IF  ISJSON(@Parameters) <> 1
	BEGIN
	  SELECT  @Parameters  = '{"UserID":0,"Terminal":"","Language":"","Request":"CachedItems"}'
	END
	SELECT 
	       @UserID       = ISNULL([UserID],     0),
	       @Terminal     = ISNULL([Terminal],   'HVSERVER'),
	       @Language     = ISNULL([Language],   'EN'),
	       @Request      = ISNULL([Request],    'CachedItems')
	       FROM OPENJSON(@Parameters, N'$') WITH ([UserID] [int], [Terminal] [varchar](80), [Language] [char](3), [Request] [varchar](80)) 
    --SELECT @Request 
    DECLARE @tblHVItems AS TABLE
		(
                [ItemType] [smallint],
                [ItemGroup] [int],
                [ItemLines] [int],
                [ItemOrder] [int],
                [ItemID] [int],
                [ItemCode] [varchar] (120),
                [AlterCode] [varchar] (120),
	            [ItemName] [nvarchar] (220),
                [ItemUser] [nvarchar] (220),
                [UpperID] [int],
                [DateFrom] [date],
                [DateTo] [date],
                [TruvaID] [int],
                [CategoryID] [int],
                [Category] [smallint],
                [Level] [smallint],
                [Status] [smallint],
                [IsSpecial] [smallint],
                [IconID] [int],
                [GroupLine] [int],
                [GroupName] [nvarchar] (220)
		)
    DECLARE @LabelSets AS TABLE
		(
                [ItemID] [int],
	            [ItemName] [nvarchar] (220),
                [ItemUser] [nvarchar] (220),
                [ItemHint] [nvarchar] (400),
                [ItemCode] [varchar] (20),
                [ItemGroup] [int],
                [ItemLines] [int],
                [ItemOrder] [int],
                [TruvaID] [int],
                [Category] [smallint],
                [Level] [smallint],
                [Status] [smallint],
                [IconID] [int],
                [GroupLine] [smallint],
                [GroupName] [nvarchar] (220)
		)
      IF @Request = 'CachedItems'
      BEGIN
        INSERT INTO @LabelSets EXEC [system].[GetLabelSets] '', @Language
        INSERT INTO @tblHVItems
------------------ Operators
        SELECT   
                 2010 AS [ItemType]
                ,0 AS [ItemGroup]
                ,0 AS [ItemLines]
                ,[Order] AS [ItemOrder]
                ,[OperatorID] AS [ItemID]
                ,[OperatorCode] AS [ItemCode]
                ,[AlterCode] AS [AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([OperatorName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [ItemName]
                ,ISNULL((SELECT [name] FROM OPENJSON([OperatorName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [ItemUser]
                ,[CountryID] AS [UpperID]
                ,[DateFrom]
                ,[DateTo]
                ,[TruvaID] AS [TruvaID]
                ,[CategoryID] AS [CategoryID]
                ,[Category] AS [Category]
                ,[Level] AS [Level]
                ,[Status] AS [Status]
                ,[IsSpecial] AS [IsSpecial]
                ,[IconID] AS [IconID]
                ,2010 AS [GroupLine]
                ,'Operators' AS [GroupName]
                 FROM [common].[Operators]
        WHERE    [Status]      = 1
        AND      [Active]    = 1
------------------ Companies
        UNION ALL  
        SELECT   
                 2010 + [Category] AS [ItemType]
                ,0 AS [ItemGroup]
                ,0 AS [ItemLines]
                ,0 AS [ItemOrder]
                ,[CompanyID]
                ,[CompanyCode]
                ,[GroupCode]
                ,[CompanyName]
                ,[OfficialName]
                ,[MainID]
                ,[OpenedDate]
                ,[ClosedDate]
                ,[TruvaID]
                ,[CategoryID] AS [CategoryID]
                ,[Category]
                ,[Level]
                ,[Status]
                ,[IsSpecial] AS [IsSpecial]
                ,[IconID]
                ,2010 + [Category] AS [GroupLine]
                ,CASE [Category] WHEN 5 THEN 'TransferCompanies' 
                                 WHEN 6 THEN 'FlightCompanies' 
                                 WHEN 7 THEN 'ExcursionCompanies'
                                 ELSE 'Companies'
                 END AS [GroupName]
                 FROM [common].[Company]
        WHERE    [CompanyID]  >= 1
        AND      [Category]   >= 1
        AND      [Status]      = 1
        AND      [Active]    = 1
------------------ Accounting Companies
        UNION ALL  
        SELECT   
                 2019 AS [ItemType]
                ,0 AS [ItemGroup]
                ,0 AS [ItemLines]
                ,0 AS [ItemOrder]
                ,[CompanyID]
                ,[CompanyCode]
                ,[GroupCode]
                ,[CompanyName]
                ,[OfficialName]
                ,[MainID]
                ,[DateFrom]
                ,[DateTo]
                ,[TruvaID]
                ,0 AS [CategoryID]
                ,[Category]
                ,[Level]
                ,[Status]
                ,[IsSpecial] AS [IsSpecial]
                ,[IconID]
                ,2010 + [Category] AS [GroupLine]
                ,'AccountingCompanies' AS [GroupName]
               FROM [common].[Compania]
      WHERE  [CompanyID]  >= 1
      AND    [Status]     >= 0
      AND    [Active]    = 1
------------------ Hotels
        UNION ALL  
        SELECT   
                 2030
                ,0 AS [ItemGroup]
                ,0 AS [ItemLines]
                ,[Order] AS [ItemOrder]
                ,[HotelID]
                ,[HotelCode] 
                ,[GiataCode] 
	            ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [HotelName]
                ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [HotelUser]
                ,[SubRegionID] AS [UpperID]
                ,[DateFrom]
                ,[DateTo]
                ,[TruvaID]
                ,[CategoryID] AS [CategoryID]
                ,[Category] AS [Category]
                ,[Level] AS [Level]
                ,[Status] AS [Status]
                ,[IsSpecial] AS [IsSpecial]
                ,[IconID] AS [IconID]
                ,2030 AS [GroupLine]
                ,'Hotels' AS [GroupName]
                 FROM [common].[Hotels]
        WHERE    [Status]      = 1
        AND      [Active]    = 1
		AND		 [Category]    = 1
------------------ Hotel Groups
        UNION ALL  
        SELECT   
                 2031
                ,0 AS [ItemGroup]
                ,0 AS [ItemLines]
                ,[Order] AS [ItemOrder]
                ,[HotelID]
                ,[HotelCode] 
                ,[GiataCode] 
	            ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [HotelName]
                ,ISNULL((SELECT [name] FROM OPENJSON([HotelName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [HotelUser]
                ,[SubRegionID] AS [UpperID]
                ,[DateFrom]
                ,[DateTo]
                ,[TruvaID]
                ,[CategoryID] AS [CategoryID]
                ,[Category] AS [Category]
                ,[Level] AS [Level]
                ,[Status] AS [Status]
                ,[IsSpecial] AS [IsSpecial]
                ,[IconID] AS [IconID]
                ,2031 AS [GroupLine]
                ,'GroupHotels' AS [GroupName]
                 FROM [common].[Hotels]
        WHERE    [Status]     >= 1
        AND      [Active]    = 1
        AND      [Category]    = 2

------------------ Hotel Rooms
        UNION ALL  
        SELECT   
                 2050
                ,0 AS [ItemGroup]
                ,0 AS [ItemLines]
                ,[Order] AS [ItemOrder]
                ,[RoomID]
                ,[RoomCode]
                ,[AlterCode] 
	            ,ISNULL((SELECT [name] FROM OPENJSON([RoomName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [RoomName]
                ,ISNULL((SELECT [name] FROM OPENJSON([RoomName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [RoomUser]
                ,[HotelID] AS [UpperID]
                ,'2024-01-01' AS [DateFrom]
                ,'2024-01-01' AS [DateTo]
                ,[TruvaID]
                ,[CategoryID] AS [CategoryID]
                ,[Category] AS [Category]
                ,[Level] AS [Level]
                ,[Status] AS [Status]
                ,[IsSpecial] AS [IsSpecial]
                ,[IconID] AS [IconID]
                ,2050 AS [GroupLine]
                ,'Rooms' AS [GroupName]
                 FROM [common].[Rooms]
        WHERE    [Status]      = 1
        AND      [Active]    = 1
        AND      [RoomID]     <= 1
------------------ Geographics
        UNION ALL  
        SELECT   
		         [GeographicType]
                ,0 AS [ItemGroup]
                ,0 AS [ItemLines]
                ,0 AS [ItemOrder]
                ,[GeographicID]
                ,[GeographicCode]
                ,[IsoAlpha3Code]
	            ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName]
                ,ISNULL((SELECT [name] FROM OPENJSON([GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser]
                ,[UpperID] AS [UpperID]
                ,'2024-01-01' AS [DateFrom]
                ,'2024-01-01' AS [DateTo]
                ,[TruvaID]
                ,0 AS [CategoryID]
                ,[Category] AS [Category]
                ,[Level] AS [Level]
                ,[Status] AS [Status]
                ,CAST([IsSpecial] AS tinyint) AS [IsSpecial]
                ,[IconID] AS [IconID]
                ,[GeographicType] AS [GroupLine]
                ,'Geographics' AS [GroupName]
                 FROM [system].[Geographics]
        WHERE    [GeographicType] >= 1110
        AND      [Status]          = 1
        AND      [Active]        = 1
        UNION ALL
        SELECT  DISTINCT
		           1123,
                   0 AS [ItemGroup],
                   0 AS [ItemLines],
                   0 AS [ItemOrder],
                   CC.[GeographicID],
                   CC.[GeographicCode],
                   CC.[IsoAlpha2Code],
	               ISNULL((SELECT [name] FROM OPENJSON(CC.[GeographicName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [GeographicName],
                   ISNULL((SELECT [name] FROM OPENJSON(CC.[GeographicName], N'$.names') WITH ([name] [nvarchar] (240), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [GeographicUser],
                   CC.[UpperID] AS [UpperID],
                   '2024-01-01' AS [DateFrom],
                   '2024-01-01' AS [DateTo],
                   CC.[TruvaID],
                   0 AS [CategoryID],
                   CC.[Category] AS [Category],
                   CC.[Level] AS [Level],
                   CC.[Status] AS [Status],
                   CAST(CC.[IsSpecial] AS tinyint) AS [IsSpecial],
                   CC.[IconID],
                   1123 AS [GroupLine],
                   'Geographics' AS [GroupName]
                   FROM [system].[Geographics] AS GG
        LEFT OUTER JOIN [system].[Geographics] AS CC ON  CC.[GeographicType] = 1112
                                                                    AND CC.[GeographicID]   IN (SELECT GC.[GeographicID] FROM [system].[Geographics] AS GC WHERE GC.[GeographicCode] IN 
	                               (SELECT value FROM OPENJSON ((SELECT [Details] FROM [system].[Geographics] WHERE GG.[GeographicType] = 1123 AND [GeographicID] = GG.[GeographicID] AND [Active] = 1), N'$') ))
        WHERE    GG.[GeographicType] = 1123
        AND      GG.[Active]       = 1
        AND      GG.[Status]         = 1
        AND      CC.[Active]       = 1
        AND      CC.[Status]         = 1
------------------ Commons
        UNION ALL  
        SELECT
		         [CommonType]
                ,[Group] AS [ItemGroup]
                ,[Lines] AS [ItemLines]
                ,[Order] AS [ItemOrder]
                ,[CommonID]
                ,[CommonCode]
                ,[AlterCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CommonName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CommonName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CommonUser]
                ,[ReferenceID] AS [UpperID]
                ,[DateFrom]
                ,[DateTo]
                ,[TruvaID]
                ,0 AS [CategoryID]
                ,[Category] AS [Category]
                ,[Level] AS [Level]
                ,[Status] AS [Status]
                ,[IsSpecial] AS [IsSpecial]
                ,[IconID] AS [IconID]
                ,[CommonType] AS [GroupLine]
                ,'Commons' AS [GroupName]
                 FROM [system].[Commons]
        WHERE    [CommonType] >= 1150
        AND      [Status]     >= 1
        AND      [Active]    = 1
------------------ System
        UNION ALL  
        SELECT DISTINCT
                  1001 AS [Type]
                 ,[Group]
                 ,[Lines]
                 ,[Order]
                 ,[SystemID]
                 ,[Code]
                 ,[Code]
                 ,ISNULL((SELECT [name] FROM OPENJSON([Name], N'$.names') WITH ([name] [nvarchar] (240), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [NameEn]
                 ,ISNULL((SELECT [name] FROM OPENJSON([Name], N'$.names') WITH ([name] [nvarchar] (240), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [NameUs]
                 ,[Product] AS [UpperID]
                ,'2024-01-01' AS [DateFrom]
                ,'2024-01-01' AS [DateTo]
                 ,[TruvaID]
                 ,[Module] AS [CategoryID]
                 ,0 AS [Category]
                 ,[Level]
                 ,[Status]
                 ,[IsSpecial]
                 ,[IconID]
                 ,[Type] AS [GroupLine]
                 ,'Systems' AS [GroupName]
                 FROM [system].[System]
        WHERE    [Type]        >= 1001
        AND      [SystemID]    >= 1
        AND    ( [Status]       = 1 )
        AND      [Active]     = 1
--        ORDER BY [Type], [Group], [Lines], [Order], [SystemID]
------------------ Captions
        UNION ALL  
        SELECT   [CaptionType]
                ,[Group] AS [ItemGroup]
                ,[Lines] AS [ItemLines]
                ,[Order] AS [ItemOrder]
                ,[CaptionID]
                ,[CaptionCode]
                ,[CaptionCode]
	            ,ISNULL((SELECT [name] FROM OPENJSON([CaptionName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CaptionName]
                ,ISNULL((SELECT [name] FROM OPENJSON([CaptionName], N'$.names') WITH ([name] [nvarchar] (120), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CaptionUser]
                ,[ReferenceID] AS [UpperID]
                ,'2024-01-01' AS [DateFrom]
                ,'2024-01-01' AS [DateTo]
                ,[TruvaID] 
                ,0 AS [CategoryID]
                ,[Category] AS [Category]
                ,[Level] AS [Level]
                ,[Status] AS [Status]
                ,CAST([IsSpecial] AS tinyint) AS [IsSpecial]
                ,[IconID]
                ,[CaptionType] AS [GroupLine]
                ,'Captions' AS [GroupName]
                 FROM [system].[Captions]
        WHERE    [CaptionType] >= 1003
        AND      [Status]       = 1
        AND      [Active]     = 1
        AND      [Group]       >= 1000 

        UNION ALL  
        SELECT
                1002 AS [ItemType],
                [ItemGroup],
                [ItemLines],
                [ItemOrder],
                [ItemID],
                [ItemCode],
                [ItemCode],
	            [ItemName],
                [ItemUser],
                0 as [UpperID],
                '2024-01-01' AS [DateFrom],
                '2024-01-01' AS [DateTo],
                [TruvaID],
                0 AS [CategoryID],
                [Category],
                [Level],
                [Status],
                0 AS [IsSpecial],
                [IconID],
                [GroupLine],
                [GroupName]
                FROM @LabelSets

      SELECT * FROM @tblHVItems
      ORDER BY [ItemType], [GroupLine], [ItemGroup], [ItemLines], [ItemOrder], [ItemCode], [ItemName]
    END
  END TRY
  BEGIN CATCH
    EXECUTE [system].[ErrorLoger]
  END CATCH
END
GO

PRINT N'144: [common].[GetEDFHotels], [shares].[GetCommonCaptions] ve [shares].[GetHVItems] hatayı günlüğe yazar.';
GO
