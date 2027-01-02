/* ============================================================================
   HappyVerse - Turlar: kontrol ekranları ve raporlar (31.12.2026)
   Tekrar çalıştırılabilir. Önce 150, 152 ve 154 çalışmış olmalıdır; ardından R001 çalışır. Tablo açmaz.

   [excursion].[TourReportFields]          kolonların başlığı, genişliği ve biçimi
   [excursion].[TourReportFilters]         süzgeçler
   [excursion].[TourReportOptions]         sabit seçimler (gruplama, durum, kontrol sonucu)
   [excursion].[TourReportDefinitions]     rapor: hangi formda açılır, süzgeçleri ve kolonları
   [excursion].[GetTourReportCenterList]   @ReportID 0: @Type formunun raporları, süzgeçleri, kolonları, seçimleri;
                                           > 0: raporun satırları
   [excursion].[GetTourListRows]           listeler (isim, bilet, iptal, çıkış, transfer); üstteki yordam çağırır
   [excursion].[GetTourFigureRows]         istatistik, performans, fiyat ve maliyet; üstteki yordam çağırır

   Formlar (@Type): 0 Raporlar 10324, 1 İstatistikler 10321, 2 Fiyat Kontrol 10322, 3 Maliyet Fiyatları 12270,
   4 Transfer Fiyatları 12271, 5 Maliyet Kontrol 12272, 6 Satış Performansları 12273, 7 Satış Fiyatları 12275.

   Eski yordamlar: HAPPYBOOKS.[excursion].[GetExcursionReports], [GetExcursionControls], [CalculateCosts]. Eskinin
   kontrol formu yalnızca kişi sayısı gösteriyordu; fiyat ve maliyet karşılaştırması ilk kez burada yazıldı.
   Eskisinden bilerek farklı:
     - İptal listesi yalnızca iptalleri verir; eskisi geçerli satışları da listeliyordu.
     - İptaller satışın kendi tarihine sayılır (eskide iptal gününe); böylece satırlar biletlerle tutar.
     - Farklı dövizler toplanmaz: tutarlı satırlar döviz başınadır. Tutarı olmayan bilet, süzülen satışların en çok
       kullanılan dövizinde sayılır.
     - Maliyet kaydı tutulmaz, her açılışta kontratlardan hesaplanır. Aynı hizmete iki maliyet kontratı uyarsa sıfır
       olmayan, sonra en yeni numaralı olan geçerlidir (eskisi ikisini toplardı).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Menü: formlar rapor ekranını açar. */
UPDATE S
SET    [Details]         = CONCAT('{"screen":{"source":"cores","entity":"tourreportcenter","type":', V.[Type], '}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 156',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10324, 0), (10321, 1), (10322, 2), (12270, 3), (12271, 4), (12272, 5), (12273, 6),
                          (12275, 7)) AS V ([SystemID], [Type])
               ON V.[SystemID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'tourreportcenter';
GO

/* Katalogda olmayan raporlar. */
INSERT INTO [system].[ReportCatalog] ([ReportID], [ModuleID], [ReportCode], [Caption], [FormUnit], [Active],
                                      [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal])
SELECT V.[ReportID], 4, V.[ReportCode], V.[Caption], 'ExcursionReports', 1, 0, 'SCRIPT 156', SYSUTCDATETIME(), 0,
       'SCRIPT 156'
FROM  (VALUES (40008, 'EXC_GUIDE_SUMMARY', N'Tour Guide Summary'),
              (40009, 'EXC_GUIDE_PERFORMANCE', N'Guide Performance'),
              (40010, 'EXC_TICKET_CONTROL', N'Ticket Check List'),
              (40021, 'EXC_STATISTICS', N'Tour Statistics'),
              (40022, 'EXC_PRICE_CONTROL', N'Tour Price Control'),
              (40023, 'EXC_COST_PRICES', N'Tour Cost Prices'),
              (40024, 'EXC_TRANSFER_USAGE', N'Tour Transfer Usage'),
              (40025, 'EXC_COST_CONTROL', N'Tour Cost Control'),
              (40026, 'EXC_SALES_PERFORMANCE', N'Tour Sales Performance'),
              (40027, 'EXC_SALES_PRICES', N'Tour Sales Prices')) AS V ([ReportID], [ReportCode], [Caption])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[ReportCatalog] AS C WHERE C.[ReportID] = V.[ReportID]);
GO

/* Kolonlar. CaptionID NULL ise başlık buradaki metindir. [Format]: T metin, G grup (metin ya da gün), D tarih, N sayı,
   A tutar, P yüzde. [Field] boşsa satırdaki alan [FieldKey] ile aynıdır. */
CREATE OR ALTER FUNCTION [excursion].[TourReportFields] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[FieldKey], COALESCE(V.[Field], V.[FieldKey]) AS [Field], V.[CaptionID], V.[TextEN], V.[TextTR],
           V.[Width], V.[Format]
    FROM  (VALUES ('TourName', NULL, 11092, N'Tour', N'Tur', 210, 'T'),
                  ('TourDate', NULL, 15782, N'Tour Date', N'Tur Tarihi', 90, 'D'),
                  ('SoldDate', NULL, 15024, N'Sale Date', N'Satış Tarihi', 90, 'D'),
                  ('CancelledOn', NULL, NULL, N'Cancelled On', N'İptal Tarihi', 90, 'D'),
                  ('CancelDays', NULL, NULL, N'Days Before Tour', N'Tura Kalan Gün', 100, 'N'),
                  ('CancelNote', NULL, NULL, N'Cancel Note', N'İptal Notu', 200, 'T'),
                  ('TicketCode', NULL, 15721, N'Ticket No', N'Bilet No', 85, 'T'),
                  ('GuideName', NULL, 12287, N'Guide', N'Rehber', 140, 'T'),
                  ('TourGuideName', NULL, 10345, N'Tour Guide', N'Tur Rehberi', 140, 'T'),
                  ('OperatorName', NULL, 11047, N'Operator', N'Operatör', 110, 'T'),
                  ('RegionName', NULL, 10538, N'Region', N'Bölge', 100, 'T'),
                  ('SubRegionName', NULL, 10539, N'Sub Region', N'Alt Bölge', 110, 'T'),
                  ('HotelName', NULL, 10097, N'Hotel', N'Otel', 190, 'T'),
                  ('RoomNumber', NULL, 10691, N'Room', N'Oda', 60, 'T'),
                  ('PickupTime', NULL, 10955, N'Pick up time', N'Alınış saati', 80, 'T'),
                  ('ClientName', NULL, 10528, N'Client Name', N'Yolcu Adı', 170, 'T'),
                  ('PaxNo', NULL, NULL, N'Pax No', N'Kişi No', 60, 'N'),
                  ('TitleName', NULL, NULL, N'Title', N'Unvan', 60, 'T'),
                  ('Age', NULL, 12111, N'Age', N'Yaş', 45, 'N'),
                  ('NationalityName', NULL, 19731, N'Nationality', N'Milliyet', 90, 'T'),
                  ('NoShow', NULL, 10051, N'No Show', N'No Show', 70, 'T'),
                  ('Phone', NULL, 10661, N'Phone', N'Telefon', 110, 'T'),
                  ('Voucher', NULL, 10096, N'Voucher', N'Fiş', 100, 'T'),
                  ('Adult', NULL, 12275, N'Adult', N'Yetişkin', 65, 'N'),
                  ('Child', NULL, NULL, N'Child', N'Çocuk', 55, 'N'),
                  ('Infant', NULL, 10676, N'Infant', N'Bebek', 55, 'N'),
                  ('TotalPax', NULL, 12694, N'Total Pax', N'Toplam Kişi', 80, 'N'),
                  ('SellingName', NULL, 12043, N'Selling Type', N'Satış Tipi', 110, 'T'),
                  ('PaymentName', NULL, 13913, N'Payment Type', N'Ödeme Şekli', 95, 'T'),
                  ('Provision', NULL, NULL, N'Provision', N'Provizyon', 85, 'T'),
                  ('Amount', NULL, NULL, N'Amount', N'Tutar', 90, 'A'),
                  ('SettledAmount', NULL, NULL, N'Settled Amount', N'Hesaplaşılan', 95, 'A'),
                  ('CurrencyCode', NULL, 11890, N'Currency', N'Döviz', 55, 'T'),
                  ('StatusName', NULL, 10306, N'Status', N'Durum', 75, 'T'),
                  ('Notes', NULL, 10243, N'Notes', N'Notlar', 220, 'T'),
                  ('TransferNotes', NULL, NULL, N'Transfer Notes', N'Transfer Notları', 220, 'T'),
                  ('MeetingPoint', NULL, 12321, N'Meeting Point', N'Buluşma Yeri', 140, 'T'),
                  ('ReturnPoint', NULL, 12323, N'Return Point', N'Dönüş Yeri', 130, 'T'),
                  ('PlanCode', NULL, NULL, N'Plan Code', N'Plan Kodu', 70, 'T'),
                  ('DropCode', NULL, NULL, N'Return Plan', N'Dönüş Planı', 80, 'T'),
                  ('MainCode', NULL, NULL, N'Main Plan', N'Ana Plan', 70, 'T'),
                  ('TaskNo', NULL, NULL, N'Task No', N'Görev No', 65, 'N'),
                  ('TaskTypeName', NULL, NULL, N'Task Type', N'Görev Tipi', 110, 'T'),
                  ('StartTime', NULL, 17822, N'Start time', N'Başlama Saati', 80, 'T'),
                  ('EndTime', NULL, 12324, N'End Time', N'Bitiş Saati', 75, 'T'),
                  ('VehicleTypeName', NULL, 12290, N'Vehicle Type', N'Araç Tipi', 95, 'T'),
                  ('VehicleCode', NULL, 12244, N'Vehicle', N'Araç', 75, 'T'),
                  ('Plate', NULL, 16084, N'Plate', N'Plaka', 85, 'T'),
                  ('CarrierName', NULL, NULL, N'Carrier', N'Taşıyıcı', 160, 'T'),
                  ('DriverName', NULL, 10348, N'Driver', N'Sürücü', 120, 'T'),
                  ('TransferistName', NULL, 10347, N'Transferist', N'Transferist', 120, 'T'),
                  ('EscortName', NULL, 12287, N'Guide', N'Rehber', 140, 'T'),
                  ('Seats', NULL, 12241, N'Seats', N'Koltuk', 60, 'N'),
                  ('Occupancy', NULL, NULL, N'Occupancy %', N'Doluluk %', 80, 'P'),
                  ('PaxPerTask', NULL, NULL, N'Pax per Task', N'Görev Başına Kişi', 110, 'A'),
                  ('Days', NULL, NULL, N'Tour Days', N'Tur Günü', 75, 'N'),
                  ('Tasks', NULL, NULL, N'Tasks', N'Görev', 65, 'N'),
                  ('Tickets', NULL, 20528, N'Tickets', N'Biletler', 65, 'N'),
                  ('Group1', NULL, NULL, N'1st Group', N'1. Grup', 200, 'G'),
                  ('Group2', NULL, NULL, N'2nd Group', N'2. Grup', 170, 'G'),
                  ('GroupGuide', 'Group1', 12287, N'Guide', N'Rehber', 190, 'G'),
                  ('GroupTour', 'Group1', 11092, N'Tour', N'Tur', 210, 'G'),
                  ('GroupRegion', 'Group2', 10538, N'Region', N'Bölge', 120, 'G'),
                  ('CancelledTickets', NULL, NULL, N'Cancelled Tickets', N'İptal Bilet', 85, 'N'),
                  ('CancelledPax', NULL, NULL, N'Cancelled Pax', N'İptal Kişi', 80, 'N'),
                  ('CancelledAmount', NULL, NULL, N'Cancelled Amount', N'İptal Tutarı', 95, 'A'),
                  ('CancelPercent', NULL, NULL, N'Cancelled %', N'İptal %', 70, 'P'),
                  ('NoShows', NULL, 14759, N'No Shows', N'No Showlar', 80, 'N'),
                  ('SharePercent', NULL, NULL, N'Share %', N'Pay %', 65, 'P'),
                  ('PaxAverage', NULL, NULL, N'Amount per Pax', N'Kişi Başı Tutar', 100, 'A'),
                  ('LastPax', NULL, NULL, N'Last Year Pax', N'Geçen Yıl Kişi', 95, 'N'),
                  ('LastAmount', NULL, NULL, N'Last Year Amount', N'Geçen Yıl Tutar', 105, 'A'),
                  ('PaxChange', NULL, NULL, N'Pax Change %', N'Kişi Farkı %', 90, 'P'),
                  ('AmountChange', NULL, NULL, N'Amount Change %', N'Tutar Farkı %', 100, 'P'),
                  ('YearNo', NULL, 11812, N'Year', N'Yıl', 50, 'N'),
                  ('M01', NULL, 13027, N'January', N'Ocak', 65, 'N'),
                  ('M02', NULL, 13028, N'February', N'Şubat', 65, 'N'),
                  ('M03', NULL, 13029, N'March', N'Mart', 65, 'N'),
                  ('M04', NULL, 13030, N'April', N'Nisan', 65, 'N'),
                  ('M05', NULL, 13031, N'May', N'Mayıs', 65, 'N'),
                  ('M06', NULL, 13032, N'June', N'Haziran', 65, 'N'),
                  ('M07', NULL, 13033, N'July', N'Temmuz', 65, 'N'),
                  ('M08', NULL, 13034, N'August', N'Ağustos', 65, 'N'),
                  ('M09', NULL, 13035, N'September', N'Eylül', 75, 'N'),
                  ('M10', NULL, 13036, N'October', N'Ekim', 65, 'N'),
                  ('M11', NULL, 13037, N'November', N'Kasım', 75, 'N'),
                  ('M12', NULL, 13038, N'December', N'Aralık', 75, 'N'),
                  ('ResultName', NULL, 12822, N'Result', N'Sonuç', 170, 'T'),
                  ('ContractID', NULL, 11898, N'Contract #', N'Kontrat No', 80, 'N'),
                  ('AdultPrice', NULL, NULL, N'Adult Price', N'Yetişkin Fiyatı', 95, 'A'),
                  ('ChildPrice', NULL, NULL, N'Child Price', N'Çocuk Fiyatı', 90, 'A'),
                  ('PaidAdults', NULL, NULL, N'Paying Adults', N'Ücretli Yetişkin', 105, 'N'),
                  ('PaidChildren', NULL, NULL, N'Paying Children', N'Ücretli Çocuk', 100, 'N'),
                  ('ListAmount', NULL, NULL, N'Contract Amount', N'Kontrat Tutarı', 100, 'A'),
                  ('ExpectedAmount', NULL, NULL, N'Expected Amount', N'Olması Gereken', 105, 'A'),
                  ('ExpectedCurrency', NULL, NULL, N'Expected Currency', N'Olması Gereken Döviz', 90, 'T'),
                  ('RecordedAmount', NULL, NULL, N'Recorded Amount', N'Kayıtlı Tutar', 100, 'A'),
                  ('Difference', NULL, NULL, N'Difference', N'Fark', 85, 'A'),
                  ('CompanyName', NULL, 10766, N'Company', N'Firma', 200, 'T'),
                  ('ServiceName', NULL, 11979, N'Service', N'Hizmet', 220, 'T'),
                  ('CostAmount', NULL, NULL, N'Cost', N'Maliyet', 95, 'A'),
                  ('VatRate', NULL, 10737, N'VAT', N'KDV', 55, 'P'),
                  ('SalesAmount', NULL, NULL, N'Sales Amount', N'Satış Tutarı', 95, 'A'),
                  ('Margin', NULL, NULL, N'Margin', N'Kalan', 90, 'A'),
                  ('MarginPercent', NULL, NULL, N'Margin %', N'Kalan %', 70, 'P'),
                  ('MissingSales', NULL, NULL, N'Tickets Without Amount', N'Tutarsız Bilet', 95, 'N'),
                  ('MissingCosts', NULL, NULL, N'Services Without Cost', N'Maliyetsiz Hizmet', 115, 'N'),
                  ('MissingNames', NULL, NULL, N'Missing Services', N'Eksik Hizmetler', 280, 'T'))
           AS V ([FieldKey], [Field], [CaptionID], [TextEN], [TextTR], [Width], [Format]);
GO

/* Süzgeçler. [Kind]: Date ya da seçim listesinin türü. */
CREATE OR ALTER FUNCTION [excursion].[TourReportFilters] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[FilterKey], V.[Kind], V.[CaptionID], V.[TextEN], V.[TextTR]
    FROM  (VALUES ('TourFrom', 'Date', NULL, N'Tour Date From', N'Tur Tarihi Başlangıç'),
                  ('TourTo', 'Date', NULL, N'Tour Date To', N'Tur Tarihi Bitiş'),
                  ('SoldFrom', 'Date', NULL, N'Sale Date From', N'Satış Tarihi Başlangıç'),
                  ('SoldTo', 'Date', NULL, N'Sale Date To', N'Satış Tarihi Bitiş'),
                  ('CancelFrom', 'Date', NULL, N'Cancel Date From', N'İptal Tarihi Başlangıç'),
                  ('CancelTo', 'Date', NULL, N'Cancel Date To', N'İptal Tarihi Bitiş'),
                  ('Years', 'Year', 11812, N'Year', N'Yıl'),
                  ('Groupings', 'Grouping', 12746, N'Grouping', N'Gruplandırma'),
                  ('Tours', 'Tour', 11092, N'Tour', N'Tur'),
                  ('Guides', 'Guide', 12287, N'Guide', N'Rehber'),
                  ('TourGuides', 'TourGuide', 10345, N'Tour Guide', N'Tur Rehberi'),
                  ('Operators', 'Operator', 11047, N'Operator', N'Operatör'),
                  ('Regions', 'Region', 10538, N'Region', N'Bölge'),
                  ('SubRegions', 'SubRegion', 10539, N'Sub Region', N'Alt Bölge'),
                  ('Hotels', 'Hotel', 10097, N'Hotel', N'Otel'),
                  ('Sellings', 'Selling', 12043, N'Selling Type', N'Satış Tipi'),
                  ('Payments', 'Payment', 13913, N'Payment Type', N'Ödeme Şekli'),
                  ('Statuses', 'Status', 10306, N'Status', N'Durum'),
                  ('Companies', 'Company', 10766, N'Company', N'Firma'),
                  ('TaskTypes', 'TaskType', NULL, N'Task Type', N'Görev Tipi'),
                  ('VehicleTypes', 'VehicleType', 12290, N'Vehicle Type', N'Araç Tipi'),
                  ('Carriers', 'Carrier', NULL, N'Carrier', N'Taşıyıcı'),
                  ('PriceResults', 'PriceResult', 12822, N'Result', N'Sonuç'),
                  ('CostResults', 'CostResult', 12822, N'Result', N'Sonuç'),
                  ('ControlResults', 'ControlResult', 12822, N'Result', N'Sonuç'))
           AS V ([FilterKey], [Kind], [CaptionID], [TextEN], [TextTR]);
GO

/* Sabit seçimler. Gruplama numaraları [GetTourFigureRows] içindeki CASE ile aynıdır. */
CREATE OR ALTER FUNCTION [excursion].[TourReportOptions] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[Kind], V.[ID], V.[CaptionID], V.[TextEN], V.[TextTR]
    FROM  (VALUES ('Grouping', 1, 11092, N'Tour', N'Tur'), ('Grouping', 2, 12287, N'Guide', N'Rehber'),
                  ('Grouping', 3, 11047, N'Operator', N'Operatör'), ('Grouping', 4, 10538, N'Region', N'Bölge'),
                  ('Grouping', 5, 10539, N'Sub Region', N'Alt Bölge'), ('Grouping', 6, 10097, N'Hotel', N'Otel'),
                  ('Grouping', 7, 12043, N'Selling Type', N'Satış Tipi'),
                  ('Grouping', 8, 13913, N'Payment Type', N'Ödeme Şekli'),
                  ('Grouping', 9, NULL, N'Tour Month', N'Tur Ayı'),
                  ('Grouping', 10, 15782, N'Tour Date', N'Tur Tarihi'),
                  ('Status', 1, NULL, N'Valid', N'Geçerli'), ('Status', 3, 10024, N'Cancelled', N'İptal'),
                  ('PriceResult', 1, NULL, N'No price in contract', N'Kontratta fiyat yok'),
                  ('PriceResult', 2, NULL, N'No amount recorded', N'Tutar yazılmamış'),
                  ('PriceResult', 3, NULL, N'Amount differs', N'Tutar farklı'),
                  ('PriceResult', 4, NULL, N'Currency differs', N'Döviz farklı'),
                  ('PriceResult', 5, NULL, N'Correct', N'Doğru'),
                  ('CostResult', 1, NULL, N'Calculated', N'Hesaplandı'),
                  ('CostResult', 2, NULL, N'No cost price', N'Maliyet fiyatı yok'),
                  ('CostResult', 3, NULL, N'No company on service card', N'Hizmet kartında firma yok'),
                  ('CostResult', 4, NULL, N'Cost price is zero', N'Maliyet fiyatı sıfır'),
                  ('ControlResult', 1, NULL, N'Complete', N'Tamam'),
                  ('ControlResult', 2, NULL, N'Tour has no services', N'Turda hizmet yok'),
                  ('ControlResult', 3, NULL, N'Cost is missing', N'Maliyet eksik'),
                  ('ControlResult', 4, NULL, N'Sales amount is missing', N'Satış tutarı eksik'),
                  ('ControlResult', 5, NULL, N'Different currencies', N'Farklı dövizler'),
                  ('ControlResult', 6, NULL, N'Loss', N'Zarar'),
                  ('Flag', 1, 10002, N'Yes', N'Evet'),
                  ('Total', 0, NULL, N'Total', N'Toplam'))
           AS V ([Kind], [ID], [CaptionID], [TextEN], [TextTR]);
GO

/* Raporlar. [Type] raporun açıldığı formdur (başlıktaki liste). [SystemID] adı veren menü satırıdır. [Family]: 1 liste,
   2 istatistik ve hesap. [Period], tarih süzgecinin ilk değeri: T bugün, W son 7 gün, M ay başından bugüne.
   {sales}: satış süzgeçleri. Sonunda ! olan süzgeç zorunludur. */
CREATE OR ALTER FUNCTION [excursion].[TourReportDefinitions] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[ReportID], V.[Type], V.[Order], V.[Family], V.[GroupEN], V.[GroupTR], V.[SystemID], V.[Period],
           REPLACE(V.[Filters], '{sales}', 'Tours,Guides,Operators,Regions,SubRegions,Hotels,Sellings,Payments')
               AS [Filters], V.[Fields]
    FROM  (VALUES
        (40001, 0, 1, 1, N'Lists', N'Listeler', 10558, 'T', 'TourFrom,TourTo,SoldFrom,SoldTo,{sales}',
         'TourName,TourDate,PickupTime,RegionName,HotelName,RoomNumber,TicketCode,PaxNo,TitleName,ClientName,Age,'
         + 'NationalityName,OperatorName,Voucher,GuideName,SoldDate,NoShow,Notes'),
        (40010, 0, 2, 1, N'Lists', N'Listeler', 10560, 'W', 'TourFrom,TourTo,SoldFrom,SoldTo,{sales},Statuses',
         'TicketCode,GuideName,SoldDate,TourDate,TourName,OperatorName,HotelName,RoomNumber,ClientName,Voucher,Adult,'
         + 'Child,Infant,SellingName,PaymentName,Provision,Amount,SettledAmount,CurrencyCode,StatusName,CancelledOn,'
         + 'Notes'),
        (40003, 0, 3, 1, N'Lists', N'Listeler', 10561, 'W', 'CancelFrom,CancelTo,TourFrom,TourTo,{sales}',
         'TicketCode,GuideName,CancelledOn,SoldDate,TourDate,CancelDays,TourName,OperatorName,HotelName,RoomNumber,'
         + 'ClientName,Voucher,Adult,Child,Infant,SellingName,PaymentName,Amount,CurrencyCode,CancelNote,Notes'),
        (40002, 0, 11, 1, N'Transfers', N'Transferler', 10559, 'T',
         'TourFrom!,TourTo!,Tours,Regions,SubRegions,Hotels,Guides,Operators',
         'TourDate,TourName,MainCode,PlanCode,PickupTime,RegionName,HotelName,RoomNumber,ClientName,Phone,Adult,Child,'
         + 'Infant,TicketCode,OperatorName,GuideName,VehicleCode,Plate,DriverName,TourGuideName,TransferistName,'
         + 'MeetingPoint,DropCode,Notes,TransferNotes'),
        (40004, 0, 12, 1, N'Transfers', N'Transferler', 10562, 'T',
         'TourFrom!,TourTo!,Tours,TourGuides,TaskTypes,VehicleTypes,Carriers',
         'TourDate,TourName,TaskTypeName,MainCode,PlanCode,TaskNo,StartTime,EndTime,VehicleTypeName,VehicleCode,Plate,'
         + 'CarrierName,DriverName,TourGuideName,TransferistName,Adult,Child,Infant,TotalPax,Seats,MeetingPoint,'
         + 'ReturnPoint,TransferNotes'),
        (40005, 0, 13, 1, N'Transfers', N'Transferler', 10563, 'T',
         'TourFrom!,TourTo!,Tours,TaskTypes,VehicleTypes,Carriers',
         'CarrierName,TourDate,StartTime,EndTime,TourName,PlanCode,VehicleTypeName,VehicleCode,Plate,DriverName,'
         + 'EscortName,TotalPax,MeetingPoint,ReturnPoint,TransferNotes'),
        (40006, 0, 21, 2, N'Statistics', N'İstatistikler', 10564, 'M', 'TourFrom,TourTo,SoldFrom,SoldTo,{sales}',
         'GroupTour,GroupRegion,Tickets,Adult,Child,Infant,TotalPax,Amount,CurrencyCode,CancelledTickets,CancelledPax,'
         + 'CancelledAmount'),
        (40007, 0, 22, 2, N'Statistics', N'İstatistikler', 10566, '', 'Years!,Groupings!,{sales}',
         'YearNo,Group1,Group2,M01,M02,M03,M04,M05,M06,M07,M08,M09,M10,M11,M12,TotalPax,LastPax,PaxChange'),
        (40008, 0, 23, 2, N'Statistics', N'İstatistikler', 10565, 'M', 'TourFrom!,TourTo!,Tours,TourGuides',
         'TourGuideName,TourName,Days,Tasks,Tickets,Adult,Child,Infant,TotalPax'),
        (40009, 0, 24, 2, N'Statistics', N'İstatistikler', 10569, 'M', 'TourFrom,TourTo,SoldFrom,SoldTo,{sales}',
         'GroupGuide,Tickets,TotalPax,Amount,CurrencyCode,SharePercent,PaxAverage,CancelledTickets,CancelPercent,'
         + 'NoShows,LastPax,LastAmount,PaxChange,AmountChange'),
        (40021, 1, 1, 2, N'', N'', 10321, 'M', 'TourFrom,TourTo,SoldFrom,SoldTo,Groupings!,{sales}',
         'Group1,Group2,Tickets,Adult,Child,Infant,TotalPax,Amount,CurrencyCode,CancelledTickets,CancelledPax,'
         + 'CancelledAmount,NoShows'),
        (40022, 2, 1, 2, N'', N'', 10322, 'W', 'TourFrom,TourTo,SoldFrom,SoldTo,PriceResults,{sales}',
         'ResultName,TicketCode,SoldDate,TourDate,TourName,RegionName,HotelName,OperatorName,GuideName,SellingName,'
         + 'ContractID,PaidAdults,PaidChildren,AdultPrice,ChildPrice,ListAmount,ExpectedAmount,ExpectedCurrency,'
         + 'RecordedAmount,CurrencyCode,Difference,SettledAmount'),
        (40023, 3, 1, 2, N'', N'', 12270, 'W', 'TourFrom,TourTo,SoldFrom,SoldTo,CostResults,Companies,{sales}',
         'CompanyName,ServiceName,TourName,ResultName,ContractID,AdultPrice,ChildPrice,Tickets,PaidAdults,PaidChildren,'
         + 'CostAmount,CurrencyCode,VatRate'),
        (40024, 4, 1, 2, N'', N'', 12271, 'W', 'TourFrom!,TourTo!,Tours,TaskTypes,VehicleTypes,Carriers',
         'CarrierName,VehicleTypeName,TourName,TaskTypeName,Days,Tasks,TotalPax,Seats,Occupancy,PaxPerTask'),
        (40025, 5, 1, 2, N'', N'', 12272, 'W', 'TourFrom!,TourTo!,ControlResults,{sales}',
         'TourDate,TourName,ResultName,Tickets,TotalPax,SalesAmount,CostAmount,CurrencyCode,Margin,MarginPercent,'
         + 'MissingSales,MissingCosts,MissingNames'),
        (40026, 6, 1, 2, N'', N'', 12273, 'M', 'TourFrom,TourTo,SoldFrom,SoldTo,Groupings!,{sales}',
         'Group1,Group2,Tickets,TotalPax,Amount,CurrencyCode,SharePercent,PaxAverage,CancelledTickets,CancelPercent,'
         + 'LastPax,LastAmount,PaxChange,AmountChange'),
        (40027, 7, 1, 2, N'', N'', 12275, 'W', 'TourFrom,TourTo,SoldFrom,SoldTo,PriceResults,{sales}',
         'TourName,RegionName,SellingName,ResultName,ContractID,AdultPrice,ChildPrice,Tickets,PaidAdults,PaidChildren,'
         + 'ExpectedAmount,ExpectedCurrency,RecordedAmount,CurrencyCode,Difference'))
           AS V ([ReportID], [Type], [Order], [Family], [GroupEN], [GroupTR], [SystemID], [Period], [Filters],
                 [Fields]);
GO

/* Liste raporları. [GetTourReportCenterList] çağırır: #Names, #Selected ve #Sales hazırdır, yetki sorulmuştur. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourListRows]
(
    @UserId   int,
    @ReportID int,
    @Language varchar(3),
    @Skip     bigint,
    @Size     int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @ReportID = 40001
    BEGIN
        -- İsim listesi: her yolcu bir satır.
        SELECT NT.[Name] AS [TourName], CONVERT(varchar(10), S.[TourDate], 23) AS [TourDate],
               ISNULL(CONVERT(varchar(5), T.[PickupTime]), '') AS [PickupTime], NR.[Name] AS [RegionName],
               NH.[Name] AS [HotelName], T.[RoomNumber], ISNULL(K.[TicketCode], '') AS [TicketCode], X.[PaxNo],
               NX.[Name] AS [TitleName], X.[FullName] AS [ClientName], NULLIF(X.[Age], 0) AS [Age],
               ISNULL(NULLIF(GN.TextUser, N''), ISNULL(GN.TextEN, N'')) AS [NationalityName],
               NO.[Name] AS [OperatorName], IIF(X.[Voucher] = '', T.[Voucher], X.[Voucher]) AS [Voucher],
               NG.[Name] AS [GuideName], CONVERT(varchar(10), S.[SoldDate], 23) AS [SoldDate],
               ISNULL(NF.[Name], N'') AS [NoShow], T.[Notes], COUNT(*) OVER () AS [TotalCount]
        FROM   #Sales AS S
               INNER JOIN [excursion].[TicketSales] AS T
                       ON T.[TicketSaleID] = S.[TicketSaleID]
               INNER JOIN [excursion].[TicketPaxes] AS X
                       ON  X.[TicketSaleID] = S.[TicketSaleID]
                       AND X.[Active] = 1
               LEFT JOIN [excursion].[Tickets] AS K
                      ON K.[TicketID] = T.[TicketID]
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = X.[NationalityID]
               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
               LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = S.[TourID]
               LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = S.[RegionID]
               LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = S.[HotelID]
               LEFT JOIN #Names AS NX ON NX.[Kind] = 'Title' AND NX.[ID] = X.[TitleID]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = S.[OperatorID]
               LEFT JOIN #Names AS NG ON NG.[Kind] = 'Guide' AND NG.[ID] = S.[GuideID]
               LEFT JOIN #Names AS NF ON NF.[Kind] = 'Flag' AND NF.[ID] = CONVERT(int, X.[IsNoShow])
        WHERE  S.[Status] = 1
        ORDER BY NT.[Name], S.[TourDate], NG.[Name], K.[TicketCode], S.[TicketSaleID], X.[PaxNo], X.[TicketPaxID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @ReportID IN (40003, 40010)
    BEGIN
        -- Bilet kontrol listesi (geçerli ve iptal) ve iptal listesi: her bilet bir satır.
        SELECT ISNULL(K.[TicketCode], '') AS [TicketCode], NG.[Name] AS [GuideName],
               CONVERT(varchar(10), S.[SoldDate], 23) AS [SoldDate],
               CONVERT(varchar(10), S.[TourDate], 23) AS [TourDate],
               ISNULL(CONVERT(varchar(10), T.[CancelledOn], 23), '') AS [CancelledOn],
               DATEDIFF(DAY, T.[CancelledOn], S.[TourDate]) AS [CancelDays], T.[CancelNote], NT.[Name] AS [TourName],
               NO.[Name] AS [OperatorName], NH.[Name] AS [HotelName], T.[RoomNumber],
               ISNULL(X.[FullName], N'') AS [ClientName], T.[Voucher], S.[Adult], S.[Child], S.[Infant],
               NS.[Name] AS [SellingName], NP.[Name] AS [PaymentName], T.[Provision], S.[Amount], S.[SettledAmount],
               ISNULL(NC.[Code], N'') AS [CurrencyCode], NU.[Name] AS [StatusName], T.[Notes],
               COUNT(*) OVER () AS [TotalCount]
        FROM   #Sales AS S
               INNER JOIN [excursion].[TicketSales] AS T
                       ON T.[TicketSaleID] = S.[TicketSaleID]
               LEFT JOIN [excursion].[Tickets] AS K
                      ON K.[TicketID] = T.[TicketID]
               OUTER APPLY (SELECT TOP (1) M.[FullName]
                            FROM   [excursion].[TicketPaxes] AS M
                            WHERE  M.[TicketSaleID] = S.[TicketSaleID]
                            AND    M.[Active] = 1
                            ORDER BY IIF(M.[FullName] = N'', 1, 0), M.[PaxNo]) AS X
               LEFT JOIN #Names AS NG ON NG.[Kind] = 'Guide' AND NG.[ID] = S.[GuideID]
               LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = S.[TourID]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = S.[OperatorID]
               LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = S.[HotelID]
               LEFT JOIN #Names AS NS ON NS.[Kind] = 'Selling' AND NS.[ID] = S.[SellingID]
               LEFT JOIN #Names AS NP ON NP.[Kind] = 'Payment' AND NP.[ID] = S.[PaymentID]
               LEFT JOIN #Names AS NC ON NC.[Kind] = 'Currency' AND NC.[ID] = S.[CurrencyID]
               LEFT JOIN #Names AS NU ON NU.[Kind] = 'Status' AND NU.[ID] = S.[Status]
        WHERE  @ReportID = 40010
        OR     S.[Status] = 3
        ORDER BY K.[TicketCode], NG.[Name], S.[TourDate], S.[TicketSaleID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @ReportID = 40002
    BEGIN
        /* Çıkış listesi: planı yapılmış biletler. Araç ve kişiler toplama görevinindir; o yoksa dağıtma görevinin.
           Telefon, yolcu listesindeki gibi yalnızca Satış formunda Update (10442) yetkisi olana dolu gelir. */
        DECLARE @SalesForm int = [system].[EntityFormID]('TicketSales', 0);
        DECLARE @Shown     bit = IIF([system].[IsSuperUser](@UserId) = 1
                                     OR EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                                                WHERE  G.[Form] = @SalesForm
                                                AND    G.[Grants] BETWEEN 10439 AND 10442), 1, 0);

        SELECT CONVERT(varchar(10), S.[TourDate], 23) AS [TourDate], NT.[Name] AS [TourName],
               ISNULL(M.[PlanCode], '') AS [MainCode], A.[PlanCode],
               ISNULL(CONVERT(varchar(5), P.[PlannedTime]), '') AS [PickupTime], NR.[Name] AS [RegionName],
               NH.[Name] AS [HotelName], T.[RoomNumber], ISNULL(X.[FullName], N'') AS [ClientName],
               IIF(@Shown = 1, ISNULL(Y.[Phone], ''), '') AS [Phone], S.[Adult], S.[Child], S.[Infant],
               ISNULL(K.[TicketCode], '') AS [TicketCode], NO.[Name] AS [OperatorName], NG.[Name] AS [GuideName],
               ISNULL(V.[Code], '') AS [VehicleCode], A.[Plate], ISNULL(PD.[Name], N'') AS [DriverName],
               ISNULL(PG.[Name], N'') AS [TourGuideName], ISNULL(PT.[Name], N'') AS [TransferistName],
               A.[MeetingPoint], IIF(P.[DropTaskID] = P.[PickupTaskID], '', ISNULL(P.[DropCode], '')) AS [DropCode],
               T.[Notes], A.[TransferNotes], COUNT(*) OVER () AS [TotalCount]
        FROM   #Sales AS S
               INNER JOIN [excursion].[TicketPlanRows]() AS P
                       ON P.[TicketSaleID] = S.[TicketSaleID]
               INNER JOIN [excursion].[TransferTasks] AS A
                       ON A.[TransferTaskID] = ISNULL(P.[PickupTaskID], P.[DropTaskID])
               LEFT JOIN [excursion].[TransferTasks] AS M
                      ON  M.[TransferTaskID] = A.[MainTaskID]
                      AND M.[TransferTaskID] <> A.[TransferTaskID]
                      AND M.[Active] = 1
               INNER JOIN [excursion].[TicketSales] AS T
                       ON T.[TicketSaleID] = S.[TicketSaleID]
               LEFT JOIN [excursion].[Tickets] AS K
                      ON K.[TicketID] = T.[TicketID]
               LEFT JOIN [operation].[Vehicles] AS V
                      ON V.[VehiclesID] = A.[VehicleID]
               LEFT JOIN [operation].[Persons] AS PD
                      ON PD.[PersonID] = A.[DriverID]
               LEFT JOIN [operation].[Persons] AS PG
                      ON PG.[PersonID] = A.[GuideID]
               LEFT JOIN [operation].[Persons] AS PT
                      ON PT.[PersonID] = A.[TransferistID]
               OUTER APPLY (SELECT TOP (1) Z.[FullName]
                            FROM   [excursion].[TicketPaxes] AS Z
                            WHERE  Z.[TicketSaleID] = S.[TicketSaleID]
                            AND    Z.[Active] = 1
                            ORDER BY IIF(Z.[FullName] = N'', 1, 0), Z.[PaxNo]) AS X
               OUTER APPLY (SELECT TOP (1) Z.[Phone]
                            FROM   [excursion].[TicketPaxes] AS Z
                            WHERE  Z.[TicketSaleID] = S.[TicketSaleID]
                            AND    Z.[Active] = 1
                            AND    Z.[Phone] <> ''
                            ORDER BY Z.[PaxNo]) AS Y
               LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = S.[TourID]
               LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = S.[RegionID]
               LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = S.[HotelID]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = S.[OperatorID]
               LEFT JOIN #Names AS NG ON NG.[Kind] = 'Guide' AND NG.[ID] = S.[GuideID]
        WHERE  S.[Status] = 1
        ORDER BY S.[TourDate], NT.[Name], ISNULL(M.[TaskNo], A.[TaskNo]), A.[TaskNo],
                 IIF(P.[PlannedTime] IS NULL, 1, 0), P.[PlannedTime], NR.[Name], NH.[Name], S.[TicketSaleID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    /* Transfer görev listesi (40004) ve araç sipariş listesi (40005; tipi OTO olan kendi araçları girmez, rehber yerine
       varsa transferist yazılır, sıra taşıyıcıya göredir). Bebek koltuk tutmaz: [TotalPax] yetişkin ve çocuktur. */
    SELECT CONVERT(varchar(10), A.[TourDate], 23) AS [TourDate], NT.[Name] AS [TourName], NK.[Name] AS [TaskTypeName],
           ISNULL(M.[PlanCode], '') AS [MainCode], A.[PlanCode], A.[TaskNo],
           ISNULL(CONVERT(varchar(5), A.[StartTime]), '') AS [StartTime],
           ISNULL(CONVERT(varchar(5), A.[EndTime]), '') AS [EndTime], ISNULL(NV.[Name], N'') AS [VehicleTypeName],
           ISNULL(V.[Code], '') AS [VehicleCode], A.[Plate], ISNULL(NC.[Name], N'') AS [CarrierName],
           ISNULL(PD.[Name], N'') AS [DriverName], ISNULL(PG.[Name], N'') AS [TourGuideName],
           ISNULL(PT.[Name], N'') AS [TransferistName], COALESCE(PT.[Name], PG.[Name], N'') AS [EscortName],
           ISNULL(X.[Adult], 0) AS [Adult], ISNULL(X.[Child], 0) AS [Child], ISNULL(X.[Infant], 0) AS [Infant],
           ISNULL(X.[Adult] + X.[Child], 0) AS [TotalPax], ISNULL(O.[Order], 0) AS [Seats],
           A.[MeetingPoint], A.[ReturnPoint], A.[TransferNotes], COUNT(*) OVER () AS [TotalCount]
    FROM   [excursion].[TransferTasks] AS A
           LEFT JOIN [excursion].[TransferTasks] AS M
                  ON  M.[TransferTaskID] = A.[MainTaskID]
                  AND M.[TransferTaskID] <> A.[TransferTaskID]
                  AND M.[Active] = 1
           LEFT JOIN #TaskPaxes AS X
                  ON X.[TransferTaskID] = A.[TransferTaskID]
           LEFT JOIN [operation].[Operations] AS O
                  ON O.[OperationID] = A.[VehicleTypeID]
           LEFT JOIN [operation].[Vehicles] AS V
                  ON V.[VehiclesID] = A.[VehicleID]
           LEFT JOIN [operation].[Persons] AS PD
                  ON PD.[PersonID] = A.[DriverID]
           LEFT JOIN [operation].[Persons] AS PG
                  ON PG.[PersonID] = A.[GuideID]
           LEFT JOIN [operation].[Persons] AS PT
                  ON PT.[PersonID] = A.[TransferistID]
           LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = A.[ExcursionID]
           LEFT JOIN #Names AS NK ON NK.[Kind] = 'TaskType' AND NK.[ID] = A.[TypeID]
           LEFT JOIN #Names AS NV ON NV.[Kind] = 'VehicleType' AND NV.[ID] = A.[VehicleTypeID]
           LEFT JOIN #Names AS NC ON NC.[Kind] = 'Carrier' AND NC.[ID] = A.[CarrierID]
    WHERE  A.[TransferTaskID] IN (SELECT K.[TransferTaskID] FROM #Tasks AS K)
    AND   (@ReportID = 40004 OR ISNULL(A.[VehicleTypeID], 0) <> 10051)
    ORDER BY IIF(@ReportID = 40005, ISNULL(NC.[Name], N''), N''), A.[TourDate],
             IIF(@ReportID = 40005, A.[StartTime], NULL), NT.[Name], ISNULL(M.[TaskNo], A.[TaskNo]), A.[TypeID],
             A.[TaskNo], A.[TransferTaskID]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* İstatistik, performans, fiyat ve maliyet. [GetTourReportCenterList] çağırır: #Names, #Selected, #Sales, #Tasks ve
   #TaskPaxes hazırdır, yetki sorulmuştur. #Sales'te IsLast 1 olanlar geçen yılın aynı günlerinin satışlarıdır. */
CREATE OR ALTER PROCEDURE [excursion].[GetTourFigureRows]
(
    @ReportID int,
    @Skip     bigint,
    @Size     int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Total nvarchar(400) = (SELECT N.[Name] FROM #Names AS N WHERE N.[Kind] = 'Total');
    DECLARE @G1    int = CASE @ReportID WHEN 40006 THEN 1 WHEN 40009 THEN 2
                                        ELSE (SELECT MIN(X.[ID]) FROM #Selected AS X WHERE X.[Code] = 'Groupings') END;
    DECLARE @G2    int = CASE @ReportID WHEN 40006 THEN 4 WHEN 40009 THEN 0
                                        ELSE ISNULL((SELECT MAX(X.[ID]) FROM #Selected AS X
                                                     WHERE  X.[Code] = 'Groupings' AND X.[ID] <> @G1), 0) END;

    IF @ReportID IN (40006, 40007, 40009, 40021, 40026)
    BEGIN
        /* Gruplama değeri kayıt numarasıdır; ayda yyyymm, günde yyyymmdd. */
        SELECT S.[IsLast], S.[Status], S.[TourDate], S.[CurrencyID], ISNULL(S.[Amount], 0) AS [Amount], S.[Adult],
               S.[Child], S.[Infant], S.[Adult] + S.[Child] + S.[Infant] AS [Pax],
               IIF(S.[Status] = 1, (SELECT COUNT(*) FROM [excursion].[TicketPaxes] AS X
                                    WHERE  X.[TicketSaleID] = S.[TicketSaleID] AND X.[Active] = 1
                                    AND    X.[IsNoShow] = 1), 0) AS [NoShows],
               ISNULL(MAX(IIF(V.[No] = 1, V.[Value], NULL)), 0) AS [K1],
               ISNULL(MAX(IIF(V.[No] = 2, V.[Value], NULL)), 0) AS [K2]
        INTO   #Keys
        FROM   #Sales AS S
               CROSS APPLY (SELECT D.[No],
                                   CASE D.[Dimension]
                                       WHEN 1 THEN S.[TourID]
                                       WHEN 2 THEN S.[GuideID]
                                       WHEN 3 THEN S.[OperatorID]
                                       WHEN 4 THEN S.[RegionID]
                                       WHEN 5 THEN S.[SubRegionID]
                                       WHEN 6 THEN S.[HotelID]
                                       WHEN 7 THEN S.[SellingID]
                                       WHEN 8 THEN S.[PaymentID]
                                       WHEN 9 THEN (YEAR(S.[TourDate]) + S.[IsLast]) * 100 + MONTH(S.[TourDate])
                                       WHEN 10 THEN CONVERT(int, CONVERT(char(8),
                                                            DATEADD(YEAR, S.[IsLast], S.[TourDate]), 112))
                                       ELSE 0 END AS [Value]
                            FROM  (VALUES (1, @G1), (2, @G2)) AS D ([No], [Dimension])) AS V
        GROUP BY S.[TicketSaleID], S.[IsLast], S.[Status], S.[TourDate], S.[CurrencyID], S.[Amount], S.[Adult],
                 S.[Child], S.[Infant]
        OPTION (RECOMPILE);

        /* Grupların adı: ay yyyy-mm, gün yyyy-mm-dd. Numarası olmayan (ör. operatörsüz) satış "-" altındadır. */
        CREATE TABLE #GroupNames ([No] tinyint NOT NULL, [ID] int NOT NULL,
                                  [Name] nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL, PRIMARY KEY ([No], [ID]));
        INSERT INTO #GroupNames ([No], [ID], [Name])
        SELECT D.[No], K.[ID],
               CASE WHEN D.[Dimension] = 9 THEN CONCAT(K.[ID] / 100, N'-', RIGHT(CONCAT('0', K.[ID] % 100), 2))
                    WHEN D.[Dimension] = 10 THEN CONVERT(nvarchar(10), CONVERT(date, CONVERT(char(8), K.[ID])), 23)
                    ELSE ISNULL(NULLIF(N.[Name], N''), N'-') END
        FROM  (VALUES (1, @G1), (2, @G2)) AS D ([No], [Dimension])
               INNER JOIN (SELECT DISTINCT 1 AS [No], X.[K1] AS [ID] FROM #Keys AS X
                           UNION ALL
                           SELECT DISTINCT 2, X.[K2] FROM #Keys AS X) AS K
                       ON K.[No] = D.[No]
               LEFT JOIN #Names AS N
                      ON  N.[ID] = K.[ID]
                      AND N.[Kind] = CASE D.[Dimension] WHEN 1 THEN 'Tour' WHEN 2 THEN 'Guide' WHEN 3 THEN 'Operator'
                                                        WHEN 4 THEN 'Region' WHEN 5 THEN 'SubRegion' WHEN 6 THEN 'Hotel'
                                                        WHEN 7 THEN 'Selling' WHEN 8 THEN 'Payment' END
        WHERE  D.[Dimension] > 0;

        IF @ReportID = 40007
        BEGIN
            -- Yılın aylarına göre kişi; her seçilen yıl ayrı satırdır ve bir önceki yılın bütünüyle karşılaştırılır.
            WITH Sums AS
            (
                SELECT Y.[ID] AS [YearNo], K.[K1], K.[K2], GROUPING(K.[K1]) AS [IsTotal],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 1, K.[Pax], 0)) AS [M01],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 2, K.[Pax], 0)) AS [M02],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 3, K.[Pax], 0)) AS [M03],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 4, K.[Pax], 0)) AS [M04],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 5, K.[Pax], 0)) AS [M05],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 6, K.[Pax], 0)) AS [M06],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 7, K.[Pax], 0)) AS [M07],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 8, K.[Pax], 0)) AS [M08],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 9, K.[Pax], 0)) AS [M09],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 10, K.[Pax], 0)) AS [M10],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 11, K.[Pax], 0)) AS [M11],
                       SUM(IIF(V.[IsYear] = 1 AND MONTH(K.[TourDate]) = 12, K.[Pax], 0)) AS [M12],
                       SUM(IIF(V.[IsYear] = 1, K.[Pax], 0)) AS [TotalPax],
                       SUM(IIF(V.[IsYear] = 1, 0, K.[Pax])) AS [LastPax]
                FROM   #Keys AS K
                       INNER JOIN #Selected AS Y
                               ON  Y.[Code] = 'Years'
                               AND YEAR(K.[TourDate]) IN (Y.[ID], Y.[ID] - 1)
                       CROSS APPLY (SELECT IIF(YEAR(K.[TourDate]) = Y.[ID], 1, 0) AS [IsYear]) AS V
                WHERE  K.[Status] = 1
                GROUP BY GROUPING SETS ((Y.[ID], K.[K1], K.[K2]), (Y.[ID]))
            )
            SELECT S.[YearNo], IIF(S.[IsTotal] = 1, @Total, N1.[Name]) AS [Group1], ISNULL(N2.[Name], N'') AS [Group2],
                   S.[M01], S.[M02], S.[M03], S.[M04], S.[M05], S.[M06], S.[M07], S.[M08], S.[M09], S.[M10], S.[M11],
                   S.[M12], S.[TotalPax], S.[LastPax],
                   100.0 * (S.[TotalPax] - S.[LastPax]) / NULLIF(S.[LastPax], 0) AS [PaxChange],
                   IIF(S.[IsTotal] = 1, 1, NULL) AS [RowKind], COUNT(*) OVER () AS [TotalCount]
            FROM   Sums AS S
                   LEFT JOIN #GroupNames AS N1 ON N1.[No] = 1 AND N1.[ID] = S.[K1]
                   LEFT JOIN #GroupNames AS N2 ON N2.[No] = 2 AND N2.[ID] = S.[K2]
            ORDER BY S.[YearNo] DESC, S.[IsTotal] DESC, N1.[Name], S.[K1], N2.[Name], S.[K2]
            OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;

            RETURN;
        END;

        -- Satırlar döviz başınadır. Performans raporları tutara, istatistikler ada göre sıralanır.
        WITH Sums AS
        (
            SELECT K.[CurrencyID], K.[K1], K.[K2], GROUPING(K.[K1]) AS [IsTotal],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 1, 1, 0)) AS [Tickets],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 1, K.[Adult], 0)) AS [Adult],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 1, K.[Child], 0)) AS [Child],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 1, K.[Infant], 0)) AS [Infant],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 1, K.[Pax], 0)) AS [TotalPax],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 1, K.[Amount], 0)) AS [Amount],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 3, 1, 0)) AS [CancelledTickets],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 3, K.[Pax], 0)) AS [CancelledPax],
                   SUM(IIF(K.[IsLast] = 0 AND K.[Status] = 3, K.[Amount], 0)) AS [CancelledAmount],
                   SUM(IIF(K.[IsLast] = 0, K.[NoShows], 0)) AS [NoShows],
                   SUM(IIF(K.[IsLast] = 1 AND K.[Status] = 1, K.[Pax], 0)) AS [LastPax],
                   SUM(IIF(K.[IsLast] = 1 AND K.[Status] = 1, K.[Amount], 0)) AS [LastAmount]
            FROM   #Keys AS K
            GROUP BY GROUPING SETS ((K.[CurrencyID], K.[K1], K.[K2]), (K.[CurrencyID]))
        )
        SELECT IIF(S.[IsTotal] = 1, @Total, N1.[Name]) AS [Group1], ISNULL(N2.[Name], N'') AS [Group2],
               ISNULL(NC.[Code], N'') AS [CurrencyCode], S.[Tickets], S.[Adult], S.[Child], S.[Infant], S.[TotalPax],
               S.[Amount], S.[CancelledTickets], S.[CancelledPax], S.[CancelledAmount], S.[NoShows],
               100.0 * S.[Amount] / NULLIF(SUM(IIF(S.[IsTotal] = 1, S.[Amount], 0))
                                           OVER (PARTITION BY S.[CurrencyID]), 0) AS [SharePercent],
               S.[Amount] / NULLIF(S.[TotalPax], 0) AS [PaxAverage],
               100.0 * S.[CancelledTickets] / NULLIF(S.[Tickets] + S.[CancelledTickets], 0) AS [CancelPercent],
               S.[LastPax], S.[LastAmount],
               100.0 * (S.[TotalPax] - S.[LastPax]) / NULLIF(S.[LastPax], 0) AS [PaxChange],
               100.0 * (S.[Amount] - S.[LastAmount]) / NULLIF(S.[LastAmount], 0) AS [AmountChange],
               IIF(S.[IsTotal] = 1, 1, NULL) AS [RowKind], COUNT(*) OVER () AS [TotalCount]
        FROM   Sums AS S
               LEFT JOIN #GroupNames AS N1 ON N1.[No] = 1 AND N1.[ID] = S.[K1]
               LEFT JOIN #GroupNames AS N2 ON N2.[No] = 2 AND N2.[ID] = S.[K2]
               LEFT JOIN #Names AS NC ON NC.[Kind] = 'Currency' AND NC.[ID] = S.[CurrencyID]
        ORDER BY S.[IsTotal] DESC, IIF(@ReportID IN (40009, 40026), NC.[Code], N''),
                 IIF(@ReportID IN (40009, 40026), S.[Amount], 0) DESC,
                 N1.[Name], S.[K1], N2.[Name], S.[K2], NC.[Code]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;

        RETURN;
    END;

    IF @ReportID = 40008
    BEGIN
        -- Tur rehberi özeti: rehberin görevli olduğu tur günleri ve taşıdığı biletler.
        SELECT IIF(X.[IsTotal] = 1, @Total, NG.[Name]) AS [TourGuideName], ISNULL(NT.[Name], N'') AS [TourName],
               X.[Days], X.[Tasks], X.[Tickets], X.[Adult], X.[Child], X.[Infant],
               X.[Adult] + X.[Child] + X.[Infant] AS [TotalPax], IIF(X.[IsTotal] = 1, 1, NULL) AS [RowKind],
               COUNT(*) OVER () AS [TotalCount]
        FROM  (SELECT T.[GuideID], T.[ExcursionID], GROUPING(T.[GuideID]) AS [IsTotal],
                      COUNT(DISTINCT CONCAT(T.[ExcursionID], '|', T.[TourDate])) AS [Days], COUNT(*) AS [Tasks],
                      SUM(ISNULL(P.[Tickets], 0)) AS [Tickets], SUM(ISNULL(P.[Adult], 0)) AS [Adult],
                      SUM(ISNULL(P.[Child], 0)) AS [Child], SUM(ISNULL(P.[Infant], 0)) AS [Infant]
               FROM   #Tasks AS K
                      INNER JOIN [excursion].[TransferTasks] AS T
                              ON T.[TransferTaskID] = K.[TransferTaskID]
                      LEFT JOIN #TaskPaxes AS P
                             ON P.[TransferTaskID] = K.[TransferTaskID]
               WHERE  T.[GuideID] > 0
               GROUP BY GROUPING SETS ((T.[GuideID], T.[ExcursionID]), ())
               HAVING COUNT(*) > 0) AS X
               LEFT JOIN #Names AS NG ON NG.[Kind] = 'TourGuide' AND NG.[ID] = X.[GuideID]
               LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = X.[ExcursionID]
        ORDER BY X.[IsTotal] DESC, NG.[Name], X.[GuideID], NT.[Name], X.[ExcursionID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;

        RETURN;
    END;

    IF @ReportID = 40024
    BEGIN
        -- Transfer kullanımı: araçların taşıdığı kişi. Transferin fiyatı eskide de yenide de tutulmuyor.
        SELECT ISNULL(NULLIF(NC.[Name], N''), N'-') AS [CarrierName], ISNULL(NV.[Name], N'-') AS [VehicleTypeName],
               NT.[Name] AS [TourName], NK.[Name] AS [TaskTypeName], X.[Days], X.[Tasks], X.[TotalPax], X.[Seats],
               100.0 * X.[SeatPax] / NULLIF(X.[Seats], 0) AS [Occupancy],
               1.0 * X.[TotalPax] / X.[Tasks] AS [PaxPerTask], COUNT(*) OVER () AS [TotalCount]
        FROM  (SELECT T.[CarrierID], T.[VehicleTypeID], T.[ExcursionID], T.[TypeID],
                      COUNT(DISTINCT T.[TourDate]) AS [Days], COUNT(*) AS [Tasks],
                      SUM(ISNULL(P.[Adult] + P.[Child], 0)) AS [TotalPax],
                      SUM(ISNULL(CONVERT(int, O.[Order]), 0)) AS [Seats],
                      SUM(IIF(O.[Order] > 0, ISNULL(P.[Adult] + P.[Child], 0), 0)) AS [SeatPax]
               FROM   #Tasks AS K
                      INNER JOIN [excursion].[TransferTasks] AS T
                              ON T.[TransferTaskID] = K.[TransferTaskID]
                      LEFT JOIN #TaskPaxes AS P
                             ON P.[TransferTaskID] = K.[TransferTaskID]
                      LEFT JOIN [operation].[Operations] AS O
                             ON O.[OperationID] = T.[VehicleTypeID]
               GROUP BY T.[CarrierID], T.[VehicleTypeID], T.[ExcursionID], T.[TypeID]) AS X
               LEFT JOIN #Names AS NC ON NC.[Kind] = 'Carrier' AND NC.[ID] = X.[CarrierID]
               LEFT JOIN #Names AS NV ON NV.[Kind] = 'VehicleType' AND NV.[ID] = X.[VehicleTypeID]
               LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = X.[ExcursionID]
               LEFT JOIN #Names AS NK ON NK.[Kind] = 'TaskType' AND NK.[ID] = X.[TypeID]
        ORDER BY [CarrierName], X.[CarrierID], [VehicleTypeName], X.[VehicleTypeID], NT.[Name], X.[ExcursionID],
                 X.[TypeID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;

        RETURN;
    END;

    IF @ReportID IN (40022, 40027)
    BEGIN
        /* Geçerli satışların bugünkü kontratlarla yeniden hesabı; kural [PriceTicketSale] ile aynıdır. Kontrat tutarı
           her satışta hesaplanır; olması gereken elle satışta girilen tutar, ücretsizde sıfırdır. Yolcusu girilmemiş
           satışta satıştaki sayılar kullanılır. */
        SELECT S.[TicketSaleID], P.[ContractID], P.[Adult] AS [AdultPrice], P.[Child] AS [ChildPrice],
               Q.[Adults] AS [PaidAdults], Q.[Children] AS [PaidChildren], L.[ListAmount], E.[Amount] AS [Expected],
               E.[CurrencyID] AS [ExpectedCurrencyID],
               CASE WHEN S.[SellingID] IN (14184, 14187) AND ISNULL(P.[Adult], 0) = 0 AND ISNULL(P.[Child], 0) = 0
                        THEN 1
                    WHEN S.[Amount] IS NULL AND E.[Amount] > 0 THEN 2
                    WHEN S.[Amount] <> 0 AND E.[Amount] <> 0
                         AND ISNULL(S.[CurrencyID], 0) <> ISNULL(E.[CurrencyID], 0) THEN 4
                    WHEN ISNULL(S.[Amount], 0) <> E.[Amount] THEN 3
                    ELSE 5 END AS [ResultID]
        INTO   #Prices
        FROM   #Sales AS S
               INNER JOIN [excursion].[TicketSales] AS T
                       ON T.[TicketSaleID] = S.[TicketSaleID]
               OUTER APPLY [excursion].[TicketPriceRow](T.[SellingID], T.[OperatorID], T.[HotelID], T.[ExcursionID],
                                                        T.[SoldDate], T.[TourDate]) AS P
               CROSS APPLY (SELECT COUNT(*) AS [Rows], ISNULL(SUM(Z.[IsAdult]), 0) AS [Adults],
                                   ISNULL(SUM(Z.[IsChild]), 0) AS [Children]
                            FROM  (SELECT IIF(X.[TitleID] < 13080
                                              OR (P.[AgeTo] > 0 AND X.[Age] > P.[AgeTo]), 1, 0) AS [IsAdult],
                                          IIF(X.[TitleID] >= 13080
                                              AND X.[Age] BETWEEN P.[AgeFrom] AND P.[AgeTo], 1, 0) AS [IsChild]
                                   FROM   [excursion].[TicketPaxes] AS X
                                   WHERE  X.[TicketSaleID] = S.[TicketSaleID]
                                   AND    X.[Active] = 1) AS Z) AS C
               CROSS APPLY (SELECT IIF(C.[Rows] = 0, S.[Adult], C.[Adults]) AS [Adults],
                                   IIF(C.[Rows] = 0, S.[Child], C.[Children]) AS [Children]) AS Q
               CROSS APPLY (SELECT P.[Adult] * Q.[Adults] + P.[Child] * Q.[Children] AS [ListAmount]) AS L
               CROSS APPLY (SELECT CASE S.[SellingID] WHEN 14186 THEN 0 WHEN 14185 THEN T.[SellingAmount]
                                                      ELSE ISNULL(L.[ListAmount], 0) END AS [Amount],
                                   IIF(S.[SellingID] = 14185, ISNULL(T.[CurrencyID], P.[CurrencyID]), P.[CurrencyID])
                                       AS [CurrencyID]) AS E
        WHERE  S.[Status] = 1
        OPTION (RECOMPILE);

        IF EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'PriceResults')
            DELETE P
            FROM   #Prices AS P
            WHERE  P.[ResultID] NOT IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'PriceResults');

        IF @ReportID = 40022
            SELECT N0.[Name] AS [ResultName], ISNULL(K.[TicketCode], '') AS [TicketCode],
                   CONVERT(varchar(10), S.[SoldDate], 23) AS [SoldDate],
                   CONVERT(varchar(10), S.[TourDate], 23) AS [TourDate], NT.[Name] AS [TourName],
                   NR.[Name] AS [RegionName], NH.[Name] AS [HotelName], NO.[Name] AS [OperatorName],
                   NG.[Name] AS [GuideName], NS.[Name] AS [SellingName], P.[ContractID], P.[PaidAdults],
                   P.[PaidChildren], P.[AdultPrice], P.[ChildPrice], P.[ListAmount],
                   IIF(P.[ResultID] = 1, NULL, P.[Expected]) AS [ExpectedAmount],
                   ISNULL(NE.[Code], N'') AS [ExpectedCurrency], S.[Amount] AS [RecordedAmount],
                   IIF(S.[Amount] IS NULL, N'', ISNULL(NC.[Code], N'')) AS [CurrencyCode],
                   IIF(P.[ResultID] IN (1, 4), NULL, ISNULL(S.[Amount], 0) - P.[Expected]) AS [Difference],
                   S.[SettledAmount], COUNT(*) OVER () AS [TotalCount]
            FROM   #Prices AS P
                   INNER JOIN #Sales AS S
                           ON S.[TicketSaleID] = P.[TicketSaleID]
                   INNER JOIN [excursion].[TicketSales] AS T
                           ON T.[TicketSaleID] = P.[TicketSaleID]
                   LEFT JOIN [excursion].[Tickets] AS K
                          ON K.[TicketID] = T.[TicketID]
                   LEFT JOIN #Names AS N0 ON N0.[Kind] = 'PriceResult' AND N0.[ID] = P.[ResultID]
                   LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = S.[TourID]
                   LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = S.[RegionID]
                   LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = S.[HotelID]
                   LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = S.[OperatorID]
                   LEFT JOIN #Names AS NG ON NG.[Kind] = 'Guide' AND NG.[ID] = S.[GuideID]
                   LEFT JOIN #Names AS NS ON NS.[Kind] = 'Selling' AND NS.[ID] = S.[SellingID]
                   LEFT JOIN #Names AS NE ON NE.[Kind] = 'Currency' AND NE.[ID] = P.[ExpectedCurrencyID]
                   LEFT JOIN #Names AS NC ON NC.[Kind] = 'Currency' AND NC.[ID] = S.[CurrencyID]
            ORDER BY P.[ResultID], S.[TourDate], NT.[Name], K.[TicketCode], S.[TicketSaleID]
            OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;
        ELSE
            SELECT NT.[Name] AS [TourName], NR.[Name] AS [RegionName], NS.[Name] AS [SellingName],
                   N0.[Name] AS [ResultName], X.[ContractID], X.[AdultPrice], X.[ChildPrice], X.[Tickets],
                   X.[PaidAdults], X.[PaidChildren], X.[ExpectedAmount], ISNULL(NE.[Code], N'') AS [ExpectedCurrency],
                   X.[RecordedAmount], ISNULL(NC.[Code], N'') AS [CurrencyCode],
                   IIF(X.[ResultID] IN (1, 4), NULL, ISNULL(X.[RecordedAmount], 0) - X.[ExpectedAmount])
                       AS [Difference], COUNT(*) OVER () AS [TotalCount]
            FROM  (SELECT S.[TourID], S.[RegionID], S.[SellingID], P.[ResultID], P.[ContractID], P.[AdultPrice],
                          P.[ChildPrice], P.[ExpectedCurrencyID], IIF(S.[Amount] IS NULL, NULL, S.[CurrencyID])
                              AS [CurrencyID], COUNT(*) AS [Tickets], SUM(P.[PaidAdults]) AS [PaidAdults],
                          SUM(P.[PaidChildren]) AS [PaidChildren],
                          IIF(P.[ResultID] = 1, NULL, SUM(P.[Expected])) AS [ExpectedAmount],
                          SUM(S.[Amount]) AS [RecordedAmount]
                   FROM   #Prices AS P
                          INNER JOIN #Sales AS S
                                  ON S.[TicketSaleID] = P.[TicketSaleID]
                   GROUP BY S.[TourID], S.[RegionID], S.[SellingID], P.[ResultID], P.[ContractID], P.[AdultPrice],
                            P.[ChildPrice], P.[ExpectedCurrencyID],
                            IIF(S.[Amount] IS NULL, NULL, S.[CurrencyID])) AS X
                   LEFT JOIN #Names AS N0 ON N0.[Kind] = 'PriceResult' AND N0.[ID] = X.[ResultID]
                   LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = X.[TourID]
                   LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = X.[RegionID]
                   LEFT JOIN #Names AS NS ON NS.[Kind] = 'Selling' AND NS.[ID] = X.[SellingID]
                   LEFT JOIN #Names AS NE ON NE.[Kind] = 'Currency' AND NE.[ID] = X.[ExpectedCurrencyID]
                   LEFT JOIN #Names AS NC ON NC.[Kind] = 'Currency' AND NC.[ID] = X.[CurrencyID]
            ORDER BY NT.[Name], X.[TourID], NR.[Name], X.[RegionID], X.[SellingID], X.[ResultID], X.[ContractID],
                     X.[AdultPrice], X.[ChildPrice], X.[ExpectedCurrencyID], X.[CurrencyID]
            OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;

        RETURN;
    END;

    /* Maliyet: geçerli satışın turundaki her hizmet, hizmet kartındaki firmanın tur gününde geçerli maliyet
       kontratından. Promosyon tur ve satış gününe uyuyorsa fiyatı onundur. Çocuk fiyatı, yaşı AgeFrom <= yaş < AgeTo
       olan çocuklara, bir de yolcu satırı girilmemiş çocuklara uygulanır; öteki çocuklar ücretsizdir (eski kural). */
    SELECT S.[TicketSaleID], S.[TourID], S.[TourDate], D.[ServiceID], NULLIF(X.[InvoicingID], 0) AS [CompanyID],
           C.[ContractID], C.[CurrencyID], C.[Adult] AS [AdultPrice], C.[Child] AS [ChildPrice],
           CASE WHEN ISNULL(X.[InvoicingID], 0) = 0 THEN 3 WHEN C.[ContractID] IS NULL THEN 2
                WHEN C.[Adult] = 0 AND C.[Child] = 0 THEN 4 ELSE 1 END AS [ResultID],
           CONVERT(int, S.[Adult]) AS [PaidAdults], Q.[Children] AS [PaidChildren],
           ISNULL(C.[Adult] * S.[Adult] + C.[Child] * Q.[Children], 0) AS [Amount],
           ISNULL(NULLIF(C.[Vat], 0), R.[Vat]) AS [VatRate]
    INTO   #Costs
    FROM   #Sales AS S
           INNER JOIN [excursion].[ExcursionDetails] AS D
                   ON  D.[ExcursionID] = S.[TourID]
                   AND D.[Active] = 1
                   AND D.[Status] = 1
                   AND D.[Count] >= 1
           INNER JOIN [common].[Excursions] AS X
                   ON  X.[ExcursionID] = D.[ServiceID]
                   AND X.[Active] = 1
           OUTER APPLY (SELECT TOP (1) M.[ContractID], M.[CurrencyID], P.[Adult], P.[Child], K.[AgeFrom], K.[AgeTo],
                               K.[Vat]
                        FROM   [excursion].[TourContracts] AS M
                               INNER JOIN [excursion].[TourCosts] AS K
                                       ON  K.[ContractID] = M.[ContractID]
                                       AND K.[ProductID] = D.[ServiceID]
                                       AND K.[Active] = 1
                               OUTER APPLY (SELECT TOP (1) Y.[Adult], Y.[Child]
                                            FROM   [excursion].[TourContracts] AS Z
                                                   INNER JOIN [excursion].[TourCosts] AS Y
                                                           ON  Y.[ContractID] = Z.[ContractID]
                                                           AND Y.[ProductID] = K.[ProductID]
                                                           AND Y.[Active] = 1
                                            WHERE  Z.[MainID] = M.[ContractID]
                                            AND    Z.[CategoryID] = 14606
                                            AND    Z.[Active] = 1
                                            AND    S.[TourDate] BETWEEN Z.[DateFrom] AND Z.[DateTo]
                                            AND    S.[SoldDate] BETWEEN Z.[SalesFrom] AND Z.[SalesTo]
                                            ORDER BY Z.[ContractID] DESC) AS O
                               CROSS APPLY (SELECT ISNULL(O.[Adult], K.[Adult]) AS [Adult],
                                                   ISNULL(O.[Child], K.[Child]) AS [Child]) AS P
                        WHERE  M.[CategoryID] = 14601
                        AND    M.[Active] = 1
                        AND    M.[AreaID] = S.[AreaID]
                        AND    M.[ProviderID] = X.[InvoicingID]
                        AND    S.[TourDate] BETWEEN M.[DateFrom] AND M.[DateTo]
                        ORDER BY IIF(P.[Adult] = 0 AND P.[Child] = 0, 1, 0), M.[ContractID] DESC) AS C
           OUTER APPLY (SELECT COUNT(*) AS [Rows], ISNULL(SUM(Z.[IsPaid]), 0) AS [Paid]
                        FROM  (SELECT IIF(Y.[Age] >= C.[AgeFrom] AND Y.[Age] < C.[AgeTo], 1, 0) AS [IsPaid]
                               FROM   [excursion].[TicketPaxes] AS Y
                               WHERE  Y.[TicketSaleID] = S.[TicketSaleID]
                               AND    Y.[Active] = 1
                               AND    Y.[TitleID] >= 13080) AS Z) AS U
           CROSS APPLY (SELECT U.[Paid] + IIF(S.[Child] > U.[Rows], S.[Child] - U.[Rows], 0) AS [Children]) AS Q
           OUTER APPLY (SELECT TOP (1) T.[Vat]
                        FROM   [system].[TaxRates] AS T
                        WHERE  T.[ProductType] = X.[CategoryID]
                        AND    T.[Active] = 1
                        AND    S.[TourDate] BETWEEN T.[DateFrom] AND T.[DateTo]
                        ORDER BY T.[DateFrom] DESC) AS R
    WHERE  S.[Status] = 1
    OPTION (RECOMPILE);

    IF @ReportID = 40023
    BEGIN
        SELECT ISNULL(NULLIF(NC.[Name], N''), N'-') AS [CompanyName], NV.[Name] AS [ServiceName],
               NT.[Name] AS [TourName], N0.[Name] AS [ResultName], C.[ContractID], C.[AdultPrice], C.[ChildPrice],
               COUNT(*) AS [Tickets], SUM(C.[PaidAdults]) AS [PaidAdults], SUM(C.[PaidChildren]) AS [PaidChildren],
               IIF(C.[ContractID] IS NULL, NULL, SUM(C.[Amount])) AS [CostAmount],
               ISNULL(NF.[Code], N'') AS [CurrencyCode], C.[VatRate], COUNT(*) OVER () AS [TotalCount]
        FROM   #Costs AS C
               LEFT JOIN #Names AS NC ON NC.[Kind] = 'Company' AND NC.[ID] = C.[CompanyID]
               LEFT JOIN #Names AS NV ON NV.[Kind] = 'Service' AND NV.[ID] = C.[ServiceID]
               LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = C.[TourID]
               LEFT JOIN #Names AS N0 ON N0.[Kind] = 'CostResult' AND N0.[ID] = C.[ResultID]
               LEFT JOIN #Names AS NF ON NF.[Kind] = 'Currency' AND NF.[ID] = C.[CurrencyID]
        WHERE (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'CostResults')
               OR C.[ResultID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'CostResults'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Companies')
               OR C.[CompanyID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Companies'))
        GROUP BY C.[CompanyID], NC.[Name], C.[ServiceID], NV.[Name], C.[TourID], NT.[Name], C.[ResultID], N0.[Name],
                 C.[ContractID], C.[AdultPrice], C.[ChildPrice], C.[CurrencyID], NF.[Code], C.[VatRate]
        ORDER BY [CompanyName], C.[CompanyID], NV.[Name], C.[ServiceID], NT.[Name], C.[TourID], C.[ResultID],
                 C.[ContractID], C.[AdultPrice], C.[ChildPrice], C.[VatRate]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;

        RETURN;
    END;

    /* Maliyet kontrolü: tur günü başına satış ve maliyet. Satışla maliyet ayrı dövizdeyse gün iki satırdır ve fark
       hesaplanmaz; bilet ve kişi yalnızca ilk satırdadır. Hizmet kartında firması olmayan hizmet eksik sayılmaz. */
    WITH TourDays AS
    (
        SELECT S.[TourID], S.[TourDate], COUNT(*) AS [Tickets], SUM(S.[Adult] + S.[Child] + S.[Infant]) AS [TotalPax],
               SUM(IIF(S.[Amount] IS NULL AND S.[SellingID] <> 14186, 1, 0)) AS [MissingSales]
        FROM   #Sales AS S
        WHERE  S.[Status] = 1
        GROUP BY S.[TourID], S.[TourDate]
    ),
    Sums AS
    (
        SELECT P.[TourID], P.[TourDate], P.[CurrencyID], SUM(P.[Sales]) AS [Sales], SUM(P.[Cost]) AS [Cost]
        FROM  (SELECT S.[TourID], S.[TourDate], S.[CurrencyID], S.[Amount] AS [Sales], CONVERT(decimal(15, 2), 0)
                          AS [Cost]
               FROM   #Sales AS S
               WHERE  S.[Status] = 1
               AND    S.[Amount] <> 0
               UNION ALL
               SELECT C.[TourID], C.[TourDate], C.[CurrencyID], 0, C.[Amount]
               FROM   #Costs AS C
               WHERE  C.[Amount] <> 0) AS P
        GROUP BY P.[TourID], P.[TourDate], P.[CurrencyID]
    ),
    Services AS
    (
        SELECT C.[TourID], C.[TourDate], C.[ServiceID], MAX(IIF(C.[ResultID] = 2, 1, 0)) AS [IsMissing]
        FROM   #Costs AS C
        GROUP BY C.[TourID], C.[TourDate], C.[ServiceID]
    ),
    ServiceDays AS
    (
        SELECT V.[TourID], V.[TourDate], SUM(V.[IsMissing]) AS [MissingCosts],
               STRING_AGG(IIF(V.[IsMissing] = 1, CONVERT(nvarchar(max), N.[Name]), NULL), N', ')
                   WITHIN GROUP (ORDER BY N.[Name]) AS [MissingNames]
        FROM   Services AS V
               LEFT JOIN #Names AS N ON N.[Kind] = 'Service' AND N.[ID] = V.[ServiceID]
        GROUP BY V.[TourID], V.[TourDate]
    ),
    Checked AS
    (
        SELECT D.[TourID], D.[TourDate], D.[Tickets], D.[TotalPax], D.[MissingSales],
               ISNULL(V.[MissingCosts], 0) AS [MissingCosts], ISNULL(V.[MissingNames], N'') AS [MissingNames],
               M.[CurrencyID], ISNULL(M.[Sales], 0) AS [Sales], ISNULL(M.[Cost], 0) AS [Cost],
               ROW_NUMBER() OVER (PARTITION BY D.[TourID], D.[TourDate]
                                  ORDER BY IIF(M.[Sales] <> 0, 0, 1), M.[CurrencyID]) AS [No],
               CASE WHEN COUNT(*) OVER (PARTITION BY D.[TourID], D.[TourDate]) > 1 THEN 5
                    WHEN V.[TourID] IS NULL THEN 2
                    WHEN V.[MissingCosts] > 0 THEN 3
                    WHEN D.[MissingSales] > 0 THEN 4
                    WHEN ISNULL(M.[Cost], 0) > ISNULL(M.[Sales], 0) THEN 6
                    ELSE 1 END AS [ResultID]
        FROM   TourDays AS D
               LEFT JOIN Sums AS M
                      ON M.[TourID] = D.[TourID] AND M.[TourDate] = D.[TourDate]
               LEFT JOIN ServiceDays AS V
                      ON V.[TourID] = D.[TourID] AND V.[TourDate] = D.[TourDate]
    )
    SELECT CONVERT(varchar(10), C.[TourDate], 23) AS [TourDate], NT.[Name] AS [TourName], N0.[Name] AS [ResultName],
           IIF(C.[No] = 1, C.[Tickets], NULL) AS [Tickets], IIF(C.[No] = 1, C.[TotalPax], NULL) AS [TotalPax],
           C.[Sales] AS [SalesAmount], C.[Cost] AS [CostAmount], ISNULL(NF.[Code], N'') AS [CurrencyCode],
           IIF(C.[ResultID] = 5, NULL, C.[Sales] - C.[Cost]) AS [Margin],
           IIF(C.[ResultID] = 5, NULL, 100.0 * (C.[Sales] - C.[Cost]) / NULLIF(C.[Sales], 0)) AS [MarginPercent],
           IIF(C.[No] = 1, C.[MissingSales], NULL) AS [MissingSales],
           IIF(C.[No] = 1, C.[MissingCosts], NULL) AS [MissingCosts],
           IIF(C.[No] = 1, C.[MissingNames], N'') AS [MissingNames], COUNT(*) OVER () AS [TotalCount]
    FROM   Checked AS C
           LEFT JOIN #Names AS NT ON NT.[Kind] = 'Tour' AND NT.[ID] = C.[TourID]
           LEFT JOIN #Names AS N0 ON N0.[Kind] = 'ControlResult' AND N0.[ID] = C.[ResultID]
           LEFT JOIN #Names AS NF ON NF.[Kind] = 'Currency' AND NF.[ID] = C.[CurrencyID]
    WHERE (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'ControlResults')
           OR C.[ResultID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'ControlResults'))
    ORDER BY C.[TourDate], NT.[Name], C.[TourID], C.[No]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;
END
GO

/* Turların kontrol ekranları ve raporları. Yetki: raporun formunda Read (10444).
   @ReportID = 0: @Type formunun tanımları. [Kind] Report, Filter (Format: Date ya da seçim listesinin türü), Column;
                  diğer satırlar seçim listeleridir
   @ReportID > 0: raporun satırları (@Type'a bakılmaz). @Filters örneği: {"Tours":[1646],"TourFrom":"2026-07-01"}; boş
                  ya da verilmeyen süzgeç uygulanmaz. Sayfa en çok 5000 satırdır, [TotalCount] bütün satırlardır,
                  [RowKind] 1 toplam satırıdır. Tur, satış ya da iptal tarihinde en çok 400 günlük aralık gerekir */
CREATE OR ALTER PROCEDURE [excursion].[GetTourReportCenterList]
(
    @UserId   int,
    @Language varchar(3)    = 'EN',
    @Type     int           = 0,
    @ReportID int           = 0,
    @Filters  nvarchar(max) = N'{}',
    @Page     int           = NULL,
    @PageSize int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Today  date = CONVERT(date, SYSDATETIME());
    DECLARE @Family tinyint;

    SET @ReportID = ISNULL(@ReportID, 0);
    SET @Type     = ISNULL(@Type, 0);
    SET @Filters  = IIF(ISNULL(ISJSON(@Filters), 0) = 1 AND LEFT(LTRIM(@Filters), 1) = N'{', @Filters, N'{}');

    SELECT @Family = D.[Family], @Type = D.[Type]
    FROM   [excursion].[TourReportDefinitions]() AS D
           INNER JOIN [system].[ReportCatalog] AS C
                   ON  C.[ReportID] = D.[ReportID]
                   AND C.[Active] = 1
    WHERE  D.[ReportID] = @ReportID;

    -- Bilinmeyen tür, eşlemede 0'ın formuna düşmesin.
    DECLARE @FormID int = IIF(@Type BETWEEN 0 AND 7, [system].[EntityFormID]('TourReportCenter', @Type), 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @ReportID <> 0 AND @Family IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The report is not valid.';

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
    SELECT X.[Kind], X.[ID], X.[Code],
           LEFT(COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), NULLIF(X.[Text], N''), X.[Code]), 400),
           X.[Sort], X.[IsChoice]
    FROM  (SELECT IIF(E.[CategoryID] = 10402, 'Tour', 'Service') AS [Kind], E.[ExcursionID] AS [ID],
                  ISNULL(CONVERT(nvarchar(100), E.[ExcursionCode]), N'') AS [Code], E.[ExcursionName] AS [Json],
                  CONVERT(nvarchar(400), N'') AS [Text], 0 AS [Sort],
                  IIF(E.[Active] = 1 AND E.[Status] = 1, 1, 0) AS [IsChoice]
           FROM   [common].[Excursions] AS E
           UNION ALL
           SELECT 'Operator', O.[OperatorID], ISNULL(CONVERT(nvarchar(100), O.[OperatorCode]), N''), O.[OperatorName],
                  N'', 0, IIF(O.[Active] = 1 AND O.[Status] = 1, 1, 0)
           FROM   [common].[Operators] AS O
           UNION ALL
           SELECT 'Hotel', H.[HotelID], ISNULL(CONVERT(nvarchar(100), H.[HotelCode]), N''), H.[HotelName], N'', 0, 1
           FROM   [common].[Hotels] AS H
           WHERE  EXISTS (SELECT 1 FROM [excursion].[TicketSales] AS S WHERE S.[HotelID] = H.[HotelID])
           UNION ALL
           SELECT IIF(G.[GeographicType] = 1114, 'Region', 'SubRegion'), G.[GeographicID],
                  ISNULL(CONVERT(nvarchar(100), G.[GeographicCode]), N''), G.[GeographicName], N'', 0, 1
           FROM   [system].[Geographics] AS G
           WHERE  G.[GeographicType] IN (1114, 1115)
           AND    G.[GeographicID] IN (SELECT V.[ID]
                                       FROM   [excursion].[TicketSales] AS S
                                              INNER JOIN [common].[Hotels] AS H
                                                      ON H.[HotelID] = S.[HotelID]
                                              INNER JOIN [system].[Geographics] AS A
                                                      ON A.[GeographicID] = H.[SubRegionID]
                                              CROSS APPLY (VALUES (A.[GeographicID]), (A.[UpperID])) AS V ([ID]))
           UNION ALL
           SELECT K.[Kind], P.[PersonID], N'', N'', CONVERT(nvarchar(400), P.[Name]), 0, 1
           FROM   [operation].[Persons] AS P
                  CROSS JOIN (VALUES ('Guide'), ('TourGuide')) AS K ([Kind])
           WHERE (K.[Kind] = 'Guide' AND EXISTS (SELECT 1 FROM [excursion].[TicketSales] AS S
                                                 WHERE S.[GuideID] = P.[PersonID]))
           OR    (K.[Kind] = 'TourGuide' AND EXISTS (SELECT 1 FROM [excursion].[TransferTasks] AS T
                                                     WHERE T.[GuideID] = P.[PersonID]))
           UNION ALL
           SELECT K.[Kind], C.[CompanyID], N'', N'', CONVERT(nvarchar(400), C.[CompanyName]), 0, 1
           FROM   [common].[Company] AS C
                  CROSS JOIN (VALUES ('Carrier'), ('Company')) AS K ([Kind])
           WHERE (K.[Kind] = 'Carrier' AND EXISTS (SELECT 1 FROM [excursion].[TransferTasks] AS T
                                                   WHERE T.[CarrierID] = C.[CompanyID]))
           OR    (K.[Kind] = 'Company' AND EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                                                   WHERE E.[InvoicingID] = C.[CompanyID] AND E.[CategoryID] <> 10402))
           UNION ALL
           SELECT 'VehicleType', O.[OperationID], N'', O.[Name], N'', IIF(O.[Order] = 0, 999, O.[Order]),
                  IIF(O.[Active] = 1 AND O.[Status] = 1, 1, 0)
           FROM   [operation].[Operations] AS O
           WHERE  O.[Types] = 1633
           UNION ALL
           SELECT 'Currency', F.[FinancialID], ISNULL(CONVERT(nvarchar(100), F.[FinancialCode]), N''), N'', N'', 0, 0
           FROM   [system].[Financials] AS F
           WHERE  F.[FinancialType] = 1132
           UNION ALL
           SELECT Y.[Kind], Y.[ID], N'', T.[CaptionName], Y.[Text], Y.[Sort], 1
           FROM  (SELECT O.[Kind], O.[ID], O.[ID] AS [CaptionID], CONVERT(nvarchar(400), N'') AS [Text],
                         O.[ID] AS [Sort]
                  FROM   [excursion].[TicketSaleOptions]() AS O
                  UNION ALL
                  SELECT 'TaskType', V.[ID], V.[ID], N'', V.[ID]
                  FROM  (VALUES (15804), (15805), (15806)) AS V ([ID])
                  UNION ALL
                  SELECT O.[Kind], O.[ID], O.[CaptionID], IIF(@Language = 'TR', O.[TextTR], O.[TextEN]), O.[ID]
                  FROM   [excursion].[TourReportOptions]() AS O) AS Y
                  LEFT JOIN [system].[Captions] AS T
                         ON T.[CaptionID] = Y.[CaptionID]
           UNION ALL
           SELECT DISTINCT 'Year', YEAR(S.[TourDate]), CONVERT(nvarchar(100), YEAR(S.[TourDate])), N'', N'',
                  -YEAR(S.[TourDate]), 1
           FROM   [excursion].[TicketSales] AS S
           WHERE  S.[Active] = 1) AS X
           OUTER APPLY [system].[CaptionTexts](X.[Json], @Language) AS N;

    IF @ReportID = 0
    BEGIN
        WITH Definitions AS
        (
            SELECT D.*
            FROM   [excursion].[TourReportDefinitions]() AS D
                   INNER JOIN [system].[ReportCatalog] AS C
                           ON  C.[ReportID] = D.[ReportID]
                           AND C.[Active] = 1
            WHERE  D.[Type] = @Type
        ),
        Filters AS
        (
            SELECT D.[ReportID], D.[Order], D.[Period], CONVERT(int, J.[key]) AS [No],
                   IIF(J.[value] LIKE N'%!', 1, 0) AS [IsRequired], F.[FilterKey], F.[Kind], F.[CaptionID], F.[TextEN],
                   F.[TextTR]
            FROM   Definitions AS D
                   CROSS APPLY OPENJSON(N'["' + REPLACE(D.[Filters], ',', '","') + N'"]') AS J
                   INNER JOIN [excursion].[TourReportFilters]() AS F
                           ON F.[FilterKey] = REPLACE(J.[value], N'!', N'') COLLATE DATABASE_DEFAULT
        )
        SELECT L.[Kind], L.[ReportID], L.[ID], L.[Code], L.[Name], L.[GroupName], L.[Format], L.[Width], L.[IsRequired],
               L.[Value]
        FROM  (SELECT 1 AS [Part], 'Report' AS [Kind], D.[ReportID], D.[ReportID] AS [ID],
                      CONVERT(nvarchar(100), C.[ReportCode]) AS [Code],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), C.[Caption]) AS [Name],
                      IIF(@Language = 'TR', D.[GroupTR], D.[GroupEN]) AS [GroupName], '' AS [Format], 0 AS [Width],
                      0 AS [IsRequired], N'' AS [Value], D.[Order] AS [Sort]
               FROM   Definitions AS D
                      INNER JOIN [system].[ReportCatalog] AS C
                              ON C.[ReportID] = D.[ReportID]
                      LEFT JOIN [system].[System] AS S
                             ON S.[SystemID] = D.[SystemID]
                      OUTER APPLY [system].[CaptionTexts](S.[Name], @Language) AS N
               UNION ALL
               SELECT 2, 'Filter', F.[ReportID], F.[No] + 1, F.[FilterKey],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                               IIF(@Language = 'TR', F.[TextTR], F.[TextEN])), N'', F.[Kind], 0, F.[IsRequired],
                      CASE WHEN F.[FilterKey] = 'PriceResults' AND F.[ReportID] = 40022 THEN N'[1,2,3,4]'
                           WHEN F.[FilterKey] = 'Groupings' THEN IIF(F.[ReportID] = 40026, N'[2]', N'[1]')
                           WHEN F.[FilterKey] = 'Years' THEN CONCAT(N'[', YEAR(@Today), N']')
                           -- İptal listesi iptal tarihiyle, ötekiler tur tarihiyle açılır.
                           WHEN F.[FilterKey] = IIF(F.[ReportID] = 40003, 'CancelFrom', 'TourFrom')
                               THEN CONVERT(nvarchar(10), CASE F.[Period] WHEN 'W' THEN DATEADD(DAY, -6, @Today)
                                                                          WHEN 'M' THEN DATEFROMPARTS(YEAR(@Today),
                                                                                                     MONTH(@Today), 1)
                                                                          ELSE @Today END, 23)
                           WHEN F.[FilterKey] = IIF(F.[ReportID] = 40003, 'CancelTo', 'TourTo')
                               THEN CONVERT(nvarchar(10), @Today, 23)
                           ELSE N'' END, F.[Order] * 100 + F.[No]
               FROM   Filters AS F
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = F.[CaptionID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               UNION ALL
               SELECT 3, 'Column', D.[ReportID], CONVERT(int, J.[key]) + 1, F.[Field],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                               IIF(@Language = 'TR', F.[TextTR], F.[TextEN])),
                      N'', F.[Format], F.[Width], 0, N'', D.[Order] * 100 + CONVERT(int, J.[key])
               FROM   Definitions AS D
                      CROSS APPLY OPENJSON(N'["' + REPLACE(D.[Fields], ',', '","') + N'"]') AS J
                      INNER JOIN [excursion].[TourReportFields]() AS F
                              ON F.[FieldKey] = J.[value] COLLATE DATABASE_DEFAULT
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = F.[CaptionID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               UNION ALL
               SELECT 4, X.[Kind], 0, X.[ID], X.[Code], X.[Name], N'', '', 0, 0, N'', X.[Sort]
               FROM   #Names AS X
               WHERE  X.[IsChoice] = 1
               AND    X.[Kind] IN (SELECT F.[Kind] FROM Filters AS F)) AS L
        ORDER BY L.[Part], IIF(L.[Part] = 4, L.[Kind], ''), L.[Sort], L.[Name], L.[ID];

        RETURN;
    END;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) BETWEEN 1 AND 5000, @PageSize, 5000);
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);

    CREATE TABLE #Selected ([Code] varchar(20) COLLATE DATABASE_DEFAULT NOT NULL, [ID] int NOT NULL,
                            PRIMARY KEY ([Code], [ID]));
    INSERT INTO #Selected ([Code], [ID])
    SELECT DISTINCT CONVERT(varchar(20), J.[key]), TRY_CONVERT(int, V.[value])
    FROM   OPENJSON(@Filters) AS J
           CROSS APPLY OPENJSON(IIF(J.[type] = 4, J.[value], N'[]')) AS V
    WHERE  TRY_CONVERT(int, V.[value]) IS NOT NULL;

    DECLARE @TourFrom   date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.TourFrom'), N''));
    DECLARE @TourTo     date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.TourTo'), N''));
    DECLARE @SoldFrom   date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.SoldFrom'), N''));
    DECLARE @SoldTo     date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.SoldTo'), N''));
    DECLARE @CancelFrom date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.CancelFrom'), N''));
    DECLARE @CancelTo   date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.CancelTo'), N''));
    DECLARE @IsYearly   bit  = IIF(@ReportID = 40007, 1, 0);
    DECLARE @IsTasks    bit  = IIF(@ReportID IN (40004, 40005, 40008, 40024), 1, 0);

    IF @IsYearly = 1 AND NOT EXISTS (SELECT 1 FROM #Selected AS X
                                     WHERE X.[Code] = 'Years' AND X.[ID] BETWEEN 2000 AND 2100)
        EXECUTE [system].[RaiseError] 400, 0, N'Select at least one year.';

    IF @ReportID IN (40007, 40021, 40026)
       AND (SELECT COUNT(*) FROM #Selected AS X WHERE X.[Code] = 'Groupings' AND X.[ID] BETWEEN 1 AND 10)
           NOT BETWEEN 1 AND 2
        EXECUTE [system].[RaiseError] 400, 0, N'Select one or two groupings.';

    IF @IsYearly = 0
       AND ISNULL(DATEDIFF(DAY, @TourFrom, @TourTo), -1) NOT BETWEEN 0 AND 400
       AND (@IsTasks = 1 OR ISNULL(DATEDIFF(DAY, @SoldFrom, @SoldTo), -1) NOT BETWEEN 0 AND 400)
       AND (@ReportID <> 40003 OR ISNULL(DATEDIFF(DAY, @CancelFrom, @CancelTo), -1) NOT BETWEEN 0 AND 400)
        EXECUTE [system].[RaiseError] 400, 0, N'Enter a date range of at most 400 days.';

    CREATE TABLE #Tasks ([TransferTaskID] int NOT NULL PRIMARY KEY);
    CREATE TABLE #TaskPaxes ([TransferTaskID] int NOT NULL PRIMARY KEY, [Tickets] int NOT NULL, [Adult] int NOT NULL,
                             [Child] int NOT NULL, [Infant] int NOT NULL);
    CREATE TABLE #Sales
    (
        [IsLast]        int            NOT NULL,
        [TicketSaleID]  int            NOT NULL,
        [TourID]        int            NOT NULL,
        [GuideID]       int            NOT NULL,
        [OperatorID]    int            NULL,
        [HotelID]       int            NOT NULL,
        [SubRegionID]   int            NULL,
        [RegionID]      int            NULL,
        [AreaID]        int            NULL,
        [SellingID]     int            NOT NULL,
        [PaymentID]     int            NOT NULL,
        [SoldDate]      date           NOT NULL,
        [TourDate]      date           NOT NULL,
        [Status]        tinyint        NOT NULL,
        [Adult]         int            NOT NULL,
        [Child]         int            NOT NULL,
        [Infant]        int            NOT NULL,
        [CurrencyID]    int            NULL,
        [Amount]        decimal(15, 2) NULL,       -- NULL: satışın tutarı yazılmamış
        [SettledAmount] decimal(15, 2) NULL,
        PRIMARY KEY ([IsLast], [TicketSaleID])
    );

    IF @IsTasks = 1
    BEGIN
        INSERT INTO #Tasks ([TransferTaskID])
        SELECT T.[TransferTaskID]
        FROM   [excursion].[TransferTasks] AS T
        WHERE  T.[Active] = 1
        AND    T.[TourDate] BETWEEN @TourFrom AND @TourTo
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Tours')
               OR T.[ExcursionID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Tours'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'TourGuides')
               OR T.[GuideID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'TourGuides'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'TaskTypes')
               OR T.[TypeID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'TaskTypes'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'VehicleTypes')
               OR T.[VehicleTypeID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'VehicleTypes'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Carriers')
               OR T.[CarrierID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Carriers'))
        OPTION (RECOMPILE);

        -- Aynı aracın topladığı ve dağıttığı bilet görevinde bir kez sayılır.
        INSERT INTO #TaskPaxes ([TransferTaskID], [Tickets], [Adult], [Child], [Infant])
        SELECT V.[TransferTaskID], COUNT(*), SUM(CONVERT(int, P.[Adult])), SUM(CONVERT(int, P.[Child])),
               SUM(CONVERT(int, P.[Infant]))
        FROM   [excursion].[TicketPlanRows]() AS P
               CROSS APPLY (SELECT P.[PickupTaskID] AS [TransferTaskID]
                            UNION
                            SELECT P.[DropTaskID]) AS V
               INNER JOIN #Tasks AS K
                       ON K.[TransferTaskID] = V.[TransferTaskID]
        WHERE  P.[TourDate] BETWEEN @TourFrom AND @TourTo
        GROUP BY V.[TransferTaskID]
        OPTION (RECOMPILE);
    END
    ELSE
    BEGIN
        -- Performans raporlarında geçen yılın aynı günleri de alınır; yıllıkta seçilen yıllar ve birer öncekiler.
        INSERT INTO #Sales ([IsLast], [TicketSaleID], [TourID], [GuideID], [OperatorID], [HotelID], [SubRegionID],
                            [RegionID], [AreaID], [SellingID], [PaymentID], [SoldDate], [TourDate], [Status], [Adult],
                            [Child], [Infant], [CurrencyID], [Amount], [SettledAmount])
        SELECT Y.[IsLast], S.[TicketSaleID], S.[ExcursionID], S.[GuideID], S.[OperatorID], S.[HotelID],
               G.[GeographicID], U.[GeographicID], U.[ReferID], S.[SellingID], S.[PaymentID], S.[SoldDate],
               S.[TourDate], S.[Status], S.[Adult], S.[Child], S.[Infant], A.[CurrencyID], A.[Amount],
               A.[SettledAmount]
        FROM   [excursion].[TicketSales] AS S
               INNER JOIN (VALUES (0), (1)) AS Y ([IsLast])
                       ON Y.[IsLast] = 0 OR @ReportID IN (40009, 40026)
               INNER JOIN [common].[Hotels] AS H
                       ON H.[HotelID] = S.[HotelID]
               LEFT JOIN [system].[Geographics] AS G
                      ON  G.[GeographicID] = H.[SubRegionID]
                      AND G.[GeographicType] = 1115
               LEFT JOIN [system].[Geographics] AS U
                      ON  U.[GeographicID] = G.[UpperID]
                      AND U.[GeographicType] = 1114
               -- Rehber tarafının tutarı satışın tutarıdır; bir satışın tutarları tek dövizdedir.
               OUTER APPLY (SELECT SUM(M.[Amount]) AS [Amount], SUM(M.[SettledAmount]) AS [SettledAmount],
                                   MAX(M.[CurrencyID]) AS [CurrencyID]
                            FROM   [excursion].[TicketAmounts] AS M
                            WHERE  M.[TicketSaleID] = S.[TicketSaleID]
                            AND    M.[Side] = 1
                            AND    M.[Active] = 1) AS A
        WHERE  S.[Active] = 1
        AND   (@IsYearly = 0 OR EXISTS (SELECT 1 FROM #Selected AS X
                                        WHERE X.[Code] = 'Years' AND YEAR(S.[TourDate]) IN (X.[ID], X.[ID] - 1)))
        AND   (@TourFrom IS NULL OR S.[TourDate] >= DATEADD(YEAR, -Y.[IsLast], @TourFrom))
        AND   (@TourTo IS NULL OR S.[TourDate] <= DATEADD(YEAR, -Y.[IsLast], @TourTo))
        AND   (@SoldFrom IS NULL OR S.[SoldDate] >= DATEADD(YEAR, -Y.[IsLast], @SoldFrom))
        AND   (@SoldTo IS NULL OR S.[SoldDate] <= DATEADD(YEAR, -Y.[IsLast], @SoldTo))
        AND   (@ReportID <> 40003 OR S.[Status] = 3)
        AND   (@CancelFrom IS NULL OR S.[CancelledOn] >= @CancelFrom)
        AND   (@CancelTo IS NULL OR S.[CancelledOn] <= @CancelTo)
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Tours')
               OR S.[ExcursionID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Tours'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Guides')
               OR S.[GuideID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Guides'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Operators')
               OR S.[OperatorID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Operators'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Regions')
               OR U.[GeographicID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Regions'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'SubRegions')
               OR G.[GeographicID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'SubRegions'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Hotels')
               OR S.[HotelID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Hotels'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Sellings')
               OR S.[SellingID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Sellings'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Payments')
               OR S.[PaymentID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Payments'))
        AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Statuses')
               OR S.[Status] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Statuses'))
        OPTION (RECOMPILE);

        -- Döviz başına toplayan raporlarda tutarsız bilet ayrı bir satır açmasın.
        IF @ReportID IN (40006, 40009, 40021, 40026)
            UPDATE S
            SET    [CurrencyID] = (SELECT TOP (1) X.[CurrencyID]
                                   FROM   #Sales AS X
                                   WHERE  X.[CurrencyID] IS NOT NULL
                                   GROUP BY X.[CurrencyID]
                                   ORDER BY COUNT(*) DESC, X.[CurrencyID])
            FROM   #Sales AS S
            WHERE  S.[CurrencyID] IS NULL
            AND    ISNULL(S.[Amount], 0) = 0;
    END;

    IF @Family = 1
        EXECUTE [excursion].[GetTourListRows] @UserId, @ReportID, @Language, @Skip, @Size;
    ELSE
        EXECUTE [excursion].[GetTourFigureRows] @ReportID, @Skip, @Size;
END
GO

/* Kontrol: menü kayıtları ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10321, 10322, 10324, 12270, 12271, 12272, 12273, 12275)
ORDER BY S.[SystemID];
GO
