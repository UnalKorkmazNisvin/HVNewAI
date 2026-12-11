USE [HAPPYCORES]
GO

/****** Object:  StoredProcedure [system].[GetCapLabels]    Script Date: 29.11.2026 21:34:25 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO



CREATE PROCEDURE  [system].[GetCapLabels]
  (
    @ReferenceID  [int],
    @Request  [nvarchar] (60),
	  @OutID [int] OUTPUT,
	  @OutType [int] OUTPUT,
	  @OutGroup [int] OUTPUT,
	  @OutLine [int] OUTPUT,
	  @OutMaxLine [int] OUTPUT,
	  @OutOrder [int] OUTPUT,
	  @OutMaxOrder [int] OUTPUT,
	  @OutCategory [int] OUTPUT,
	  @OutMaxCategory [int] OUTPUT,
	  @OutLevel [int] OUTPUT,
	  @OutMaxLevel [int] OUTPUT
  )
WITH EXECUTE AS CALLER
AS
BEGIN
  SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
  BEGIN TRY
    DECLARE @pdtTransTimes [datetime]
    SELECT  @pdtTransTimes = GETDATE()
    DECLARE @CaptionID [int] = -1
    DECLARE @CaptionType [smallint] = -1
    DECLARE @CapGroup [smallint] = -1
    DECLARE @CapLines [smallint] = -1
    DECLARE @CapOrder [smallint] = -1
    DECLARE @MaxLines [smallint] = -1
    DECLARE @MaxOrder [smallint] = -1
    DECLARE @Category [smallint] = -1
    DECLARE @MaxCategory [smallint] = -1
    DECLARE @Level [smallint] = -1
    DECLARE @MaxLevel [smallint] = -1
    DECLARE @RequestEx  [nvarchar] (20) = ''
--	PRINT ' // ' + @Request
    IF @Request = 'GetCaptionItem'
    BEGIN
      SELECT TOP 1
               @CaptionType = [CaptionType]
               FROM [system].[Captions] WITH (NOLOCK)
      WHERE    [CaptionType] >= 1000
      AND    ( [CaptionID]    = @ReferenceID)
      AND    ( [Active]      = 1 )
      SET @CaptionID    = @ReferenceID
    END ELSE IF @Request = 'CoreMessageItem' OR @Request = 'GetMessageItem' OR @Request = 'MessageItem'
    BEGIN
      SET @CaptionType = 1005
      SET @CaptionID    = @ReferenceID
    END ELSE IF @Request = 'CoreLabelItem' OR @Request = 'GetLabelItem' OR @Request = 'GetCaptionItem' OR @Request = 'CaptionItem'
    BEGIN
      SET @CaptionType = 1003
      SET @CaptionID    = @ReferenceID
    END ELSE IF @Request = 'SystemLabels'
    BEGIN
      SET @CaptionType = 1003
    END ELSE IF @Request = 'SystemMessages'
    BEGIN
      SET @CaptionType = 1005
    END ELSE IF (@Request = 'CoreLabelGroup') OR (@Request = 'LabelGroups') OR (@Request = 'CaptionGroups')
    BEGIN
      SET @CaptionType = 1003
      SET @Level       = 0
      SET @MaxLevel    = 0
    END ELSE IF (@Request = 'CoreLabelGroupItem') OR (@Request = 'LabelGroupItems') OR (@Request = 'CaptionGroupItems')
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = @ReferenceID
      SET @CapLines    = @OutLine
      SET @MaxLines    = @OutLine
      SET @Level       = 0
      SET @MaxLevel    = 9
    END ELSE IF (@Request = 'CoreMessageGroup') OR (@Request = 'MessageGroups')
    BEGIN
      SET @CaptionType = 1005
      SET @Level       = 0
      SET @MaxLevel    = 0
    END ELSE IF (@Request = 'CoreMessageGroupItem')  OR (@Request = 'MessageGroupItems')
    BEGIN
      SET @CaptionType = 1005
      SET @CapGroup    = @ReferenceID
      SET @CapLines    = @OutLine
      SET @MaxLines    = @OutLine
      SET @Level       = 0
      SET @MaxLevel    = 9
    END ELSE IF @Request = 'Icons'
    BEGIN
      SET @CaptionType = 1000
      SET @CapGroup = 0000
      SET @CapLines = 0000
      SET @MaxLines = 0000
      SET @CapOrder = 00
      SET @MaxOrder = 00
    END ELSE IF @Request = 'Days'
    BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1101
        SET @CapLines = 1101
        SET @MaxLines = 1101
        SET @CapOrder = 01
        SET @MaxOrder = 07
      END ELSE IF @Request = 'Months'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1101
        SET @CapLines = 1102
        SET @MaxLines = 1102
        SET @CapOrder = 01
        SET @MaxOrder = 12
      END ELSE IF @Request = 'Numbers'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1101
        SET @CapLines = 1103
        SET @MaxLines = 1103
        SET @CapOrder = 01
        SET @MaxOrder = 32
      END ELSE IF @Request = 'YesNo'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1002
        SET @MaxLines = 1002
        SET @CapOrder = 01
        SET @MaxOrder = 02
      END ELSE IF @Request = 'NoYes'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1002
        SET @MaxLines = 1002
        SET @CapOrder = 03
        SET @MaxOrder = 04
      END ELSE IF @Request = 'InactiveActive'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1002
        SET @MaxLines = 1002
        SET @CapOrder = 07
        SET @MaxOrder = 08
      END ELSE IF @Request = 'DisableEnable'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1002
        SET @MaxLines = 1002
        SET @CapOrder = 09
        SET @MaxOrder = 10
      END ELSE IF @Request = 'EditorTypes'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1011
        SET @MaxLines = 1011
        SET @CapOrder = 01
        SET @MaxOrder = 08
      END ELSE IF @Request = 'PersonRoles'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1012
        SET @MaxLines = 1012
        SET @CapOrder = 01
        SET @MaxOrder = 08
      END ELSE IF @Request = 'OperationPersons'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1012
        SET @MaxLines = 1012
        SET @CapOrder = 02
        SET @MaxOrder = 05
      END ELSE IF @Request = 'TruvaStyles'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1013
        SET @MaxLines = 1013
        SET @CapOrder = 01
        SET @MaxOrder = 42
      END ELSE IF @Request = 'UserRights'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1000
        SET @CapLines = 1052
        SET @MaxLines = 1052
        SET @CapOrder = 01
        SET @MaxOrder = 13
      END ELSE IF @Request = 'ContractTypes'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 2100
        SET @CapLines = 1010
        SET @MaxLines = 1010
        SET @CapOrder = 01
        SET @MaxOrder = 07
      END ELSE IF @Request = 'Gender'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1105
        SET @CapLines = 1105
        SET @MaxLines = 1105
        SET @CapOrder = 01
        SET @MaxOrder = 02
      END ELSE IF @Request = 'PaxTitle'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1105
        SET @CapLines = 1106
        SET @MaxLines = 1106
        SET @CapOrder = 01
        SET @MaxOrder = 04
      END ELSE IF @Request = 'PaxTypes'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 1105
        SET @CapLines = 1107
        SET @MaxLines = 1107
        SET @CapOrder = 01
        SET @MaxOrder = 04
      END ELSE IF @Request = 'RateType'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 2100
        SET @CapLines = 1115
        SET @MaxLines = 1115
        SET @CapOrder = 01
        SET @MaxOrder = 12
      END ELSE IF @Request = 'AllotmentType'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 2100
        SET @CapLines = 1200
        SET @MaxLines = 1200
        SET @CapOrder = 01
        SET @MaxOrder = 04
      END ELSE IF @Request = 'RateDuration'
      BEGIN
        SET @CaptionType = 1003
        SET @CapGroup = 2100
        SET @CapLines = 1190
        SET @MaxLines = 1190
        SET @CapOrder = 01
        SET @MaxOrder = 05
      END ELSE IF @Request = 'RestaurantReservation'
      BEGIN
        SET @CaptionType = 1003
        SET @CapLines = 1500
        SET @MaxLines = 1500
        SET @CapOrder = 1
        SET @MaxOrder = 2
      END ELSE IF @Request = 'RestaurantCategory'
      BEGIN
        SET @CaptionType = 1003
        SET @CapLines = 1500
        SET @MaxLines = 1500
        SET @CapOrder = 3
        SET @MaxOrder = 9
      END ELSE IF @Request = 'PlaceCategory'
      BEGIN
        SET @CaptionType = 1003
        SET @CapLines = 1390
        SET @MaxLines = 1390
        SET @CapOrder = 1
        SET @MaxOrder = 9
      END ELSE IF @Request = 'PlaceType'
      BEGIN
        SET @CaptionType = 1003
        SET @CapLines = 1395
        SET @MaxLines = 1395
        SET @CapOrder = 1
        SET @MaxOrder = 9
    END ELSE IF @Request = 'TransferDirection'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3500
      SET @CapLines = 1055
      SET @MaxLines = 1055
      SET @CapOrder = 1
      SET @MaxOrder = 3
--      SET @Level = 0
--      SET @MaxLevel = 1
    END ELSE IF @Request = 'OperationJobTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3500
      SET @CapLines = 1055
      SET @MaxLines = 1055
      SET @CapOrder = 01
      SET @MaxOrder = 13
    END ELSE IF @Request = 'OperationJobTypesExtra'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3500
      SET @CapLines = 1055
      SET @MaxLines = 1055
      SET @CapOrder = 08
      SET @MaxOrder = 13
    END ELSE IF @Request = 'OperationTours'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3500
      SET @CapLines = 1055
      SET @MaxLines = 1055
      SET @CapOrder = 04
      SET @MaxOrder = 06
    END ELSE IF @Request = 'OperationDirection'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 960
      SET @MaxLines = 960
      SET @CapOrder = 2
      SET @MaxOrder = 3
--      SET @Level = 0
--      SET @MaxLevel = 1
    END ELSE IF @Request = 'OperationAction'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 960
      SET @MaxLines = 960
      SET @CapOrder = 1
      SET @MaxOrder = 4
      SET @Level = 0
      SET @MaxLevel = 1
    END ELSE IF @Request = 'VehicleCategory'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1250
      SET @MaxLines = 1250
    END ELSE IF @Request = 'FlightPlanType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1240
      SET @MaxLines = 1240
    END ELSE IF @Request = 'TransportationClass'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1260
      SET @MaxLines = 1260
    END ELSE IF @Request = 'VehicleOperation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2510
      SET @MaxLines = 2510
      SET @CapOrder = 1
      SET @MaxOrder = 8
    END ELSE IF @Request = 'VehicleUsage'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2512
      SET @MaxLines = 2512
      SET @CapOrder = 1
      SET @MaxOrder = 8
    END ELSE IF @Request = 'CompanyRoles'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 1014
      SET @MaxLines = 1014
      SET @CapOrder = 01
      SET @MaxOrder = 12
    END ELSE IF @Request = 'ProductTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 1015
      SET @MaxLines = 1015
      SET @CapOrder = 01
      SET @MaxOrder = 12
    END ELSE IF @Request = 'ProductTypesOther'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 1015
      SET @MaxLines = 1015
      SET @CapOrder = 07
      SET @MaxOrder = 12
    END ELSE IF @Request = 'AccomodationTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1020
      SET @MaxLines = 1020
      SET @CapOrder = 01
      SET @MaxOrder = 05
    END ELSE IF @Request = 'BookingStyle'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 200
      SET @MaxLines = 200
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'SellingStyle'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 400
      SET @MaxLines = 400
      SET @CapOrder = 41
      SET @MaxOrder = 45
    END ELSE IF @Request = 'SystemManuel'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1150
      SET @MaxLines = 1150
      SET @CapOrder = 01
      SET @MaxOrder = 02
    END ELSE IF @Request = 'ReceiptFormat'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1160
      SET @MaxLines = 1160
      SET @CapOrder = 116
      SET @MaxOrder = 118
    END ELSE IF @Request = 'ReceiptOrderingType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1160
      SET @MaxLines = 1160
      SET @CapOrder = 111
      SET @MaxOrder = 113
    END ELSE IF @Request = 'ExchangeRateTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 950
      SET @MaxLines = 950
      SET @CapOrder = 151
      SET @MaxOrder = 154
    END ELSE IF @Request = 'WorkingDateCheck'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 970
      SET @MaxLines = 970
      SET @CapOrder = 171
      SET @MaxOrder = 173
    END ELSE IF @Request = 'TourOperation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3300
      SET @CapLines = 1010
      SET @MaxLines = 1010
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'TourOperationDates'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3300
      SET @CapLines = 1021
      SET @MaxLines = 1021
      SET @CapOrder = 1
      SET @MaxOrder = 2
    END ELSE IF @Request = 'AccountingOnline'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4150
      SET @CapLines = 1030
      SET @MaxLines = 1030
      SET @CapOrder = 01
      SET @MaxOrder = 08
    END ELSE IF @Request = 'EInvoiceStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 4170
      SET @MaxLines = 4170
      SET @CapOrder = 1
      SET @MaxOrder = 11
    END ELSE IF @Request = 'EInvoiceSendingStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 4170
      SET @MaxLines = 4170
      SET @CapOrder = 12
      SET @MaxOrder = 13
    END ELSE IF @Request = 'EJournalTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 4180
      SET @MaxLines = 4180
      SET @CapOrder = 2
      SET @MaxOrder = 5
    END ELSE IF @Request = 'JournalBookStyles'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1175
      SET @MaxLines = 1175
      SET @CapOrder = 25
      SET @MaxOrder = 27
    END ELSE IF @Request = 'AccountingType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1005
      SET @MaxLines = 1005
      SET @CapOrder = 241
      SET @MaxOrder = 246
    END ELSE IF @Request = 'ReceiptTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1160
      SET @MaxLines = 1160
      SET @CapOrder = 1
      SET @MaxOrder = 7
    END ELSE IF @Request = 'DocumentTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1125
      SET @MaxLines = 1125
      SET @CapOrder = 1
      SET @MaxOrder = 9
    END ELSE IF @Request = 'CurrencyFollow'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1050
      SET @MaxLines = 1050
      SET @CapOrder = 21
      SET @MaxOrder = 24
    END ELSE IF @Request = 'FinancialStatements'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1315
      SET @MaxLines = 1315
      SET @CapOrder = 1
      SET @MaxOrder = 7
    END ELSE IF @Request = 'MonthsAll'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1101
      SET @CapLines = 1102
      SET @MaxLines = 1102
      SET @CapOrder = 01
      SET @MaxOrder = 13
    END ELSE IF @Request = 'CompanyRolesA'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 1014
      SET @MaxLines = 1014
      SET @CapOrder = 01
      SET @MaxOrder = 09
    END ELSE IF @Request = 'ProductTypeAll'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1008
      SET @MaxLines = 1008
      SET @CapOrder = 01
      SET @MaxOrder = 29
    END ELSE IF @Request = 'InvoiceTypesAll'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1008
      SET @MaxLines = 1008
      SET @CapOrder = 01
      SET @MaxOrder = 39
    END ELSE IF @Request = 'CompanyPaymentType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1010
      SET @MaxLines = 1010
      SET @CapOrder = 217
      SET @MaxOrder = 219
    END ELSE IF @Request = 'HotelPaymentMethod'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1010
      SET @MaxLines = 1010
      SET @CapOrder = 217
      SET @MaxOrder = 218
    END ELSE IF @Request = 'BalanceType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1005
      SET @MaxLines = 1005
      SET @CapOrder = 208
      SET @MaxOrder = 210
    END ELSE IF @Request = 'StatementType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1005
      SET @MaxLines = 1005
      SET @CapOrder = 231
      SET @MaxOrder = 232
    END ELSE IF @Request = 'ColumnType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1140
      SET @MaxLines = 1140
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'AccountStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1060
      SET @MaxLines = 1060
      SET @CapOrder = 11
      SET @MaxOrder = 13
    END ELSE IF @Request = 'AccountOperations'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4150
      SET @CapLines = 1011
      SET @MaxLines = 1011
      SET @CapOrder = 1
      SET @MaxOrder = 4
	  --tekrar ettiği için kaldırıldı
	  /*
    END ELSE IF @Request = 'ReceiptTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1160
      SET @MaxLines = 1160
      SET @CapOrder = 1
      SET @MaxOrder = 7
     END ELSE IF @Request = 'DocumentTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1125
      SET @MaxLines = 1125
      SET @CapOrder = 1
      SET @MaxOrder = 9
	*/
    END ELSE IF @Request = 'ContractUsage'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1030
      SET @MaxLines = 1030
      SET @CapOrder = 11
      SET @MaxOrder = 12
    END ELSE IF @Request = 'CalculationMethod'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1030
      SET @MaxLines = 1030
      SET @CapOrder = 16
      SET @MaxOrder = 17
    END ELSE IF @Request = 'PaymentType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1060
      SET @MaxLines = 1060
      SET @CapOrder = 7
      SET @MaxOrder = 9
    END ELSE IF @Request = 'DurationType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1190
      SET @MaxLines = 1190
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'PaymentDayType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1060
      SET @MaxLines = 1060
      SET @CapOrder = 12
      SET @MaxOrder = 14
    END ELSE IF @Request = 'SalesDateRestriction'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1030
      SET @MaxLines = 1030
      SET @CapOrder = 121
      SET @MaxOrder = 125
    END ELSE IF @Request = 'ApplicationStyle'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1180
      SET @MaxLines = 1180
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'AmountTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1150
      SET @MaxLines = 1150
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'AmountTypesAll'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1150
      SET @MaxLines = 1150
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'AmountAffecting'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1130
      SET @MaxLines = 1130
      SET @CapOrder = 1
      SET @MaxOrder = 10
    END ELSE IF @Request = 'PercentAffecting'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1130
      SET @MaxLines = 1130
      SET @CapOrder = 11
      SET @MaxOrder = 12
    END ELSE IF @Request = 'SupplementTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1170
      SET @MaxLines = 1170
      SET @CapOrder = 1
      SET @MaxOrder = 19
    END ELSE IF @Request = 'SupplementEBTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1170
      SET @MaxLines = 1170
      SET @CapOrder = 2
      SET @MaxOrder = 3
    END ELSE IF @Request = 'SupplementDiffTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1170
      SET @MaxLines = 1170
      SET @CapOrder = 4
      SET @MaxOrder = 7
    END ELSE IF @Request = 'SupplementOthers'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1170
      SET @MaxLines = 1170
      SET @CapOrder = 8
      SET @MaxOrder = 10
    END ELSE IF @Request = 'SupplementChild'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1170
      SET @MaxLines = 1170
      SET @CapOrder = 20
      SET @MaxOrder = 20
    END
    ELSE IF @Request = 'SupplementRevisions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1170
      SET @MaxLines = 1170
      SET @CapOrder = 13
      SET @MaxOrder = 15
    END ELSE IF @Request = 'SupplementDayTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1140
      SET @MaxLines = 1140
      SET @CapOrder = 1
      /* 2026-10-16 (kullanici: 'gunler arasi indirim girilmeyecek ... secenegi goremesin, mevcut indirimlere
         dokunma'): Konaklama Sureli secim listesi Order 1-4 (13978 Gun Kal / Ode, 13979 Gun Kal / Indirim,
         13980 Gunden Fazla Tumune, 13981 Gunden Fazla Sonrasina). ONCE 1-5: 5 = 13982 Gunler Arasi.
         Mevcut 13982 kayitlarin adi genel caption listesinden okunur -> ekranda gorunmeye, motorda
         calismaya devam eder; yalniz yeni secim yapilamaz. */
      SET @MaxOrder = 4
    END ELSE IF @Request = 'SupplementDayOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1155
      SET @MaxLines = 1155
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'EarlyBookingTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1152
      SET @MaxLines = 1152
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'CompulsoryTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1153
      SET @MaxLines = 1153
      SET @CapOrder = 1  
      SET @MaxOrder = 9
    END ELSE IF @Request = 'AllotmentManagement'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 1
      SET @MaxOrder = 4
    END ELSE IF @Request = 'ForecastTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1205
      SET @MaxLines = 1205
      SET @CapOrder = 01
      SET @MaxOrder = 18
      SET @Level = 2
      SET @MaxLevel = 2
    END ELSE IF @Request = 'ForecastTypesAll'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1205
      SET @MaxLines = 1205
      SET @CapOrder = 01
      SET @MaxOrder = 18
      SET @Level = 2
      SET @MaxLevel = 3
    END ELSE IF @Request = 'PeriodChange'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1303
      SET @MaxLines = 1303
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'ContractCopyOps'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2150
      SET @CapLines = 1011
      SET @MaxLines = 1011
      SET @Level = 0
      SET @MaxLevel = 1
    END ELSE IF @Request = 'RateCopyOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2150
      SET @CapLines = 1011
      SET @MaxLines = 1011
      SET @CapOrder = 11
      SET @MaxOrder = 14
    END ELSE IF @Request = 'RateAffecting'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2150
      SET @CapLines = 1011
      SET @MaxLines = 1011
      SET @CapOrder = 21
      SET @MaxOrder = 22
    END ELSE IF @Request = 'BookingDirection'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 960
      SET @MaxLines = 960
      SET @CapOrder = 11
      SET @MaxOrder = 12
    END ELSE IF @Request = 'ReservationStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 300
      SET @MaxLines = 300
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'OperationStatsGroup'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3500
      SET @CapLines = 3500
      SET @MaxLines = 3500
      SET @CapOrder = 31
      SET @MaxOrder = 49
    END ELSE IF @Request = 'SettlementMains'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1005
      SET @MaxLines = 1005
      SET @CapOrder = 01
      SET @MaxOrder = 04
    END ELSE IF @Request = 'SettlementTours'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1060
      SET @MaxLines = 1060
      SET @CapOrder = 01
      SET @MaxOrder = 04
    END ELSE IF @Request = 'SettlementCurrent'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1021
      SET @MaxLines = 1021
      SET @CapOrder = 01
      SET @MaxOrder = 10
    END ELSE IF @Request = 'SettlementCurrentOption'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1041
      SET @MaxLines = 1041
      SET @CapOrder = 01
      SET @MaxOrder = 10
    END ELSE IF @Request = 'SettlementAdvance'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1022
      SET @MaxLines = 1022
      SET @CapOrder = 01
      SET @MaxOrder = 10
    END ELSE IF @Request = 'SettlementAdvanceOption'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1042
      SET @MaxLines = 1042
      SET @CapOrder = 01
      SET @MaxOrder = 10
    END ELSE IF @Request = 'InvoicesMainOption'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1057
      SET @MaxLines = 1057
      SET @CapOrder = 01
      SET @MaxOrder = 05
    END ELSE IF @Request = 'InvoicesPrintOption'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1031
      SET @MaxLines = 1031
      SET @CapOrder = 01
      SET @MaxOrder = 07
    END ELSE IF @Request = 'InvoicesControlOption'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1055
      SET @MaxLines = 1055
      SET @CapOrder = 01
      SET @MaxOrder = 07
    END ELSE IF @Request = 'SettlementBooksControl'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1023
      SET @MaxLines = 1023
      SET @CapOrder = 01
      SET @MaxOrder = 10
    END ELSE IF @Request = 'SettlementBooksSummary'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1024
      SET @MaxLines = 1024
      SET @CapOrder = 01
      SET @MaxOrder = 05
    END ELSE IF @Request = 'VoucherInvoiceOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1053
      SET @MaxLines = 1053
      SET @CapOrder = 001
      SET @MaxOrder = 003
    END ELSE IF @Request = 'VoucherTransactionOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1010
      SET @MaxLines = 1010
      SET @CapOrder = 151
      SET @MaxOrder = 159
    END ELSE IF @Request = 'SettlementColumns'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4200
      SET @CapLines = 1010
      SET @MaxLines = 1010
      SET @CapOrder = 31
      SET @MaxOrder = 33
    END ELSE IF @Request = 'ReportOutput'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1007
      SET @CapLines = 1021
      SET @MaxLines = 1021
      SET @CapOrder = 01
      SET @MaxOrder = 07
    END ELSE IF @Request = 'ReportDetail'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1007
      SET @CapLines = 1022
      SET @MaxLines = 1022
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'ReportNewPage'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1007
      SET @CapLines = 1020
      SET @MaxLines = 1020
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'ReportColumnsRes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1080
      SET @MaxLines = 1080
      SET @CapOrder = 01
      SET @MaxOrder = 20
    END ELSE IF @Request = 'ReportColumnsTours'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1082
      SET @MaxLines = 1082
      SET @CapOrder = 01
      SET @MaxOrder = 08
    END ELSE IF @Request = 'ReportDateTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1080
      SET @MaxLines = 1080
      SET @CapOrder = 08
      SET @MaxOrder = 11
    END ELSE IF @Request = 'ConfirmationStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 330
      SET @MaxLines = 330
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'StopSalesStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 330
      SET @MaxLines = 330
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'WebConfirmationStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1105
      SET @MaxLines = 1105
      SET @CapOrder = 1
      SET @MaxOrder = 2
    END ELSE IF @Request = 'ReservationSpecial'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 3125
      SET @MaxLines = 3125
      SET @CapOrder = 01
      SET @MaxOrder = 05
    END ELSE IF @Request = 'ModificationReason'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1365
      SET @MaxLines = 1365
      SET @CapOrder = 01
      SET @MaxOrder = 12
    END ELSE IF @Request = 'TurboEBOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1141
      SET @MaxLines = 1141
      SET @CapOrder = 01
      SET @MaxOrder = 02
    END ELSE IF @Request = 'WebTransactions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1104
      SET @MaxLines = 1104
      SET @CapOrder = 01
      SET @MaxOrder = 09
    END ELSE IF @Request = 'DataErrorTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 910
      SET @MaxLines = 910
      SET @CapOrder = 1
      SET @MaxOrder = 19
    END ELSE IF @Request = 'DataListSorting'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 920
      SET @MaxLines = 920
      SET @CapOrder = 131
      SET @MaxOrder = 137
    END ELSE IF @Request = 'DataTransferLists'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 3160
      SET @MaxLines = 3160
      SET @CapOrder = 1
      SET @MaxOrder = 7
    END ELSE IF @Request = 'TrialBalanceLevel'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3150
      SET @CapLines = 1101
      SET @MaxLines = 1101
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'TrialBalanceLevelAll'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3150
      SET @CapLines = 1101
      SET @MaxLines = 1101
      SET @CapOrder = 1
      SET @MaxOrder = 10
    END ELSE IF @Request = 'AmountZero'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3150
      SET @CapLines = 1021
      SET @MaxLines = 1021
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'AmountBuySell'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1007
      SET @CapLines = 1009
      SET @MaxLines = 1009
      SET @CapOrder = 1
      SET @MaxOrder = 6
    END ELSE IF @Request = 'HandlingCalculation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1159
      SET @MaxLines = 1159
      SET @CapOrder = 1
      SET @MaxOrder = 2
    END ELSE IF @Request = 'TransferCostCalculation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3550
      SET @CapLines = 1081
      SET @MaxLines = 1081
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'ToursCostCalculation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1195
      SET @MaxLines = 1195
      SET @CapOrder = 11
      SET @MaxOrder = 13
    END ELSE IF @Request = 'ToursRateType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1195
      SET @MaxLines = 1195
      SET @CapOrder = 41
      SET @MaxOrder = 43
    END ELSE IF @Request = 'TransferSaleCalculation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3550
      SET @CapLines = 1082
      SET @MaxLines = 1082
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'TransferPlanInfo'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3550
      SET @CapLines = 1031
      SET @MaxLines = 1031
      SET @CapOrder = 0
      SET @MaxOrder = 5
    END ELSE IF @Request = 'TransferClass'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3500
      SET @CapLines = 1315
      SET @MaxLines = 1315
      SET @CapOrder = 1
      SET @MaxOrder = 9
    END ELSE IF @Request = 'TransferPolicy'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3500
      SET @CapLines = 1316
      SET @MaxLines = 1316
      SET @CapOrder = 1
      SET @MaxOrder = 7
    END ELSE IF @Request = 'FlightChangeOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3550
      SET @CapLines = 1021
      SET @MaxLines = 1021
      SET @CapOrder = 1
      SET @MaxOrder = 7
    END ELSE IF @Request = 'TransactionType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1220
      SET @MaxLines = 1220
      SET @CapOrder = 11
      SET @MaxOrder = 14
    END ELSE IF @Request = 'TransactionTypeEx'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1220
      SET @MaxLines = 1220
      SET @CapOrder = 23
      SET @MaxOrder = 30
    END ELSE IF @Request = 'TransactionExtra'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1225
      SET @MaxLines = 1225
      SET @CapOrder = 11
      SET @MaxOrder = 16
    END ELSE IF @Request = 'ServiceInvoicing'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1220
      SET @MaxLines = 1220
      SET @CapOrder = 17
      SET @MaxOrder = 18
    END ELSE IF @Request = 'Multiply'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1161
      SET @MaxLines = 1161
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'ReceivedPaid'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1250
      SET @MaxLines = 1250
      SET @CapOrder = 1
      SET @MaxOrder = 2
    END ELSE IF @Request = 'PreTypePayment'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1250
      SET @MaxLines = 1250
      SET @CapOrder = 31
      SET @MaxOrder = 32
    END ELSE IF @Request = 'ReductionPolicy'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1250
      SET @MaxLines = 1250
      SET @CapOrder = 41
      SET @MaxOrder = 45
    END ELSE IF @Request = 'CurrentPaymentTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1044
      SET @MaxLines = 1044
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'TransactionReceiptTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1051
      SET @MaxLines = 1051
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'IFormatDetail'-- //InvoiceFormatDetail
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4250
      SET @CapLines = 1015
      SET @MaxLines = 1015
      SET @CapOrder = 1
      SET @MaxOrder = 35
    END ELSE IF @Request = 'InvoiceType2' --//fatura tipi
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1008
      SET @MaxLines = 1008
      SET @CapOrder = 20
      SET @MaxOrder = 29
    END ELSE IF @Request = 'AccountList'-- // list tipi
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1050
      SET @MaxLines = 1050
      SET @CapOrder = 13
      SET @MaxOrder = 14
    END ELSE IF @Request = 'BalanceStatus' --//
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3150
      SET @CapLines = 1102
      SET @MaxLines = 1102
      SET @CapOrder = 1
      SET @MaxOrder = 4
    END ELSE IF @Request = 'BalanceSelect'-- //
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3150
      SET @CapLines = 1103
      SET @MaxLines = 1104
      SET @CapOrder = 1
      SET @MaxOrder = 6
    END ELSE IF @Request = 'AccountingCRCB'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4150
      SET @CapLines = 1012
      SET @MaxLines = 1012
      SET @CapOrder = 1
      SET @MaxOrder = 4
    END ELSE IF @Request = 'AccountingReceiptTrans'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4150
      SET @CapLines = 1013
      SET @MaxLines = 1013
      SET @CapOrder = 1
      SET @MaxOrder = 21
    END ELSE IF @Request = 'ModificationDescriptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1365
      SET @MaxLines = 1365
      SET @CapOrder = 13
      SET @MaxOrder = 17
    END ELSE IF @Request = 'LockStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 3130
      SET @MaxLines = 3130
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'AmountComparison'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 3131
      SET @MaxLines = 3131
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'PriceRates'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1350
      SET @CapLines = 1169
      SET @MaxLines = 1169
      SET @CapOrder = 18
      SET @MaxOrder = 19
    END ELSE IF @Request = 'DateTypeChange'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1007
      SET @CapLines = 1012
      SET @MaxLines = 1012
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'RezFormPrintSelection'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3150
      SET @CapLines = 1011
      SET @MaxLines = 1011
      SET @CapOrder = 1
      SET @MaxOrder = 6
    END ELSE IF @Request = 'TourMenuTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2500
      SET @MaxLines = 2500
      SET @CapOrder = 1
      SET @MaxOrder = 9
    END ELSE IF @Request = 'TourSellingTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1195
      SET @MaxLines = 1195
      SET @CapOrder = 17
      SET @MaxOrder = 20
    END ELSE IF @Request = 'TourPaymentTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1165
      SET @MaxLines = 1165
      SET @CapOrder = 2
      SET @MaxOrder = 3
    END ELSE IF @Request = 'TourPaymentTypesAll'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1165
      SET @MaxLines = 1165
      SET @CapOrder = 1
      SET @MaxOrder = 4
    END ELSE IF @Request = 'InvoicingPolicy'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3150
      SET @CapLines = 1012
      SET @MaxLines = 1012
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'ReceivedGiven'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1010
      SET @MaxLines = 1010
      SET @CapOrder = 31
      SET @MaxOrder = 32
    END ELSE IF @Request = 'TakenMethod'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1270
      SET @MaxLines = 1270
      SET @CapOrder = 1
      /* 2026-09-02 (Durukan Bey): "Aksiyonlarda Kontrat Aksiyonlari / Kontrat Sonrasi diye
         2 secenek yapabilir, 3 opsiyona gerek yok sezonda gibi."
         03 -> 02 = "Aksiyon Alinis Sekli" listesi 2 secenege iner. Order bandi 1..2:
           1 = 14308  "Kontrat Aksiyonlari"  (eski ad: Kontrat Sirasinda)
           2 = 14310  "Kontrat Sonrasi"      (eski ad: Sezonda;  Order 3 -> 2)
         14309 "Sezon Baslamadan" Order 3'e alinir (bant DISI) -> secicide CIKMAZ; mevcut
         kayitlari 14310'a tasinir. [IsActive] ELLENMEZ: bant daraltmasi zaten yeterli,
         boylece tasima gecikirse bile eski kayit BOS degil eski adini gosterir.
         GUVENLI: Group 2100 / Line 1270 BU caption ailesine OZELDIR (o Line'da baska
         caption YOK) -> bant daraltmasi baska hicbir seciciyi etkilemez. 2026-07-30'da
         AllotmentType'ta yasanan "paylasilan Line 1200" riski BURADA YOKTUR.
         BIRLIKTE KOSULACAK (sira onemli):
           1) TakenMethod veri tasima betigi (2026-09-02)   (14309 -> 14310)
           2) TakenMethod caption (2 secenek) betigi (2026-09-02)
              (adlar + 14310/14309 Order; [IsActive] degismez)
           3) BU DOSYA (ALTER PROCEDURE)
         Kullanici karari 02.09; TakenID fiyat motorunda okunmaz -> FIYAT-NOTR. */
      SET @MaxOrder = 2
    END ELSE IF @Request = 'SPOStats'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2630
      SET @MaxLines = 2630
      SET @CapOrder = 1
      SET @MaxOrder = 10
    END ELSE IF @Request = 'StopOpenSale'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 8
      SET @MaxOrder = 10
    END ELSE IF @Request = 'AllotmentUpdate'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 1
      SET @MaxOrder = 4
    END ELSE IF @Request = 'DataServicesCommon'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3900
      SET @CapLines = 1001
      SET @MaxLines = 1001
      SET @CapOrder = 1
      SET @MaxOrder = 39
    END ELSE IF @Request = 'DataServicesContract'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3900
      SET @CapLines = 1001
      SET @MaxLines = 1001
      SET @CapOrder = 101
      SET @MaxOrder = 119
    END ELSE IF @Request = 'DataServicesFormat'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3900
      SET @CapLines = 1001
      SET @MaxLines = 1001
      SET @CapOrder = 201
      SET @MaxOrder = 239
    END ELSE IF @Request = 'ContractOperatorUsage'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1320
      SET @MaxLines = 1320
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'ContractMarkUp'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1325
      SET @MaxLines = 1325
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'WeekDayTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1161
      SET @MaxLines = 1161
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'SpecialApplications'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1163
      SET @MaxLines = 1163
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'DateTypeReservation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1007
      SET @CapLines = 1024
      SET @MaxLines = 1024
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'WithHolding'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1020
      SET @MaxLines = 1020
      SET @CapOrder = 01
      SET @MaxOrder = 29
    END ELSE IF @Request = 'RecordType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2110
      SET @MaxLines = 2110
      SET @CapOrder = 01
     -- SET @CapOrder = 02
      SET @MaxOrder = 10
    END ELSE IF @Request = 'TransactionType' 
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2111
      SET @MaxLines = 2111
      SET @CapOrder = 01
      SET @MaxOrder = 10
    END ELSE IF @Request = 'TransactionStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2112
      SET @MaxLines = 2112
      SET @CapOrder = 01
      SET @MaxOrder = 10
    END ELSE IF @Request = 'RequestCodes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2910
      SET @MaxLines = 2910
      SET @CapOrder = 01
      SET @MaxOrder = 10	
    END ELSE IF @Request = 'EJournalPrep'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4150
      SET @CapLines = 1015
      SET @MaxLines = 1015
      SET @CapOrder = 01
      SET @MaxOrder = 21	
    END ELSE IF @Request = 'LabelTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1008
      SET @MaxLines = 1008
      SET @CapOrder = 01
      SET @MaxOrder = 05	
    END ELSE IF @Request = 'MessageTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1007
      SET @MaxLines = 1007
      SET @CapOrder = 01
      SET @MaxOrder = 07	
    END ELSE IF @Request = 'FormTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1006
      SET @MaxLines = 1006
      SET @CapOrder = 01
      SET @MaxOrder = 08	
    END ELSE IF @Request = 'ModuleTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1002
      SET @MaxLines = 1002
      SET @CapOrder = 01
      SET @MaxOrder = 07	
    END ELSE IF @Request = 'HotelPlacements'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1300
      SET @CapLines = 1130
      SET @MaxLines = 1130
      SET @CapOrder = 01
      SET @MaxOrder = 09	
    END ELSE IF @Request = 'HotelPositions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1300
      SET @CapLines = 1133
      SET @MaxLines = 1133
      SET @CapOrder = 01
      SET @MaxOrder = 09	
    END ELSE IF @Request = 'ChildCalculation'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1070
      SET @MaxLines = 1070
      SET @CapOrder = 01
      SET @MaxOrder = 06
    END ELSE IF @Request = 'OperatorTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1011
      SET @MaxLines = 1011
      SET @CapOrder = 01
      SET @MaxOrder = 08
    END ELSE IF @Request = 'ContractStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1003
      SET @MaxLines = 1003
      SET @CapOrder = 01
      SET @MaxOrder = 05
    END ELSE IF @Request = 'ContractDetailStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1003
      SET @MaxLines = 1003
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'PromotionStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1003
      SET @MaxLines = 1003
      SET @CapOrder = 01
      SET @MaxOrder = 03
    END ELSE IF @Request = 'NoteTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1013
      SET @MaxLines = 1013
      SET @CapOrder = 01
      SET @MaxOrder = 09
    END ELSE IF @Request = 'NoteCategories'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1014
      SET @MaxLines = 1014
      SET @CapOrder = 01
      SET @MaxOrder = 09
    END ELSE IF @Request = 'NotePermissions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1015
      SET @MaxLines = 1015
      SET @CapOrder = 01
      SET @MaxOrder = 09
    END ELSE IF @Request = 'SearchHeaders'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1002
      SET @CapLines = 1002
      SET @MaxLines = 1002
      SET @CapOrder = 0001
      SET @MaxOrder = 9999
    END ELSE IF @Request = 'UserLevels'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = 1000
      SET @CapLines    = 1051
      SET @MaxLines    = 1051
      SET @CapOrder    = 001
      SET @MaxOrder    = 999
    END ELSE IF @Request = 'PermissionMethods'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = 1003
      SET @CapLines    = 1056
      SET @MaxLines    = 1056
      SET @CapOrder    = 001
      SET @MaxOrder    = 999
    END ELSE IF @Request = 'DefaultCombinations'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = 2100
      SET @CapLines    = 1145
      SET @MaxLines    = 1145
      SET @CapOrder    = 001
      SET @MaxOrder    = 019
    END ELSE IF @Request = 'AllotmentShares'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = 2100
      SET @CapLines    = 1200
      SET @MaxLines    = 1200
      SET @CapOrder    = 001
      SET @MaxOrder    = 003
    END ELSE IF @Request = 'WeekdayOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = 2100
      SET @CapLines    = 1161
      SET @MaxLines    = 1161
      SET @CapOrder    = 001
      SET @MaxOrder    = 005
    END ELSE IF @Request = 'PromoCombinations'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = 2100
      SET @CapLines    = 1164
      SET @MaxLines    = 1164
      SET @CapOrder    = 001
      SET @MaxOrder    = 005
    END ELSE IF @Request = 'ContractTransactions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup    = 2150
      SET @CapLines    = 1013
      SET @MaxLines    = 1013
      SET @CapOrder    = 001
      SET @MaxOrder    = 005
    END ELSE IF @Request = 'CreationMethods'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 200
      SET @MaxLines = 200
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'DetailedPromotions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1170
      SET @MaxLines = 1170
      SET @CapOrder = 13
      SET @MaxOrder = 15
    END ELSE IF @Request = 'HotelWebStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 320
      SET @MaxLines = 320
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'RecordStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 340
      SET @MaxLines = 340
      SET @CapOrder = 1
      SET @MaxOrder = 3														
    END ELSE IF @Request = 'WebViewStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3100
      SET @CapLines = 1106
      SET @MaxLines = 1106
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'ChildOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1199
      SET @MaxLines = 1199
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'YieldManagement'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 1
      SET @MaxOrder = 10
    END ELSE IF @Request = 'CopyableYieldManagement'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 5
      SET @MaxOrder = 8
    END ELSE IF @Request = 'AllotmentOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 1
      SET @MaxOrder = 4
    END ELSE IF @Request = 'StopSalesOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 8
      SET @MaxOrder = 10
    END ELSE IF @Request = 'OpenSalesOptions'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1201
      SET @MaxLines = 1201
      SET @CapOrder = 9
      SET @MaxOrder = 10
    END ELSE IF @Request = 'StopSalesReasons'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 2620
      SET @MaxLines = 2620
      SET @CapOrder = 11
      SET @MaxOrder = 13
    END ELSE IF @Request = 'KeepsTableTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4150
      SET @CapLines = 1011
      SET @MaxLines = 1011
      SET @CapOrder = 1
      SET @MaxOrder = 4
    END ELSE IF @Request = 'DateCheck'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1301
      SET @MaxLines = 1301
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'ReceiptLayout'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 980
      SET @MaxLines = 980
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'JournalPaymentType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1127
      SET @MaxLines = 1127
      SET @CapOrder = 2
      SET @MaxOrder = 6
    END ELSE IF @Request = 'RecordAvailability'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1013
      SET @MaxLines = 1013
      SET @CapOrder = 1
      SET @MaxOrder = 6
    END ELSE IF @Request = 'JournalAccountType'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1176
      SET @MaxLines = 1176
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'ContractSystemStatus'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2100
      SET @CapLines = 1005
      SET @MaxLines = 1005
      SET @CapOrder = 1
      SET @MaxOrder = 2
    END ELSE IF @Request = 'InvoicingTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 4100
      SET @CapLines = 1203
      SET @MaxLines = 1203
      SET @CapOrder = 1
      SET @MaxOrder = 2
    END ELSE IF @Request = 'ArtisanCompanyRoles'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 1017
      SET @MaxLines = 1017
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'ArtisanProductGroups'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1000
      SET @CapLines = 1018
      SET @MaxLines = 1018
      SET @CapOrder = 1
      SET @MaxOrder = 5
    END ELSE IF @Request = 'TransferPromotionTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3550
      SET @CapLines = 1024
      SET @MaxLines = 1024
      SET @CapOrder = 1
      SET @MaxOrder = 2
    END ELSE IF @Request = 'DiscountMethods'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 3550
      SET @CapLines = 1024
      SET @MaxLines = 1024
      SET @CapOrder = 1
      SET @MaxOrder = 3
    END ELSE IF @Request = 'OperationContractTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 1003
      SET @CapLines = 1021
      SET @MaxLines = 1021
      SET @CapOrder = 1
      SET @MaxOrder = 7
    END ELSE IF @Request = 'ExcursionContractTypes'
    BEGIN
      SET @CaptionType = 1003
      SET @CapGroup = 2150
      SET @CapLines = 1030
      SET @MaxLines = 1030
      SET @CapOrder = 21
      SET @MaxOrder = 24
    END
	  SET @OutID          = @CaptionID
	  SET @OutType        = @CaptionType
	  SET @OutGroup       = @CapGroup
	  SET @OutLine        = @CapLines
	  SET @OutMaxLine     = @MaxLines
	  SET @OutOrder       = @CapOrder
	  SET @OutMaxOrder    = @MaxOrder
	  SET @OutCategory    = @Category
	  SET @OutMaxCategory = @MaxCategory
	  SET @OutLevel       = @Level
	  SET @OutMaxLevel    = @MaxLevel
  END TRY
  BEGIN CATCH
    EXECUTE [system].[ErrorLoger]
	SET NOCOUNT OFF 
  END CATCH
END
GO

