/* 008_label_set_records.sql  -  Seçim listesi (label set) tanımlarının caption kaydı olarak eklenmesi.

   Eski [system].[GetLabelSets] yordamındaki her set için [system].[Captions] tablosuna bir kayıt eklenir:
     [CaptionType] = 1003
     [Group]       = 1000
     [Lines]       = 1003
     [Order]       = set numarası (eski yordamdaki @Options: 2 .. 236)
     [CaptionName] = set adı (eski yordamdaki @Request; İngilizce ve Türkçe metne aynı ad yazılır)
   Kayıt numarası [system].[CaptionID] sequence'inden (kolonun varsayılanı) alınır; [CaptionCode] = 'CAP' + numara
   ([system].[CrudCaptions] ile aynı kural). Diğer kolonlar tablonun varsayılanlarıyla dolar.

   232 set eklenir. Eski döngüdeki şu numaralar bilerek alınmamıştır:
     1          Icons: döngü 2'den başladığı için hiç dönmüyordu.
     68, 69     tanımsız: eski yordam bu turlarda bir önceki seti (AccountOperations) yeniden döndürüyordu.
     184        TransactionType: 141 ile aynı ad; ad bir kez eklenir (141).
   Script tekrar çalıştırılabilir: aynı [Group] + [Lines] + [Order] değerinde aktif kayıt varsa eklemez. */

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- [CaptionID] kolonun varsayılanından (sequence) gelir; [CaptionCode] aşağıda numaradan üretilir.
INSERT INTO [system].[Captions]
    ([CaptionType], [CaptionName], [Group], [Lines], [Order])
SELECT 1003,
       CONCAT(N'{"names":[{"code":"EN","name":"', V.[SetName], N'"},{"code":"TR","name":"', V.[SetName], N'"}]}'),
       1000,
       1003,
       V.[SetNo]
FROM  (VALUES
            (  2, N'Days'), (  3, N'Months'), (  4, N'Numbers'),
            (  5, N'YesNo'), (  6, N'NoYes'), (  7, N'InactiveActive'),
            (  8, N'DisableEnable'), (  9, N'EditorTypes'), ( 10, N'PersonRoles'),
            ( 11, N'TruvaStyles'), ( 12, N'UserRights'), ( 13, N'ContractTypes'),
            ( 14, N'Gender'), ( 15, N'PaxTitle'), ( 16, N'PaxTypes'),
            ( 17, N'RateType'), ( 18, N'AllotmentType'), ( 19, N'RateDuration'),
            ( 20, N'RestaurantReservation'), ( 21, N'RestaurantCategory'), ( 22, N'PlaceCategory'),
            ( 23, N'PlaceType'), ( 24, N'TransferDirection'), ( 25, N'OperationJobTypes'),
            ( 26, N'OperationJobTypesExtra'), ( 27, N'OperationTours'), ( 28, N'OperationDirection'),
            ( 29, N'OperationAction'), ( 30, N'VehicleCategory'), ( 31, N'FlightPlanType'),
            ( 32, N'TransportationClass'), ( 33, N'VehicleOperation'), ( 34, N'CompanyRoles'),
            ( 35, N'ProductTypes'), ( 36, N'ProductTypesOther'), ( 37, N'AccomodationTypes'),
            ( 38, N'BookingStyle'), ( 39, N'SellingStyle'), ( 40, N'SystemManuel'),
            ( 41, N'ReceiptFormat'), ( 42, N'ReceiptOrderingType'), ( 43, N'ExchangeRateTypes'),
            ( 44, N'WorkingDateCheck'), ( 45, N'TourOperation'), ( 46, N'TourOperationDates'),
            ( 47, N'AccountingOnline'), ( 48, N'EInvoiceStatus'), ( 49, N'EInvoiceSendingStatus'),
            ( 50, N'EJournalTypes'), ( 51, N'JournalBookStyles'), ( 52, N'AccountingType'),
            ( 53, N'ReceiptTypes'), ( 54, N'DocumentTypes'), ( 55, N'CurrencyFollow'),
            ( 56, N'FinancialStatements'), ( 57, N'MonthsAll'), ( 58, N'CompanyRolesA'),
            ( 59, N'ProductTypeAll'), ( 60, N'InvoiceTypesAll'), ( 61, N'CompanyPaymentType'),
            ( 62, N'HotelPaymentMethod'), ( 63, N'BalanceType'), ( 64, N'StatementType'),
            ( 65, N'ColumnType'), ( 66, N'AccountStatus'), ( 67, N'AccountOperations'),
            ( 70, N'ContractUsage'), ( 71, N'CalculationMethod'), ( 72, N'PaymentType'),
            ( 73, N'DurationType'), ( 74, N'PaymentDayType'), ( 75, N'SalesDateRestriction'),
            ( 76, N'ApplicationStyle'), ( 77, N'AmountTypes'), ( 78, N'AmountTypesAll'),
            ( 79, N'AmountAffecting'), ( 80, N'PercentAffecting'), ( 81, N'SupplementTypes'),
            ( 82, N'SupplementEBTypes'), ( 83, N'SupplementDiffTypes'), ( 84, N'SupplementOthers'),
            ( 85, N'SupplementRevisions'), ( 86, N'SupplementDayTypes'), ( 87, N'SupplementDayOptions'),
            ( 88, N'EarlyBookingTypes'), ( 89, N'CompulsoryTypes'), ( 90, N'AllotmentManagement'),
            ( 91, N'ForecastTypes'), ( 92, N'ForecastTypesAll'), ( 93, N'PeriodChange'),
            ( 94, N'ContractCopyOps'), ( 95, N'RateCopyOptions'), ( 96, N'RateAffecting'),
            ( 97, N'BookingDirection'), ( 98, N'ReservationStatus'), ( 99, N'OperationStatsGroup'),
            (100, N'SettlementMains'), (101, N'SettlementTours'), (102, N'SettlementCurrent'),
            (103, N'SettlementCurrentOption'), (104, N'SettlementAdvance'), (105, N'SettlementAdvanceOption'),
            (106, N'InvoicesMainOption'), (107, N'InvoicesPrintOption'), (108, N'InvoicesControlOption'),
            (109, N'SettlementBooksControl'), (110, N'SettlementBooksSummary'), (111, N'VoucherInvoiceOptions'),
            (112, N'VoucherTransactionOptions'), (113, N'SettlementColumns'), (114, N'ReportOutput'),
            (115, N'ReportDetail'), (116, N'ReportNewPage'), (117, N'ReportColumnsRes'),
            (118, N'ReportColumnsTours'), (119, N'ReportDateTypes'), (120, N'ConfirmationStatus'),
            (121, N'WebConfirmationStatus'), (122, N'ReservationSpecial'), (123, N'ModificationReason'),
            (124, N'TurboEBOptions'), (125, N'WebTransactions'), (126, N'DataErrorTypes'),
            (127, N'DataListSorting'), (128, N'DataTransferLists'), (129, N'TrialBalanceLevel'),
            (130, N'TrialBalanceLevelAll'), (131, N'AmountZero'), (132, N'AmountBuySell'),
            (133, N'HandlingCalculation'), (134, N'TransferCostCalculation'), (135, N'ToursCostCalculation'),
            (136, N'ToursRateType'), (137, N'TransferSaleCalculation'), (138, N'TransferPlanInfo'),
            (139, N'TransferClass'), (140, N'FlightChangeOptions'), (141, N'TransactionType'),
            (142, N'TransactionTypeEx'), (143, N'TransactionExtra'), (144, N'ServiceInvoicing'),
            (145, N'Multiply'), (146, N'ReceivedPaid'), (147, N'PreTypePayment'),
            (148, N'ReductionPolicy'), (149, N'CurrentPaymentTypes'), (150, N'TransactionReceiptTypes'),
            (151, N'IFormatDetail'), (152, N'InvoiceType2'), (153, N'AccountList'),
            (154, N'BalanceStatus'), (155, N'BalanceSelect'), (156, N'AccountingCRCB'),
            (157, N'AccountingReceiptTrans'), (158, N'ModificationDescriptions'), (159, N'LockStatus'),
            (160, N'AmountComparison'), (161, N'PriceRates'), (162, N'DateTypeChange'),
            (163, N'RezFormPrintSelection'), (164, N'TourMenuTypes'), (165, N'TourSellingTypes'),
            (166, N'TourPaymentTypes'), (167, N'TourPaymentTypesAll'), (168, N'InvoicingPolicy'),
            (169, N'ReceivedGiven'), (170, N'TakenMethod'), (171, N'SPOStats'),
            (172, N'StopOpenSale'), (173, N'AllotmentUpdate'), (174, N'DataServicesCommon'),
            (175, N'DataServicesContract'), (176, N'DataServicesFormat'), (177, N'ContractOperatorUsage'),
            (178, N'ContractMarkUp'), (179, N'WeekDayTypes'), (180, N'SpecialApplications'),
            (181, N'DateTypeReservation'), (182, N'WithHolding'), (183, N'RecordType'),
            (185, N'TransactionStatus'), (186, N'RequestCodes'), (187, N'EJournalPrep'),
            (188, N'LabelTypes'), (189, N'MessageTypes'), (190, N'FormTypes'),
            (191, N'ModuleTypes'), (192, N'HotelPositions'), (193, N'ChildCalculation'),
            (194, N'OperatorTypes'), (195, N'ContractStatus'), (196, N'NoteTypes'),
            (197, N'NoteCategories'), (198, N'NotePermissions'), (199, N'SearchHeaders'),
            (200, N'UserLevels'), (201, N'PermissionMethods'), (202, N'DefaultCombinations'),
            (203, N'AllotmentShares'), (204, N'WeekdayOptions'), (205, N'PromoCombinations'),
            (206, N'ContractTransactions'), (207, N'CreationMethods'), (208, N'DetailedPromotions'),
            (209, N'HotelWebStatus'), (210, N'RecordStatus'), (211, N'WebViewStatus'),
            (212, N'ChildOptions'), (213, N'YieldManagement'), (214, N'AllotmentOptions'),
            (215, N'StopSalesReasons'), (216, N'KeepsTableTypes'), (217, N'DateCheck'),
            (218, N'ReceiptLayout'), (219, N'JournalPaymentType'), (220, N'PromotionStatus'),
            (221, N'StopSalesOptions'), (222, N'RecordAvailability'), (223, N'JournalAccountType'),
            (224, N'ContractSystemStatus'), (225, N'InvoicingTypes'), (226, N'OpenSalesOptions'),
            (227, N'StopSalesStatus'), (228, N'ArtisanCompanyRoles'), (229, N'ArtisanProductGroups'),
            (230, N'CopyableYieldManagement'), (231, N'OperationPersons'), (232, N'TransferPolicy'),
            (233, N'VehicleUsage'), (234, N'TransferPromotionTypes'), (235, N'OperationContractTypes'),
            (236, N'DiscountMethods')
      ) AS V ([SetNo], [SetName])
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[Captions] AS C
                   WHERE  C.[CaptionType] = 1003
                   AND    C.[Group]       = 1000
                   AND    C.[Lines]       = 1003
                   AND    C.[Order]       = V.[SetNo]
                   AND    C.[Active]      = 1);

-- Kodu henüz verilmemiş set kayıtlarına 'CAP' + numara yazılır.
UPDATE [system].[Captions]
SET    [CaptionCode] = CONCAT('CAP', [CaptionID]),
       [IconId]      = 1361
WHERE  [CaptionType] = 1003
AND    [Group]       = 1000
AND    [Lines]       = 1003
AND    [Active]      = 1
AND    ISNULL([CaptionCode], '') = '';
GO

/* Kontrol (elle çalıştırılır): eklenen set kayıtları.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order] AS SetNo, N.TextEN AS SetName
FROM   [system].[Captions] AS C
CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS N
WHERE  C.[CaptionType] = 1003
AND    C.[Group]       = 1000
AND    C.[Lines]       = 1003
AND    C.[Active]      = 1
ORDER BY C.[Order];
*/
