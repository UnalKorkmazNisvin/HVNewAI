/* ============================================================================
   HappyVerse - Kontrat Raporları (form 10248): 16 rapor tek formda (29.12.2026)
   Tekrar çalıştırılabilir. Önce 093, 096, 102, 106, 127 ve 129 çalışmış olmalıdır; ardından R001 çalışır.
   Tablo açmaz. Kontratlar ekranından açılan rapor penceresi (117) değişmez.

   [contract].[ReportFields]            kolonların başlığı, genişliği ve biçimi
   [contract].[ReportDefinitions]       raporun menü başlığı, grubu, süzgeçleri ve kolonları
   [contract].[OperatorTotals]          kişi / ciro raporlarında birlikte toplanan operatörler
   [contract].[GetContractReportCenterList]  @ReportID 0: raporlar, süzgeçler, kolonlar ve seçim listeleri;
                                             > 0: raporun satırları
   [booking].[GetPaxRevenueList]        kişi / ciro raporları (10011 - 10014); üstteki yordam çağırır

   Rapor listesi [system].[ReportCatalog] (ModuleID 1), başlıkları eski menünün [system].[System] satırlarıdır.
   Eski yordamlar: HAPPYCONTRACTS.[tscontract].[tspGetContractReports], [PromosReports], [GetPromoConflictLog] ve
   HAPPYBOOKS.[books].[GetBookingsReports]. Eskisinden bilerek farklı:
     - Eski ContractID yenide RevisionID'dir: kontrat raporları her fiyat (revizyon) için bir satırdır.
     - Tarih süzgeçleri kesişime bakar; eskisi dönemin bütünüyle aralıkta olmasını isterdi.
     - EB Turbo ile EB Normal tek rapordur (10007), türü süzgeçten seçilir.
     - Çakışan indirimler (10015) o an hesaplanır (102); eskisinin günlük kaydı yeni sistemde tutulmuyor.
     - Uygulanan rezervasyon sayısı (10010) [booking].[BookingRoomActions]'tandır: yeni sistemde fiyatlanan
       rezervasyonları sayar, eskiden aktarılanların uygulanan aksiyonu yoktur.
     - Kişi / ciro: dövizler tutarın kendi dövizidir (eskide operatöre göre sabitti); rezervasyonda sezon
       tutulmadığından sezon, giriş tarihinin sezonudur. Rezervasyonlar 128 ile 01.01.2025 girişinden başlar;
       daha eski yılla karşılaştırma boş kalır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Menü: form rapor ekranını açar. */
UPDATE S
SET    [Details]         = N'{"screen":{"source":"cores","entity":"contractreportcenter","type":0}}',
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 147',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  S.[SystemID] = 10248
AND    ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'contractreportcenter';
GO

/* Eski menüde olup katalogda olmayan rapor: Güncel İndirimler. */
INSERT INTO [system].[ReportCatalog] ([ReportID], [ModuleID], [ReportCode], [Caption], [FormUnit], [Active],
                                      [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal])
SELECT 10016, 1, 'CON_ACTIVE_PROMOS', N'Active Promos Reports', 'ContractReports', 1, 0, 'SCRIPT 147',
       SYSUTCDATETIME(), 0, 'SCRIPT 147'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[ReportCatalog] AS C WHERE C.[ReportID] = 10016);
GO

/* Kolonlar ve tarih süzgeçleri. CaptionID NULL ise başlık buradaki metindir.
   [Format]: T metin, D tarih, N sayı, A tutar, P yüzde. [Field] boşsa satırdaki alan [FieldKey] ile aynıdır. */
CREATE OR ALTER FUNCTION [contract].[ReportFields] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[FieldKey], COALESCE(V.[Field], V.[FieldKey]) AS [Field], V.[CaptionID], V.[TextEN], V.[TextTR],
           V.[Width], V.[Format]
    FROM  (VALUES ('HotelName', NULL, 10740, N'Hotel', N'Otel', 230, 'T'),
                  ('GroupName', NULL, 22206, N'Hotel Group', N'Otel Grubu', 180, 'T'),
                  ('RegionName', NULL, 10538, N'Region', N'Bölge', 120, 'T'),
                  ('OperatorName', NULL, 10035, N'Tour Operator', N'Tur Operatörü', 140, 'T'),
                  ('ContractorName', NULL, NULL, N'Contract Operator', N'Kontrat Operatörü', 140, 'T'),
                  ('ContractID', NULL, 11898, N'Contract #', N'Kontrat No', 80, 'N'),
                  ('RevisionNo', NULL, 23076, N'Revision No', N'Revizyon No', 80, 'N'),
                  ('SeasonCode', NULL, 11934, N'Season', N'Sezon', 65, 'T'),
                  ('BoardName', NULL, 10672, N'Board', N'Pansiyon Tipi', 130, 'T'),
                  ('CurrencyCode', NULL, 11890, N'Currency', N'Döviz', 65, 'T'),
                  ('MarketName', NULL, 10549, N'Market', N'Pazar', 130, 'T'),
                  ('UsageName', NULL, 11352, N'Usage', N'Kullanım', 110, 'T'),
                  ('DateFrom', NULL, 10747, N'Date From', N'Başlama Tarihi', 95, 'D'),
                  ('DateTo', NULL, 10748, N'Date To', N'Bitiş Tarihi', 95, 'D'),
                  ('SalesFrom', NULL, 22320, N'Sales Start Date', N'Satış Başlama', 95, 'D'),
                  ('SalesTo', NULL, 22321, N'Sales End Date', N'Satış Bitiş', 95, 'D'),
                  ('Signed', NULL, 22224, N'Signed Date', N'İmzalanma Tarihi', 95, 'D'),
                  ('StatusName', NULL, 10306, N'Status', N'Durum', 100, 'T'),
                  ('HotelStatusName', NULL, 21930, N'Contract Hotel Status', N'Kontrat Otel Durumu', 120, 'T'),
                  ('ApplicationName', NULL, 11827, N'Application Type', N'Uygulama Şekli', 130, 'T'),
                  ('PaymentName', NULL, 12397, N'Payment', N'Ödeme', 120, 'T'),
                  ('DurationName', NULL, NULL, N'Duration Type', N'Süre Tipi', 120, 'T'),
                  ('ChildrenName', NULL, 13212, N'Child Calculation', N'Çocuk Hesaplama', 130, 'T'),
                  ('PaymentDayName', NULL, 13921, N'Payment Day Type', N'Ödeme Gün Tipi', 130, 'T'),
                  ('PaymentDay', NULL, 13917, N'Payment Day', N'Ödeme Günü', 80, 'N'),
                  ('BuyingContractID', NULL, 13716, N'Buying Contract', N'Alış Kontratı', 95, 'N'),
                  ('HotelSignedBy', NULL, 22225, N'Hotel Represented By', N'Otel Adına Temsil Eden', 150, 'T'),
                  ('SignedBy', NULL, 22226, N'Operator Represented By', N'Operatör Adına Temsil Eden', 150, 'T'),
                  ('MinStay', NULL, 22252, N'Minimum Stay', N'Min Konaklama', 90, 'N'),
                  ('MinRooms', NULL, NULL, N'Minimum Rooms', N'Min Oda', 80, 'N'),
                  ('Countries', NULL, 20518, N'Countries', N'Ülkeler', 160, 'T'),
                  ('Shares', NULL, 22231, N'Shared Operators', N'Paylaşılan Operatörler', 180, 'T'),
                  ('DirectPayment', NULL, 12713, N'Direct Payment', N'Direkt Ödeme', 95, 'T'),
                  ('Exporting', NULL, NULL, N'Can Be Exported', N'Aktarılabilir', 95, 'T'),
                  ('Shareable', NULL, 10932, N'Can be shared', N'Paylaştırılabilir', 95, 'T'),
                  ('Sharing', NULL, 24023, N'Shared Allotment', N'Ortak Kontenjan', 110, 'T'),
                  ('Notes', NULL, 10243, N'Notes', N'Notlar', 260, 'T'),
                  ('CategoryName', NULL, 11923, N'Category', N'Kategori', 150, 'T'),
                  ('RuleText', NULL, 23925, N'Condition', N'Koşul', 200, 'T'),
                  ('AmountTypeName', NULL, NULL, N'Amount Type', N'Tutar Tipi', 80, 'T'),
                  ('Amount', NULL, 12105, N'Amount', N'Tutar', 80, 'A'),
                  ('ChildAmount', NULL, NULL, N'Child Amount', N'Çocuk Tutarı', 85, 'A'),
                  ('AffectingName', NULL, 14557, N'Affect to Rate', N'Fiyat Etkileme', 130, 'T'),
                  ('DayAgeMin', NULL, NULL, N'Day Age Min', N'Gün Yaş Min', 85, 'N'),
                  ('DayAgeMax', NULL, NULL, N'Day Age Max', N'Gün Yaş Max', 85, 'N'),
                  ('CalculationText', NULL, 14007, N'Calculation Order', N'Hesaplama Sırası', 95, 'T'),
                  ('Buying', NULL, 12386, N'Buying', N'Alış', 65, 'T'),
                  ('Selling', NULL, 12387, N'Selling', N'Satış', 65, 'T'),
                  ('ActionID', NULL, NULL, N'Action #', N'Aksiyon No', 80, 'N'),
                  ('AppliedCount', NULL, NULL, N'Applied Bookings', N'Uygulanan Rezervasyon', 110, 'N'),
                  ('Applied', NULL, NULL, N'Applied', N'Uygulandı', 80, 'T'),
                  ('HotelActionCount', NULL, NULL, N'Reductions of Hotel', N'Otelin İndirimi', 100, 'N'),
                  ('HotelAppliedCount', NULL, NULL, N'Applied of Hotel', N'Otelde Uygulanan', 110, 'N'),
                  ('Days', NULL, 15014, N'Days', N'Gün Sayı', 65, 'N'),
                  ('ReleaseDays', NULL, 14382, N'Release Days', N'Opsiyon Günleri', 95, 'N'),
                  ('ChangeName', NULL, 14311, N'Pricing on Season Change', N'Sezon Değişiminde Fiyatlandırma', 170,
                   'T'),
                  ('OtherActionID', NULL, NULL, N'Conflicts With #', N'Çakıştığı Aksiyon No', 110, 'N'),
                  ('OtherCategoryName', NULL, NULL, N'Conflicts With', N'Çakıştığı Aksiyon', 150, 'T'),
                  ('OtherDateFrom', NULL, 10747, N'Date From', N'Başlama Tarihi', 95, 'D'),
                  ('OtherDateTo', NULL, 10748, N'Date To', N'Bitiş Tarihi', 95, 'D'),
                  ('OtherSalesFrom', NULL, 22320, N'Sales Start Date', N'Satış Başlama', 95, 'D'),
                  ('OtherSalesTo', NULL, 22321, N'Sales End Date', N'Satış Bitiş', 95, 'D'),
                  ('OtherAmountTypeName', NULL, NULL, N'Amount Type', N'Tutar Tipi', 80, 'T'),
                  ('OtherAmount', NULL, 12105, N'Amount', N'Tutar', 80, 'A'),
                  ('AllowedOverlap', NULL, 23333, N'Overlapping', N'Çakıştırılabilir', 100, 'T'),
                  ('HeadOperator', 'HeadName', 10035, N'Tour Operator', N'Tur Operatörü', 180, 'T'),
                  ('HeadHotel', 'HeadName', 10740, N'Hotel', N'Otel', 230, 'T'),
                  ('HeadGroup', 'HeadName', 22206, N'Hotel Group', N'Otel Grubu', 200, 'T'),
                  ('SectionName', NULL, NULL, N'Section', N'Bölüm', 110, 'T'),
                  ('ItemName', NULL, NULL, N'Detail', N'Detay', 230, 'T'),
                  ('Pax', NULL, 12566, N'Pax', N'Kişi', 75, 'N'),
                  ('LastPax', NULL, NULL, N'Last Year Pax', N'Geçen Yıl Kişi', 95, 'N'),
                  ('PaxChange', NULL, NULL, N'Pax Change %', N'Kişi Farkı %', 90, 'P'),
                  ('Turnover', NULL, 19963, N'Turnover', N'Ciro', 110, 'A'),
                  ('LastTurnover', NULL, NULL, N'Last Year Turnover', N'Geçen Yıl Ciro', 120, 'A'),
                  ('TurnoverChange', NULL, NULL, N'Turnover Change %', N'Ciro Farkı %', 100, 'P'),
                  ('LastTotalPax', NULL, NULL, N'Last Year Total Pax', N'Geçen Yıl Toplam Kişi', 115, 'N'),
                  ('LastTotalTurnover', NULL, NULL, N'Last Year Total Turnover', N'Geçen Yıl Toplam Ciro', 135, 'A'),
                  ('GiataCode', NULL, 11977, N'Giata Code', N'Giata Kod', 80, 'T'))
           AS V ([FieldKey], [Field], [CaptionID], [TextEN], [TextTR], [Width], [Format]);
GO

/* Süzgeçler: [Code] @Filters içindeki alan, [Kind] seçim listesi; 'Date' tarihtir.  */
CREATE OR ALTER FUNCTION [contract].[ReportFilters] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[FilterKey], V.[Code], V.[Kind], V.[CaptionID], V.[TextEN], V.[TextTR]
    FROM  (VALUES ('Operators', 'Operators', 'Operator', 10035, N'Tour Operator', N'Tur Operatörü'),
                  ('Hotels', 'Hotels', 'Hotel', 10740, N'Hotel', N'Otel'),
                  ('HotelGroups', 'HotelGroups', 'HotelGroup', 22206, N'Hotel Group', N'Otel Grubu'),
                  ('Regions', 'Regions', 'Region', 10538, N'Region', N'Bölge'),
                  ('Branches', 'Branches', 'Branch', 18832, N'Branches', N'Şubeler'),
                  ('Seasons', 'Seasons', 'Season', 11934, N'Season', N'Sezon'),
                  ('Boards', 'Boards', 'Board', 10672, N'Board', N'Pansiyon Tipi'),
                  ('Currencies', 'Currencies', 'Currency', 11890, N'Currency', N'Döviz'),
                  ('Markets', 'Markets', 'Market', 10549, N'Market', N'Pazar'),
                  ('Usages', 'Usages', 'Usage', 11352, N'Usage', N'Kullanım'),
                  ('Services', 'Services', 'Service', 15627, N'Service Types', N'Servis Tipleri'),
                  ('Categories', 'Categories', 'ActionCategory', 11923, N'Category', N'Kategori'),
                  ('EbCategories', 'Categories', 'EbCategory', 11923, N'Category', N'Kategori'),
                  ('Applications', 'Applications', 'ActionApplication', 11827, N'Application Type', N'Uygulama Şekli'),
                  ('Statuses', 'Statuses', 'Status', 10306, N'Status', N'Durum'),
                  ('ActionStatuses', 'Statuses', 'ActionStatus', 10306, N'Status', N'Durum'),
                  ('HotelStatuses', 'HotelStatuses', 'HotelStatus', 21930, N'Contract Hotel Status',
                   N'Kontrat Otel Durumu'),
                  ('StayFrom', 'StayFrom', 'Date', NULL, N'Stay From', N'Konaklama Başı'),
                  ('StayTo', 'StayTo', 'Date', NULL, N'Stay To', N'Konaklama Sonu'),
                  ('SaleFrom', 'SaleFrom', 'Date', NULL, N'Sale From', N'Satış Başı'),
                  ('SaleTo', 'SaleTo', 'Date', NULL, N'Sale To', N'Satış Sonu'),
                  ('SignedFrom', 'SignedFrom', 'Date', NULL, N'Signed Since', N'İmza Tarihinden İtibaren'),
                  ('ArrivalFrom', 'ArrivalFrom', 'Date', NULL, N'Arrival From', N'Giriş Başı'),
                  ('ArrivalTo', 'ArrivalTo', 'Date', NULL, N'Arrival To', N'Giriş Sonu'),
                  ('DepartureFrom', 'DepartureFrom', 'Date', NULL, N'Departure From', N'Çıkış Başı'),
                  ('DepartureTo', 'DepartureTo', 'Date', NULL, N'Departure To', N'Çıkış Sonu'))
           AS V ([FilterKey], [Code], [Kind], [CaptionID], [TextEN], [TextTR]);
GO

/* Raporlar. [SystemID] eski menüdeki başlık; NULL ise başlık buradaki metindir. [Family]: 1 kontrat, 2 aksiyon,
   3 dönem, 4 çakışma, 5 kişi / ciro. Süzgeç adının sonundaki ! alanın zorunlu olduğunu söyler. */
CREATE OR ALTER FUNCTION [contract].[ReportDefinitions] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[ReportID], V.[Order], V.[Family], V.[GroupCaptionID], V.[SystemID], V.[TextEN], V.[TextTR],
           REPLACE(V.[Filters], '{contract}', 'HotelGroups,Regions,Seasons,Boards,Currencies,Markets,Usages')
               AS [Filters],
           REPLACE(V.[Fields], '{terms}',
                   'RuleText,ApplicationName,AmountTypeName,Amount,ChildAmount,DayAgeMin,DayAgeMax')
               AS [Fields]
    FROM  (VALUES
           (10001, 1, 1, 13811, 10494, NULL, NULL,
            'Operators!,Hotels,{contract},Statuses,HotelStatuses,StayFrom,StayTo,SaleFrom,SaleTo,SignedFrom',
            'OperatorName,HotelName,ContractID,RevisionNo,SeasonCode,CurrencyCode,MarketName,BoardName,UsageName,'
            + 'DirectPayment,DateFrom,DateTo,SalesFrom,SalesTo,Signed,StatusName,Shares'),
           (10002, 2, 1, 13811, 10495, NULL, NULL,
            'Hotels,Operators,{contract},Statuses,HotelStatuses,StayFrom,StayTo,SaleFrom,SaleTo,SignedFrom',
            'HotelName,OperatorName,ContractID,RevisionNo,RegionName,SeasonCode,DateFrom,DateTo,CurrencyCode,'
            + 'MarketName,'
            + 'BoardName,Signed,SalesFrom,SalesTo,UsageName,StatusName,HotelStatusName,PaymentName,PaymentDayName,'
            + 'PaymentDay,ApplicationName,DurationName,ChildrenName,BuyingContractID,HotelSignedBy,SignedBy,MinStay,'
            + 'MinRooms,Countries,Shares,Exporting,Shareable,Sharing,DirectPayment,Notes'),
           (10003, 3, 1, 13811, NULL, N'Group Hotel Contracts', N'Grup Otel Kontratları',
            'HotelGroups,Hotels,Operators,Regions,Seasons,Boards,Currencies,Markets,Usages,Statuses,HotelStatuses,'
            + 'StayFrom,StayTo,SaleFrom,SaleTo,SignedFrom',
            'GroupName,HotelName,OperatorName,ContractID,RevisionNo,SeasonCode,CurrencyCode,MarketName,BoardName,'
            + 'UsageName,DirectPayment,DateFrom,DateTo,SalesFrom,SalesTo,Signed,StatusName'),
           (10008, 4, 3, 13811, 10505, NULL, NULL,
            'Hotels,Operators,{contract},Statuses,StayFrom,StayTo,SaleFrom,SaleTo,SignedFrom',
            'HotelName,OperatorName,ContractID,RevisionNo,SeasonCode,CurrencyCode,MarketName,BoardName,Signed,DateFrom,'
            + 'DateTo,Days,ReleaseDays,MinStay,ChangeName'),
           (10004, 1, 2, 14330, 10498, NULL, NULL,
            'Operators!,Hotels,{contract},Categories,Applications,ActionStatuses,StayFrom,StayTo,SaleFrom,SaleTo,'
            + 'SignedFrom',
            'OperatorName,CategoryName,HotelName,ContractID,SeasonCode,CurrencyCode,MarketName,BoardName,DateFrom,'
            + 'DateTo,'
            + 'SalesFrom,SalesTo,{terms},Buying,Selling,Signed,Notes'),
           (10009, 2, 2, 14330, 10499, NULL, NULL,
            'Hotels,Operators,{contract},Categories,Applications,ActionStatuses,StayFrom,StayTo,SaleFrom,SaleTo,'
            + 'SignedFrom',
            'HotelName,OperatorName,CategoryName,ContractID,SeasonCode,CurrencyCode,MarketName,BoardName,DateFrom,'
            + 'DateTo,'
            + 'SalesFrom,SalesTo,{terms},Signed,Notes'),
           (10016, 3, 2, 14330, 10501, NULL, NULL,
            'Operators,Hotels,{contract},Categories,Applications,StayFrom,StayTo,SaleFrom,SaleTo,SignedFrom',
            'OperatorName,HotelName,CategoryName,ContractID,ContractorName,SeasonCode,CurrencyCode,MarketName,'
            + 'BoardName,'
            + 'DateFrom,DateTo,SalesFrom,SalesTo,{terms},Buying,Selling,Signed,Notes'),
           (10010, 4, 2, 14330, 10502, NULL, NULL,
            'Operators,Hotels,{contract},Categories,Applications,StayFrom,StayTo,SaleFrom,SaleTo,SignedFrom',
            'OperatorName,HotelName,CategoryName,ContractID,ContractorName,SeasonCode,CurrencyCode,MarketName,'
            + 'BoardName,'
            + 'DateFrom,DateTo,SalesFrom,SalesTo,{terms},CalculationText,Buying,Selling,Signed,ActionID,AppliedCount,'
            + 'Applied,HotelActionCount,HotelAppliedCount,Notes'),
           (10005, 5, 2, 14330, 10506, NULL, NULL,
            'Categories,Hotels,Operators,{contract},Applications,ActionStatuses,StayFrom,StayTo,SaleFrom,SaleTo,'
            + 'SignedFrom',
            'CategoryName,HotelName,OperatorName,ContractID,SeasonCode,CurrencyCode,MarketName,BoardName,DateFrom,'
            + 'DateTo,'
            + 'SalesFrom,SalesTo,{terms},Signed,Notes'),
           (10006, 6, 2, 14330, 10507, NULL, NULL,
            'Hotels,Operators,{contract},Categories,Applications,ActionStatuses,StayFrom,StayTo,SaleFrom,SaleTo,'
            + 'SignedFrom',
            'HotelName,ContractID,UsageName,Signed,SalesFrom,SalesTo,CategoryName,DateFrom,DateTo,RuleText,'
            + 'AmountTypeName,Amount,DayAgeMin,DayAgeMax,Notes'),
           (10007, 7, 2, 14330, NULL, N'Early Bookings (EB)', N'Erken Rezervasyon (EB)',
            'EbCategories,Hotels,Operators,{contract},Applications,ActionStatuses,StayFrom,StayTo,SaleFrom,SaleTo,'
            + 'SignedFrom',
            'HotelName,OperatorName,CategoryName,ContractID,Signed,SalesFrom,SalesTo,DateFrom,DateTo,RuleText,'
            + 'AmountTypeName,Amount,DayAgeMin,DayAgeMax,CalculationText,Notes'),
           (10015, 8, 4, 14330, 12290, NULL, NULL,
            'Hotels,Operators,{contract},Categories,ActionStatuses,StayFrom,StayTo,SaleFrom,SaleTo',
            'HotelName,RegionName,ContractID,OperatorName,SeasonCode,ActionID,CategoryName,DateFrom,DateTo,SalesFrom,'
            + 'SalesTo,AmountTypeName,Amount,OtherActionID,OtherCategoryName,OtherDateFrom,OtherDateTo,OtherSalesFrom,'
            + 'OtherSalesTo,OtherAmountTypeName,OtherAmount,Buying,Selling,AllowedOverlap'),
           (10011, 1, 5, 12566, 10512, NULL, NULL, 'Operators,Hotels,{pax}', 'HeadOperator,{pax}'),
           (10012, 2, 5, 12566, 10503, NULL, NULL, 'Hotels,Operators,{pax}', 'HeadHotel,{pax}'),
           (10013, 3, 5, 12566, 10513, NULL, NULL, 'Operators,Hotels,{pax}', 'HeadOperator,{pax}'),
           (10014, 4, 5, 12566, 10510, NULL, NULL, 'Hotels,Operators,{pax}', 'HeadGroup,{pax}'))
           AS V ([ReportID], [Order], [Family], [GroupCaptionID], [SystemID], [TextEN], [TextTR], [Filters], [Fields]);
GO

/* Kişi / ciro raporlarında ayrıca toplanan operatörler (eski rapordaki gruplar). */
CREATE OR ALTER FUNCTION [contract].[OperatorTotals] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[Name], V.[OperatorID]
    FROM  (VALUES (N'ALL-BYE', 1066), (N'ALL-BYE', 1075),
                  (N'VTOURS TOTAL', 1125), (N'VTOURS TOTAL', 1126), (N'VTOURS TOTAL', 1127), (N'VTOURS TOTAL', 1144),
                  (N'NOVATURAS TOTAL', 1166), (N'NOVATURAS TOTAL', 1167), (N'NOVATURAS TOTAL', 1168),
                  (N'AURUM TOTAL', 1139), (N'AURUM TOTAL', 1165),
                  (N'VAS TOTAL', 1131), (N'VAS TOTAL', 1132), (N'VAS TOTAL', 1133), (N'VAS TOTAL', 1134))
           AS V ([Name], [OperatorID]);
GO

/* Kişi / ciro raporları. Yetkiyi çağıran yordam denetler. Satırın [RowKind] değeri: 1 toplam, 2 ay, 3 ayrıntı,
   0 birden çok dövizin euro toplamı (kuru olmayan tutar varsa boştur).
     Geçen yıl        : aynı tarihler bir yıl önce; satış tarihi süzgeci de bir yıl önceye kayar
     Geçen yıl toplam : satış tarihine bakılmaz; sezon seçiliyse aynı türden önceki sezonun tamamı
     Kişi             : yetişkin + çocuk; yalnızca kesin rezervasyonun kesin odaları, balon satışlar hariç
     Ciro             : odanın alışı (101), kullanım yalnızca 13807 seçiliyse satışı (201); otele doğrudan
                        ödenende 0 */
CREATE OR ALTER PROCEDURE [booking].[GetPaxRevenueList]
(
    @ReportID int,
    @Language varchar(3)    = 'EN',
    @Filters  nvarchar(max) = N'{}',
    @Skip     bigint        = 0,
    @Size     int           = 5000
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @EUR int = 30059;

    CREATE TABLE #Selected ([Code] varchar(20) COLLATE DATABASE_DEFAULT NOT NULL, [ID] int NOT NULL,
                            PRIMARY KEY ([Code], [ID]));
    INSERT INTO #Selected ([Code], [ID])
    SELECT DISTINCT CONVERT(varchar(20), J.[key]), TRY_CONVERT(int, V.[value])
    FROM   OPENJSON(@Filters) AS J
           CROSS APPLY OPENJSON(IIF(J.[type] = 4, J.[value], N'[]')) AS V
    WHERE  TRY_CONVERT(int, V.[value]) IS NOT NULL;

    DECLARE @ArrivalFrom   date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.ArrivalFrom'), N''));
    DECLARE @ArrivalTo     date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.ArrivalTo'), N''));
    DECLARE @DepartureFrom date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.DepartureFrom'), N''));
    DECLARE @DepartureTo   date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.DepartureTo'), N''));
    DECLARE @SaleFrom      date = ISNULL(TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.SaleFrom'), N'')),
                                         '19000101');
    DECLARE @SaleTo        date = ISNULL(TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.SaleTo'), N'')), '20991231');
    DECLARE @HasOperators  bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Operators'), 1, 0);
    DECLARE @HasHotels     bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Hotels'), 1, 0);
    DECLARE @HasGroups     bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'HotelGroups'), 1, 0);
    DECLARE @HasRegions    bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Regions'), 1, 0);
    DECLARE @HasBranches   bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Branches'), 1, 0);
    DECLARE @HasServices   bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Services'), 1, 0);
    DECLARE @HasSeasons    bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Seasons'), 1, 0);
    DECLARE @TypeID   smallint = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Usages' AND [ID] = 13807)
                                     AND NOT EXISTS (SELECT 1 FROM #Selected
                                                     WHERE [Code] = 'Usages' AND [ID] <> 13807), 201, 101);

    IF @HasSeasons = 0 AND (@ArrivalFrom IS NULL OR @ArrivalTo IS NULL)
                       AND (@DepartureFrom IS NULL OR @DepartureTo IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'Select a season or fill in both arrival or both departure dates.';

    /* Giriş tarihinin aralıkları. [Part]: 1 bu yıl, 2 geçen yıl, 3 geçen yıl toplam. Önceki sezon, aynı türden
       (S / W) ve seçilen başlamadan biten son sezondur; yoksa bir yıl öncesi. */
    CREATE TABLE #Windows ([Part] tinyint NOT NULL, [DateFrom] date NOT NULL, [DateTo] date NOT NULL);

    IF @HasSeasons = 1
        INSERT INTO #Windows ([Part], [DateFrom], [DateTo])
        SELECT V.[Part], V.[DateFrom], V.[DateTo]
        FROM   #Selected AS X
               INNER JOIN [system].[Commons] AS S
                       ON  S.[CommonID] = X.[ID]
                       AND S.[CommonType] = 1197
               OUTER APPLY (SELECT TOP (1) P.[DateFrom], P.[DateTo]
                            FROM   [system].[Commons] AS P
                            WHERE  P.[CommonType] = 1197
                            AND    LEFT(P.[CommonCode], 1) = LEFT(S.[CommonCode], 1)
                            AND    P.[DateTo] < S.[DateFrom]
                            ORDER BY P.[DateTo] DESC) AS P
               CROSS APPLY (SELECT ISNULL(P.[DateFrom], DATEADD(YEAR, -1, S.[DateFrom])) AS [LastFrom],
                                   ISNULL(P.[DateTo], DATEADD(YEAR, -1, S.[DateTo])) AS [LastTo]) AS L
               CROSS APPLY (VALUES (1, GREATEST(S.[DateFrom], @ArrivalFrom), LEAST(S.[DateTo], @ArrivalTo)),
                                   (2, GREATEST(L.[LastFrom], DATEADD(YEAR, -1, @ArrivalFrom)),
                                    LEAST(L.[LastTo], DATEADD(YEAR, -1, @ArrivalTo))),
                                   (3, L.[LastFrom], L.[LastTo])) AS V ([Part], [DateFrom], [DateTo])
        WHERE  X.[Code] = 'Seasons'
        AND    V.[DateFrom] <= V.[DateTo];
    ELSE
        INSERT INTO #Windows ([Part], [DateFrom], [DateTo])
        SELECT V.[Part], DATEADD(YEAR, V.[Years], ISNULL(@ArrivalFrom, '19010101')),
               DATEADD(YEAR, V.[Years], ISNULL(@ArrivalTo, '20981231'))
        FROM  (VALUES (1, 0), (2, -1), (3, -1)) AS V ([Part], [Years]);

    /* Kişi, odanın en büyük tutarının dövizinde bir kez sayılır. Ay, bu yılın ayına kaydırılır. */
    SELECT P.[Part], R.[BookingRoomID], B.[OperatorID], R.[HotelID], ISNULL(H.[GroupID], 0) AS [GroupID],
           CONVERT(char(7), DATEADD(YEAR, IIF(P.[Part] = 1, 0, 1), R.[ArrivalDate]), 23) AS [Month],
           R.[Adult] + R.[Child] AS [Pax], ISNULL(M.[CurrencyID], @EUR) AS [CurrencyID],
           CONVERT(bit, IIF(R.[IsDirectPayment] = 1 OR T.[IsDirectPayment] = 1, 1, 0)) AS [IsDirect]
    INTO   #Rooms
    FROM  (VALUES (1), (2), (3)) AS P ([Part])
           INNER JOIN [booking].[BookingRooms] AS R
                   ON EXISTS (SELECT 1 FROM #Windows AS W
                              WHERE W.[Part] = P.[Part] AND R.[ArrivalDate] BETWEEN W.[DateFrom] AND W.[DateTo])
           INNER JOIN [booking].[Bookings] AS B
                   ON B.[BookingID] = R.[BookingID]
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = R.[HotelID]
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           LEFT JOIN [contract].[ContractRevisions] AS V
                  ON V.[RevisionID] = R.[RevisionID]
           LEFT JOIN [contract].[Contracts] AS T
                  ON T.[ContractID] = V.[ContractID]
           OUTER APPLY (SELECT TOP (1) A.[CurrencyID]
                        FROM   [booking].[BookingAmounts] AS A
                        WHERE  A.[BookingRoomID] = R.[BookingRoomID]
                        AND    A.[TypeID] = @TypeID
                        AND    A.[Active] = 1
                        ORDER BY ABS(A.[Amount]) DESC, A.[CurrencyID]) AS M
    WHERE  R.[Active] = 1
    AND    R.[Status] = 1
    AND    R.[SpecialID] = 15140
    AND    B.[Active] = 1
    AND    B.[Status] = 1
    AND    B.[Voucher] NOT IN ('', '0')
    AND    B.[OperatorID] IS NOT NULL
    AND    (@ReportID NOT IN (10013, 10014) OR H.[GroupID] > 0)
    AND    (P.[Part] = 3
            OR IIF(@TypeID = 201, B.[SoldDate], R.[SoldDate])
               BETWEEN DATEADD(YEAR, IIF(P.[Part] = 1, 0, -1), @SaleFrom)
               AND     DATEADD(YEAR, IIF(P.[Part] = 1, 0, -1), @SaleTo))
    AND    ((P.[Part] = 3 AND @HasSeasons = 1)
            OR R.[DepartureDate] BETWEEN DATEADD(YEAR, IIF(P.[Part] = 1, 0, -1), ISNULL(@DepartureFrom, '19010101'))
                                 AND     DATEADD(YEAR, IIF(P.[Part] = 1, 0, -1), ISNULL(@DepartureTo, '20981231')))
    AND    (@HasOperators = 0 OR B.[OperatorID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Operators'))
    AND    (@HasHotels = 0 OR R.[HotelID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Hotels'))
    AND    (@HasGroups = 0 OR H.[GroupID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'HotelGroups'))
    AND    (@HasRegions = 0 OR G.[UpperID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Regions'))
    AND    (@HasBranches = 0 OR H.[BranchID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Branches'))
    AND    (@HasServices = 0 OR B.[ServiceID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Services'))
    OPTION (RECOMPILE);

    /* Kişi ve tutar ayrı satırlardadır. [HeadID] raporun başlığı, [ItemID] ayrıntısı:
       10011 operatör - otel, 10012 otel - operatör, 10013 operatör - otel grubu, 10014 otel grubu - otel. */
    SELECT F.[Part], K.[HeadID], K.[ItemID], F.[Month], F.[CurrencyID], SUM(F.[Pax]) AS [Pax],
           SUM(F.[Amount]) AS [Amount], SUM(F.[AmountEUR]) AS [AmountEUR], SUM(F.[NoRate]) AS [NoRate]
    INTO   #Facts
    FROM  (SELECT R.[Part], R.[OperatorID], R.[HotelID], R.[GroupID], R.[Month], R.[CurrencyID], R.[Pax],
                  CONVERT(decimal(19, 4), 0) AS [Amount], CONVERT(decimal(19, 4), 0) AS [AmountEUR], 0 AS [NoRate]
           FROM   #Rooms AS R
           UNION ALL
           SELECT R.[Part], R.[OperatorID], R.[HotelID], R.[GroupID], R.[Month], A.[CurrencyID], 0, A.[Amount],
                  ISNULL(E.[AmountEUR], 0), IIF(E.[AmountEUR] IS NULL AND A.[Amount] <> 0, 1, 0)
           FROM   #Rooms AS R
                  INNER JOIN [booking].[BookingAmounts] AS A
                          ON  A.[BookingRoomID] = R.[BookingRoomID]
                          AND A.[TypeID] = @TypeID
                          AND A.[Active] = 1
                  CROSS APPLY (SELECT IIF(A.[CurrencyID] = @EUR, A.[Amount], A.[AmountEUR]) AS [AmountEUR]) AS E
           WHERE  R.[IsDirect] = 0) AS F
           CROSS APPLY (SELECT CASE @ReportID WHEN 10012 THEN F.[HotelID] WHEN 10014 THEN F.[GroupID]
                                              ELSE F.[OperatorID] END AS [HeadID],
                               CASE @ReportID WHEN 10012 THEN F.[OperatorID] WHEN 10013 THEN F.[GroupID]
                                              ELSE F.[HotelID] END AS [ItemID]) AS K
    GROUP BY F.[Part], K.[HeadID], K.[ItemID], F.[Month], F.[CurrencyID];

    /* Adlar: operatör ve otel numaraları ayrı listelerdendir, çakışabilir. */
    CREATE TABLE #Names ([IsOperator] bit NOT NULL, [ID] int NOT NULL,
                         [Name] nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
                         [GiataCode] nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL, PRIMARY KEY ([IsOperator], [ID]));
    INSERT INTO #Names ([IsOperator], [ID], [Name], [GiataCode])
    SELECT 1, O.[OperatorID], COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), O.[OperatorCode], N''), N''
    FROM   [common].[Operators] AS O
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
    WHERE  O.[OperatorID] IN (SELECT R.[OperatorID] FROM #Rooms AS R)
    UNION ALL
    SELECT 0, H.[HotelID], COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), H.[HotelCode], N''),
           ISNULL(H.[GiataCode], N'')
    FROM   [common].[Hotels] AS H
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
    WHERE  H.[HotelID] IN (SELECT R.[HotelID] FROM #Rooms AS R UNION SELECT R.[GroupID] FROM #Rooms AS R);

    /* Başlıklar: hepsi, birlikte toplanan operatörler (en az ikisi varsa), sonra tek tek. */
    CREATE TABLE #Heads ([Sort] tinyint NOT NULL, [Name] nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
                         [GiataCode] nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL, [GroupID] int NOT NULL,
                         [HeadID] int NOT NULL, PRIMARY KEY ([GroupID], [HeadID]));
    INSERT INTO #Heads ([Sort], [Name], [GiataCode], [GroupID], [HeadID])
    SELECT 0, UPPER(COALESCE(NULLIF(N.TextUser, N''), N.TextEN, N'ALL')), N'', 0, K.[HeadID]
    FROM  (SELECT DISTINCT F.[HeadID] FROM #Facts AS F) AS K
           LEFT JOIN [system].[Captions] AS C
                  ON C.[CaptionID] = 10155
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    UNION ALL
    SELECT 1, X.[Name], N'', X.[GroupID], X.[OperatorID]
    FROM  (SELECT T.[Name], T.[OperatorID], -1 * CONVERT(int, DENSE_RANK() OVER (ORDER BY T.[Name])) AS [GroupID],
                  COUNT(*) OVER (PARTITION BY T.[Name]) AS [Members]
           FROM   [contract].[OperatorTotals]() AS T
           WHERE  T.[OperatorID] IN (SELECT F.[HeadID] FROM #Facts AS F)) AS X
    WHERE  @ReportID IN (10011, 10013)
    AND    X.[Members] > 1
    UNION ALL
    SELECT 2, ISNULL(N.[Name], CONCAT(N'#', K.[HeadID])), ISNULL(N.[GiataCode], N''), K.[HeadID], K.[HeadID]
    FROM  (SELECT DISTINCT F.[HeadID] FROM #Facts AS F) AS K
           LEFT JOIN #Names AS N
                  ON  N.[IsOperator] = IIF(@ReportID IN (10011, 10013), 1, 0)
                  AND N.[ID] = K.[HeadID];

    WITH Grouped AS
    (
        SELECT H.[Sort], H.[Name], MAX(H.[GiataCode]) AS [HeadGiata], H.[GroupID], F.[CurrencyID], F.[Month],
               F.[ItemID],
               CASE WHEN GROUPING(F.[CurrencyID]) = 1 THEN 0 WHEN GROUPING(F.[Month]) = 0 THEN 2
                    WHEN GROUPING(F.[ItemID]) = 0 THEN 3 ELSE 1 END AS [RowKind],
               COUNT(DISTINCT F.[CurrencyID]) AS [Currencies],
               SUM(IIF(F.[Part] = 1, F.[Pax], 0)) AS [Pax], SUM(IIF(F.[Part] = 2, F.[Pax], 0)) AS [LastPax],
               SUM(IIF(F.[Part] = 3, F.[Pax], 0)) AS [LastTotalPax],
               SUM(IIF(F.[Part] = 1, F.[Amount], 0)) AS [Turnover],
               SUM(IIF(F.[Part] = 2, F.[Amount], 0)) AS [LastTurnover],
               SUM(IIF(F.[Part] = 3, F.[Amount], 0)) AS [LastTotalTurnover],
               IIF(SUM(IIF(F.[Part] = 1, F.[NoRate], 0)) = 0, SUM(IIF(F.[Part] = 1, F.[AmountEUR], 0)), NULL) AS [EUR],
               IIF(SUM(IIF(F.[Part] = 2, F.[NoRate], 0)) = 0, SUM(IIF(F.[Part] = 2, F.[AmountEUR], 0)),
                   NULL) AS [LastEUR],
               IIF(SUM(IIF(F.[Part] = 3, F.[NoRate], 0)) = 0, SUM(IIF(F.[Part] = 3, F.[AmountEUR], 0)), NULL)
                   AS [LastTotalEUR]
        FROM   #Facts AS F
               INNER JOIN #Heads AS H
                       ON H.[HeadID] = F.[HeadID]
        GROUP BY GROUPING SETS ((H.[Sort], H.[Name], H.[GroupID]),
                                (H.[Sort], H.[Name], H.[GroupID], F.[CurrencyID]),
                                (H.[Sort], H.[Name], H.[GroupID], F.[CurrencyID], F.[Month]),
                                (H.[Sort], H.[Name], H.[GroupID], F.[CurrencyID], F.[ItemID]))
    )
    SELECT G.[Name] AS [HeadName], G.[RowKind],
           ISNULL(COALESCE(NULLIF(S.TextUser, N''), S.TextEN), N'') AS [SectionName],
           CASE G.[RowKind] WHEN 2 THEN CONVERT(nvarchar(400), G.[Month])
                            WHEN 3 THEN ISNULL(N.[Name], CONCAT(N'#', G.[ItemID])) ELSE N'' END AS [ItemName],
           IIF(G.[RowKind] = 0, N'EUR', ISNULL(C.[FinancialCode], N'')) AS [CurrencyCode],
           G.[Pax], G.[LastPax],
           CONVERT(decimal(9, 1), (G.[Pax] - G.[LastPax]) * 100.0 / NULLIF(G.[LastPax], 0)) AS [PaxChange],
           CONVERT(decimal(19, 2), A.[Turnover]) AS [Turnover],
           CONVERT(decimal(19, 2), A.[LastTurnover]) AS [LastTurnover],
           TRY_CONVERT(decimal(9, 1), (A.[Turnover] - A.[LastTurnover]) * 100.0 / NULLIF(A.[LastTurnover], 0))
               AS [TurnoverChange],
           G.[LastTotalPax], CONVERT(decimal(19, 2), A.[LastTotalTurnover]) AS [LastTotalTurnover],
           IIF(G.[RowKind] = 3, ISNULL(N.[GiataCode], N''), G.[HeadGiata]) AS [GiataCode],
           COUNT(*) OVER () AS [TotalCount]
    FROM   Grouped AS G
           CROSS APPLY (SELECT IIF(G.[RowKind] = 0, G.[EUR], G.[Turnover]) AS [Turnover],
                               IIF(G.[RowKind] = 0, G.[LastEUR], G.[LastTurnover]) AS [LastTurnover],
                               IIF(G.[RowKind] = 0, G.[LastTotalEUR],
                                   G.[LastTotalTurnover]) AS [LastTotalTurnover]) AS A
           LEFT JOIN [system].[Financials] AS C
                  ON C.[FinancialID] = G.[CurrencyID]
           LEFT JOIN #Names AS N
                  ON  G.[RowKind] = 3
                  AND N.[IsOperator] = IIF(@ReportID = 10012, 1, 0)
                  AND N.[ID] = G.[ItemID]
           LEFT JOIN [system].[Captions] AS P
                  ON P.[CaptionID] = CASE G.[RowKind] WHEN 0 THEN 12331 WHEN 1 THEN 14223 WHEN 2 THEN 11813
                                                      ELSE CASE @ReportID WHEN 10012 THEN 10035 WHEN 10013 THEN 22206
                                                                          ELSE 10740 END END
           OUTER APPLY [system].[CaptionTexts](P.[CaptionName], @Language) AS S
    WHERE  G.[RowKind] > 0
    OR     G.[Currencies] > 1
    ORDER BY G.[Sort], G.[Name], G.[GroupID], IIF(G.[RowKind] = 0, 0, 1), C.[FinancialCode], G.[RowKind], G.[Month],
             G.[Pax] DESC, N.[Name], G.[ItemID]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* @ReportID 0: ekranın tanımları; satırın türü [Kind]:
     Report  raporlar ([GroupName] listedeki başlığı)
     Filter  raporun süzgeçleri: [Code] @Filters alanı, [Format] seçim listesinin Kind'ı ya da Date, [Value] ilk değer
     Column  raporun kolonları: [Code] satırdaki alan
     diğer   seçim listeleri
   @ReportID > 0: raporun satırları. @Filters örneği: {"Operators":[1127],"StayFrom":"2027-05-01"}; boş ya da
   verilmeyen süzgeç uygulanmaz. Sayfa en çok 5000 satırdır, [TotalCount] bütün satırlardır. */
CREATE OR ALTER PROCEDURE [contract].[GetContractReportCenterList]
(
    @UserId   int,
    @Language varchar(3)    = 'EN',
    @ReportID int           = 0,
    @Filters  nvarchar(max) = N'{}',
    @Page     int           = NULL,
    @PageSize int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int  = [system].[EntityFormID]('ContractReportCenter', 0);
    DECLARE @Today  date = CONVERT(date, SYSDATETIME());

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SET @ReportID = ISNULL(@ReportID, 0);
    SET @Filters  = IIF(ISNULL(ISJSON(@Filters), 0) = 1 AND LEFT(LTRIM(@Filters), 1) = N'{', @Filters, N'{}');

    DECLARE @Family tinyint = (SELECT D.[Family]
                               FROM   [contract].[ReportDefinitions]() AS D
                                      INNER JOIN [system].[ReportCatalog] AS C
                                              ON  C.[ReportID] = D.[ReportID]
                                              AND C.[Active] = 1
                               WHERE  D.[ReportID] = @ReportID);

    IF @ReportID <> 0 AND @Family IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The report is not valid.';

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) BETWEEN 1 AND 5000, @PageSize, 5000);
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);

    IF @Family = 5
    BEGIN
        EXECUTE [booking].[GetPaxRevenueList] @ReportID, @Language, @Filters, @Skip, @Size;
        RETURN;
    END;

    /* Seçim listeleri ve satırlardaki adlar. [IsChoice] 0: artık seçilemeyen (pasif) kayıt. */
    CREATE TABLE #Names
    (
        [Kind]     varchar(20)   COLLATE DATABASE_DEFAULT NOT NULL,
        [ID]       int           NOT NULL,
        [Code]     nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
        [Name]     nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [Sort]     int           NOT NULL,
        [IsChoice] bit           NOT NULL,
        PRIMARY KEY ([Kind], [ID])
    );

    INSERT INTO #Names ([Kind], [ID], [Code], [Name], [Sort], [IsChoice])
    SELECT X.[Kind], X.[ID], X.[Code], COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), X.[Code]), X.[Sort],
           X.[IsChoice]
    FROM  (SELECT 'Operator' AS [Kind], O.[OperatorID] AS [ID],
           ISNULL(CONVERT(nvarchar(100), O.[OperatorCode]), N'') AS [Code],
                  O.[OperatorName] AS [Json], 0 AS [Sort], IIF(O.[Active] = 1 AND O.[Status] = 1, 1, 0) AS [IsChoice]
           FROM   [common].[Operators] AS O
           UNION ALL
           SELECT CASE C.[CommonType] WHEN 1151 THEN 'Board' WHEN 1156 THEN 'Service' ELSE 'Season' END, C.[CommonID],
                  ISNULL(CONVERT(nvarchar(100), C.[CommonCode]), N''), C.[CommonName],
                  ISNULL(IIF(C.[CommonType] = 1197, -C.[Order], C.[Order]), 0),
                  IIF(C.[Active] = 1 AND C.[Status] = 1, 1, 0)
           FROM   [system].[Commons] AS C
           WHERE  C.[CommonType] IN (1151, 1156, 1197)
           UNION ALL
           SELECT 'Currency', F.[FinancialID], ISNULL(CONVERT(nvarchar(100), F.[FinancialCode]), N''),
                  F.[FinancialName],
                  ISNULL(F.[Order], 0), IIF(F.[Active] = 1 AND F.[Status] = 1, 1, 0)
           FROM   [system].[Financials] AS F
           WHERE  F.[FinancialType] = 1132
           UNION ALL
           SELECT CASE G.[GeographicType] WHEN 1122 THEN 'Branch' ELSE 'Market' END, G.[GeographicID],
                  ISNULL(CONVERT(nvarchar(100), G.[GeographicCode]), N''), G.[GeographicName],
                  IIF(G.[GeographicType] = 1112, 1, 0), IIF(G.[Active] = 1 AND G.[Status] = 1, 1, 0)
           FROM   [system].[Geographics] AS G
           WHERE  G.[GeographicType] IN (1112, 1122, 1123)
           UNION ALL
           SELECT 'Region', G.[GeographicID], ISNULL(CONVERT(nvarchar(100), G.[GeographicCode]), N''),
                  G.[GeographicName],
                  0, 1
           FROM   [system].[Geographics] AS G
           WHERE  G.[GeographicID] IN (SELECT S.[UpperID]
                                       FROM   [common].[Hotels] AS H
                                              INNER JOIN [system].[Geographics] AS S
                                                      ON S.[GeographicID] = H.[SubRegionID]
                                       WHERE  EXISTS (SELECT 1 FROM [contract].[Contracts] AS C
                                                      WHERE C.[HotelID] = H.[HotelID] AND C.[Active] = 1))
           UNION ALL
           SELECT K.[Kind], P.[ID], N'', T.[CaptionName], P.[ID], 1
           FROM   [contract].[ContractOptions]() AS P
                  INNER JOIN (VALUES ('Usage', 'Usage'), ('Application', 'Application'), ('Duration', 'Duration'),
                                     ('Children', 'Children'), ('Payment', 'Payment'), ('PaymentDay', 'PaymentDay'),
                                     ('Status', 'Status'), ('HotelStatus', 'HotelStatus'),
                                     ('PeriodChange', 'PeriodChange'), ('ActionCategory', 'ActionCategory'),
                                     ('ActionCategory', 'EbCategory'), ('ActionApplication', 'ActionApplication'),
                                     ('ActionAmount', 'ActionAmount'), ('ActionAffecting', 'ActionAffecting'),
                                     ('ActionRelation', 'ActionRelation'), ('ActionOption', 'ActionOption'),
                                     ('ActionStatus', 'ActionStatus')) AS K ([Source], [Kind])
                          ON K.[Source] = P.[Kind]
                  LEFT JOIN [system].[Captions] AS T
                         ON T.[CaptionID] = P.[CaptionID]
           WHERE  K.[Kind] <> 'EbCategory'
           OR     P.[ID] IN (14107, 14108)
           UNION ALL
           SELECT 'Flag', V.[ID], N'', T.[CaptionName], 0, 0
           FROM  (VALUES (0, 10003), (1, 10002)) AS V ([ID], [CaptionID])
                  LEFT JOIN [system].[Captions] AS T
                         ON T.[CaptionID] = V.[CaptionID]) AS X
           OUTER APPLY [system].[CaptionTexts](X.[Json], @Language) AS N;

    IF @ReportID = 0
    BEGIN
        WITH Hotels AS
        (
            SELECT H.[HotelID], H.[GroupID], H.[HotelCode], COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                                                                    H.[HotelCode], N'') AS [Name]
            FROM   [common].[Hotels] AS H
                   OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
            WHERE  EXISTS (SELECT 1 FROM [contract].[Contracts] AS C WHERE C.[HotelID] = H.[HotelID] AND C.[Active] = 1)
            OR     EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS R WHERE R.[HotelID] = H.[HotelID])
        ),
        Definitions AS
        (
            SELECT D.*
            FROM   [contract].[ReportDefinitions]() AS D
                   INNER JOIN [system].[ReportCatalog] AS C
                           ON  C.[ReportID] = D.[ReportID]
                           AND C.[Active] = 1
        )
        SELECT L.[Kind], L.[ReportID], L.[ID], L.[Code], L.[Name], L.[GroupName], L.[Format], L.[Width], L.[IsRequired],
               L.[Value]
        FROM  (SELECT 1 AS [Part], 'Report' AS [Kind], D.[ReportID], D.[ReportID] AS [ID],
                      CONVERT(nvarchar(100), C.[ReportCode]) AS [Code],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                               IIF(@Language = 'TR', D.[TextTR], D.[TextEN]),
                               C.[Caption]) AS [Name],
                      ISNULL(COALESCE(NULLIF(GN.TextUser, N''), GN.TextEN), N'') AS [GroupName], '' AS [Format],
                      0 AS [Width],
                      0 AS [IsRequired], N'' AS [Value],
                      CASE D.[GroupCaptionID] WHEN 13811 THEN 100 WHEN 14330 THEN 200 ELSE 300 END + D.[Order] AS [Sort]
               FROM   Definitions AS D
                      INNER JOIN [system].[ReportCatalog] AS C
                              ON C.[ReportID] = D.[ReportID]
                      LEFT JOIN [system].[System] AS S
                             ON S.[SystemID] = D.[SystemID]
                      OUTER APPLY [system].[CaptionTexts](S.[Name], @Language) AS N
                      LEFT JOIN [system].[Captions] AS G
                             ON G.[CaptionID] = D.[GroupCaptionID]
                      OUTER APPLY [system].[CaptionTexts](G.[CaptionName], @Language) AS GN
               UNION ALL
               SELECT 2, 'Filter', D.[ReportID], CONVERT(int, J.[key]) + 1, F.[Code],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                               IIF(@Language = 'TR', F.[TextTR], F.[TextEN])),
                      N'', F.[Kind], 0, IIF(J.[value] LIKE N'%!', 1, 0),
                      CASE WHEN F.[FilterKey] = 'ActionStatuses' THEN N'[1]'
                           WHEN D.[Family] <> 5 THEN N''
                           WHEN F.[FilterKey] = 'Usages' THEN N'[13806]'
                           WHEN F.[FilterKey] = 'Services' THEN N'[100536,100541]'
                           WHEN F.[FilterKey] = 'SaleFrom'
                               THEN CONVERT(nvarchar(10), DATEFROMPARTS(YEAR(@Today) - 2, 1, 1), 23)
                           WHEN F.[FilterKey] = 'SaleTo' THEN CONVERT(nvarchar(10), @Today, 23)
                           ELSE N'' END,
                      D.[ReportID] * 100 + CONVERT(int, J.[key])
               FROM   Definitions AS D
                      CROSS APPLY OPENJSON(N'["' + REPLACE(REPLACE(D.[Filters], '{pax}',
                                               'HotelGroups,Regions,Branches,Seasons,Usages,Services,ArrivalFrom,'
                                               + 'ArrivalTo,'
                                               + 'DepartureFrom,DepartureTo,SaleFrom,SaleTo'), ',', '","') + N'"]') AS J
                      INNER JOIN [contract].[ReportFilters]() AS F
                              ON F.[FilterKey] = REPLACE(J.[value], N'!', N'') COLLATE DATABASE_DEFAULT
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = F.[CaptionID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               UNION ALL
               SELECT 3, 'Column', D.[ReportID], CONVERT(int, J.[key]) + 1, F.[Field],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                               IIF(@Language = 'TR', F.[TextTR], F.[TextEN])),
                      N'', F.[Format], F.[Width], 0, N'', D.[ReportID] * 100 + CONVERT(int, J.[key])
               FROM   Definitions AS D
                      CROSS APPLY OPENJSON(N'["' + REPLACE(REPLACE(D.[Fields], '{pax}',
                                               'SectionName,ItemName,CurrencyCode,Pax,LastPax,PaxChange,Turnover,'
                                               + 'LastTurnover,TurnoverChange,LastTotalPax,LastTotalTurnover,'
                                               + 'GiataCode'),
                                               ',', '","') + N'"]') AS J
                      INNER JOIN [contract].[ReportFields]() AS F
                              ON F.[FieldKey] = J.[value] COLLATE DATABASE_DEFAULT
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = F.[CaptionID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               UNION ALL
               SELECT 4, X.[Kind], 0, X.[ID], X.[Code], X.[Name], N'', '', 0, 0, N'', X.[Sort]
               FROM   #Names AS X
               WHERE  X.[IsChoice] = 1
               AND    X.[Kind] IN (SELECT F.[Kind] FROM [contract].[ReportFilters]() AS F)
               UNION ALL
               SELECT 4, 'Hotel', 0, H.[HotelID], ISNULL(H.[HotelCode], N''), H.[Name], N'', '', 0, 0, N'', 0
               FROM   Hotels AS H
               UNION ALL
               SELECT 4, 'HotelGroup', 0, H.[HotelID], ISNULL(H.[HotelCode], N''),
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), H.[HotelCode], N''), N'', '', 0, 0, N'',
                      0
               FROM   [common].[Hotels] AS H
                      OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
               WHERE  H.[HotelID] IN (SELECT X.[GroupID] FROM Hotels AS X
                                      WHERE X.[GroupID] > 0
                                      GROUP BY X.[GroupID]
                                      HAVING COUNT(*) > 1)) AS L
        ORDER BY L.[Part], IIF(L.[Part] = 4, L.[Kind], ''), L.[Sort], L.[Name], L.[ID];

        RETURN;
    END;

    CREATE TABLE #Selected ([Code] varchar(20) COLLATE DATABASE_DEFAULT NOT NULL, [ID] int NOT NULL,
                            PRIMARY KEY ([Code], [ID]));
    INSERT INTO #Selected ([Code], [ID])
    SELECT DISTINCT CONVERT(varchar(20), J.[key]), TRY_CONVERT(int, V.[value])
    FROM   OPENJSON(@Filters) AS J
           CROSS APPLY OPENJSON(IIF(J.[type] = 4, J.[value], N'[]')) AS V
    WHERE  TRY_CONVERT(int, V.[value]) IS NOT NULL;

    IF @ReportID IN (10001, 10004) AND NOT EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Operators')
        EXECUTE [system].[RaiseError] 400, 0, N'Select at least one tour operator.';

    DECLARE @FromStay   date = ISNULL(TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.StayFrom'), N'')), '00010101');
    DECLARE @ToStay     date = ISNULL(TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.StayTo'), N'')), '99991231');
    DECLARE @FromSale   date = ISNULL(TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.SaleFrom'), N'')), '00010101');
    DECLARE @ToSale     date = ISNULL(TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.SaleTo'), N'')), '99991231');
    DECLARE @SignedFrom date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.SignedFrom'), N''));
    DECLARE @HasOperators     bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Operators'), 1, 0);
    DECLARE @HasHotels        bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Hotels'), 1, 0);
    DECLARE @HasGroups        bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'HotelGroups'), 1, 0);
    DECLARE @HasRegions       bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Regions'), 1, 0);
    DECLARE @HasSeasons       bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Seasons'), 1, 0);
    DECLARE @HasBoards        bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Boards'), 1, 0);
    DECLARE @HasCurrencies    bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Currencies'), 1, 0);
    DECLARE @HasMarkets       bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Markets'), 1, 0);
    DECLARE @HasUsages        bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Usages'), 1, 0);
    DECLARE @HasCategories    bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Categories'), 1, 0);
    DECLARE @HasApplications  bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Applications'), 1, 0);
    DECLARE @HasStatuses      bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'Statuses'), 1, 0);
    DECLARE @HasHotelStatuses bit = IIF(EXISTS (SELECT 1 FROM #Selected WHERE [Code] = 'HotelStatuses'), 1, 0);

    /* Kontratın her raporda aynı olan bilgisi bir kez hazırlanır. Operatör süzgeci kontrat ve dönem raporlarında
       kontratın kendi operatörüne ya da paylaşımına (10002'de yalnızca kendi operatörüne), aksiyon raporlarında
       aksiyonun operatörüne bakar. */
    CREATE TABLE #Contracts
    (
        [ContractID]     int           NOT NULL PRIMARY KEY,
        [HotelID]        int           NOT NULL,
        [HotelName]      nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [GroupName]      nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [RegionName]     nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [ContractorName] nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [SeasonCode]     nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
        [BoardName]      nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [CurrencyCode]   nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
        [MarketName]     nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [UsageName]      nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL
    );

    INSERT INTO #Contracts ([ContractID], [HotelID], [HotelName], [GroupName], [RegionName], [ContractorName],
                            [SeasonCode], [BoardName], [CurrencyCode], [MarketName], [UsageName])
    SELECT C.[ContractID], C.[HotelID], COALESCE(NULLIF(HN.TextUser, N''), NULLIF(HN.TextEN, N''), H.[HotelCode], N''),
           COALESCE(NULLIF(XN.TextUser, N''), XN.TextEN, N''), ISNULL(R.[Name], N''), ISNULL(O.[Name], N''),
           ISNULL(S.[Code], N''), ISNULL(B.[Name], N''), ISNULL(F.[Code], N''), ISNULL(M.[Name], N''),
           ISNULL(U.[Name], N'')
    FROM   [contract].[Contracts] AS C
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [common].[Hotels] AS X
                  ON  X.[HotelID] = H.[GroupID]
                  AND X.[HotelID] <> H.[HotelID]
           OUTER APPLY [system].[CaptionTexts](X.[HotelName], @Language) AS XN
           LEFT JOIN [system].[Geographics] AS G
                  ON G.[GeographicID] = H.[SubRegionID]
           LEFT JOIN #Names AS R
                  ON R.[Kind] = 'Region' AND R.[ID] = G.[UpperID]
           LEFT JOIN #Names AS O
                  ON O.[Kind] = 'Operator' AND O.[ID] = C.[OperatorID]
           LEFT JOIN #Names AS S
                  ON S.[Kind] = 'Season' AND S.[ID] = C.[SeasonID]
           LEFT JOIN #Names AS B
                  ON B.[Kind] = 'Board' AND B.[ID] = C.[BoardID]
           LEFT JOIN #Names AS F
                  ON F.[Kind] = 'Currency' AND F.[ID] = C.[CurrencyID]
           LEFT JOIN #Names AS M
                  ON M.[Kind] = 'Market' AND M.[ID] = C.[MarketID]
           LEFT JOIN #Names AS U
                  ON U.[Kind] = 'Usage' AND U.[ID] = C.[UsageID]
    WHERE  C.[Active] = 1
    AND    (@HasHotels = 0 OR C.[HotelID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Hotels'))
    AND    (@HasGroups = 0 OR H.[GroupID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'HotelGroups'))
    AND    (@HasRegions = 0 OR G.[UpperID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Regions'))
    AND    (@HasSeasons = 0 OR C.[SeasonID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Seasons'))
    AND    (@HasBoards = 0 OR C.[BoardID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Boards'))
    AND    (@HasCurrencies = 0 OR C.[CurrencyID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Currencies'))
    AND    (@HasMarkets = 0 OR C.[MarketID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Markets'))
    AND    (@HasUsages = 0 OR C.[UsageID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Usages'))
    AND    (@HasOperators = 0 OR @Family IN (2, 4)
            OR C.[OperatorID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Operators')
            OR (@ReportID <> 10002
                AND EXISTS (SELECT 1
                            FROM   [contract].[ContractShares] AS Y
                                   INNER JOIN #Selected AS X
                                           ON X.[Code] = 'Operators' AND X.[ID] = Y.[OperatorID]
                            WHERE  Y.[ContractID] = C.[ContractID]
                            AND    Y.[Active] = 1)))
    OPTION (RECOMPILE);

    IF @Family = 1
    BEGIN
        WITH Pages AS
        (
            SELECT R.[RevisionID], COUNT(*) OVER () AS [TotalCount],
                   ROW_NUMBER() OVER (ORDER BY IIF(@ReportID = 10003 AND C.[GroupName] = N'', 1, 0),
                                               CASE @ReportID WHEN 10001 THEN C.[ContractorName]
                                                              WHEN 10003 THEN C.[GroupName] ELSE N'' END,
                                               C.[HotelName], C.[HotelID], C.[ContractorName], C.[ContractID],
                                               R.[RevisionNo]) AS [RowNo]
            FROM   #Contracts AS C
                   INNER JOIN [contract].[ContractRevisions] AS R
                           ON  R.[ContractID] = C.[ContractID]
                           AND R.[Active] = 1
            WHERE  (@HasStatuses = 0
                    OR R.[Status] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Statuses'))
            AND    (@HasHotelStatuses = 0
                    OR R.[HotelStatus] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'HotelStatuses'))
            AND    R.[DateFrom] <= @ToStay AND R.[DateTo] >= @FromStay
            AND    R.[SalesFrom] <= @ToSale AND R.[SalesTo] >= @FromSale
            AND    (@SignedFrom IS NULL OR R.[Signed] >= @SignedFrom)
        )
        SELECT C.[ContractID], C.[HotelName], C.[GroupName], C.[RegionName], C.[ContractorName] AS [OperatorName],
               C.[SeasonCode], C.[BoardName], C.[CurrencyCode], C.[MarketName], C.[UsageName], R.[RevisionNo],
               R.[DateFrom], R.[DateTo], R.[SalesFrom], R.[SalesTo],
               ISNULL(CONVERT(varchar(10), R.[Signed], 23), '') AS [Signed], N1.[Name] AS [StatusName],
               N2.[Name] AS [HotelStatusName], N3.[Name] AS [ApplicationName], N4.[Name] AS [PaymentName],
               N5.[Name] AS [DurationName], N6.[Name] AS [ChildrenName], N7.[Name] AS [PaymentDayName], T.[PaymentDay],
               ISNULL(T.[BuyingContractID], 0) AS [BuyingContractID],
               T.[HotelSignedBy] + IIF(T.[HotelSignedByEx] = N'', N'', N', ' + T.[HotelSignedByEx]) AS [HotelSignedBy],
               T.[SignedBy], T.[MinStay], T.[MinRooms], F1.[Name] AS [DirectPayment], F2.[Name] AS [Exporting],
               F3.[Name] AS [Shareable], F4.[Name] AS [Sharing], R.[Notes],
               ISNULL((SELECT STRING_AGG(CONVERT(nvarchar(max), Y.[OperatorCode]), N', ')
                              WITHIN GROUP (ORDER BY Y.[OperatorCode])
                       FROM   [contract].[ContractShares] AS X
                              INNER JOIN [common].[Operators] AS Y
                                      ON Y.[OperatorID] = X.[OperatorID]
                       WHERE  X.[ContractID] = C.[ContractID]
                       AND    X.[Active] = 1), N'') AS [Shares],
               ISNULL((SELECT STRING_AGG(CONVERT(nvarchar(max), Y.[GeographicCode]), N', ')
                              WITHIN GROUP (ORDER BY Y.[GeographicCode])
                       FROM   [contract].[ContractMarkets] AS X
                              INNER JOIN [system].[Geographics] AS Y
                                      ON Y.[GeographicID] = X.[CountryID]
                       WHERE  X.[ContractID] = C.[ContractID]
                       AND    X.[Active] = 1), N'') AS [Countries],
               P.[TotalCount]
        FROM   Pages AS P
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON R.[RevisionID] = P.[RevisionID]
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = R.[ContractID]
               INNER JOIN [contract].[Contracts] AS T
                       ON T.[ContractID] = C.[ContractID]
               LEFT JOIN #Names AS N1 ON N1.[Kind] = 'Status' AND N1.[ID] = R.[Status]
               LEFT JOIN #Names AS N2 ON N2.[Kind] = 'HotelStatus' AND N2.[ID] = R.[HotelStatus]
               LEFT JOIN #Names AS N3 ON N3.[Kind] = 'Application' AND N3.[ID] = T.[ApplicationID]
               LEFT JOIN #Names AS N4 ON N4.[Kind] = 'Payment' AND N4.[ID] = T.[PaymentID]
               LEFT JOIN #Names AS N5 ON N5.[Kind] = 'Duration' AND N5.[ID] = T.[DurationID]
               LEFT JOIN #Names AS N6 ON N6.[Kind] = 'Children' AND N6.[ID] = T.[ChildrenID]
               LEFT JOIN #Names AS N7 ON N7.[Kind] = 'PaymentDay' AND N7.[ID] = T.[PaymentDayID]
               LEFT JOIN #Names AS F1 ON F1.[Kind] = 'Flag' AND F1.[ID] = T.[IsDirectPayment]
               LEFT JOIN #Names AS F2 ON F2.[Kind] = 'Flag' AND F2.[ID] = T.[IsExporting]
               LEFT JOIN #Names AS F3 ON F3.[Kind] = 'Flag' AND F3.[ID] = T.[IsShareable]
               LEFT JOIN #Names AS F4 ON F4.[Kind] = 'Flag' AND F4.[ID] = T.[IsSharing]
        WHERE  P.[RowNo] > @Skip
        AND    P.[RowNo] <= @Skip + @Size
        ORDER BY P.[RowNo]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @Family = 3
    BEGIN
        SELECT C.[ContractID], C.[HotelName], C.[ContractorName] AS [OperatorName], C.[SeasonCode], C.[BoardName],
               C.[CurrencyCode], C.[MarketName], R.[RevisionNo],
               ISNULL(CONVERT(varchar(10), R.[Signed], 23), '') AS [Signed], P.[DateFrom], P.[DateTo],
               DATEDIFF(DAY, P.[DateFrom], P.[DateTo]) + 1 AS [Days], P.[ReleaseDays], P.[MinStay],
               N.[Name] AS [ChangeName], COUNT(*) OVER () AS [TotalCount]
        FROM   #Contracts AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[Active] = 1
               INNER JOIN [contract].[ContractPeriods] AS P
                       ON  P.[RevisionID] = R.[RevisionID]
                       AND P.[Active] = 1
               LEFT JOIN #Names AS N
                      ON N.[Kind] = 'PeriodChange' AND N.[ID] = P.[ChangeID]
        WHERE  (@HasStatuses = 0 OR R.[Status] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Statuses'))
        AND    P.[DateFrom] <= @ToStay AND P.[DateTo] >= @FromStay
        AND    R.[SalesFrom] <= @ToSale AND R.[SalesTo] >= @FromSale
        AND    (@SignedFrom IS NULL OR R.[Signed] >= @SignedFrom)
        ORDER BY C.[HotelName], C.[HotelID], C.[ContractorName], C.[ContractID], R.[RevisionNo], P.[DateFrom],
                 P.[PeriodID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @Family = 4
    BEGIN
        SELECT C.[ContractID], C.[HotelName], C.[RegionName], C.[ContractorName] AS [OperatorName], C.[SeasonCode],
               A.[ActionID], N1.[Name] AS [CategoryName], A.[DateFrom], A.[DateTo], A.[SalesFrom], A.[SalesTo],
               N2.[Name] AS [AmountTypeName], A.[Amount], B.[ActionID] AS [OtherActionID],
               N3.[Name] AS [OtherCategoryName], B.[DateFrom] AS [OtherDateFrom], B.[DateTo] AS [OtherDateTo],
               B.[SalesFrom] AS [OtherSalesFrom], B.[SalesTo] AS [OtherSalesTo], N4.[Name] AS [OtherAmountTypeName],
               B.[Amount] AS [OtherAmount], F1.[Name] AS [Buying], F2.[Name] AS [Selling],
               F3.[Name] AS [AllowedOverlap], COUNT(*) OVER () AS [TotalCount]
        FROM   #Contracts AS C
               CROSS APPLY [contract].[ActionConflicts](C.[ContractID], 0, @Today) AS X
               INNER JOIN [contract].[ContractActions] AS A
                       ON A.[ActionID] = X.[ActionID]
               INNER JOIN [contract].[ContractActions] AS B
                       ON B.[ActionID] = X.[OtherActionID]
               LEFT JOIN #Names AS N1 ON N1.[Kind] = 'ActionCategory' AND N1.[ID] = A.[CategoryID]
               LEFT JOIN #Names AS N2 ON N2.[Kind] = 'ActionAmount' AND N2.[ID] = A.[AmountTypeID]
               LEFT JOIN #Names AS N3 ON N3.[Kind] = 'ActionCategory' AND N3.[ID] = B.[CategoryID]
               LEFT JOIN #Names AS N4 ON N4.[Kind] = 'ActionAmount' AND N4.[ID] = B.[AmountTypeID]
               LEFT JOIN #Names AS F1 ON F1.[Kind] = 'Flag' AND F1.[ID] = X.[OnBuying]
               LEFT JOIN #Names AS F2 ON F2.[Kind] = 'Flag' AND F2.[ID] = X.[OnSelling]
               LEFT JOIN #Names AS F3 ON F3.[Kind] = 'Flag'
                                     AND F3.[ID] = IIF(A.[AllowOverlap] = 1 OR B.[AllowOverlap] = 1, 1, 0)
        WHERE  (@HasCategories = 0
                OR A.[CategoryID] IN (SELECT Y.[ID] FROM #Selected AS Y WHERE Y.[Code] = 'Categories')
                OR B.[CategoryID] IN (SELECT Y.[ID] FROM #Selected AS Y WHERE Y.[Code] = 'Categories'))
        AND    (@HasStatuses = 0
                OR (A.[Status] IN (SELECT Y.[ID] FROM #Selected AS Y WHERE Y.[Code] = 'Statuses')
                    AND B.[Status] IN (SELECT Y.[ID] FROM #Selected AS Y WHERE Y.[Code] = 'Statuses')))
        AND    A.[DateFrom] <= @ToStay AND A.[DateTo] >= @FromStay
        AND    B.[DateFrom] <= @ToStay AND B.[DateTo] >= @FromStay
        AND    A.[SalesFrom] <= @ToSale AND A.[SalesTo] >= @FromSale
        AND    B.[SalesFrom] <= @ToSale AND B.[SalesTo] >= @FromSale
        AND    (@HasOperators = 0
                OR EXISTS (SELECT 1
                           FROM   [contract].[ContractActionOperators] AS Y
                                  INNER JOIN [contract].[ContractActionOperators] AS Z
                                          ON  Z.[ActionID] = B.[ActionID]
                                          AND Z.[OperatorID] = Y.[OperatorID]
                                          AND Z.[Active] = 1
                                  INNER JOIN #Selected AS S
                                          ON S.[Code] = 'Operators' AND S.[ID] = Y.[OperatorID]
                           WHERE  Y.[ActionID] = A.[ActionID]
                           AND    Y.[Active] = 1))
        ORDER BY C.[HotelName], C.[HotelID], C.[ContractID], A.[ActionID], B.[ActionID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    /* Aksiyonlar. 10004, 10010 ve 10016'da satır aksiyonun operatörüdür, değerler operatörün kendi değerleridir
       (yoksa karttaki); diğerlerinde satır aksiyonun kendisidir ve operatör kontratınkidir.
       10010 ve 10016 yayında fiyatı olan kontratın onaylı aksiyonlarıdır; 10016 yalnızca bugün konaklaması ya da
       satışı süren aksiyonları verir. */
    DECLARE @PerOperator bit = IIF(@ReportID IN (10004, 10010, 10016), 1, 0);

    CREATE TABLE #Actions
    (
        [ActionID]   int            NOT NULL,
        [OperatorID] int            NOT NULL,
        [ContractID] int            NOT NULL,
        [DateFrom]   date           NOT NULL,
        [DateTo]     date           NOT NULL,
        [SalesFrom]  date           NOT NULL,
        [SalesTo]    date           NOT NULL,
        [Amount]     numeric(15, 2) NOT NULL,
        [IsBuying]   tinyint        NULL,
        [IsSelling]  tinyint        NULL,
        [OperatorName] nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
        [Applied]    int            NOT NULL DEFAULT (0),
        PRIMARY KEY ([ActionID], [OperatorID])
    );

    INSERT INTO #Actions ([ActionID], [OperatorID], [ContractID], [DateFrom], [DateTo], [SalesFrom], [SalesTo],
                          [Amount],
                          [IsBuying], [IsSelling], [OperatorName])
    SELECT A.[ActionID], ISNULL(O.[OperatorID], 0), A.[ContractID], V.[DateFrom], V.[DateTo], V.[SalesFrom],
           V.[SalesTo],
           ISNULL(O.[Amount], A.[Amount]), O.[IsBuying], O.[IsSelling], ISNULL(N.[Name], C.[ContractorName])
    FROM   #Contracts AS C
           INNER JOIN [contract].[ContractActions] AS A
                   ON  A.[ContractID] = C.[ContractID]
                   AND A.[Active] = 1
           LEFT JOIN [contract].[ContractActionOperators] AS O
                  ON  @PerOperator = 1
                  AND O.[ActionID] = A.[ActionID]
                  AND O.[Active] = 1
           LEFT JOIN #Names AS N
                  ON N.[Kind] = 'Operator' AND N.[ID] = O.[OperatorID]
           CROSS APPLY (SELECT ISNULL(O.[DateFrom], A.[DateFrom]) AS [DateFrom],
                        ISNULL(O.[DateTo], A.[DateTo]) AS [DateTo],
                               ISNULL(O.[SalesFrom], A.[SalesFrom]) AS [SalesFrom],
                               ISNULL(O.[SalesTo], A.[SalesTo]) AS [SalesTo]) AS V
    WHERE  (@PerOperator = 0 OR O.[OperatorID] IS NOT NULL)
    AND    (@HasOperators = 0
            OR (@PerOperator = 1 AND O.[OperatorID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Operators'))
            OR (@PerOperator = 0
                AND EXISTS (SELECT 1
                            FROM   [contract].[ContractActionOperators] AS Y
                                   INNER JOIN #Selected AS X
                                           ON X.[Code] = 'Operators' AND X.[ID] = Y.[OperatorID]
                            WHERE  Y.[ActionID] = A.[ActionID]
                            AND    Y.[Active] = 1)))
    AND    (@ReportID <> 10007 OR A.[CategoryID] IN (14107, 14108))
    AND    (@HasCategories = 0 OR A.[CategoryID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Categories'))
    AND    (@HasApplications = 0
            OR A.[ApplicationID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Applications'))
    AND    (@ReportID IN (10010, 10016) OR @HasStatuses = 0
            OR A.[Status] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Statuses'))
    AND    (@ReportID NOT IN (10010, 10016)
            OR (A.[Status] = 1
                AND EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                            WHERE R.[ContractID] = A.[ContractID] AND R.[Status] = 1 AND R.[Active] = 1)))
    AND    (@ReportID <> 10016 OR @Today BETWEEN V.[DateFrom] AND V.[DateTo]
            OR @Today BETWEEN V.[SalesFrom] AND V.[SalesTo])
    AND    V.[DateFrom] <= @ToStay AND V.[DateTo] >= @FromStay
    AND    V.[SalesFrom] <= @ToSale AND V.[SalesTo] >= @FromSale
    AND    (@SignedFrom IS NULL OR A.[Signed] >= @SignedFrom)
    OPTION (RECOMPILE);

    /* İptaller de sayılır: soru aksiyonun hiç kullanılıp kullanılmadığıdır (eskisi gibi). */
    IF @ReportID = 10010
        UPDATE A
        SET    [Applied] = X.[Bookings]
        FROM   #Actions AS A
               INNER JOIN (SELECT T.[ActionID], B.[OperatorID], COUNT(DISTINCT B.[BookingID]) AS [Bookings]
                           FROM   [booking].[BookingRoomActions] AS T
                                  INNER JOIN [booking].[BookingRooms] AS R
                                          ON R.[BookingRoomID] = T.[BookingRoomID]
                                  INNER JOIN [booking].[Bookings] AS B
                                          ON B.[BookingID] = R.[BookingID]
                           WHERE  T.[ActionID] IN (SELECT Y.[ActionID] FROM #Actions AS Y)
                           AND    R.[Active] = 1
                           AND    B.[Active] = 1
                           GROUP BY T.[ActionID], B.[OperatorID]) AS X
                       ON  X.[ActionID] = A.[ActionID]
                       AND X.[OperatorID] = A.[OperatorID];

    WITH Pages AS
    (
        SELECT P.*, COUNT(*) OVER () AS [TotalCount],
               COUNT(*) OVER (PARTITION BY P.[OperatorID], C.[HotelID]) AS [HotelActions],
               SUM(IIF(P.[Applied] > 0, 1, 0)) OVER (PARTITION BY P.[OperatorID], C.[HotelID]) AS [HotelApplied],
               ROW_NUMBER() OVER (ORDER BY CASE WHEN @PerOperator = 1 THEN P.[OperatorName] ELSE N'' END,
                                           CASE WHEN @ReportID IN (10004, 10005) THEN N.[Name] ELSE N'' END,
                                           C.[HotelName], C.[HotelID],
                                           CASE WHEN @PerOperator = 0 THEN P.[OperatorName] ELSE N'' END,
                                           CASE WHEN @ReportID IN (10010, 10016) THEN N'' ELSE N.[Name] END,
                                           P.[DateFrom], P.[SalesFrom], P.[ActionID]) AS [RowNo]
        FROM   #Actions AS P
               INNER JOIN #Contracts AS C
                       ON C.[ContractID] = P.[ContractID]
               INNER JOIN [contract].[ContractActions] AS A
                       ON A.[ActionID] = P.[ActionID]
               LEFT JOIN #Names AS N
                      ON N.[Kind] = 'ActionCategory' AND N.[ID] = A.[CategoryID]
    )
    SELECT C.[ContractID], C.[HotelName], C.[ContractorName], P.[OperatorName], C.[SeasonCode], C.[BoardName],
           C.[CurrencyCode], C.[MarketName], C.[UsageName], A.[ActionID], N1.[Name] AS [CategoryName], P.[DateFrom],
           P.[DateTo], P.[SalesFrom], P.[SalesTo],
           CONCAT_WS(N' | ', N2.[Name], N3.[Name], N4.[Name],
                     (SELECT STRING_AGG(CONCAT(J.[Stay], N'/', J.[Pay]), N', ')
                      FROM   OPENJSON(IIF(ISJSON(A.[StayPay]) = 1, A.[StayPay], '[]'))
                             WITH ([Stay] int '$.Stay', [Pay] int '$.Pay') AS J)) AS [RuleText],
           N5.[Name] AS [ApplicationName], N6.[Name] AS [AmountTypeName], N7.[Name] AS [AffectingName], P.[Amount],
           A.[ChildAmount], A.[DayAgeMin], A.[DayAgeMax], CONCAT(A.[Calculation], N' - ',
                                                                 A.[CalculationEx]) AS [CalculationText],
           F1.[Name] AS [Buying], F2.[Name] AS [Selling], ISNULL(CONVERT(varchar(10), A.[Signed], 23), '') AS [Signed],
           P.[Applied] AS [AppliedCount], F3.[Name] AS [Applied], P.[HotelActions] AS [HotelActionCount],
           P.[HotelApplied] AS [HotelAppliedCount], A.[Notes], P.[TotalCount]
    FROM   Pages AS P
           INNER JOIN #Contracts AS C
                   ON C.[ContractID] = P.[ContractID]
           INNER JOIN [contract].[ContractActions] AS A
                   ON A.[ActionID] = P.[ActionID]
           LEFT JOIN #Names AS N1 ON N1.[Kind] = 'ActionCategory' AND N1.[ID] = A.[CategoryID]
           LEFT JOIN #Names AS N2 ON N2.[Kind] = 'ActionRelation' AND N2.[ID] = A.[RelationID]
           LEFT JOIN #Names AS N3 ON N3.[Kind] = 'Board' AND N3.[ID] = A.[BoardID]
           LEFT JOIN #Names AS N4 ON N4.[Kind] = 'ActionOption' AND N4.[ID] = A.[OptionID]
           LEFT JOIN #Names AS N5 ON N5.[Kind] = 'ActionApplication' AND N5.[ID] = A.[ApplicationID]
           LEFT JOIN #Names AS N6 ON N6.[Kind] = 'ActionAmount' AND N6.[ID] = A.[AmountTypeID]
           LEFT JOIN #Names AS N7 ON N7.[Kind] = 'ActionAffecting' AND N7.[ID] = A.[AffectingID]
           LEFT JOIN #Names AS F1 ON F1.[Kind] = 'Flag' AND F1.[ID] = P.[IsBuying]
           LEFT JOIN #Names AS F2 ON F2.[Kind] = 'Flag' AND F2.[ID] = P.[IsSelling]
           LEFT JOIN #Names AS F3 ON F3.[Kind] = 'Flag' AND F3.[ID] = IIF(P.[Applied] > 0, 1, 0)
    WHERE  P.[RowNo] > @Skip
    AND    P.[RowNo] <= @Skip + @Size
    ORDER BY P.[RowNo]
    OPTION (RECOMPILE);
END
GO

/* Kontrol: menü kaydı ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants]
FROM   [system].[System] AS S
WHERE  S.[SystemID] = 10248;
GO
