USE [HAPPYCORES]
GO

/****** Object:  StoredProcedure [system].[GetLabelSets]    Script Date: 29.11.2026 21:33:52 ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO



CREATE PROCEDURE  [system].[GetLabelSets]
  (
    @Parameters  [nvarchar] (60),
    @Language  [varchar] (3)
  )
WITH EXECUTE AS CALLER
AS
BEGIN
  SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
  BEGIN TRY
    DECLARE @Options smallint = 2
    DECLARE @Request VARCHAR(60) = ''
    DECLARE @tvtLabelOrg TABLE ([CaptionID] integer, [CaptionType] smallint, [CaptionCode] varchar (20), 
	                            [CaptionName] Nvarchar (240), [CaptionUser] Nvarchar (240), [CaptionHint] Nvarchar (400),
                                [Group] smallint, [Line] smallint, [Order] smallint, TruvaID integer, GroupCode varchar (20),
								[Category] smallint, [Level] smallint, [Status] smallint, [IconID] smallint,
            INDEX IX10 CLUSTERED ([CaptionID]),
            INDEX IX21 NONCLUSTERED ([Status])
--            INDEX IX22 NONCLUSTERED ([CaptionCode]),
--            INDEX IX23 NONCLUSTERED ([Group]),
--            INDEX IX24 NONCLUSTERED ([Line]),
--            INDEX IX25 NONCLUSTERED ([Order]),
--            INDEX IX11 NONCLUSTERED ([CaptionType])
--            INDEX IX12 NONCLUSTERED ([CaptionName]),
--            INDEX IX13 NONCLUSTERED ([CaptionUser]),
--            INDEX IX14 NONCLUSTERED ([CaptionHint])
								)

    DECLARE @tvtLabels TABLE (CaptionID integer, CaptionName Nvarchar (250), CaptionUser Nvarchar (250), CaptionHint Nvarchar (400), CaptionCode varchar (20), [Group] smallint, [Line] smallint, 
                          [Order] smallint, TruvaID integer, [Category] smallint, [Level] smallint, [Status] smallint, [IconID] smallint, [GroupLine] smallint, [GroupName] nvarchar (240),
                          INDEX IX10 CLUSTERED ([CaptionID]),
                          INDEX IX11 NONCLUSTERED ([Group]),
                          INDEX IX12 NONCLUSTERED ([CaptionName]),
                          INDEX IX13 NONCLUSTERED ([CaptionUser])
                          ) 
    DECLARE @tvtLabelEx TABLE (CaptionID integer, CaptionType smallint, CaptionCode varchar (20), CaptionName Nvarchar (250), CaptionUser Nvarchar (250), CaptionHint Nvarchar (400),
                          [Group] smallint, [Line] smallint, [Order] smallint, TruvaID integer, GroupCode varchar (20), [Category] smallint, [Level] smallint, [Status] smallint, [IconID] smallint,
                          INDEX IX10 CLUSTERED ([CaptionID]),
                          INDEX IX11 NONCLUSTERED ([CaptionType]),
                          INDEX IX12 NONCLUSTERED ([CaptionName]),
                          INDEX IX13 NONCLUSTERED ([CaptionUser])
                          ) 

    DECLARE @CaptionOut [int] = -1
    DECLARE @CaptionType [smallint] = -1
    DECLARE @CapGroup [smallint] = -1
    DECLARE @CapLines [smallint] = -1
    DECLARE @CapOrder [smallint] = -1
    DECLARE @Category [smallint] = -1
    DECLARE @Level    [smallint] = -1
    DECLARE @MaxLines [smallint] = -1
    DECLARE @MaxOrder [smallint] = -1
    DECLARE @MaxCategory [smallint] = -1
    DECLARE @MaxLevel    [smallint] = -1
    INSERT INTO @tvtLabelOrg 
      SELECT
               [CaptionID]
              ,[CaptionType]
              ,[CaptionCode]
              ,ISNULL((SELECT [name] FROM OPENJSON([CaptionName], N'$.names') WITH ([name] [nvarchar] (240), [code]  [varchar] (3)) WHERE [code] = 'EN'), '') AS [CaptionName]
              ,ISNULL((SELECT [name] FROM OPENJSON([CaptionName], N'$.names') WITH ([name] [nvarchar] (240), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CaptionUser]
              ,ISNULL((SELECT [name] FROM OPENJSON([CaptionHint], N'$.names') WITH ([name] [nvarchar] (400), [code]  [varchar] (3)) WHERE [code] = ''+@Language+''), '') AS [CaptionHint] 
              ,[Group]
              ,[Lines]
              ,[Order]
              ,[TruvaID]
              ,[GroupCode]
              ,[Category]
              ,[Level]
              ,[Status]
              ,[IconID]
               FROM [system].[Captions] WITH (NOLOCK)
      WHERE    [CaptionType]  = 1003
--      AND      [CaptionType]  = 1003
--      AND      [Group]       >= 0
--      AND      [Line]        >= 0
--      AND      [Order]       >= 0
--      AND      [Category]    >= 0
--      AND      [Level]       >= 0
      AND      [Status]      >= 0
      AND      [Active]     = 1
--	SELECT * FROM @tvtLabelOrg ORDER BY [Group], [Line], [Order], [CaptionID]
-----------------
   WHILE @Options <= 236
   BEGIN
  	  IF @Options =   1 SELECT @Request = 'Icons' ELSE 
      IF @Options =   2 SELECT @Request = 'Days' ELSE 
      IF @Options =   3 SELECT @Request = 'Months' ELSE 
      IF @Options =   4 SELECT @Request = 'Numbers' ELSE 
      IF @Options =   5 SELECT @Request = 'YesNo' ELSE 
      IF @Options =   6 SELECT @Request = 'NoYes' ELSE 
      IF @Options =   7 SELECT @Request = 'InactiveActive' ELSE 
      IF @Options =   8 SELECT @Request = 'DisableEnable' ELSE 
      IF @Options =   9 SELECT @Request = 'EditorTypes' ELSE 
      IF @Options =  10 SELECT @Request = 'PersonRoles' ELSE 
      IF @Options =  11 SELECT @Request = 'TruvaStyles' ELSE 
      IF @Options =  12 SELECT @Request = 'UserRights' ELSE 
      IF @Options =  13 SELECT @Request = 'ContractTypes' ELSE 
      IF @Options =  14 SELECT @Request = 'Gender' ELSE 
      IF @Options =  15 SELECT @Request = 'PaxTitle' ELSE 
      IF @Options =  16 SELECT @Request = 'PaxTypes' ELSE 
      IF @Options =  17 SELECT @Request = 'RateType' ELSE 
      IF @Options =  18 SELECT @Request = 'AllotmentType' ELSE 
      IF @Options =  19 SELECT @Request = 'RateDuration' ELSE 
      IF @Options =  20 SELECT @Request = 'RestaurantReservation' ELSE 
      IF @Options =  21 SELECT @Request = 'RestaurantCategory' ELSE 
      IF @Options =  22 SELECT @Request = 'PlaceCategory' ELSE 
      IF @Options =  23 SELECT @Request = 'PlaceType' ELSE 
      IF @Options =  24 SELECT @Request = 'TransferDirection' ELSE 
      IF @Options =  25 SELECT @Request = 'OperationJobTypes' ELSE 
      IF @Options =  26 SELECT @Request = 'OperationJobTypesExtra' ELSE 
      IF @Options =  27 SELECT @Request = 'OperationTours' ELSE 
      IF @Options =  28 SELECT @Request = 'OperationDirection' ELSE 
      IF @Options =  29 SELECT @Request = 'OperationAction' ELSE 
      IF @Options =  30 SELECT @Request = 'VehicleCategory' ELSE 
      IF @Options =  31 SELECT @Request = 'FlightPlanType' ELSE 
      IF @Options =  32 SELECT @Request = 'TransportationClass' ELSE 
      IF @Options =  33 SELECT @Request = 'VehicleOperation' ELSE 
      IF @Options =  34 SELECT @Request = 'CompanyRoles' ELSE 
      IF @Options =  35 SELECT @Request = 'ProductTypes' ELSE 
      IF @Options =  36 SELECT @Request = 'ProductTypesOther' ELSE 
      IF @Options =  37 SELECT @Request = 'AccomodationTypes' ELSE 
      IF @Options =  38 SELECT @Request = 'BookingStyle' ELSE 
      IF @Options =  39 SELECT @Request = 'SellingStyle' ELSE 
      IF @Options =  40 SELECT @Request = 'SystemManuel' ELSE 
      IF @Options =  41 SELECT @Request = 'ReceiptFormat' ELSE 
      IF @Options =  42 SELECT @Request = 'ReceiptOrderingType' ELSE 
      IF @Options =  43 SELECT @Request = 'ExchangeRateTypes' ELSE 
      IF @Options =  44 SELECT @Request = 'WorkingDateCheck' ELSE 
      IF @Options =  45 SELECT @Request = 'TourOperation' ELSE 
      IF @Options =  46 SELECT @Request = 'TourOperationDates' ELSE 
      IF @Options =  47 SELECT @Request = 'AccountingOnline' ELSE 
      IF @Options =  48 SELECT @Request = 'EInvoiceStatus' ELSE 
      IF @Options =  49 SELECT @Request = 'EInvoiceSendingStatus' ELSE 
      IF @Options =  50 SELECT @Request = 'EJournalTypes' ELSE 
      IF @Options =  51 SELECT @Request = 'JournalBookStyles' ELSE 
      IF @Options =  52 SELECT @Request = 'AccountingType' ELSE 
      IF @Options =  53 SELECT @Request = 'ReceiptTypes' ELSE 
      IF @Options =  54 SELECT @Request = 'DocumentTypes' ELSE 
      IF @Options =  55 SELECT @Request = 'CurrencyFollow' ELSE 
      IF @Options =  56 SELECT @Request = 'FinancialStatements' ELSE 
      IF @Options =  57 SELECT @Request = 'MonthsAll' ELSE 
      IF @Options =  58 SELECT @Request = 'CompanyRolesA' ELSE 
      IF @Options =  59 SELECT @Request = 'ProductTypeAll' ELSE 
      IF @Options =  60 SELECT @Request = 'InvoiceTypesAll' ELSE 
      IF @Options =  61 SELECT @Request = 'CompanyPaymentType' ELSE 
      IF @Options =  62 SELECT @Request = 'HotelPaymentMethod' ELSE 
      IF @Options =  63 SELECT @Request = 'BalanceType' ELSE 
      IF @Options =  64 SELECT @Request = 'StatementType' ELSE 
      IF @Options =  65 SELECT @Request = 'ColumnType' ELSE 
      IF @Options =  66 SELECT @Request = 'AccountStatus' ELSE 
      IF @Options =  67 SELECT @Request = 'AccountOperations' ELSE 
      IF @Options =  70 SELECT @Request = 'ContractUsage' ELSE 
      IF @Options =  71 SELECT @Request = 'CalculationMethod' ELSE 
      IF @Options =  72 SELECT @Request = 'PaymentType' ELSE 
      IF @Options =  73 SELECT @Request = 'DurationType' ELSE 
      IF @Options =  74 SELECT @Request = 'PaymentDayType' ELSE 
      IF @Options =  75 SELECT @Request = 'SalesDateRestriction' ELSE 
      IF @Options =  76 SELECT @Request = 'ApplicationStyle' ELSE 
      IF @Options =  77 SELECT @Request = 'AmountTypes' ELSE 
      IF @Options =  78 SELECT @Request = 'AmountTypesAll' ELSE 
      IF @Options =  79 SELECT @Request = 'AmountAffecting' ELSE 
      IF @Options =  80 SELECT @Request = 'PercentAffecting' ELSE 
      IF @Options =  81 SELECT @Request = 'SupplementTypes' ELSE 
      IF @Options =  82 SELECT @Request = 'SupplementEBTypes' ELSE 
      IF @Options =  83 SELECT @Request = 'SupplementDiffTypes' ELSE 
      IF @Options =  84 SELECT @Request = 'SupplementOthers' ELSE 
      IF @Options =  85 SELECT @Request = 'SupplementRevisions' ELSE 
      IF @Options =  86 SELECT @Request = 'SupplementDayTypes' ELSE 
      IF @Options =  87 SELECT @Request = 'SupplementDayOptions' ELSE 
      IF @Options =  88 SELECT @Request = 'EarlyBookingTypes' ELSE 
      IF @Options =  89 SELECT @Request = 'CompulsoryTypes' ELSE 
      IF @Options =  90 SELECT @Request = 'AllotmentManagement' ELSE 
      IF @Options =  91 SELECT @Request = 'ForecastTypes' ELSE 
      IF @Options =  92 SELECT @Request = 'ForecastTypesAll' ELSE 
      IF @Options =  93 SELECT @Request = 'PeriodChange' ELSE 
      IF @Options =  94 SELECT @Request = 'ContractCopyOps' ELSE 
      IF @Options =  95 SELECT @Request = 'RateCopyOptions' ELSE 
      IF @Options =  96 SELECT @Request = 'RateAffecting' ELSE 
      IF @Options =  97 SELECT @Request = 'BookingDirection' ELSE 
      IF @Options =  98 SELECT @Request = 'ReservationStatus' ELSE 
      IF @Options =  99 SELECT @Request = 'OperationStatsGroup' ELSE 
      IF @Options = 100 SELECT @Request = 'SettlementMains' ELSE 
      IF @Options = 101 SELECT @Request = 'SettlementTours' ELSE 
      IF @Options = 102 SELECT @Request = 'SettlementCurrent' ELSE 
      IF @Options = 103 SELECT @Request = 'SettlementCurrentOption' ELSE 
      IF @Options = 104 SELECT @Request = 'SettlementAdvance' ELSE 
      IF @Options = 105 SELECT @Request = 'SettlementAdvanceOption' ELSE 
      IF @Options = 106 SELECT @Request = 'InvoicesMainOption' ELSE 
      IF @Options = 107 SELECT @Request = 'InvoicesPrintOption' ELSE 
      IF @Options = 108 SELECT @Request = 'InvoicesControlOption' ELSE 
      IF @Options = 109 SELECT @Request = 'SettlementBooksControl' ELSE 
      IF @Options = 110 SELECT @Request = 'SettlementBooksSummary' ELSE 
      IF @Options = 111 SELECT @Request = 'VoucherInvoiceOptions' ELSE 
      IF @Options = 112 SELECT @Request = 'VoucherTransactionOptions' ELSE 
      IF @Options = 113 SELECT @Request = 'SettlementColumns' ELSE 
      IF @Options = 114 SELECT @Request = 'ReportOutput' ELSE 
      IF @Options = 115 SELECT @Request = 'ReportDetail' ELSE 
      IF @Options = 116 SELECT @Request = 'ReportNewPage' ELSE 
      IF @Options = 117 SELECT @Request = 'ReportColumnsRes' ELSE 
      IF @Options = 118 SELECT @Request = 'ReportColumnsTours' ELSE 
      IF @Options = 119 SELECT @Request = 'ReportDateTypes' ELSE 
      IF @Options = 120 SELECT @Request = 'ConfirmationStatus' ELSE 
      IF @Options = 121 SELECT @Request = 'WebConfirmationStatus' ELSE 
      IF @Options = 122 SELECT @Request = 'ReservationSpecial' ELSE 
      IF @Options = 123 SELECT @Request = 'ModificationReason' ELSE 
      IF @Options = 124 SELECT @Request = 'TurboEBOptions' ELSE 
      IF @Options = 125 SELECT @Request = 'WebTransactions' ELSE 
      IF @Options = 126 SELECT @Request = 'DataErrorTypes' ELSE 
      IF @Options = 127 SELECT @Request = 'DataListSorting' ELSE 
      IF @Options = 128 SELECT @Request = 'DataTransferLists' ELSE 
      IF @Options = 129 SELECT @Request = 'TrialBalanceLevel' ELSE 
      IF @Options = 130 SELECT @Request = 'TrialBalanceLevelAll' ELSE 
      IF @Options = 131 SELECT @Request = 'AmountZero' ELSE 
      IF @Options = 132 SELECT @Request = 'AmountBuySell' ELSE 
      IF @Options = 133 SELECT @Request = 'HandlingCalculation' ELSE 
      IF @Options = 134 SELECT @Request = 'TransferCostCalculation' ELSE 
      IF @Options = 135 SELECT @Request = 'ToursCostCalculation' ELSE 
      IF @Options = 136 SELECT @Request = 'ToursRateType' ELSE 
      IF @Options = 137 SELECT @Request = 'TransferSaleCalculation' ELSE 
      IF @Options = 138 SELECT @Request = 'TransferPlanInfo' ELSE 
      IF @Options = 139 SELECT @Request = 'TransferClass' ELSE 
      IF @Options = 140 SELECT @Request = 'FlightChangeOptions' ELSE 
      IF @Options = 141 SELECT @Request = 'TransactionType' ELSE 
      IF @Options = 142 SELECT @Request = 'TransactionTypeEx' ELSE 
      IF @Options = 143 SELECT @Request = 'TransactionExtra' ELSE 
      IF @Options = 144 SELECT @Request = 'ServiceInvoicing' ELSE 
      IF @Options = 145 SELECT @Request = 'Multiply' ELSE 
      IF @Options = 146 SELECT @Request = 'ReceivedPaid' ELSE
      IF @Options = 147 SELECT @Request = 'PreTypePayment' ELSE
      IF @Options = 148 SELECT @Request = 'ReductionPolicy' ELSE
      IF @Options = 149 SELECT @Request = 'CurrentPaymentTypes' ELSE
      IF @Options = 150 SELECT @Request = 'TransactionReceiptTypes' ELSE
      IF @Options = 151 SELECT @Request = 'IFormatDetail' ELSE
      IF @Options = 152 SELECT @Request = 'InvoiceType2' ELSE
      IF @Options = 153 SELECT @Request = 'AccountList' ELSE
      IF @Options = 154 SELECT @Request = 'BalanceStatus' ELSE
      IF @Options = 155 SELECT @Request = 'BalanceSelect' ELSE
      IF @Options = 156 SELECT @Request = 'AccountingCRCB' ELSE
      IF @Options = 157 SELECT @Request = 'AccountingReceiptTrans' ELSE
      IF @Options = 158 SELECT @Request = 'ModificationDescriptions' ELSE
      IF @Options = 159 SELECT @Request = 'LockStatus' ELSE
      IF @Options = 160 SELECT @Request = 'AmountComparison' ELSE 
      IF @Options = 161 SELECT @Request = 'PriceRates' ELSE 
      IF @Options = 162 SELECT @Request = 'DateTypeChange' ELSE 
      IF @Options = 163 SELECT @Request = 'RezFormPrintSelection' ELSE 
      IF @Options = 164 SELECT @Request = 'TourMenuTypes' ELSE 
      IF @Options = 165 SELECT @Request = 'TourSellingTypes' ELSE 
      IF @Options = 166 SELECT @Request = 'TourPaymentTypes' ELSE 
      IF @Options = 167 SELECT @Request = 'TourPaymentTypesAll' ELSE 
      IF @Options = 168 SELECT @Request = 'InvoicingPolicy' ELSE 
      IF @Options = 169 SELECT @Request = 'ReceivedGiven' ELSE 
      IF @Options = 170 SELECT @Request = 'TakenMethod' ELSE 
      IF @Options = 171 SELECT @Request = 'SPOStats' ELSE 
      IF @Options = 172 SELECT @Request = 'StopOpenSale' ELSE 
      IF @Options = 173 SELECT @Request = 'AllotmentUpdate' ELSE 
      IF @Options = 174 SELECT @Request = 'DataServicesCommon' ELSE 
      IF @Options = 175 SELECT @Request = 'DataServicesContract' ELSE 
      IF @Options = 176 SELECT @Request = 'DataServicesFormat' ELSE 
      IF @Options = 177 SELECT @Request = 'ContractOperatorUsage' ELSE 
      IF @Options = 178 SELECT @Request = 'ContractMarkUp' ELSE 
      IF @Options = 179 SELECT @Request = 'WeekDayTypes' ELSE 
      IF @Options = 180 SELECT @Request = 'SpecialApplications' ELSE 
      IF @Options = 181 SELECT @Request = 'DateTypeReservation' ELSE 
      IF @Options = 182 SELECT @Request = 'WithHolding' ELSE 
      IF @Options = 183 SELECT @Request = 'RecordType' ELSE 
      IF @Options = 184 SELECT @Request = 'TransactionType' ELSE 
      IF @Options = 185 SELECT @Request = 'TransactionStatus' ELSE 
      IF @Options = 186 SELECT @Request = 'RequestCodes' ELSE 
      IF @Options = 187 SELECT @Request = 'EJournalPrep' ELSE 
      IF @Options = 188 SELECT @Request = 'LabelTypes' ELSE 
      IF @Options = 189 SELECT @Request = 'MessageTypes' ELSE 
      IF @Options = 190 SELECT @Request = 'FormTypes' ELSE 
      IF @Options = 191 SELECT @Request = 'ModuleTypes' ELSE
      IF @Options = 192 SELECT @Request = 'HotelPositions' ELSE
      IF @Options = 193 SELECT @Request = 'ChildCalculation' ELSE
      IF @Options = 194 SELECT @Request = 'OperatorTypes' ELSE
      IF @Options = 195 SELECT @Request = 'ContractStatus' ELSE
      IF @Options = 196 SELECT @Request = 'NoteTypes' ELSE
      IF @Options = 197 SELECT @Request = 'NoteCategories' ELSE
      IF @Options = 198 SELECT @Request = 'NotePermissions' ELSE
      IF @Options = 199 SELECT @Request = 'SearchHeaders' ELSE
      IF @Options = 200 SELECT @Request = 'UserLevels' ELSE
      IF @Options = 201 SELECT @Request = 'PermissionMethods' ELSE
      IF @Options = 202 SELECT @Request = 'DefaultCombinations' ELSE
      IF @Options = 203 SELECT @Request = 'AllotmentShares' ELSE
      IF @Options = 204 SELECT @Request = 'WeekdayOptions' ELSE
      IF @Options = 205 SELECT @Request = 'PromoCombinations' ELSE
      IF @Options = 206 SELECT @Request = 'ContractTransactions' ELSE
      IF @Options = 207 SELECT @Request = 'CreationMethods' ELSE
      IF @Options = 208 SELECT @Request = 'DetailedPromotions' ELSE
      IF @Options = 209 SELECT @Request = 'HotelWebStatus' ELSE
      IF @Options = 210 SELECT @Request = 'RecordStatus' ELSE
      IF @Options = 211 SELECT @Request = 'WebViewStatus' ELSE
      IF @Options = 212 SELECT @Request = 'ChildOptions' ELSE
      IF @Options = 213 SELECT @Request = 'YieldManagement' ELSE
      IF @Options = 214 SELECT @Request = 'AllotmentOptions' ELSE
      IF @Options = 215 SELECT @Request = 'StopSalesReasons' ELSE
      IF @Options = 216 SELECT @Request = 'KeepsTableTypes' ELSE
      IF @Options = 217 SELECT @Request = 'DateCheck' ELSE
      IF @Options = 218 SELECT @Request = 'ReceiptLayout' ELSE
      IF @Options = 219 SELECT @Request = 'JournalPaymentType' ELSE 
      IF @Options = 220 SELECT @Request = 'PromotionStatus' ELSE
      IF @Options = 221 SELECT @Request = 'StopSalesOptions' ELSE
      IF @Options = 222 SELECT @Request = 'RecordAvailability' ELSE
      IF @Options = 223 SELECT @Request = 'JournalAccountType' ELSE
      IF @Options = 224 SELECT @Request = 'ContractSystemStatus' ELSE
      IF @Options = 225 SELECT @Request = 'InvoicingTypes' ELSE
      IF @Options = 226 SELECT @Request = 'OpenSalesOptions' ELSE
	    IF @Options = 227 SELECT @Request = 'StopSalesStatus' ELSE
	    IF @Options = 228 SELECT @Request = 'ArtisanCompanyRoles' ELSE
	    IF @Options = 229 SELECT @Request = 'ArtisanProductGroups' ELSE
	    IF @Options = 230 SELECT @Request = 'CopyableYieldManagement' ELSE
	    IF @Options = 231 SELECT @Request = 'OperationPersons' ELSE
	    IF @Options = 232 SELECT @Request = 'TransferPolicy'  ELSE
	    IF @Options = 233 SELECT @Request = 'VehicleUsage'  ELSE 
	    IF @Options = 234 SELECT @Request = 'TransferPromotionTypes' ELSE 
	    IF @Options = 235 SELECT @Request = 'OperationContractTypes' ELSE
	    IF @Options = 236 SELECT @Request = 'DiscountMethods'
      
	    IF @Request <> ''
	    BEGIN
	      DELETE FROM @tvtLabelEx
----------------

        EXEC [system].[GetCapLabels]  0,  @Request, @CaptionOut OUTPUT, @CaptionType OUTPUT, @CapGroup OUTPUT, @CapLines OUTPUT, @MaxLines OUTPUT,
	        @CapOrder OUTPUT, @MaxOrder OUTPUT, @Category OUTPUT, @MaxCategory OUTPUT, @Level OUTPUT, @MaxLevel OUTPUT

        INSERT INTO @tvtLabelEx 
          SELECT
                   [CaptionID],
                   [CaptionType],
                   [CaptionCode],
                   [CaptionName],
                   [CaptionUser],
                   [CaptionHint],
                   [Group],
                   [Line],
                   [Order],
	               [TruvaID],
                   [GroupCode],
                   [Category],
                   [Level],
                   [Status],
                   [IconID]
                   FROM @tvtLabelOrg
          WHERE  ( [Group]  = @CapGroup OR @CapGroup = -1)
          AND   (( [Line]  >= @CapLines AND [Line]  <= @MaxLines)    OR @CapLines = -1)
          AND   (( @Request = 'SupplementEBTypes' AND [CaptionID] = 23841) OR   -- 2026-10-23 (kullanici: Opaque ayri sekme degil, EB ekranindaki Kategori secimine): Opaque EB kategorisinde
                 ( @Request = 'SupplementOthers' AND [Order] IN (8, 9, 10, 18, 19)) OR
		         ( @Request = 'PromotionStatus' AND [Order] IN (1, 3 )) OR
		        (@Request NOT IN ('SupplementOthers', 'PromotionStatus') AND ( [Order] >= @CapOrder AND [Order] <= @MaxOrder) OR @CapOrder = -1))
          AND   (( [Category]     >= @Category AND [Category]     <= @MaxCategory) OR @Category = -1)
          AND   (( [Level]        >= @Level    AND [Level]        <= @MaxLevel)    OR @Level    = -1)
          AND    ( [Status]        = 1 )
          

	    INSERT INTO @tvtLabels SELECT  CaptionID, CaptionName, CaptionUser, CaptionHint, CaptionCode,
                          [Group], [Line], [Order], TruvaID, (ROW_NUMBER() OVER ( ORDER BY [Group], [Line], [Order])), [Level], [Status], [IconID], @Options, @Request FROM @tvtLabelEx
      END   
	    SELECT @Options = @Options + 1
    END
  	SELECT * FROM @tvtLabels ORDER BY [GroupLine], [GroupName], [Group], [Line], [Order], [CaptionID]
  END TRY
  BEGIN CATCH
    EXECUTE [system].[ErrorLoger]
  END CATCH
END
GO

