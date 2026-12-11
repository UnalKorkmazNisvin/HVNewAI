/* 009_label_sets_column.sql  -  Seçim listeleri (label set'leri): tek kolon, tek SELECT.

   008_label_set_records.sql'den sonra çalıştırılır. İstemci setleri girişten sonra "entities/list"
   ucundan (labelsets) alır ve TLabelSets ile kullanır.

   ESKİ YAPI
     [system].[GetLabelSets]  : 2..236 arası 235 turluk WHILE döngüsü; her turda [system].[GetCapLabels]
                                çağrılır ve tablo değişkenine INSERT yapılır.
     [system].[GetCapLabels]  : set adı -> Group / Lines aralığı / Order aralığı eşlemesi, 2000 satırlık
                                IF ... ELSE IF zinciri olarak yordamın içinde yazılı.

   YENİ YAPI
     [system].[Captions].[LabelSets] : caption'ın girdiği setlerin ADLARI, virgülle ayrılmış.
                                       Örnek: 'Months,MonthsAll'. Hiçbir sete girmiyorsa NULL.
     [system].[GetLabelSetList]      : setlerin tamamını (ya da tek seti) TEK SELECT ile döndürür.
   Bir caption'ı bir sete eklemek ya da çıkarmak için bu kolona set adını yazmak / silmek yeterlidir;
   set içindeki sıra caption'ın [Group], [Lines], [Order] değerleridir. Ayrı bir eşleme tablosu yoktur.

   Eski yordamlara dokunulmaz; iki sonuç karşılaştırılabilir (dosyanın sonundaki sorgu).
   Script tekrar çalıştırılabilir: kolonu dolu olan caption'lara dokunmaz. */

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Captions sistem sürümlü (temporal) bir tablodur; kolon geçmiş tablosuna da kendiliğinden eklenir.
IF COL_LENGTH(N'[system].[Captions]', N'LabelSets') IS NULL
    ALTER TABLE [system].[Captions] ADD [LabelSets] varchar(400) NULL;
GO

/* İlk doldurma: eski yordamlardaki eşlemenin aynısı (29.11.2026 tarihli GetLabelSets + GetCapLabels'tan
   üretildi; 232 set, 235 aralık satırı). Yalnızca [LabelSets] kolonu boş (NULL) olan caption'lar
   doldurulur; elle değiştirilen değerlere dokunulmaz. Bir kez çalışması yeterlidir.
   Aralık kolonları: SetNo (eski @Options; yalnızca adların sırası için), SetName, Group, LinesFrom, LinesTo,
   OrderFrom, OrderTo, CaptionID. NULL = süzgeç yok. Aynı setin birden çok satırı olabilir
   (ör. SupplementOthers: Order 8-10 ve 18-19; SupplementEBTypes: Order 2-3 ve ayrıca 23841 numaralı kayıt). */
WITH Ranges AS
(
    SELECT V.[SetNo], V.[SetName], V.[Group], V.[LinesFrom], V.[LinesTo], V.[OrderFrom], V.[OrderTo], V.[CaptionID]
    FROM  (VALUES
            (  2, 'Days',                       1101,  1101,  1101,    1,    7,   NULL),
            (  3, 'Months',                     1101,  1102,  1102,    1,   12,   NULL),
            (  4, 'Numbers',                    1101,  1103,  1103,    1,   32,   NULL),
            (  5, 'YesNo',                      1000,  1002,  1002,    1,    2,   NULL),
            (  6, 'NoYes',                      1000,  1002,  1002,    3,    4,   NULL),
            (  7, 'InactiveActive',             1000,  1002,  1002,    7,    8,   NULL),
            (  8, 'DisableEnable',              1000,  1002,  1002,    9,   10,   NULL),
            (  9, 'EditorTypes',                1000,  1011,  1011,    1,    8,   NULL),
            ( 10, 'PersonRoles',                1000,  1012,  1012,    1,    8,   NULL),
            ( 11, 'TruvaStyles',                1000,  1013,  1013,    1,   42,   NULL),
            ( 12, 'UserRights',                 1000,  1052,  1052,    1,   13,   NULL),
            ( 13, 'ContractTypes',              2100,  1010,  1010,    1,    7,   NULL),
            ( 14, 'Gender',                     1105,  1105,  1105,    1,    2,   NULL),
            ( 15, 'PaxTitle',                   1105,  1106,  1106,    1,    4,   NULL),
            ( 16, 'PaxTypes',                   1105,  1107,  1107,    1,    4,   NULL),
            ( 17, 'RateType',                   2100,  1115,  1115,    1,   12,   NULL),
            ( 18, 'AllotmentType',              2100,  1200,  1200,    1,    4,   NULL),
            ( 19, 'RateDuration',               2100,  1190,  1190,    1,    5,   NULL),
            ( 20, 'RestaurantReservation',      NULL,  1500,  1500,    1,    2,   NULL),
            ( 21, 'RestaurantCategory',         NULL,  1500,  1500,    3,    9,   NULL),
            ( 22, 'PlaceCategory',              NULL,  1390,  1390,    1,    9,   NULL),
            ( 23, 'PlaceType',                  NULL,  1395,  1395,    1,    9,   NULL),
            ( 24, 'TransferDirection',          3500,  1055,  1055,    1,    3,   NULL),
            ( 25, 'OperationJobTypes',          3500,  1055,  1055,    1,   13,   NULL),
            ( 26, 'OperationJobTypesExtra',     3500,  1055,  1055,    8,   13,   NULL),
            ( 27, 'OperationTours',             3500,  1055,  1055,    4,    6,   NULL),
            ( 28, 'OperationDirection',         1000,   960,   960,    2,    3,   NULL),
            ( 29, 'OperationAction',            1000,   960,   960,    1,    4,   NULL),
            ( 30, 'VehicleCategory',            2100,  1250,  1250, NULL, NULL,   NULL),
            ( 31, 'FlightPlanType',             2100,  1240,  1240, NULL, NULL,   NULL),
            ( 32, 'TransportationClass',        2100,  1260,  1260, NULL, NULL,   NULL),
            ( 33, 'VehicleOperation',           2100,  2510,  2510,    1,    8,   NULL),
            ( 34, 'CompanyRoles',               1000,  1014,  1014,    1,   12,   NULL),
            ( 35, 'ProductTypes',               1000,  1015,  1015,    1,   12,   NULL),
            ( 36, 'ProductTypesOther',          1000,  1015,  1015,    7,   12,   NULL),
            ( 37, 'AccomodationTypes',          2100,  1020,  1020,    1,    5,   NULL),
            ( 38, 'BookingStyle',               1000,   200,   200,    1,    3,   NULL),
            ( 39, 'SellingStyle',               1000,   400,   400,   41,   45,   NULL),
            ( 40, 'SystemManuel',               4100,  1150,  1150,    1,    2,   NULL),
            ( 41, 'ReceiptFormat',              4100,  1160,  1160,  116,  118,   NULL),
            ( 42, 'ReceiptOrderingType',        4100,  1160,  1160,  111,  113,   NULL),
            ( 43, 'ExchangeRateTypes',          1000,   950,   950,  151,  154,   NULL),
            ( 44, 'WorkingDateCheck',           1000,   970,   970,  171,  173,   NULL),
            ( 45, 'TourOperation',              3300,  1010,  1010,    1,    5,   NULL),
            ( 46, 'TourOperationDates',         3300,  1021,  1021,    1,    2,   NULL),
            ( 47, 'AccountingOnline',           4150,  1030,  1030,    1,    8,   NULL),
            ( 48, 'EInvoiceStatus',             4100,  4170,  4170,    1,   11,   NULL),
            ( 49, 'EInvoiceSendingStatus',      4100,  4170,  4170,   12,   13,   NULL),
            ( 50, 'EJournalTypes',              4100,  4180,  4180,    2,    5,   NULL),
            ( 51, 'JournalBookStyles',          4100,  1175,  1175,   25,   27,   NULL),
            ( 52, 'AccountingType',             1003,  1005,  1005,  241,  246,   NULL),
            ( 53, 'ReceiptTypes',               4100,  1160,  1160,    1,    7,   NULL),
            ( 54, 'DocumentTypes',              4100,  1125,  1125,    1,    9,   NULL),
            ( 55, 'CurrencyFollow',             4100,  1050,  1050,   21,   24,   NULL),
            ( 56, 'FinancialStatements',        4100,  1315,  1315,    1,    7,   NULL),
            ( 57, 'MonthsAll',                  1101,  1102,  1102,    1,   13,   NULL),
            ( 58, 'CompanyRolesA',              1000,  1014,  1014,    1,    9,   NULL),
            ( 59, 'ProductTypeAll',             3100,  1008,  1008,    1,   29,   NULL),
            ( 60, 'InvoiceTypesAll',            3100,  1008,  1008,    1,   39,   NULL),
            ( 61, 'CompanyPaymentType',         4250,  1010,  1010,  217,  219,   NULL),
            ( 62, 'HotelPaymentMethod',         4250,  1010,  1010,  217,  218,   NULL),
            ( 63, 'BalanceType',                1003,  1005,  1005,  208,  210,   NULL),
            ( 64, 'StatementType',              1003,  1005,  1005,  231,  232,   NULL),
            ( 65, 'ColumnType',                 4100,  1140,  1140,    1,    5,   NULL),
            ( 66, 'AccountStatus',              4100,  1060,  1060,   11,   13,   NULL),
            ( 67, 'AccountOperations',          4150,  1011,  1011,    1,    4,   NULL),
            ( 70, 'ContractUsage',              2100,  1030,  1030,   11,   12,   NULL),
            ( 71, 'CalculationMethod',          2100,  1030,  1030,   16,   17,   NULL),
            ( 72, 'PaymentType',                2100,  1060,  1060,    7,    9,   NULL),
            ( 73, 'DurationType',               2100,  1190,  1190,    1,    3,   NULL),
            ( 74, 'PaymentDayType',             2100,  1060,  1060,   12,   14,   NULL),
            ( 75, 'SalesDateRestriction',       2100,  1030,  1030,  121,  125,   NULL),
            ( 76, 'ApplicationStyle',           2100,  1180,  1180,    1,    5,   NULL),
            ( 77, 'AmountTypes',                2100,  1150,  1150,    1,    3,   NULL),
            ( 78, 'AmountTypesAll',             2100,  1150,  1150,    1,    5,   NULL),
            ( 79, 'AmountAffecting',            2100,  1130,  1130,    1,   10,   NULL),
            ( 80, 'PercentAffecting',           2100,  1130,  1130,   11,   12,   NULL),
            ( 81, 'SupplementTypes',            2100,  1170,  1170,    1,   19,   NULL),
            ( 82, 'SupplementEBTypes',          2100,  1170,  1170,    2,    3,   NULL),
            ( 82, 'SupplementEBTypes',          2100,  1170,  1170, NULL, NULL,  23841),
            ( 83, 'SupplementDiffTypes',        2100,  1170,  1170,    4,    7,   NULL),
            ( 84, 'SupplementOthers',           2100,  1170,  1170,    8,   10,   NULL),
            ( 84, 'SupplementOthers',           2100,  1170,  1170,   18,   19,   NULL),
            ( 85, 'SupplementRevisions',        2100,  1170,  1170,   13,   15,   NULL),
            ( 86, 'SupplementDayTypes',         2100,  1140,  1140,    1,    4,   NULL),
            ( 87, 'SupplementDayOptions',       2100,  1155,  1155,    1,    5,   NULL),
            ( 88, 'EarlyBookingTypes',          2100,  1152,  1152,    1,    3,   NULL),
            ( 89, 'CompulsoryTypes',            2100,  1153,  1153,    1,    9,   NULL),
            ( 90, 'AllotmentManagement',        2100,  1201,  1201,    1,    4,   NULL),
            ( 91, 'ForecastTypes',              2100,  1205,  1205,    1,   18,   NULL),
            ( 92, 'ForecastTypesAll',           2100,  1205,  1205,    1,   18,   NULL),
            ( 93, 'PeriodChange',               2100,  1303,  1303,    1,    3,   NULL),
            ( 94, 'ContractCopyOps',            2150,  1011,  1011, NULL, NULL,   NULL),
            ( 95, 'RateCopyOptions',            2150,  1011,  1011,   11,   14,   NULL),
            ( 96, 'RateAffecting',              2150,  1011,  1011,   21,   22,   NULL),
            ( 97, 'BookingDirection',           1000,   960,   960,   11,   12,   NULL),
            ( 98, 'ReservationStatus',          1000,   300,   300,    1,    5,   NULL),
            ( 99, 'OperationStatsGroup',        3500,  3500,  3500,   31,   49,   NULL),
            (100, 'SettlementMains',            4250,  1005,  1005,    1,    4,   NULL),
            (101, 'SettlementTours',            4250,  1060,  1060,    1,    4,   NULL),
            (102, 'SettlementCurrent',          4250,  1021,  1021,    1,   10,   NULL),
            (103, 'SettlementCurrentOption',    4250,  1041,  1041,    1,   10,   NULL),
            (104, 'SettlementAdvance',          4250,  1022,  1022,    1,   10,   NULL),
            (105, 'SettlementAdvanceOption',    4250,  1042,  1042,    1,   10,   NULL),
            (106, 'InvoicesMainOption',         4250,  1057,  1057,    1,    5,   NULL),
            (107, 'InvoicesPrintOption',        4250,  1031,  1031,    1,    7,   NULL),
            (108, 'InvoicesControlOption',      4250,  1055,  1055,    1,    7,   NULL),
            (109, 'SettlementBooksControl',     4250,  1023,  1023,    1,   10,   NULL),
            (110, 'SettlementBooksSummary',     4250,  1024,  1024,    1,    5,   NULL),
            (111, 'VoucherInvoiceOptions',      4250,  1053,  1053,    1,    3,   NULL),
            (112, 'VoucherTransactionOptions',  4250,  1010,  1010,  151,  159,   NULL),
            (113, 'SettlementColumns',          4200,  1010,  1010,   31,   33,   NULL),
            (114, 'ReportOutput',               1007,  1021,  1021,    1,    7,   NULL),
            (115, 'ReportDetail',               1007,  1022,  1022,    1,    3,   NULL),
            (116, 'ReportNewPage',              1007,  1020,  1020,    1,    3,   NULL),
            (117, 'ReportColumnsRes',           1003,  1080,  1080,    1,   20,   NULL),
            (118, 'ReportColumnsTours',         1003,  1082,  1082,    1,    8,   NULL),
            (119, 'ReportDateTypes',            1003,  1080,  1080,    8,   11,   NULL),
            (120, 'ConfirmationStatus',         1000,   330,   330,    1,    3,   NULL),
            (121, 'WebConfirmationStatus',      3100,  1105,  1105,    1,    2,   NULL),
            (122, 'ReservationSpecial',         3100,  3125,  3125,    1,    5,   NULL),
            (123, 'ModificationReason',         3100,  1365,  1365,    1,   12,   NULL),
            (124, 'TurboEBOptions',             2100,  1141,  1141,    1,    2,   NULL),
            (125, 'WebTransactions',            3100,  1104,  1104,    1,    9,   NULL),
            (126, 'DataErrorTypes',             1000,   910,   910,    1,   19,   NULL),
            (127, 'DataListSorting',            1000,   920,   920,  131,  137,   NULL),
            (128, 'DataTransferLists',          3100,  3160,  3160,    1,    7,   NULL),
            (129, 'TrialBalanceLevel',          3150,  1101,  1101,    1,    3,   NULL),
            (130, 'TrialBalanceLevelAll',       3150,  1101,  1101,    1,   10,   NULL),
            (131, 'AmountZero',                 3150,  1021,  1021,    1,    3,   NULL),
            (132, 'AmountBuySell',              1007,  1009,  1009,    1,    6,   NULL),
            (133, 'HandlingCalculation',        2100,  1159,  1159,    1,    2,   NULL),
            (134, 'TransferCostCalculation',    3550,  1081,  1081,    1,    3,   NULL),
            (135, 'ToursCostCalculation',       2100,  1195,  1195,   11,   13,   NULL),
            (136, 'ToursRateType',              2100,  1195,  1195,   41,   43,   NULL),
            (137, 'TransferSaleCalculation',    3550,  1082,  1082,    1,    3,   NULL),
            (138, 'TransferPlanInfo',           3550,  1031,  1031,    0,    5,   NULL),
            (139, 'TransferClass',              3500,  1315,  1315,    1,    9,   NULL),
            (140, 'FlightChangeOptions',        3550,  1021,  1021,    1,    7,   NULL),
            (141, 'TransactionType',            4100,  1220,  1220,   11,   14,   NULL),
            (142, 'TransactionTypeEx',          4100,  1220,  1220,   23,   30,   NULL),
            (143, 'TransactionExtra',           4100,  1225,  1225,   11,   16,   NULL),
            (144, 'ServiceInvoicing',           4100,  1220,  1220,   17,   18,   NULL),
            (145, 'Multiply',                   4100,  1161,  1161,    1,    3,   NULL),
            (146, 'ReceivedPaid',               4100,  1250,  1250,    1,    2,   NULL),
            (147, 'PreTypePayment',             4100,  1250,  1250,   31,   32,   NULL),
            (148, 'ReductionPolicy',            4100,  1250,  1250,   41,   45,   NULL),
            (149, 'CurrentPaymentTypes',        4250,  1044,  1044,    1,    5,   NULL),
            (150, 'TransactionReceiptTypes',    4250,  1051,  1051,    1,    3,   NULL),
            (151, 'IFormatDetail',              4250,  1015,  1015,    1,   35,   NULL),
            (152, 'InvoiceType2',               3100,  1008,  1008,   20,   29,   NULL),
            (153, 'AccountList',                4100,  1050,  1050,   13,   14,   NULL),
            (154, 'BalanceStatus',              3150,  1102,  1102,    1,    4,   NULL),
            (155, 'BalanceSelect',              3150,  1103,  1104,    1,    6,   NULL),
            (156, 'AccountingCRCB',             4150,  1012,  1012,    1,    4,   NULL),
            (157, 'AccountingReceiptTrans',     4150,  1013,  1013,    1,   21,   NULL),
            (158, 'ModificationDescriptions',   3100,  1365,  1365,   13,   17,   NULL),
            (159, 'LockStatus',                 3100,  3130,  3130,    1,    3,   NULL),
            (160, 'AmountComparison',           3100,  3131,  3131,    1,    3,   NULL),
            (161, 'PriceRates',                 1350,  1169,  1169,   18,   19,   NULL),
            (162, 'DateTypeChange',             1007,  1012,  1012,    1,    3,   NULL),
            (163, 'RezFormPrintSelection',      3150,  1011,  1011,    1,    6,   NULL),
            (164, 'TourMenuTypes',              2100,  2500,  2500,    1,    9,   NULL),
            (165, 'TourSellingTypes',           2100,  1195,  1195,   17,   20,   NULL),
            (166, 'TourPaymentTypes',           4100,  1165,  1165,    2,    3,   NULL),
            (167, 'TourPaymentTypesAll',        4100,  1165,  1165,    1,    4,   NULL),
            (168, 'InvoicingPolicy',            3150,  1012,  1012,    1,    3,   NULL),
            (169, 'ReceivedGiven',              3100,  1010,  1010,   31,   32,   NULL),
            (170, 'TakenMethod',                2100,  1270,  1270,    1,    2,   NULL),
            (171, 'SPOStats',                   2100,  2630,  2630,    1,   10,   NULL),
            (172, 'StopOpenSale',               2100,  1201,  1201,    8,   10,   NULL),
            (173, 'AllotmentUpdate',            2100,  1201,  1201,    1,    4,   NULL),
            (174, 'DataServicesCommon',         3900,  1001,  1001,    1,   39,   NULL),
            (175, 'DataServicesContract',       3900,  1001,  1001,  101,  119,   NULL),
            (176, 'DataServicesFormat',         3900,  1001,  1001,  201,  239,   NULL),
            (177, 'ContractOperatorUsage',      2100,  1320,  1320,    1,    3,   NULL),
            (178, 'ContractMarkUp',             2100,  1325,  1325,    1,    3,   NULL),
            (179, 'WeekDayTypes',               2100,  1161,  1161,    1,    3,   NULL),
            (180, 'SpecialApplications',        2100,  1163,  1163,    1,    3,   NULL),
            (181, 'DateTypeReservation',        1007,  1024,  1024,    1,    3,   NULL),
            (182, 'WithHolding',                3100,  1020,  1020,    1,   29,   NULL),
            (183, 'RecordType',                 2100,  2110,  2110,    1,   10,   NULL),
            (185, 'TransactionStatus',          2100,  2112,  2112,    1,   10,   NULL),
            (186, 'RequestCodes',               2100,  2910,  2910,    1,   10,   NULL),
            (187, 'EJournalPrep',               4150,  1015,  1015,    1,   21,   NULL),
            (188, 'LabelTypes',                 1003,  1008,  1008,    1,    5,   NULL),
            (189, 'MessageTypes',               1003,  1007,  1007,    1,    7,   NULL),
            (190, 'FormTypes',                  1003,  1006,  1006,    1,    8,   NULL),
            (191, 'ModuleTypes',                1003,  1002,  1002,    1,    7,   NULL),
            (192, 'HotelPositions',             1300,  1133,  1133,    1,    9,   NULL),
            (193, 'ChildCalculation',           2100,  1070,  1070,    1,    6,   NULL),
            (194, 'OperatorTypes',              1003,  1011,  1011,    1,    8,   NULL),
            (195, 'ContractStatus',             2100,  1003,  1003,    1,    5,   NULL),
            (196, 'NoteTypes',                  1003,  1013,  1013,    1,    9,   NULL),
            (197, 'NoteCategories',             1003,  1014,  1014,    1,    9,   NULL),
            (198, 'NotePermissions',            1003,  1015,  1015,    1,    9,   NULL),
            (199, 'SearchHeaders',              1002,  1002,  1002,    1, 9999,   NULL),
            (200, 'UserLevels',                 1000,  1051,  1051,    1,  999,   NULL),
            (201, 'PermissionMethods',          1003,  1056,  1056,    1,  999,   NULL),
            (202, 'DefaultCombinations',        2100,  1145,  1145,    1,   19,   NULL),
            (203, 'AllotmentShares',            2100,  1200,  1200,    1,    3,   NULL),
            (204, 'WeekdayOptions',             2100,  1161,  1161,    1,    5,   NULL),
            (205, 'PromoCombinations',          2100,  1164,  1164,    1,    5,   NULL),
            (206, 'ContractTransactions',       2150,  1013,  1013,    1,    5,   NULL),
            (207, 'CreationMethods',            1000,   200,   200,    1,    5,   NULL),
            (208, 'DetailedPromotions',         2100,  1170,  1170,   13,   15,   NULL),
            (209, 'HotelWebStatus',             1000,   320,   320,    1,    3,   NULL),
            (210, 'RecordStatus',               1000,   340,   340,    1,    3,   NULL),
            (211, 'WebViewStatus',              3100,  1106,  1106,    1,    5,   NULL),
            (212, 'ChildOptions',               2100,  1199,  1199,    1,    5,   NULL),
            (213, 'YieldManagement',            2100,  1201,  1201,    1,   10,   NULL),
            (214, 'AllotmentOptions',           2100,  1201,  1201,    1,    4,   NULL),
            (215, 'StopSalesReasons',           2100,  2620,  2620,   11,   13,   NULL),
            (216, 'KeepsTableTypes',            4150,  1011,  1011,    1,    4,   NULL),
            (217, 'DateCheck',                  4100,  1301,  1301,    1,    3,   NULL),
            (218, 'ReceiptLayout',              1000,   980,   980,    1,    3,   NULL),
            (219, 'JournalPaymentType',         4100,  1127,  1127,    2,    6,   NULL),
            (220, 'PromotionStatus',            2100,  1003,  1003,    1,    1,   NULL),
            (220, 'PromotionStatus',            2100,  1003,  1003,    3,    3,   NULL),
            (221, 'StopSalesOptions',           2100,  1201,  1201,    8,   10,   NULL),
            (222, 'RecordAvailability',         2100,  1013,  1013,    1,    6,   NULL),
            (223, 'JournalAccountType',         4100,  1176,  1176,    1,    3,   NULL),
            (224, 'ContractSystemStatus',       2100,  1005,  1005,    1,    2,   NULL),
            (225, 'InvoicingTypes',             4100,  1203,  1203,    1,    2,   NULL),
            (226, 'OpenSalesOptions',           2100,  1201,  1201,    9,   10,   NULL),
            (227, 'StopSalesStatus',            1000,   330,   330,    1,    5,   NULL),
            (228, 'ArtisanCompanyRoles',        1000,  1017,  1017,    1,    5,   NULL),
            (229, 'ArtisanProductGroups',       1000,  1018,  1018,    1,    5,   NULL),
            (230, 'CopyableYieldManagement',    2100,  1201,  1201,    5,    8,   NULL),
            (231, 'OperationPersons',           1000,  1012,  1012,    2,    5,   NULL),
            (232, 'TransferPolicy',             3500,  1316,  1316,    1,    7,   NULL),
            (233, 'VehicleUsage',               2100,  2512,  2512,    1,    8,   NULL),
            (234, 'TransferPromotionTypes',     3550,  1024,  1024,    1,    2,   NULL),
            (235, 'OperationContractTypes',     1003,  1021,  1021,    1,    7,   NULL),
            (236, 'DiscountMethods',            3550,  1024,  1024,    1,    3,   NULL)
          ) AS V ([SetNo], [SetName], [Group], [LinesFrom], [LinesTo], [OrderFrom], [OrderTo], [CaptionID])
),
Members AS
(
    -- Caption aynı setin iki aralığına uysa da sete bir kez girer.
    SELECT C.[CaptionID], R.[SetName], MIN(R.[SetNo]) AS SetNo
    FROM   [system].[Captions] AS C
    INNER JOIN Ranges AS R
            ON  (R.[Group]     IS NULL OR C.[Group] = R.[Group])
            AND (R.[LinesFrom] IS NULL OR C.[Lines] BETWEEN R.[LinesFrom] AND R.[LinesTo])
            AND (R.[OrderFrom] IS NULL OR C.[Order] BETWEEN R.[OrderFrom] AND R.[OrderTo])
            AND (R.[CaptionID] IS NULL OR C.[CaptionID] = R.[CaptionID])
    WHERE  C.[CaptionType] = 1003
    GROUP BY C.[CaptionID], R.[SetName]
),
Lists AS
(
    SELECT M.[CaptionID], STRING_AGG(M.[SetName], ',') WITHIN GROUP (ORDER BY M.SetNo) AS Names
    FROM   Members AS M
    GROUP BY M.[CaptionID]
)
UPDATE C
SET    C.[LabelSets] = L.Names
FROM   [system].[Captions] AS C
INNER JOIN Lists AS L
        ON L.[CaptionID] = C.[CaptionID]
WHERE  C.[LabelSets] IS NULL;
GO

/* Seçim listelerinin tamamı (ya da @SetName verilirse tek set), TEK SELECT ile.
   Kolonlar eski [system].[GetLabelSets] ile aynıdır:
     CaptionName = İngilizce ad, CaptionUser = @Language dilindeki ad, CaptionHint = @Language dilindeki ipucu
     [Line]      = caption'ın [Lines] kolonu (eski kolon adı korunmuştur)
     [Category]  = caption'ın kategorisi DEĞİL, set içindeki sıra numarasıdır (eski yordam böyle döndürür)
     GroupName   = set adı; istemci seti bu adla bulur
     GroupLine   = setin sonuçtaki sıra numarası (adlara göre 1, 2, 3 ...). Eski yordamdaki @Options
                   numarası DEĞİLDİR; yalnızca kolon yapısı aynı kalsın diye döndürülür.
   Yalnızca aktif ([Active] = 1) ve kullanımda ([Status] = 1) caption'lar gelir. */
CREATE OR ALTER PROCEDURE [system].[GetLabelSetList]
(
    @Language varchar(3),
    @SetName  varchar(60) = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    WITH Members AS
    (
        -- Listedeki her ad için bir satır; boşluklar atılır, aynı ad iki kez yazılmışsa bir kez sayılır.
        SELECT DISTINCT C.[CaptionID], LTRIM(RTRIM(S.[value])) AS SetName
        FROM   [system].[Captions] AS C
        CROSS APPLY STRING_SPLIT(C.[LabelSets], ',') AS S
        WHERE  C.[LabelSets] IS NOT NULL
        AND    C.[Active] = 1
        AND    C.[Status] = 1
        AND    LTRIM(RTRIM(S.[value])) <> ''
        AND    (@SetName IS NULL OR LTRIM(RTRIM(S.[value])) = @SetName)
    )
    SELECT C.[CaptionID],
           N.TextEN   AS CaptionName,
           N.TextUser AS CaptionUser,
           H.TextUser AS CaptionHint,
           C.[CaptionCode],
           C.[Group],
           C.[Lines]  AS [Line],
           C.[Order],
           C.[TruvaID],
           ROW_NUMBER() OVER (PARTITION BY M.SetName
                              ORDER BY C.[Group], C.[Lines], C.[Order], C.[CaptionID]) AS [Category],
           C.[Level],
           C.[Status],
           C.[IconID],
           DENSE_RANK() OVER (ORDER BY M.SetName) AS GroupLine,
           M.SetName AS GroupName
    FROM   Members AS M
    INNER JOIN [system].[Captions] AS C
            ON C.[CaptionID] = M.[CaptionID]
    -- Metinler yalnızca bir sete giren caption'lar için JSON'dan ayrıştırılır.
    CROSS APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[CaptionHint], @Language) AS H
    ORDER BY M.SetName, C.[Group], C.[Lines], C.[Order], C.[CaptionID]
    OPTION (RECOMPILE);
END
GO

/* Kullanım örnekleri (elle çalıştırılır):

-- Bir caption'ı bir sete eklemek (kolon boşsa ad tek başına, doluysa virgülle eklenir):
UPDATE [system].[Captions]
SET    [LabelSets] = CONCAT_WS(',', NULLIF([LabelSets], ''), 'Months')
WHERE  [CaptionID] = 12345;

-- Bir setin üyeleri:
EXECUTE [system].[GetLabelSetList] 'TR', 'Months';

-- Hangi setler var, kaçar üyesi var:
SELECT LTRIM(RTRIM(S.[value])) AS SetName, COUNT(*) AS Members
FROM   [system].[Captions] AS C
CROSS APPLY STRING_SPLIT(C.[LabelSets], ',') AS S
WHERE  C.[Active] = 1
GROUP BY LTRIM(RTRIM(S.[value]))
ORDER BY SetName;
*/

/* Karşılaştırma (elle çalıştırılır): eski ve yeni sonuç aynı mı? Set adı + caption numarası karşılaştırılır.
   Beklenen fark yoktur. (Eski yordam AccountOperations setini 67, 68 ve 69 numarasıyla üç kez, TransactionType
   setini 141 ve 184 numarasıyla iki kez döndürür; ada göre karşılaştırmada bunlar tek settir.)

CREATE TABLE #Old (CaptionID int, CaptionName nvarchar(250), CaptionUser nvarchar(250), CaptionHint nvarchar(400),
                   CaptionCode varchar(20), [Group] smallint, [Line] smallint, [Order] smallint, TruvaID int,
                   [Category] smallint, [Level] smallint, [Status] smallint, IconID smallint,
                   GroupLine smallint, GroupName nvarchar(240));
CREATE TABLE #New (CaptionID int, CaptionName nvarchar(max), CaptionUser nvarchar(max), CaptionHint nvarchar(max),
                   CaptionCode nvarchar(20), [Group] smallint, [Line] smallint, [Order] smallint, TruvaID int,
                   [Category] bigint, [Level] tinyint, [Status] tinyint, IconID int,
                   GroupLine bigint, GroupName varchar(400));

INSERT INTO #Old EXECUTE [system].[GetLabelSets] N'', 'TR';
INSERT INTO #New EXECUTE [system].[GetLabelSetList] 'TR';

SELECT GroupName, CaptionID FROM #Old EXCEPT SELECT GroupName, CaptionID FROM #New;   -- eskide var, yenide yok
SELECT GroupName, CaptionID FROM #New EXCEPT SELECT GroupName, CaptionID FROM #Old;   -- yenide var, eskide yok

DROP TABLE #Old;
DROP TABLE #New;
*/

/* "LabelSets" seti: set tanım kayıtlarının kendisi ([Group] = 1000, [Lines] = 1003; bkz. 008).
   Caption giriş formundaki "Label sets" listesi bu setten dolar: bir caption'ın gireceği setler
   oradan işaretlenir. Yeni bir set için 1000 / 1003 altına bir caption kaydı açılır ve bu kaydın
   "Label sets" listesinde LabelSets işaretlenir; set o andan itibaren seçilebilir olur.
   Aşağıdaki iki ifade tekrar çalıştırılabilir. */

-- Setin kendi tanım kaydı (listede "LabelSets" adı da bulunsun diye).
INSERT INTO [system].[Captions] ([CaptionType], [CaptionName], [Group], [Lines], [Order])
SELECT 1003, N'{"names":[{"code":"EN","name":"LabelSets"},{"code":"TR","name":"LabelSets"}]}', 1000, 1003, 237
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[Captions] AS C
                   CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS N
                   WHERE  C.[CaptionType] = 1003
                   AND    C.[Group]       = 1000
                   AND    C.[Lines]       = 1003
                   AND    C.[Active]      = 1
                   AND    N.TextEN        = N'LabelSets');

UPDATE [system].[Captions]
SET    [CaptionCode] = CONCAT('CAP', [CaptionID])
WHERE  [CaptionType] = 1003
AND    [Group]       = 1000
AND    [Lines]       = 1003
AND    [Active]      = 1
AND    ISNULL([CaptionCode], '') = '';

-- Set tanım kayıtları "LabelSets" setine alınır (kolonda başka adlar varsa sonuna eklenir).
UPDATE C
SET    C.[LabelSets] = CONCAT_WS(',', NULLIF(C.[LabelSets], ''), 'LabelSets')
FROM   [system].[Captions] AS C
WHERE  C.[CaptionType] = 1003
AND    C.[Group]       = 1000
AND    C.[Lines]       = 1003
AND    C.[Active]      = 1
AND    NOT EXISTS (SELECT 1
                   FROM   STRING_SPLIT(ISNULL(C.[LabelSets], ''), ',') AS S
                   WHERE  LTRIM(RTRIM(S.[value])) = 'LabelSets');
GO

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin):
GRANT EXECUTE ON OBJECT::[system].[GetLabelSetList] TO [hv_api];
*/
