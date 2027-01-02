/* ============================================================================
   HappyVerse - Transfer operasyonu, 3. aşama: kontrol ekranları, istatistikler ve raporlar (01.01.2027)
   Tekrar çalıştırılabilir. Önce 157 ve 159 çalışmış olmalıdır; ardından R001 çalışır. Tablo açmaz.

   [operation].[TransferReportFields]         kolonların başlığı, genişliği ve biçimi
   [operation].[TransferReportFilters]        süzgeçler
   [operation].[TransferReportOptions]        sabit seçimler (gruplama)
   [operation].[TransferReportDefinitions]    rapor: hangi formda açılır, süzgeçleri ve kolonları
   [operation].[GetTransferReportCenterList]  @ReportID 0: @Type formunun raporları, süzgeçleri, kolonları, seçimleri;
                                              > 0: raporun satırları
   [operation].[GetTransferListRows]          listeler ve kontroller; üstteki yordam çağırır
   [operation].[GetTransferFigureRows]        toplamlar ve istatistikler; üstteki yordam çağırır

   Formlar (@Type): 0 Raporlar 10334, 1 Çakışan Uçaklar 12265, 2 Çakışan Oteller 12266, 3 Görevsizler 12267,
   4 Özel Misafirler 12268, 5 İstatistikler 10330.

   Eski yordamlar: HAPPYBOOKS.[operation].[GetOperationReports], [GetDailyPlanReport], [GetFlightStatistics],
   [GetTaskStatistics], [GetOperationFlights]. Eskinin menüsündeki 28 kayıttan yalnızca 7'sinin yordamı ya da ekranı
   vardı (10572, 10573, 10575, 10581, 10582, 10589, 10592); ötekiler adlarından kuruldu. Aynı içeriği verecek
   kayıtlar birleşti:
     Görev Raporları (10584) = Görevler; Uçak İsim Listesi - II (10592) = Uçak İsim Listesi; Günlük Uçuş Planı
     (10580) = Uçak Özet; Gün Özeti (10593), Son Hafta Özeti (10594) ve Aktif Hafta Özeti (10595) = Gün Özeti;
     Aktif Hafta Detay (10597) = Haftalık Detay. Etiketlerin (10570, 10583) eskide tanımı yoktu; burada da yoktur.
   Eskisinden bilerek farklı:
     - Toplam kişi bebekleri de sayar (izleme ve planlama ekranlarıyla aynı); eskisi saymazdı.
     - Çakışan Uçaklar aynı yönün uçuşlarını karşılaştırır: kodu iki yönde de kullanılan uçak çakışma değildir.
     - Görevsizler yalnızca görevsiz yolcuları sayar; eskisi rezervasyonun bütün yolcularını yazardı.
     - Uçuş şirketi istatistiği gerçekten şirkete göredir; eskisi operatörün toplamını şirket adıyla yazardı.
     - Yalnızca dönüşü olan grup da görünür. Otel ve operatör gruplarında görev bir kez sayılır.
     - Günlük Transfer Planı tablo değil listedir; tablo Transfer Planlama ekranındadır.
     - Yolcusu kalmamış görev yalnızca Görevler listesinde görünür; siparişe ve sayılara girmez.
     - Listelerde ara toplam satırı yoktur; toplamlar özet raporlardadır. Alınış saati aralığı süzgeci de yoktur.
     - Görev Yolcu Listesi, eski Görev İsim Listesi'nin her yolcuya bir satır veren Excel biçimidir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Menü: formlar rapor ekranını açar. */
UPDATE S
SET    [Details]         = CONCAT('{"screen":{"source":"cores","entity":"transferreportcenter","type":', V.[Type],
                                  '}}'),
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 161',
       [UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[System] AS S
       INNER JOIN (VALUES (10334, 0), (12265, 1), (12266, 2), (12267, 3), (12268, 4), (10330, 5))
                  AS V ([SystemID], [Type])
               ON V.[SystemID] = S.[SystemID]
       CROSS APPLY (SELECT IIF(ISJSON(S.[Details]) = 1, S.[Details], N'{}') AS [Json]) AS J
WHERE  ISNULL(JSON_VALUE(J.[Json], '$.screen.entity'), N'') <> N'transferreportcenter'
OR     ISNULL(JSON_VALUE(J.[Json], '$.screen.type'), N'') <> CONVERT(nvarchar(10), V.[Type]);
GO

/* Katalogda olmayan raporlar. */
INSERT INTO [system].[ReportCatalog] ([ReportID], [ModuleID], [ReportCode], [Caption], [FormUnit], [Active],
                                      [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedBy], [UpdatedTerminal])
SELECT V.[ReportID], 3, V.[ReportCode], V.[Caption], 'OperationReports', 1, 0, 'SCRIPT 161', SYSUTCDATETIME(), 0,
       'SCRIPT 161'
FROM  (VALUES (30007, 'OPS_TASK_SUMMARY', N'Operation Task Summary'),
              (30008, 'OPS_FLIGHT_SUMMARY', N'Flight Summary'),
              (30009, 'OPS_HOTEL_SUMMARY', N'Hotel Transfer Summary'),
              (30010, 'OPS_HOTEL_NAME_LIST', N'Hotel Name List'),
              (30011, 'OPS_UNASSIGNED_PAX', N'Unassigned Transfer Passengers'),
              (30012, 'OPS_OPERATOR_REGION', N'Operator - Region Totals'),
              (30013, 'OPS_AIRLINE_TOTALS', N'Flight Company Totals'),
              (30014, 'OPS_FLIGHT_OPERATOR', N'Daily Flight - Operator Totals'),
              (30015, 'OPS_OPERATOR_COMPARE', N'Transfer Operator Comparison'),
              (30016, 'OPS_DAY_SUMMARY', N'Transfer Day Summary'),
              (30017, 'OPS_WEEKLY_DETAIL', N'Transfer Weekly Detail'),
              (30018, 'OPS_PAS_TRANSFERS', N'Pas Transfers'),
              (30019, 'OPS_TASK_GUESTS', N'Task Passenger List'),
              (30021, 'OPS_FLIGHT_STATISTICS', N'Flight Statistics'),
              (30022, 'OPS_TASK_STATISTICS', N'Transfer Statistics'),
              (30023, 'OPS_CONFLICT_FLIGHTS', N'Conflicting Flights'),
              (30024, 'OPS_CONFLICT_HOTELS', N'Conflicting Hotels'),
              (30025, 'OPS_UNASSIGNED', N'Unassigned Transfers'),
              (30026, 'OPS_SPECIAL_CLIENTS', N'Special Clients')) AS V ([ReportID], [ReportCode], [Caption])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[ReportCatalog] AS C WHERE C.[ReportID] = V.[ReportID]);
GO

/* Kolonlar. CaptionID NULL ise başlık buradaki metindir. [Format]: T metin, G grup (metin ya da gün), D tarih, N sayı,
   A tutar, P yüzde. Satırdaki alanın adı [FieldKey]'dir. */
CREATE OR ALTER FUNCTION [operation].[TransferReportFields] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[FieldKey], V.[CaptionID], V.[TextEN], V.[TextTR], V.[Width], V.[Format]
    FROM  (VALUES ('MoveDate', NULL, N'Date', N'Tarih', 90, 'D'),
                  ('DirectionName', NULL, N'Direction', N'Yön', 85, 'T'),
                  ('TaskNo', NULL, N'Task No', N'Görev No', 65, 'N'),
                  ('PlanCode', NULL, N'Plan Code', N'Plan Kodu', 70, 'T'),
                  ('StartTime', 17822, N'Start Time', N'Başlama Saati', 85, 'T'),
                  ('EndTime', 12324, N'End Time', N'Bitiş Saati', 80, 'T'),
                  ('RouteName', NULL, N'Route', N'Güzergah', 150, 'T'),
                  ('AirportCode', NULL, N'Airport', N'Havaalanı', 75, 'T'),
                  ('TerminalName', NULL, N'Terminal', N'Terminal', 95, 'T'),
                  ('ClassName', 22050, N'Transfer Class', N'Transfer Sınıfı', 95, 'T'),
                  ('VehicleTypeName', 12290, N'Vehicle Type', N'Araç Tipi', 95, 'T'),
                  ('VehicleCode', 12244, N'Vehicle', N'Araç No', 75, 'T'),
                  ('Plate', 16084, N'Plate', N'Plaka', 85, 'T'),
                  ('CarrierName', 10552, N'Carrier Company', N'Taşıyıcı Şirket', 160, 'T'),
                  ('DriverName', 10348, N'Driver', N'Sürücü', 120, 'T'),
                  ('TransferistName', 10347, N'Transferist', N'Transferist', 120, 'T'),
                  ('MeetingPoint', 12321, N'Meeting Point', N'Buluşma Yeri', 130, 'T'),
                  ('FlightCodes', NULL, N'Flights', N'Uçuşlar', 160, 'T'),
                  ('Flights', NULL, N'Flights', N'Uçuş', 65, 'N'),
                  ('Seats', 12241, N'Seats', N'Koltuk', 60, 'N'),
                  ('Occupancy', NULL, N'Occupancy %', N'Doluluk %', 80, 'P'),
                  ('Kilometer', 11208, N'Kilometer', N'Kilometre', 80, 'A'),
                  ('TransferNotes', NULL, N'Transfer Notes', N'Transfer Notları', 220, 'T'),
                  ('FlightCode', NULL, N'Flight', N'Uçuş', 85, 'T'),
                  ('PortFrom', NULL, N'From', N'Nereden', 65, 'T'),
                  ('PortTo', NULL, N'To', N'Nereye', 65, 'T'),
                  ('Port', NULL, N'Port', N'Liman', 60, 'T'),
                  ('TakeOff', NULL, N'Take Off', N'Kalkış', 65, 'T'),
                  ('Landing', NULL, N'Landing', N'İniş', 75, 'T'),
                  ('FlightTime', NULL, N'Flight Time', N'Uçuş Saati', 80, 'T'),
                  ('AirlineName', 10393, N'Flight Company', N'Uçuş Şirketi', 150, 'T'),
                  ('OperatorName', 11047, N'Operator', N'Operatör', 130, 'T'),
                  ('Voucher', 10096, N'Voucher', N'Voucher', 110, 'T'),
                  ('GuestNames', 10528, N'Client Name', N'Yolcu Adı', 220, 'T'),
                  ('NationalityCode', NULL, N'Nationality', N'Uyruk', 75, 'T'),
                  ('GenderName', NULL, N'Gender', N'Cinsiyet', 75, 'T'),
                  ('MaskedName', 10528, N'Client Name', N'Yolcu Adı', 180, 'T'),
                  ('RegionName', 10538, N'Region', N'Bölge', 105, 'T'),
                  ('SubRegionName', 10539, N'Sub Region', N'Alt Bölge', 110, 'T'),
                  ('HotelName', 10097, N'Hotel', N'Otel', 200, 'T'),
                  ('TargetName', NULL, N'To Hotel', N'Gidilen Otel', 180, 'T'),
                  ('PickupDate', NULL, N'Pick up Date', N'Alınış Tarihi', 90, 'D'),
                  ('PickupTime', 10955, N'Pick up time', N'Alınış saati', 85, 'T'),
                  ('ArrivalDate', NULL, N'Check-in', N'Otele Giriş', 90, 'D'),
                  ('DepartureDate', NULL, N'Check-out', N'Otelden Çıkış', 95, 'D'),
                  ('ArrivalFlight', NULL, N'Arrival Flight', N'Geliş Uçuşu', 130, 'T'),
                  ('DepartureFlight', NULL, N'Departure Flight', N'Dönüş Uçuşu', 130, 'T'),
                  ('PasName', NULL, N'Given / Received', N'Verilen / Alınan', 110, 'G'),
                  ('Notes', 10243, N'Notes', N'Notlar', 220, 'T'),
                  ('Adult', 12275, N'Adult', N'Yetişkin', 65, 'N'),
                  ('Child', 13084, N'Child', N'Çocuk', 55, 'N'),
                  ('Infant', 10676, N'Infant', N'Bebek', 55, 'N'),
                  ('TotalPax', 12694, N'Total Pax', N'Toplam Kişi', 80, 'N'),
                  ('Bookings', NULL, N'Bookings', N'Rezervasyon', 85, 'N'),
                  ('Hotels', 15719, N'Hotels', N'Oteller', 60, 'N'),
                  ('Tasks', NULL, N'Tasks', N'Görev', 60, 'N'),
                  ('Planned', NULL, N'Planned', N'Planlı', 65, 'N'),
                  ('Unplanned', NULL, N'Unplanned', N'Görevsiz', 75, 'N'),
                  ('Group1', NULL, N'1st Group', N'1. Grup', 200, 'G'),
                  ('Group2', NULL, N'2nd Group', N'2. Grup', 170, 'G'),
                  ('ArrFlights', NULL, N'Arrival Flights', N'Geliş Uçuş', 85, 'N'),
                  ('ArrTasks', NULL, N'Arrival Tasks', N'Geliş Görev', 85, 'N'),
                  ('ArrAdult', NULL, N'Arrival Adult', N'Geliş Yetişkin', 95, 'N'),
                  ('ArrChild', NULL, N'Arrival Child', N'Geliş Çocuk', 85, 'N'),
                  ('ArrInfant', NULL, N'Arrival Infant', N'Geliş Bebek', 85, 'N'),
                  ('ArrPax', NULL, N'Arrival Pax', N'Geliş Kişi', 80, 'N'),
                  ('ArrMale', NULL, N'Arrival Male', N'Geliş Erkek', 85, 'N'),
                  ('ArrFemale', NULL, N'Arrival Female', N'Geliş Kadın', 90, 'N'),
                  ('ArrUnplanned', NULL, N'Arrival Unplanned', N'Geliş Görevsiz', 100, 'N'),
                  ('ArrKilometer', NULL, N'Arrival Km', N'Geliş Km', 80, 'A'),
                  ('DepFlights', NULL, N'Departure Flights', N'Dönüş Uçuş', 90, 'N'),
                  ('DepTasks', NULL, N'Departure Tasks', N'Dönüş Görev', 90, 'N'),
                  ('DepAdult', NULL, N'Departure Adult', N'Dönüş Yetişkin', 100, 'N'),
                  ('DepChild', NULL, N'Departure Child', N'Dönüş Çocuk', 90, 'N'),
                  ('DepInfant', NULL, N'Departure Infant', N'Dönüş Bebek', 90, 'N'),
                  ('DepPax', NULL, N'Departure Pax', N'Dönüş Kişi', 85, 'N'),
                  ('DepMale', NULL, N'Departure Male', N'Dönüş Erkek', 90, 'N'),
                  ('DepFemale', NULL, N'Departure Female', N'Dönüş Kadın', 95, 'N'),
                  ('DepUnplanned', NULL, N'Departure Unplanned', N'Dönüş Görevsiz', 105, 'N'),
                  ('DepKilometer', NULL, N'Departure Km', N'Dönüş Km', 85, 'A'),
                  ('SubTasks', NULL, N'Sub Transfer Tasks', N'Ara Transfer Görev', 115, 'N'),
                  ('SubPax', NULL, N'Sub Transfer Pax', N'Ara Transfer Kişi', 110, 'N'),
                  ('SharePercent', NULL, N'Share %', N'Pay %', 65, 'P'),
                  ('LastPax', NULL, N'Last Year Pax', N'Geçen Yıl Kişi', 95, 'N'),
                  ('PaxChange', NULL, N'Pax Change %', N'Kişi Değişimi %', 105, 'P'))
           AS V ([FieldKey], [CaptionID], [TextEN], [TextTR], [Width], [Format]);
GO

/* Süzgeçler. [Kind] seçim listesinin türüdür; listeler #Names'ten gelir. Date tarih, Text metin kutusudur. */
CREATE OR ALTER FUNCTION [operation].[TransferReportFilters] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[FilterKey], V.[Kind], V.[CaptionID], V.[TextEN], V.[TextTR]
    FROM  (VALUES ('DateFrom', 'Date', NULL, N'Date From', N'Başlangıç Tarihi'),
                  ('DateTo', 'Date', NULL, N'Date To', N'Bitiş Tarihi'),
                  ('Groupings', 'Grouping', 12746, N'Grouping', N'Gruplandırma'),
                  ('TaskGroupings', 'TaskGrouping', 12746, N'Grouping', N'Gruplandırma'),
                  ('Directions', 'Direction', NULL, N'Direction', N'Yön'),
                  ('Airports', 'Airport', 15922, N'Operation Airport', N'Operasyon Havaalanı'),
                  ('Operators', 'Operator', 11047, N'Operator', N'Operatör'),
                  ('Airlines', 'Airline', 10393, N'Flight Company', N'Uçuş Şirketi'),
                  ('FlightCode', 'Text', NULL, N'Flight Code', N'Uçuş Kodu'),
                  ('Terminals', 'Terminal', NULL, N'Terminal', N'Terminal'),
                  ('Regions', 'Region', 10538, N'Region', N'Bölge'),
                  ('SubRegions', 'SubRegion', 10539, N'Sub Region', N'Alt Bölge'),
                  ('Hotels', 'Hotel', 10097, N'Hotel', N'Otel'),
                  ('Classes', 'Class', 22050, N'Transfer Class', N'Transfer Sınıfı'),
                  ('Carriers', 'Carrier', 10552, N'Carrier Company', N'Taşıyıcı Şirket'),
                  ('VehicleTypes', 'VehicleType', 12290, N'Vehicle Type', N'Araç Tipi'),
                  ('Transferists', 'Transferist', 10347, N'Transferist', N'Transferist'),
                  ('Routes', 'Route', NULL, N'Route', N'Güzergah'))
           AS V ([FilterKey], [Kind], [CaptionID], [TextEN], [TextTR]);
GO

/* Sabit seçimler. [Dimension] gruplama değerini ve adın türünü belirler ([GetTransferFigureRows]). */
CREATE OR ALTER FUNCTION [operation].[TransferReportOptions] ()
RETURNS TABLE
AS
RETURN
    SELECT K.[Kind], V.[ID], V.[CaptionID], V.[TextEN], V.[TextTR], V.[NameKind]
    FROM  (VALUES (1, 11047, N'Operator', N'Operatör', 'Operator', 1, 1),
                  (2, 10538, N'Region', N'Bölge', 'Region', 1, 1),
                  (3, 10539, N'Sub Region', N'Alt Bölge', 'SubRegion', 1, 1),
                  (4, 10097, N'Hotel', N'Otel', 'Hotel', 1, 1),
                  (5, 22050, N'Transfer Class', N'Transfer Sınıfı', 'Class', 1, 1),
                  (6, 10393, N'Flight Company', N'Uçuş Şirketi', 'Airline', 1, 0),
                  (7, NULL, N'Port', N'Liman', 'Port', 1, 0),
                  (8, 15922, N'Operation Airport', N'Operasyon Havaalanı', 'Port', 1, 1),
                  (9, 10536, N'Country', N'Ülke', 'Country', 1, 0),
                  (10, NULL, N'Day', N'Gün', '', 1, 1),
                  (11, NULL, N'Month', N'Ay', '', 1, 1),
                  (12, 10552, N'Carrier Company', N'Taşıyıcı Şirket', 'Carrier', 0, 1),
                  (13, 12290, N'Vehicle Type', N'Araç Tipi', 'VehicleType', 0, 1),
                  (14, 12244, N'Vehicle', N'Araç No', 'Vehicle', 0, 1),
                  (15, 10347, N'Transferist', N'Transferist', 'Transferist', 0, 1),
                  (16, NULL, N'Route', N'Güzergah', 'Route', 0, 1),
                  (17, 10348, N'Driver', N'Sürücü', 'Driver', 0, 1))
           AS V ([ID], [CaptionID], [TextEN], [TextTR], [NameKind], [OfPax], [OfTasks])
           INNER JOIN (VALUES ('Grouping'), ('TaskGrouping')) AS K ([Kind])
                   ON (K.[Kind] = 'Grouping' AND V.[OfPax] = 1) OR (K.[Kind] = 'TaskGrouping' AND V.[OfTasks] = 1)
    UNION ALL
    SELECT V.[Kind], V.[ID], V.[CaptionID], V.[TextEN], V.[TextTR], ''
    FROM  (VALUES ('Direction', 1, 15801, N'Arrival', N'Geliş'), ('Direction', 2, 15802, N'Departure', N'Dönüş'),
                  ('Direction', 3, 15803, N'Sub Transfer', N'Ara Transfer'),
                  ('Class', 15823, 15823, N'Shuttle', N'Normal'), ('Class', 15824, 15824, N'Private', N'Private'),
                  ('Class', 15825, 15825, N'VIP', N'VIP'), ('Class', 23242, 23242, N'Speedy', N'Speedy'),
                  ('Gender', 1, 13075, N'Male', N'Erkek'), ('Gender', 2, 13076, N'Female', N'Kadın'),
                  ('Pas', 1, NULL, N'Received', N'Alınan'), ('Pas', 2, NULL, N'Given', N'Verilen'),
                  ('Total', 0, 12655, N'Total', N'Toplam')) AS V ([Kind], [ID], [CaptionID], [TextEN], [TextTR]);
GO

/* Raporlar. [Type] raporun açıldığı formdur (başlıktaki liste). Adı [SystemID] menü satırı verir; boşsa [NameEN] ve
   [NameTR] geçerlidir. [Family]: 1 liste, 2 toplam. [Source]: 1 yolcular, 2 araç görevleri. [Period], tarih süzgecinin
   ilk değeri: T bugün, W son 7 gün, N bugünden 7 gün, C içinde bulunulan hafta (pazartesi - pazar), M ay başından
   bugüne. [MaxDays] en uzun aralıktır. Sonunda ! olan süzgeç zorunludur. */
CREATE OR ALTER FUNCTION [operation].[TransferReportDefinitions] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[ReportID], V.[Type], V.[Order], V.[Family], V.[Source], V.[GroupEN], V.[GroupTR], V.[SystemID],
           V.[NameEN], V.[NameTR], V.[Period], V.[MaxDays],
           REPLACE(REPLACE(REPLACE(V.[Filters], '{pax}',
                       'Directions,FlightCode,Airports,Terminals,Operators,Airlines,Regions,SubRegions,Hotels,'
                       + 'Classes'),
                       '{back}', 'FlightCode,Airports,Terminals,Operators,Airlines,Regions,SubRegions,Hotels,Classes'),
                       '{task}', 'Directions,Airports,Terminals,Carriers,VehicleTypes,Transferists,Routes,Regions,'
                                 + 'SubRegions,Classes') AS [Filters], V.[Fields]
    FROM  (VALUES
        (30001, 0, 1, 1, 2, N'Tasks', N'Görevler', 10572, N'', N'', 'T', 92,
         'DateFrom!,DateTo!,{task},FlightCode,Operators,Hotels',
         'MoveDate,DirectionName,TaskNo,PlanCode,StartTime,EndTime,AirportCode,TerminalName,RegionName,ClassName,'
         + 'VehicleTypeName,VehicleCode,Plate,CarrierName,DriverName,TransferistName,MeetingPoint,FlightCodes,Adult,'
         + 'Child,Infant,TotalPax,Seats,Kilometer,TransferNotes'),
        (30004, 0, 2, 1, 2, N'Tasks', N'Görevler', 10573, N'', N'', 'T', 92,
         'DateFrom!,DateTo!,{task},FlightCode,Operators,Hotels',
         'CarrierName,MoveDate,DirectionName,StartTime,TaskNo,PlanCode,VehicleTypeName,VehicleCode,Plate,'
         + 'TransferistName,MeetingPoint,TerminalName,RegionName,FlightCodes,Adult,Child,Infant,TotalPax,'
         + 'TransferNotes'),
        (30002, 0, 3, 1, 1, N'Tasks', N'Görevler', 10575, N'', N'', 'T', 31,
         'DateFrom!,DateTo!,{pax},Carriers,VehicleTypes,Transferists,Routes',
         'MoveDate,DirectionName,TaskNo,PlanCode,StartTime,CarrierName,VehicleTypeName,VehicleCode,Plate,'
         + 'TransferistName,MeetingPoint,PickupTime,RegionName,SubRegionName,HotelName,TargetName,ClassName,'
         + 'OperatorName,Voucher,GuestNames,FlightCode,Port,FlightTime,TerminalName,Adult,Child,Infant,'
         + 'TotalPax,Notes,TransferNotes'),
        (30019, 0, 6, 1, 1, N'Tasks', N'Görevler', NULL, N'Task Passenger List', N'Görev Yolcu Listesi', 'T', 31,
         'DateFrom!,DateTo!,{pax},Carriers,VehicleTypes,Transferists,Routes',
         'MoveDate,DirectionName,TaskNo,PlanCode,GuestNames,NationalityCode,GenderName,Voucher,OperatorName,'
         + 'TransferistName,HotelName,FlightCode,FlightTime,PickupTime,Adult,Child,Infant'),
        (30007, 0, 4, 2, 2, N'Tasks', N'Görevler', 10574, N'', N'', 'W', 366,
         'DateFrom!,DateTo!,TaskGroupings!,{task}',
         'Group1,Group2,Tasks,Flights,Adult,Child,Infant,TotalPax,Seats,Occupancy,Kilometer'),
        (30003, 0, 5, 1, 1, N'Tasks', N'Görevler', 10581, N'', N'', 'T', 31,
         'DateFrom!,DateTo!,{pax},Carriers,VehicleTypes,Routes',
         'MoveDate,DirectionName,RegionName,SubRegionName,HotelName,FlightCode,Port,FlightTime,ClassName,PickupTime,'
         + 'PlanCode,VehicleTypeName,VehicleCode,Adult,Child,Infant,TotalPax'),
        (30008, 0, 11, 1, 1, N'Flights', N'Uçuşlar', 10576, N'', N'', 'T', 92, 'DateFrom!,DateTo!,{pax}',
         'MoveDate,DirectionName,FlightCode,AirlineName,PortFrom,PortTo,TakeOff,Landing,TerminalName,Bookings,Hotels,'
         + 'Adult,Child,Infant,TotalPax,Planned,Unplanned,Tasks'),
        (30005, 0, 12, 1, 1, N'Flights', N'Uçuşlar', 10577, N'', N'', 'T', 31, 'DateFrom!,DateTo!,{pax}',
         'MoveDate,DirectionName,FlightCode,Port,FlightTime,OperatorName,Voucher,GuestNames,HotelName,SubRegionName,'
         + 'ClassName,Adult,Child,Infant,PickupDate,PickupTime,PlanCode,Notes'),
        (30014, 0, 13, 1, 1, N'Flights', N'Uçuşlar', 10591, N'', N'', 'T', 92, 'DateFrom!,DateTo!,{pax}',
         'MoveDate,DirectionName,FlightCode,Port,FlightTime,OperatorName,Bookings,Adult,Child,Infant,TotalPax,'
         + 'Unplanned'),
        (30013, 0, 14, 2, 1, N'Flights', N'Uçuşlar', NULL, N'Flight Company Totals', N'Uçuş Şirketi Toplamları', 'M',
         366, 'DateFrom!,DateTo!,Groupings!,{pax}', 'Group1,Group2,ArrPax,DepPax,Adult,Child,Infant,TotalPax,'
         + 'SharePercent'),
        (30009, 0, 21, 1, 1, N'Hotels and guests', N'Oteller ve misafirler', 10578, N'', N'', 'T', 92,
         'DateFrom!,DateTo!,{pax}',
         'MoveDate,DirectionName,RegionName,SubRegionName,HotelName,Flights,Bookings,Adult,Child,Infant,TotalPax,'
         + 'Planned,Unplanned,Tasks'),
        (30010, 0, 22, 1, 1, N'Hotels and guests', N'Oteller ve misafirler', NULL, N'Hotel Name List',
         N'Otel İsim Listesi', 'T', 31, 'DateFrom!,DateTo!,{pax}',
         'RegionName,SubRegionName,HotelName,MoveDate,DirectionName,PickupDate,PickupTime,OperatorName,Voucher,'
         + 'GuestNames,ClassName,FlightCode,Port,FlightTime,Adult,Child,Infant,PlanCode,VehicleCode,Notes'),
        (30011, 0, 23, 1, 1, N'Hotels and guests', N'Oteller ve misafirler', NULL, N'Unassigned Transfer Passengers',
         N'Transferi Verilmemiş Yolcular', 'T', 31, 'DateFrom!,DateTo!,{pax}',
         'MoveDate,DirectionName,FlightCode,Port,FlightTime,OperatorName,Voucher,GuestNames,RegionName,SubRegionName,'
         + 'HotelName,ClassName,Adult,Child,Infant,Notes'),
        (30006, 0, 24, 1, 1, N'Hotels and guests', N'Oteller ve misafirler', 10582, N'', N'', 'T', 31,
         'DateFrom!,DateTo!,{back}',
         'HotelName,MoveDate,FlightCode,PortTo,TerminalName,TakeOff,Landing,PickupDate,PickupTime,Voucher,MaskedName,'
         + 'Adult,Child,Infant,ClassName'),
        (30018, 0, 25, 1, 1, N'Hotels and guests', N'Oteller ve misafirler', 10587, N'', N'', 'W', 92,
         'DateFrom!,DateTo!,{pax},Carriers',
         'PasName,MoveDate,DirectionName,OperatorName,CarrierName,Voucher,GuestNames,Adult,Child,Infant,TotalPax,'
         + 'HotelName,RegionName,FlightCode,Port,FlightTime,PickupTime,PlanCode,Notes'),
        (30016, 0, 31, 2, 1, N'Totals', N'Toplamlar', 10586, N'', N'', 'C', 366, 'DateFrom!,DateTo!,{back}',
         'MoveDate,ArrFlights,ArrPax,ArrUnplanned,ArrTasks,DepFlights,DepPax,DepUnplanned,DepTasks,SubPax,SubTasks,'
         + 'TotalPax'),
        (30017, 0, 32, 2, 1, N'Totals', N'Toplamlar', NULL, N'Weekly Detail', N'Haftalık Detay', 'C', 92,
         'DateFrom!,DateTo!,Groupings!,{pax}',
         'Group1,Group2,ArrAdult,ArrChild,ArrInfant,ArrPax,DepAdult,DepChild,DepInfant,DepPax,SubPax,TotalPax,'
         + 'Unplanned'),
        (30012, 0, 33, 2, 1, N'Totals', N'Toplamlar', 10589, N'', N'', 'M', 366,
         'DateFrom!,DateTo!,Groupings!,{pax}',
         'Group1,Group2,ArrPax,DepPax,SubPax,Adult,Child,Infant,TotalPax,SharePercent'),
        (30015, 0, 34, 2, 1, N'Totals', N'Toplamlar', 10588, N'', N'', 'M', 366, 'DateFrom!,DateTo!,{pax}',
         'Group1,ArrPax,DepPax,SubPax,TotalPax,SharePercent,LastPax,PaxChange'),
        (30021, 5, 1, 2, 1, N'', N'', NULL, N'Flight Statistics', N'Uçuş İstatistikleri', 'N', 366,
         'DateFrom!,DateTo!,Groupings!,{pax}',
         'Group1,Group2,ArrAdult,ArrChild,ArrInfant,ArrPax,ArrMale,ArrFemale,DepAdult,DepChild,DepInfant,DepPax,'
         + 'DepMale,DepFemale,TotalPax,LastPax,PaxChange'),
        (30022, 5, 2, 2, 2, N'', N'', NULL, N'Transfer Statistics', N'Transfer İstatistikleri', 'W', 366,
         'DateFrom!,DateTo!,TaskGroupings!,{task}',
         'Group1,Group2,ArrTasks,ArrAdult,ArrChild,ArrInfant,ArrPax,ArrKilometer,DepTasks,DepAdult,DepChild,DepInfant,'
         + 'DepPax,DepKilometer,SubTasks,SubPax'),
        (30023, 1, 1, 1, 1, N'', N'', 12265, N'', N'', 'T', 31, 'DateFrom!,DateTo!,Directions,Airports',
         'MoveDate,DirectionName,FlightCode,PortFrom,PortTo,TakeOff,Landing,Bookings,TotalPax,Voucher'),
        (30024, 2, 1, 1, 0, N'', N'', 12266, N'', N'', 'T', 31,
         'DateFrom!,DateTo!,Operators,Regions,SubRegions,Hotels',
         'Voucher,OperatorName,GuestNames,Adult,Child,Infant,HotelName,SubRegionName,ArrivalDate,DepartureDate,'
         + 'ArrivalFlight,DepartureFlight'),
        (30025, 3, 1, 1, 1, N'', N'', 12267, N'', N'', 'T', 31, 'DateFrom!,DateTo!,{pax}',
         'MoveDate,DirectionName,FlightCode,PortFrom,PortTo,TakeOff,Landing,OperatorName,Voucher,RegionName,HotelName,'
         + 'GuestNames,ClassName,Adult,Child,Infant,TotalPax,Notes'),
        (30026, 4, 1, 1, 1, N'', N'', 12268, N'', N'', 'T', 31, 'DateFrom!,DateTo!,{pax}',
         'MoveDate,DirectionName,FlightCode,PortFrom,PortTo,TakeOff,Landing,OperatorName,Voucher,RegionName,HotelName,'
         + 'ClassName,GuestNames,Adult,Child,Infant,TotalPax,PlanCode,PickupTime,VehicleTypeName,DriverName,Notes'))
           AS V ([ReportID], [Type], [Order], [Family], [Source], [GroupEN], [GroupTR], [SystemID], [NameEN],
                 [NameTR], [Period], [MaxDays], [Filters], [Fields]);
GO
/* Basılan raporlar ve yerleşimleri. Yeni bir baskı için yalnızca burası ve satırlarını yazan yordam değişir; masaüstü
   (uReportPrint) ve web (reportPrint) yerleşimi olduğu gibi uygular. Ölçüler puntodur. [Layout]:
     Size     satırların yazı boyu                     Titles   sayfa başındaki satırların yazı boyları
     Box      1: sayfanın iki yanında çizgi            Head     kolon başlıkları (boşsa yordam yazar)
     Columns  [genişlik payı, hiza, kalın, iki yanı çizgili, tarih]
     Spans    satır türünün hücreleri kaç kolon kaplar; yoksa her hücre bir kolondur
     Styles   satır türünün görünüşü. Bold, Size ve Align hücre sırasıyladır, son değer sonraki hücrelerde de
              geçerlidir; yoksa kolonunki uygulanır. Lines: T üst, B alt, S yan çizgiler, G dördü. Plain 1: kolonun yan
              çizgisi yazılmaz. Repeat 1: sayfa başıyla birlikte yinelenir. Wrap 1: metin alt satıra geçer.
              Images: son hücrenin resimleri. */
CREATE OR ALTER FUNCTION [operation].[TransferReportPrints] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[ReportID], V.[TitleEN], V.[TitleTR], V.[Layout]
    FROM  (VALUES
        (30001, N'Tasks', N'Görevler',
         N'{"Size":7,"Box":0,"Titles":[10,10,10],"Columns":[[14,"L",0,0,0],[12,"L",0,0,0],[15,"C",0,0,0],[23,"C",0,0,
           0],[41,"L",0,0,0],[44,"L",0,0,0],[15,"C",0,0,0],[22,"L",0,0,0],[30,"L",0,0,0],[38,"L",0,0,0],[28,"C",1,0,0],
           [11,"C",0,0,0],[11,"C",0,0,0],[11,"C",0,0,0],[13,"C",0,1,0],[28,"C",0,0,1]],"Spans":{"Group":[16],
           "Total":[11,1,1,1,1,1]},"Styles":{"Head":{"Height":11.8,"Lines":"TB","Bold":[1],"Plain":1,"Repeat":1},
           "Group":{"Height":9.8,"Lines":"TB","Bold":[1],"Align":["L"]},"Row":{"Height":9.8},"Total":{"Height":15.4,
           "Lines":"T","Bold":[1]}},"Head":["Task","Plan","Vehicle","Type","Transferist","Meeting Point","Time",
           "Task Type","Region","Top","Terminal","A","C","I","T","Date"]}'),
        (30004, N'Vehicle Order', N'Araç Sipariş',
         N'{"Size":7,"Box":0,"Titles":[10,10,10],"Columns":[[11,"L",0,0,0],[17,"L",0,0,0],[14,"L",0,0,0],[17,"C",0,0,
           0],[28,"C",0,0,0],[36,"L",0,0,0],[42,"L",0,0,0],[15,"C",0,0,0],[24,"L",0,0,0],[30,"L",0,0,0],[38,"L",1,0,0],
           [11,"C",0,0,0],[11,"C",0,0,0],[13,"C",0,0,0],[28,"C",1,0,0]],"Spans":{"Group":[15],"Total":[13,1,1]},
           "Styles":{"Head":{"Height":11.8,"Lines":"TB","Bold":[1],"Plain":1,"Repeat":1},"Group":{"Height":9.8,
           "Lines":"TB","Bold":[1],"Align":["L"]},"Row":{"Height":9.8},"Total":{"Height":15.4,"Lines":"T","Bold":[1]}},
           "Head":["SR","Task","Plan","Vehicle","Vehicle Type","Transferist","Meeting Point","Time","Task Type",
           "Region","Notes","Y","Ç","T","Terminal"]}'),
        (30002, N'Task Name List', N'Görevler İsim Listesi',
         N'{"Size":7,"Box":1,"Titles":[10,10,10],"Columns":[[40,"L",1,0,0],[74,"L",1,0,0],[64,"C",0,0,0],[80,"L",0,0,
           0],[54,"L",0,0,0],[53,"L",0,0,0],[34,"L",0,0,0],[51,"L",0,0,0],[52,"L",0,0,0],[59,"L",1,0,0],[54,"L",0,0,0],
           [25,"C",0,0,0],[26,"C",0,0,0],[25,"C",0,0,0],[30,"C",0,0,0]],"Spans":{"Head":[1,1,1,1,3,1,1,1,1,1,1,1,1],
           "Task":[1,1,1,1,3,1,1,1,1,1,1,1,1],"Hotel":[4,4,2,1,4],"Row":[2,1,2,1,1,1,1,1,1,1,1,1,1],"Sub":[11,1,1,1,1],
           "Total":[11,1,1,1,1],"Foot":[8,7],"Notice":[8,7]},"Styles":{"Head":{"Height":11.8,"Lines":"TB","Bold":[1],
           "Plain":1,"Repeat":1},"Task":{"Height":9.8,"Lines":"T","Bold":[0]},"Hotel":{"Height":11.8,"Lines":"T",
           "Bold":[1,0,1],"Size":[8.5,7]},"Row":{"Height":9.8},"Sub":{"Height":15.4,"Lines":"T","Bold":[1]},
           "Total":{"Height":15.4,"Lines":"T","Bold":[1]},"Foot":{"Height":46,"Bold":[1],"Align":["L"],"Wrap":1,
           "Images":["Stamp1","Stamp2"]},"Notice":{"Height":15.4,"Lines":"B","Bold":[1],"Size":[8.5],"Align":["C"]}},
           "Head":["Task","Plan","Type","Transferist","Meeting Point","Time","Task Type","Terminal","","Adt","Chld",
           "Inf","Top"]}'),
        (30003, N'Daily Transfer Plan', N'Günlük Transfer Planı',
         N'{"Size":6.5,"Box":0,"Titles":[13,9.5,9.5],"Columns":[[409,"L",0,0,0],[93,"L",0,0,0],[93,"L",0,0,0],[93,"L",
           0,0,0],[93,"L",0,0,0],[93,"L",0,0,0],[93,"L",0,0,0],[93,"L",0,0,0],[93,"L",0,0,0],[93,"L",0,0,0],[93,"L",0,
           0,0],[47,"C",0,0,0],[46,"C",0,0,0],[41,"C",0,0,0],[59,"C",0,0,0]],"Spans":{"Flight1":[1,1,1,1,1,1,1,1,1,1,1,
           4],"Flight2":[1,1,1,1,1,1,1,1,1,1,1,4],"Flight3":[1,1,1,1,1,1,1,1,1,1,1,4],"Sums":[11,1,1,1,1],"Group":[15],
           "Gap":[15],"Space":[15]},"Styles":{"Flight1":{"Height":12.5,"Lines":"TS",
           "Bold":[0,1],"Size":[5,6.5],"Align":["L","C"],
           "Repeat":1},"Flight2":{"Height":11,"Lines":"S","Bold":[1],"Align":["L","C"],"Repeat":1},
           "Flight3":{"Height":12.5,"Lines":"SB","Bold":[1],"Align":["L","C"],"Repeat":1},"Sums":{"Height":12.5,
           "Bold":[1],"Repeat":1},"Group":{"Height":12.5,"Bold":[1]},"Row":{"Height":12.5,"Lines":"G"},
           "Gap":{"Height":37},"Space":{"Height":25},"Total":{"Height":12.5,"Lines":"G",
           "Bold":[1],"Align":["L","C","C","C","C","C","C","C",
           "C","C","C","C","C","C","C"]},"Operator":{"Height":12.5,"Lines":"G","Align":["L","C","C","C","C","C","C",
           "C","C","C","C","C","C","C","C"]}},"Head":[]}'),
        (30005, N'Flight Name List', N'Uçak İsim Listesi',
         N'{"Size":7,"Box":0,"Titles":[10,10,10],"Columns":[[57,"C",0,0,0],[16,"L",0,0,0],[37,"L",0,0,0],[98,"L",0,0,
           0],[105,"L",0,0,0],[42,"L",0,0,0],[24,"L",1,0,0],[11,"C",0,0,0],[11,"C",0,0,0],[12,"C",0,0,0],[31,"C",0,0,
           0]],"Spans":{"Flight":[1,1,1,1,7],"Total":[7,1,1,1,1]},"Styles":{"Head":{"Height":11.8,"Lines":"TB",
           "Bold":[1],"Plain":1,"Repeat":1},"Flight":{"Height":13,"Bold":[1],"Align":["R","L"]},"Row":{"Height":13},
           "Total":{"Height":13,"Lines":"T"}},"Head":[]}'),
        (30006, N'Departure List', N'Departure List',
         N'{"Size":9,"Box":0,"Titles":[20,20],"Columns":[[27,"L",0,0,0],[28,"L",0,0,0],[23,"L",0,0,1],[23,"L",0,0,0],
           [19,"L",0,0,0],[18,"L",0,0,0],[26,"L",0,0,1]],"Spans":{"Day":[2,5],"Place":[2,5],"Date":[6,1],"End":[7],
           "Note":[7],"Bye":[7]},"Styles":{"Day":{"Height":34,"Lines":"T","Size":[14],"Repeat":1},"Place":{"Height":25,
           "Size":[14],"Repeat":1},"Head":{"Height":13,"Lines":"TB","Bold":[1],"Plain":1,"Repeat":1},
           "Flight":{"Height":24,"Lines":"T","Bold":[1]},"Date":{"Height":14},"Guest":{"Height":22,"Bold":[0,0,0,0,0,0,
           1]},"End":{"Height":54,"Lines":"T"},"Note":{"Height":22,"Lines":"T","Bold":[1],"Size":[6.5],"Align":["C"]},
           "Bye":{"Height":20,"Bold":[0],"Size":[6.5],"Align":["C"]}},"Head":["Flight","Name","Flight No","Terminal",
           "Departure","Arrival","Hotel Pick-up Time"]}'))
           AS V ([ReportID], [TitleEN], [TitleTR], [Layout]);
GO

-- Araç görevlerinin çıktıları: Görevler, Araç Sipariş ve Görev İsim Listesi. Satırları #Lines'a yazar.
CREATE OR ALTER PROCEDURE [operation].[FillTransferTaskPrint]
(
    @ReportID int,
    @Title    nvarchar(100),
    @Culture  varchar(5),
    @DateFrom date,
    @DateTo   date
)
AS
BEGIN
    SET NOCOUNT ON;

    /* Görevler tek bölümdür ve yöne göre gruplanır. Araç Sipariş her gün, yön ve taşıyıcı için, isim listesi her gün
       ve yön için ayrı bölümdür. [VehicleCode] araç tipinin aracıdır. */
    SELECT T.[TransferTaskID], T.[TaskDate], T.[TypeID], T.[AirportID], T.[StartAt], X.[CarrierName],
           DENSE_RANK() OVER (ORDER BY IIF(@ReportID = 30001, NULL, T.[TaskDate]),
                                       IIF(@ReportID = 30001, NULL, T.[TypeID]),
                                       IIF(@ReportID = 30004, X.[CarrierName], NULL)) AS [Section],
           ROW_NUMBER() OVER (PARTITION BY IIF(@ReportID = 30001, NULL, T.[TaskDate]), T.[TypeID],
                                           IIF(@ReportID = 30004, X.[CarrierName], NULL)
                              ORDER BY T.[TaskDate], ISNULL(T.[StartAt], T.[TaskDate]), T.[TaskNo],
                                       T.[TransferTaskID]) AS [RowNo],
           ISNULL(NY.[Name], N'') AS [DirectionName], ISNULL(CONVERT(varchar(12), T.[TaskNo]), '') AS [TaskNo],
           T.[PlanCode], ISNULL(CONVERT(varchar(5), T.[StartAt], 108), '') AS [StartTime],
           ISNULL(J.[Code], '') AS [VehicleCode], ISNULL(NV.[Name], N'') AS [VehicleTypeName],
           ISNULL(TRIM(PT.[Name]), N'') AS [TransferistName], ISNULL(T.[MeetingPoint], N'') AS [MeetingPoint],
           ISNULL(NR.[Name], N'') AS [RegionName], ISNULL(NK.[Name], N'') AS [TerminalName],
           ISNULL(C.[CompanyCode], '') AS [CarrierCode], ISNULL(T.[TransferNotes], N'') AS [TransferNotes],
           ISNULL(Q.[Adult], 0) AS [Adult], ISNULL(Q.[Child], 0) AS [Child], ISNULL(Q.[Infant], 0) AS [Infant]
    INTO   #Print
    FROM  (SELECT U.[TransferTaskID] FROM #Tasks AS U WHERE @ReportID <> 30002
           UNION
           SELECT M.[TransferTaskID] FROM #Moves AS M WHERE @ReportID = 30002) AS K
           INNER JOIN [operation].[TransferTasks] AS T
                   ON T.[TransferTaskID] = K.[TransferTaskID]
           LEFT JOIN (SELECT M.[TransferTaskID], SUM(M.[Adult]) AS [Adult], SUM(M.[Child]) AS [Child],
                             SUM(M.[Infant]) AS [Infant]
                      FROM   #Moves AS M
                      GROUP BY M.[TransferTaskID]) AS Q
                  ON Q.[TransferTaskID] = T.[TransferTaskID]
           LEFT JOIN [common].[Company] AS C
                  ON C.[CompanyID] = T.[CarrierID]
           LEFT JOIN [operation].[Persons] AS PT
                  ON PT.[PersonID] = T.[TransferistID]
           OUTER APPLY (SELECT TOP (1) V.[Code]
                        FROM   [operation].[Vehicles] AS V
                        WHERE  V.[TypeID] = T.[VehicleTypeID]
                        ORDER BY V.[Active] DESC, V.[VehiclesID]) AS J
           LEFT JOIN #Names AS NY ON NY.[Kind] = 'Direction' AND NY.[ID] = T.[TypeID] - 15800
           LEFT JOIN #Names AS NK ON NK.[Kind] = 'Terminal' AND NK.[ID] = T.[TerminalID]
           LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = T.[RegionID]
           LEFT JOIN #Names AS NV ON NV.[Kind] = 'VehicleType' AND NV.[ID] = T.[VehicleTypeID]
           LEFT JOIN #Names AS NC ON NC.[Kind] = 'Carrier' AND NC.[ID] = T.[CarrierID]
           CROSS APPLY (SELECT ISNULL(NC.[Name], N'') AS [CarrierName]) AS X
    WHERE  @ReportID <> 30004
    OR     EXISTS (SELECT 1 FROM [operation].[Vehicles] AS O
                   WHERE  O.[TypeID] = T.[VehicleTypeID] AND O.[OperationID] = 14348 AND O.[Active] = 1)
    OPTION (RECOMPILE);

    -- Sayfa başı: rapor ve yön, gün ya da aralık, havaalanı (siparişte taşıyıcı).
    INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
    SELECT S.[Section], 0, 0, 0, 'Page',
           JSON_ARRAY(IIF(@ReportID = 30001, @Title, CONCAT(@Title, N' - ', S.[DirectionName])),
                      IIF(@ReportID = 30001, CONCAT(CONVERT(varchar(10), @DateFrom, 23), N' - ',
                                                    CONVERT(varchar(10), @DateTo, 23)),
                          CONCAT(CONVERT(varchar(10), S.[TaskDate], 23), N' - ',
                                 FORMAT(S.[TaskDate], 'dddd', @Culture))),
                      IIF(@ReportID = 30004, S.[CarrierName], ISNULL(A.[Names], N'')))
    FROM  (SELECT P.[Section], MIN(P.[TaskDate]) AS [TaskDate], MIN(P.[DirectionName]) AS [DirectionName],
                  MIN(P.[CarrierName]) AS [CarrierName]
           FROM   #Print AS P
           GROUP BY P.[Section]) AS S
           OUTER APPLY (SELECT STRING_AGG(COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                                                   G.[GeographicCode]), N', ')
                                   WITHIN GROUP (ORDER BY G.[GeographicID]) AS [Names]
                        FROM   [system].[Geographics] AS G
                               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], UPPER(LEFT(@Culture, 2))) AS N
                        WHERE  G.[GeographicID] IN (SELECT P.[AirportID] FROM #Print AS P
                                                    WHERE  P.[Section] = S.[Section])) AS A;

    IF @ReportID IN (30001, 30004)
        INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
        SELECT P.[Section], P.[TypeID], 1, P.[RowNo], 'Row',
               IIF(@ReportID = 30001,
                   JSON_ARRAY(P.[TaskNo], P.[PlanCode], P.[VehicleCode], P.[VehicleTypeName], P.[TransferistName],
                              P.[MeetingPoint], P.[StartTime], P.[DirectionName], P.[RegionName], P.[CarrierName],
                              P.[TerminalName], P.[Adult], P.[Child], P.[Infant], P.[Adult] + P.[Child],
                              CONVERT(varchar(10), P.[TaskDate], 23)),
                   JSON_ARRAY(P.[RowNo], P.[TaskNo], P.[PlanCode], P.[VehicleCode], P.[VehicleTypeName],
                              P.[TransferistName], P.[MeetingPoint], P.[StartTime], P.[DirectionName],
                              P.[RegionName], P.[TransferNotes], P.[Adult], P.[Child], P.[Adult] + P.[Child],
                              -- Dönüşte terminal yazılmaz: araç otele gider.
                              IIF(P.[TypeID] = 15801, P.[TerminalName], N'')))
        FROM   #Print AS P
        UNION ALL
        SELECT P.[Section], P.[TypeID], 0, 0, 'Group', JSON_ARRAY(MIN(P.[DirectionName]))
        FROM   #Print AS P
        GROUP BY P.[Section], P.[TypeID]
        UNION ALL
        SELECT P.[Section], P.[TypeID], 2, 0, 'Total',
               IIF(@ReportID = 30001,
                   JSON_ARRAY(N'', SUM(P.[Adult]), SUM(P.[Child]), SUM(P.[Infant]), SUM(P.[Adult] + P.[Child]), N''),
                   JSON_ARRAY(N'', SUM(P.[Adult] + P.[Child]), N''))
        FROM   #Print AS P
        GROUP BY P.[Section], P.[TypeID];
    ELSE
    BEGIN
        -- Rezervasyonun aynı uçuş, otel ve sınıftaki yolcuları tek satırdır; ilk yetişkinin adı yazılır.
        SELECT M.[TransferTaskID], M.[HotelID], M.[TargetHotelID], M.[ClassID], M.[BookingID], M.[FlightKey],
               MAX(M.[FlightCode]) AS [FlightCode], MAX(M.[Port]) AS [Port], MAX(M.[FlightTime]) AS [FlightTime],
               MIN(M.[FlightAt]) AS [FlightAt], MAX(M.[OperatorID]) AS [OperatorID], MAX(M.[Voucher]) AS [Voucher],
               MAX(M.[TerminalID]) AS [TerminalID], MAX(M.[RegionID]) AS [RegionID],
               MAX(M.[SubRegionID]) AS [SubRegionID], MIN(M.[PickupDate]) AS [PickupDate],
               MIN(M.[PlanTime]) AS [PlanTime], ISNULL(MIN(IIF(M.[Adult] > 0, M.[BookingGuestID], NULL)),
                                                       MIN(M.[BookingGuestID])) AS [GuestID],
               SUM(M.[Adult]) AS [Adult], SUM(M.[Child]) AS [Child], SUM(M.[Infant]) AS [Infant]
        INTO   #Guests
        FROM   #Moves AS M
        WHERE  M.[TransferTaskID] IN (SELECT P.[TransferTaskID] FROM #Print AS P)
        GROUP BY M.[TransferTaskID], M.[HotelID], M.[TargetHotelID], M.[ClassID], M.[BookingID], M.[FlightKey];

        -- Otel bloğu: dönüşte ve ara transferde alınış sırasıyla. Gece yarısını geçen turda önce bir önceki gün gelir.
        SELECT G.[TransferTaskID], G.[HotelID], G.[TargetHotelID], G.[ClassID], MAX(G.[RegionID]) AS [RegionID],
               MAX(CONCAT(NH.[Name], N' > ' + NT.[Name])) AS [HotelName],
               MAX(CONCAT(NS.[Name], N' / ', NR.[Name])) AS [PlaceName], ISNULL(MAX(NL.[Name]), N'') AS [ClassName],
               ROW_NUMBER() OVER (PARTITION BY G.[TransferTaskID]
                                  ORDER BY MIN(G.[PickupDate]),
                                           MIN(IIF(P.[TypeID] <> 15802 AND G.[PlanTime] < CONVERT(time(0), P.[StartAt]),
                                                   1, 0)), MIN(G.[PlanTime]), MAX(NR.[Name]), MAX(NS.[Name]),
                                           MAX(NH.[Name]), G.[HotelID], G.[TargetHotelID], G.[ClassID]) AS [Block],
               SUM(G.[Adult]) AS [Adult], SUM(G.[Child]) AS [Child], SUM(G.[Infant]) AS [Infant]
        INTO   #Blocks
        FROM   #Guests AS G
               INNER JOIN #Print AS P
                       ON P.[TransferTaskID] = G.[TransferTaskID]
               LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = G.[HotelID]
               LEFT JOIN #Names AS NT ON NT.[Kind] = 'Hotel' AND NT.[ID] = G.[TargetHotelID]
               LEFT JOIN #Names AS NS ON NS.[Kind] = 'SubRegion' AND NS.[ID] = G.[SubRegionID]
               LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = G.[RegionID]
               LEFT JOIN #Names AS NL ON NL.[Kind] = 'Class' AND NL.[ID] = G.[ClassID]
        GROUP BY G.[TransferTaskID], G.[HotelID], G.[TargetHotelID], G.[ClassID]
        OPTION (RECOMPILE);

        INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
        SELECT P.[Section], P.[RowNo], 0, V.[Line], V.[Kind], V.[Cells]
        FROM   #Print AS P
               CROSS APPLY (VALUES (0, 'Break', N'[]'),
                                   (1, 'Task', JSON_ARRAY(P.[TaskNo], P.[PlanCode], P.[VehicleTypeName],
                                                          P.[TransferistName], P.[MeetingPoint], P.[StartTime],
                                                          P.[DirectionName], N'', N'', N'', N'', N'',
                                                          P.[CarrierCode]))) AS V ([Line], [Kind], [Cells])
        WHERE  V.[Line] = 1
        OR     P.[RowNo] > 1
        UNION ALL
        SELECT P.[Section], P.[RowNo], B.[Block], V.[Line], V.[Kind], V.[Cells]
        FROM   #Blocks AS B
               INNER JOIN #Print AS P
                       ON P.[TransferTaskID] = B.[TransferTaskID]
               CROSS APPLY (VALUES (0, 'Hotel', JSON_ARRAY(B.[HotelName], B.[PlaceName], B.[ClassName],
                                                           IIF(P.[TypeID] = 15801, '', 'Pickup'), N'')),
                                   (1000000, 'Sub', JSON_ARRAY(N'', B.[Adult], B.[Child], B.[Infant],
                                                               B.[Adult] + B.[Child])))
                           AS V ([Line], [Kind], [Cells])
        UNION ALL
        SELECT P.[Section], P.[RowNo], B.[Block],
               ROW_NUMBER() OVER (PARTITION BY G.[TransferTaskID], B.[Block]
                                  ORDER BY G.[PickupDate], G.[PlanTime], G.[FlightAt], NO.[Name], G.[Voucher],
                                           G.[GuestID]), 'Row',
               JSON_ARRAY(ISNULL(NO.[Name], N''), G.[Voucher],
                          CONCAT(CHOOSE(Y.[TitleID] - 13077, N'Mr. ', N'Mrs. ', N'Chd. ', N'Inf. '), Y.[LastName],
                                 N', ' + NULLIF(Y.[FirstName], N'')),
                          G.[FlightCode], G.[Port], G.[FlightTime], N'', ISNULL(NK.[Name], N''),
                          IIF(P.[TypeID] = 15801, '', ISNULL(CONVERT(varchar(5), G.[PlanTime]), '')),
                          G.[Adult], G.[Child], G.[Infant], G.[Adult] + G.[Child])
        FROM   #Guests AS G
               INNER JOIN #Print AS P
                       ON P.[TransferTaskID] = G.[TransferTaskID]
               INNER JOIN #Blocks AS B
                       ON  B.[TransferTaskID] = G.[TransferTaskID]
                       AND ISNULL(B.[HotelID], 0) = ISNULL(G.[HotelID], 0)
                       AND ISNULL(B.[TargetHotelID], 0) = ISNULL(G.[TargetHotelID], 0)
                       AND ISNULL(B.[ClassID], 0) = ISNULL(G.[ClassID], 0)
               INNER JOIN [booking].[BookingGuests] AS Y
                       ON Y.[BookingGuestID] = G.[GuestID]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = G.[OperatorID]
               LEFT JOIN #Names AS NK ON NK.[Kind] = 'Terminal' AND NK.[ID] = G.[TerminalID]
        UNION ALL
        SELECT P.[Section], P.[RowNo], 1000000, V.[Line], V.[Kind], V.[Cells]
        FROM   #Print AS P
               -- Mola, Private ve VIP yolcusu (15824, 15825) ya da Alanya (10405) dışında oteli olan görevde yasaktır.
               CROSS APPLY (VALUES (0, 'Total', JSON_ARRAY(N'', P.[Adult], P.[Child], P.[Infant],
                                                           P.[Adult] + P.[Child])),
                                   (1, 'Foot', JSON_ARRAY(P.[TransferNotes], N'')),
                                   (2, 'Notice', JSON_ARRAY(N'',
                                       IIF(EXISTS (SELECT 1 FROM #Blocks AS B
                                                   WHERE  B.[TransferTaskID] = P.[TransferTaskID]
                                                   AND   (B.[ClassID] IN (15824, 15825)
                                                          OR ISNULL(B.[RegionID], 0) <> 10405)),
                                           N'MOLAYA GİRMEK YASAKTIR!!!', N''))))
                           AS V ([Line], [Kind], [Cells])
        OPTION (RECOMPILE);
    END;
END
GO

/* Yolcuların çıktıları; satırları #Lines'a yazar:
     30003 Günlük Transfer Planı: her gün ve yön için, bir sayfada en çok 10 uçuş; satırlarda bölge ve oteller, hücrede
           yetişkin ve çocuk sayısıyla plan kodu. Her sayfanın sonunda operatörlerin toplamı, günün ve yönün son
           sayfasının sonunda bütün sayfaların operatör ve araç tipi toplamları vardır
     30005 Uçak İsim Listesi: her gün ve yön için, uçuşa göre yolcular
     30006 Dönüş Yolcu Bilgilendirme: otel panosu için, her otel ve gün ayrı sayfa; ad maskelidir, metni İngilizcedir */
CREATE OR ALTER PROCEDURE [operation].[FillTransferGuestPrint]
(
    @ReportID int,
    @Title    nvarchar(100),
    @Culture  varchar(5)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Language varchar(3) = UPPER(LEFT(@Culture, 2));
    DECLARE @Flights  int        = 10;      -- planda bir sayfadaki uçuş

    SELECT F.*,
           DENSE_RANK() OVER (ORDER BY IIF(@ReportID = 30006, F.[HotelName], N''),
                                       IIF(@ReportID = 30006, F.[HotelID], 0),
                                       F.[MoveDate], F.[Direction],
                                       IIF(@ReportID = 30003, (F.[FlightNo] - 1) / @Flights, 0)) AS [Section]
    INTO   #Print
    FROM  (SELECT M.[MoveDate], M.[Direction], M.[FlightCode], M.[PortTo], M.[Port], M.[TakeOff], M.[Landing],
                  M.[FlightTime], M.[AirportID], M.[BookingID], M.[BookingGuestID], M.[GuestName], M.[OperatorID],
                  M.[Voucher], ISNULL(M.[HotelID], 0) AS [HotelID], ISNULL(M.[TargetHotelID], 0) AS [TargetHotelID],
                  ISNULL(M.[RegionID], 0) AS [RegionID], M.[SubRegionID], ISNULL(M.[ClassID], 0) AS [ClassID],
                  M.[TransferTaskID], M.[PlanTime], M.[PickupDate], M.[TerminalID], M.[Adult], M.[Child], M.[Infant],
                  CONCAT(NH.[Name], N' > ' + NT.[Name]) AS [HotelName], ISNULL(NY.[Name], N'') AS [DirectionName],
                  DENSE_RANK() OVER (PARTITION BY M.[MoveDate], M.[Direction]
                                     ORDER BY M.[FlightAt], M.[FlightCode], M.[FlightKey]) AS [FlightNo]
           FROM   #Moves AS M
                  LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = M.[HotelID]
                  LEFT JOIN #Names AS NT ON NT.[Kind] = 'Hotel' AND NT.[ID] = M.[TargetHotelID]
                  LEFT JOIN #Names AS NY ON NY.[Kind] = 'Direction' AND NY.[ID] = M.[Direction]) AS F
    OPTION (RECOMPILE);

    INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
    SELECT S.[Section], 0, 0, 0, 'Page',
           IIF(@ReportID = 30006, JSON_ARRAY(@Title, ISNULL(A.[Names], N'')),
               JSON_ARRAY(CONCAT(@Title, N' - ', S.[DirectionName]),
                          CONCAT(CONVERT(varchar(10), S.[MoveDate], 23), N' - ',
                                 FORMAT(S.[MoveDate], 'dddd', @Culture)),
                          ISNULL(A.[Names], N'')))
    FROM  (SELECT P.[Section], MIN(P.[MoveDate]) AS [MoveDate], MIN(P.[DirectionName]) AS [DirectionName]
           FROM   #Print AS P
           GROUP BY P.[Section]) AS S
           OUTER APPLY (SELECT STRING_AGG(COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                                                   G.[GeographicCode]), N', ')
                                   WITHIN GROUP (ORDER BY G.[GeographicID]) AS [Names]
                        FROM   [system].[Geographics] AS G
                               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N
                        WHERE  G.[GeographicID] IN (SELECT P.[AirportID] FROM #Print AS P
                                                    WHERE  P.[Section] = S.[Section])) AS A;

    IF @ReportID = 30005
        INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
        SELECT P.[Section], P.[FlightNo], 0, 0, 'Flight',
               JSON_ARRAY(MIN(P.[FlightCode]), N'', MIN(P.[Port]), MIN(P.[FlightTime]), N'')
        FROM   #Print AS P
        GROUP BY P.[Section], P.[FlightNo]
        UNION ALL
        -- Alınış saati yalnızca dönüşte ve ara transferde vardır.
        SELECT P.[Section], 0, 1, 0, 'Head',
               JSON_ARRAY(N'No', N'T.Opr', N'Voucher', N'Full Name', N'Hotel', N'Region', N'', N'Adl', N'Chd', N'Inf',
                          IIF(MIN(P.[Direction]) = 1, N'', IIF(@Language = 'TR', N'Alınış Saati', N'Pick-up')))
        FROM   #Print AS P
        GROUP BY P.[Section]
        UNION ALL
        SELECT P.[Section], P.[FlightNo], 1, N.[No], 'Row',
               JSON_ARRAY(N.[No], ISNULL(NO.[Code], N''), P.[Voucher],
                          CONCAT(CHOOSE(Y.[TitleID] - 13077, N'Mr. ', N'Mrs. ', N'Chd. ', N'Inf. '), Y.[LastName],
                                 N', ' + NULLIF(Y.[FirstName], N'')),
                          P.[HotelName], ISNULL(NS.[Name], N''),
                          -- Normal (15823) yazılmaz.
                          IIF(P.[ClassID] = 15823, N'', ISNULL(NL.[Name], N'')), P.[Adult], P.[Child], P.[Infant],
                          IIF(P.[Direction] = 1, '', ISNULL(CONVERT(varchar(5), P.[PlanTime]), '')))
        FROM  (SELECT X.*, ROW_NUMBER() OVER (PARTITION BY X.[Section], X.[FlightNo]
                                              ORDER BY X.[HotelName], X.[OperatorID], X.[Voucher], X.[BookingID],
                                                       X.[BookingGuestID]) AS [RowNo]
               FROM   #Print AS X) AS P
               CROSS APPLY (SELECT CONVERT(int, P.[RowNo]) AS [No]) AS N
               INNER JOIN [booking].[BookingGuests] AS Y
                       ON Y.[BookingGuestID] = P.[BookingGuestID]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = P.[OperatorID]
               LEFT JOIN #Names AS NS ON NS.[Kind] = 'SubRegion' AND NS.[ID] = P.[SubRegionID]
               LEFT JOIN #Names AS NL ON NL.[Kind] = 'Class' AND NL.[ID] = P.[ClassID]
        UNION ALL
        SELECT P.[Section], P.[FlightNo], 2, 0, 'Total',
               JSON_ARRAY(N'', SUM(P.[Adult]), SUM(P.[Child]), SUM(P.[Infant]), N'')
        FROM   #Print AS P
        GROUP BY P.[Section], P.[FlightNo]
        OPTION (RECOMPILE);

    IF @ReportID = 30006
    BEGIN
        -- Rezervasyonun aynı uçuş, sınıf ve alınıştaki yolcuları tek kayıttır; ilk yolcunun maskeli adı yazılır.
        SELECT P.[Section], ROW_NUMBER() OVER (PARTITION BY P.[Section]
                                               ORDER BY P.[FlightNo], P.[PickupDate], P.[PlanTime], MAX(P.[Voucher]),
                                                        P.[BookingID], P.[ClassID]) AS [RowNo],
               MAX(P.[PortTo]) AS [PortTo], MAX(P.[FlightCode]) AS [FlightCode], MAX(P.[TakeOff]) AS [TakeOff],
               MAX(P.[Landing]) AS [Landing], MAX(P.[TerminalID]) AS [TerminalID], MAX(P.[Voucher]) AS [Voucher],
               P.[PickupDate], P.[PlanTime], P.[ClassID], MIN(P.[BookingGuestID]) AS [GuestID],
               SUM(P.[Adult]) AS [Adult], SUM(P.[Child]) AS [Child], SUM(P.[Infant]) AS [Infant]
        INTO   #Guests
        FROM   #Print AS P
        GROUP BY P.[Section], P.[FlightNo], P.[PickupDate], P.[PlanTime], P.[BookingID], P.[ClassID];

        INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
        SELECT S.[Section], V.[TaskRow], V.[Block], 0, V.[Kind], V.[Cells]
        FROM  (SELECT P.[Section], MIN(P.[MoveDate]) AS [MoveDate], MIN(P.[HotelName]) AS [HotelName]
               FROM   #Print AS P
               GROUP BY P.[Section]) AS S
               CROSS APPLY (VALUES (0, 1, 'Day', JSON_ARRAY(N'Departure Date', CONVERT(varchar(10), S.[MoveDate], 23))),
                                   (0, 2, 'Place', JSON_ARRAY(N'Hotel:', S.[HotelName])),
                                   (1000000, 0, 'End', JSON_ARRAY(N'')),
                                   (1000000, 1, 'Note', JSON_ARRAY(CONCAT(
                                       N'Due to road construction and heavy airport traffic, transfer times have been ',
                                       N'adjusted.  Guests are required at the airport at least 3 hours prior to ',
                                       N'departure.'))),
                                   (1000000, 2, 'Bye', JSON_ARRAY(N'Have a pleasant journey.')))
                           AS V ([TaskRow], [Block], [Kind], [Cells])
        UNION ALL
        SELECT G.[Section], G.[RowNo], 0, V.[Line], V.[Kind], V.[Cells]
        FROM   #Guests AS G
               LEFT JOIN #Names AS NK ON NK.[Kind] = 'Terminal' AND NK.[ID] = G.[TerminalID]
               LEFT JOIN #Names AS NL ON NL.[Kind] = 'Class' AND NL.[ID] = G.[ClassID]
               -- Her sözcüğün ilk iki harfi kalır.
               OUTER APPLY (SELECT STRING_AGG(CONCAT(LEFT(X.[value], 2), REPLICATE(N'*', LEN(X.[value]) - 2)), N' ')
                                       WITHIN GROUP (ORDER BY X.[ordinal]) AS [MaskedName]
                            FROM  (SELECT TOP (1) P.[GuestName]
                                   FROM   #Print AS P
                                   WHERE  P.[Section] = G.[Section]
                                   AND    P.[BookingGuestID] = G.[GuestID]) AS M
                                   CROSS APPLY STRING_SPLIT(M.[GuestName], N' ', 1) AS X
                            WHERE  X.[value] <> N'') AS W
               CROSS APPLY (VALUES (0, 'Flight', JSON_ARRAY(G.[PortTo], N'', G.[FlightCode], ISNULL(NK.[Name], N''),
                                                            G.[TakeOff], G.[Landing],
                                                            ISNULL(CONVERT(varchar(5), G.[PlanTime]), ''))),
                                   (1, 'Date', JSON_ARRAY(N'', ISNULL(CONVERT(varchar(10), G.[PickupDate], 23), ''))),
                                   (2, 'Guest', JSON_ARRAY(G.[Voucher], ISNULL(W.[MaskedName], N''),
                                                           CONCAT(N'Adult: ', G.[Adult]), CONCAT(N'Child: ', G.[Child]),
                                                           CONCAT(N'Infant: ', G.[Infant]), N'',
                                                           ISNULL(NL.[Name], N''))))
                           AS V ([Line], [Kind], [Cells])
        OPTION (RECOMPILE);
    END;

    IF @ReportID = 30003
    BEGIN
        -- Çizelgenin dolu hücreleri: [Slot] 0 ad, 1-10 uçuşlar, 11-14 yetişkin, çocuk, bebek ve toplam.
        CREATE TABLE #Cells
        (
            [Section] int           NOT NULL,
            [TaskRow] int           NOT NULL,
            [Block]   int           NOT NULL,
            [Line]    int           NOT NULL,
            [Kind]    varchar(10)   NOT NULL,
            [Slot]    int           NOT NULL,
            [Text]    nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL,
            PRIMARY KEY ([Section], [TaskRow], [Block], [Line], [Slot])
        );

        /* Otel satırları. Bir uçuşta birkaç plan kodu olan otel o kadar satırdır. Bölgelerin sırası havaalanının bölge
           ayarlarındadır (güzergâhsız satırlar, RouteID 0; dönüşte dönüş sırası), otelinki otel ayarlarında. */
        SELECT C.[Section], C.[Slot], C.[HotelID], C.[TargetHotelID], C.[RegionID], C.[PlanCode], C.[Adult],
               C.[Child], C.[Infant],
               DENSE_RANK() OVER (PARTITION BY C.[Section]
                                  ORDER BY C.[RegionOrder], NR.[Name], C.[RegionID]) AS [TaskRow],
               DENSE_RANK() OVER (PARTITION BY C.[Section]
                                  ORDER BY C.[SubRegionOrder], C.[HotelOrder], C.[HotelName], C.[HotelID],
                                           C.[TargetHotelID]) AS [Block],
               ROW_NUMBER() OVER (PARTITION BY C.[Section], C.[HotelID], C.[TargetHotelID], C.[RegionID], C.[Slot]
                                  ORDER BY C.[PlanCode]) AS [Line],
               C.[HotelName], ISNULL(NR.[Name], N'') AS [RegionName]
        INTO   #Plan
        FROM  (SELECT P.[Section], (P.[FlightNo] - 1) % @Flights + 1 AS [Slot], P.[HotelID], P.[TargetHotelID],
                      P.[RegionID], ISNULL(T.[PlanCode], '') AS [PlanCode], MIN(P.[HotelName]) AS [HotelName],
                      MIN(ISNULL(R.[RowOrder], 999)) AS [RegionOrder],
                      MIN(ISNULL(U.[RowOrder], 999)) AS [SubRegionOrder],
                      MIN(ISNULL(H.[RowOrder], 9999)) AS [HotelOrder], SUM(P.[Adult]) AS [Adult],
                      SUM(P.[Child]) AS [Child], SUM(P.[Infant]) AS [Infant]
               FROM   #Print AS P
                      LEFT JOIN [operation].[TransferTasks] AS T
                             ON T.[TransferTaskID] = P.[TransferTaskID]
                      LEFT JOIN (SELECT X.[AirportID], X.[RegionID], MIN(X.[Order]) AS [GoOrder],
                                        MIN(X.[ReturnOrder]) AS [BackOrder]
                                 FROM   [operation].[RouteRegions] AS X
                                 WHERE  X.[RouteID] = 0
                                 AND    X.[Active] = 1
                                 GROUP BY X.[AirportID], X.[RegionID]) AS RR
                             ON  RR.[AirportID] = P.[AirportID]
                             AND RR.[RegionID] = P.[RegionID]
                      CROSS APPLY (SELECT IIF(P.[Direction] = 2, RR.[BackOrder], RR.[GoOrder]) AS [RowOrder]) AS R
                      LEFT JOIN (SELECT X.[AirportID], X.[SubRegionID], MIN(X.[Order]) AS [RowOrder]
                                 FROM   [operation].[RouteSubRegions] AS X
                                 WHERE  X.[RouteID] = 0
                                 AND    X.[Active] = 1
                                 GROUP BY X.[AirportID], X.[SubRegionID]) AS U
                             ON  U.[AirportID] = P.[AirportID]
                             AND U.[SubRegionID] = P.[SubRegionID]
                      LEFT JOIN (SELECT X.[AirportID], X.[HotelID], MIN(X.[Order]) AS [RowOrder]
                                 FROM   [operation].[RouteHotels] AS X
                                 WHERE  X.[RouteID] = 0
                                 AND    X.[Active] = 1
                                 GROUP BY X.[AirportID], X.[HotelID]) AS H
                             ON  H.[AirportID] = P.[AirportID]
                             AND H.[HotelID] = P.[HotelID]
               GROUP BY P.[Section], (P.[FlightNo] - 1) % @Flights + 1, P.[HotelID], P.[TargetHotelID], P.[RegionID],
                        ISNULL(T.[PlanCode], '')) AS C
               LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = C.[RegionID]
        OPTION (RECOMPILE);

        /* Toplam blokları: 1 sayfanın operatörleri; günün ve yönün son sayfasında 4 bütün sayfaların operatörleri, 7
           araç tipleri. Genel toplamda kolon, uçuşların sayfalarındaki sırasıdır: 1. kolon her sayfanın 1. uçuşudur.
           Görevi ya da görevinin araç tipi olmayan yolcular araç tiplerinin sonundaki Araçsız satırındadır. */
        SELECT V.[Section], V.[Block], (P.[FlightNo] - 1) % @Flights + 1 AS [Slot], V.[Name], P.[Adult], P.[Child],
               P.[Infant],
               DENSE_RANK() OVER (PARTITION BY V.[Section], V.[Block] ORDER BY V.[Sort], V.[Name], V.[ID]) AS [LineNo]
        INTO   #Totals
        FROM   #Print AS P
               INNER JOIN (SELECT X.[MoveDate], X.[Direction], MAX(X.[Section]) AS [LastSection]
                           FROM   #Print AS X
                           GROUP BY X.[MoveDate], X.[Direction]) AS E
                       ON  E.[MoveDate] = P.[MoveDate]
                       AND E.[Direction] = P.[Direction]
               LEFT JOIN [operation].[TransferTasks] AS T
                      ON T.[TransferTaskID] = P.[TransferTaskID]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = P.[OperatorID]
               LEFT JOIN #Names AS NV ON NV.[Kind] = 'VehicleType' AND NV.[ID] = T.[VehicleTypeID]
               OUTER APPLY (SELECT TOP (1) O.[Names]
                            FROM   [operation].[Vehicles] AS O
                            WHERE  O.[TypeID] = T.[VehicleTypeID]
                            ORDER BY O.[Active] DESC, O.[VehiclesID]) AS J
               CROSS APPLY (VALUES (P.[Section], 1, ISNULL(P.[OperatorID], 0), ISNULL(NO.[Name], N''), 0),
                                   (E.[LastSection], 4, ISNULL(P.[OperatorID], 0), ISNULL(NO.[Name], N''), 0),
                                   (E.[LastSection], 7, ISNULL(T.[VehicleTypeID], 0),
                                    IIF(ISNULL(T.[VehicleTypeID], 0) = 0,
                                        IIF(@Language = 'TR', N'Araçsız', N'No Vehicle'),
                                        COALESCE(NULLIF(J.[Names], N''), NV.[Name], N'')),
                                    IIF(ISNULL(T.[VehicleTypeID], 0) = 0, 1000, ISNULL(NV.[Sort], 999))))
                           AS V ([Section], [Block], [ID], [Name], [Sort])
        OPTION (RECOMPILE);

        -- Sayfa başı: sayfanın günlük sırası, uçuşlar; toplamlar.
        INSERT INTO #Cells ([Section], [TaskRow], [Block], [Line], [Kind], [Slot], [Text])
        SELECT F.[Section], 0, V.[Block], 0, V.[Kind], (F.[FlightNo] - 1) % @Flights + 1, V.[Text]
        FROM  (SELECT P.[Section], P.[FlightNo], MIN(P.[FlightCode]) AS [FlightCode], MIN(P.[Port]) AS [Port],
                      MIN(P.[FlightTime]) AS [FlightTime]
               FROM   #Print AS P
               GROUP BY P.[Section], P.[FlightNo]) AS F
               CROSS APPLY (VALUES (1, 'Flight1', F.[FlightCode]), (2, 'Flight2', F.[Port]),
                                   (3, 'Flight3', F.[FlightTime])) AS V ([Block], [Kind], [Text])
        UNION ALL
        SELECT P.[Section], 0, 1, 0, 'Flight1', 0, CONVERT(nvarchar(12), (MIN(P.[FlightNo]) - 1) / @Flights + 1)
        FROM   #Print AS P
        GROUP BY P.[Section]
        UNION ALL
        SELECT L.[Section], L.[TaskRow], L.[Block], L.[Line], 'Row', L.[Slot],
               CONCAT(N' ', L.[Adult] + L.[Child], N'    ', L.[PlanCode])
        FROM   #Plan AS L
        UNION ALL
        SELECT L.[Section], L.[TaskRow], L.[Block], L.[Line], 'Row', V.[Slot], V.[Text]
        FROM  (SELECT X.[Section], X.[TaskRow], X.[Block], X.[Line], MIN(X.[HotelName]) AS [HotelName],
                      SUM(X.[Adult]) AS [Adult], SUM(X.[Child]) AS [Child], SUM(X.[Infant]) AS [Infant]
               FROM   #Plan AS X
               GROUP BY X.[Section], X.[TaskRow], X.[Block], X.[Line]) AS L
               CROSS APPLY (VALUES (0, L.[HotelName]), (11, CONVERT(nvarchar(12), L.[Adult])),
                                   (12, CONVERT(nvarchar(12), L.[Child])), (13, CONVERT(nvarchar(12), L.[Infant])),
                                   (14, CONVERT(nvarchar(12), L.[Adult] + L.[Child]))) AS V ([Slot], [Text])
        UNION ALL
        SELECT Q.[Section], 1000000, Q.[Block] + IIF(Q.[IsAll] = 1, 0, 1), IIF(Q.[IsAll] = 1, 0, Q.[LineNo]),
               IIF(Q.[IsAll] = 1, 'Total', 'Operator'), V.[Slot], V.[Text]
        FROM  (SELECT X.[Section], X.[Block], GROUPING(X.[LineNo]) AS [IsAll], X.[LineNo], X.[Slot],
                      GROUPING(X.[Slot]) AS [IsRow], MIN(X.[Name]) AS [Name], SUM(X.[Adult]) AS [Adult],
                      SUM(X.[Child]) AS [Child], SUM(X.[Infant]) AS [Infant]
               FROM   #Totals AS X
               GROUP BY GROUPING SETS ((X.[Section], X.[Block]), (X.[Section], X.[Block], X.[Slot]),
                                       (X.[Section], X.[Block], X.[LineNo]),
                                       (X.[Section], X.[Block], X.[LineNo], X.[Slot]))) AS Q
               CROSS APPLY (SELECT Q.[Slot] AS [Slot], CONVERT(nvarchar(400), Q.[Adult] + Q.[Child]) AS [Text]
                            WHERE  Q.[IsRow] = 0
                            UNION ALL
                            SELECT W.[Slot], W.[Text]
                            FROM  (VALUES (0, IIF(Q.[IsAll] = 1, IIF(@Language = 'TR', N'Toplam', N'Total'),
                                                  Q.[Name])),
                                          (11, CONVERT(nvarchar(12), Q.[Adult])),
                                          (12, CONVERT(nvarchar(12), Q.[Child])),
                                          (13, CONVERT(nvarchar(12), Q.[Infant])),
                                          (14, CONVERT(nvarchar(12), Q.[Adult] + Q.[Child]))) AS W ([Slot], [Text])
                            WHERE  Q.[IsRow] = 1) AS V
        OPTION (RECOMPILE);

        -- Uçuş satırlarında sağdaki dört kolon tek boş hücredir (Spans).
        INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
        SELECT K.[Section], K.[TaskRow], K.[Block], K.[Line], K.[Kind],
               CONCAT(N'[', STRING_AGG(CONVERT(nvarchar(max), CONCAT(N'"', STRING_ESCAPE(C.[Text], 'json'),
                                                                     N'"')), N',')
                                WITHIN GROUP (ORDER BY N.[Slot]), N']')
        FROM  (SELECT DISTINCT X.[Section], X.[TaskRow], X.[Block], X.[Line], X.[Kind] FROM #Cells AS X) AS K
               INNER JOIN (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9), (10), (11), (12), (13), (14))
                          AS N ([Slot])
                       ON N.[Slot] <= IIF(K.[TaskRow] = 0, 11, 14)
               LEFT JOIN #Cells AS C
                      ON  C.[Section] = K.[Section]
                      AND C.[TaskRow] = K.[TaskRow]
                      AND C.[Block] = K.[Block]
                      AND C.[Line] = K.[Line]
                      AND C.[Slot] = N.[Slot]
        GROUP BY K.[Section], K.[TaskRow], K.[Block], K.[Line], K.[Kind]
        UNION ALL
        SELECT L.[Section], L.[TaskRow], 0, 0, 'Group', JSON_ARRAY(MIN(L.[RegionName]))
        FROM   #Plan AS L
        GROUP BY L.[Section], L.[TaskRow]
        UNION ALL
        SELECT DISTINCT P.[Section], 0, 4, 0, 'Sums', JSON_ARRAY(N'', N'A', N'C', N'I', N'T')
        FROM   #Print AS P
        UNION ALL
        SELECT DISTINCT X.[Section], 1000000, X.[Block] - 1, 0, IIF(X.[Block] = 7, 'Space', 'Gap'), JSON_ARRAY(N'')
        FROM   #Totals AS X
        OPTION (RECOMPILE);
    END;
END
GO

/* Basılan raporun satırları; ekranlar yukarıdan aşağı yazar. [GetTransferReportCenterList] çağırır: #Names, #Selected,
   #Moves ve (araç görevi raporlarında) #Tasks hazırdır, yetki sorulmuştur. [Cells] hücrelerin JSON dizisidir;
   tarihler yyyy-mm-dd'dir. [Kind]:
     Layout  yerleşim nesnesi; ilk satırdır
     Page    yeni sayfa; hücreler sayfa başındaki satırlardır ve sonraki Page'e kadar her sayfada yinelenir
     Break   yeni sayfa, başlık aynı
     ötekiler yerleşimin Styles ve Spans'ındaki satır türleridir
   Çıktıda toplam kişi (T, Top) yetişkin ve çocuktur; bebek kendi kolonundadır. */
CREATE OR ALTER PROCEDURE [operation].[GetTransferPrintRows]
(
    @ReportID int,
    @Language varchar(3),
    @DateFrom date,
    @DateTo   date,
    @Skip     bigint,
    @Size     int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Title   nvarchar(100);
    DECLARE @Layout  nvarchar(max);
    DECLARE @Culture varchar(5) = IIF(@Language = 'TR', 'tr-TR', 'en-US');
    DECLARE @Logo    varchar(3) = 'STC';

    SELECT @Title = IIF(@Language = 'TR', P.[TitleTR], P.[TitleEN]), @Layout = P.[Layout]
    FROM   [operation].[TransferReportPrints]() AS P
    WHERE  P.[ReportID] = @ReportID;

    -- Tek operatör seçiliyse onun logosu; logosu yoksa acentenin.
    SELECT @Logo = V.[Logo]
    FROM  (VALUES (1065, 'ADO'), (1085, 'HPL'), (1102, 'NVT'), (1105, 'PCT'), (1106, 'PRE'), (1107, 'SAT'),
                  (1119, 'TT'), (1127, 'VTO'), (1139, 'AUR'), (1141, 'NUR'), (1145, 'RYL'), (1150, 'MXT'),
                  (1164, 'OGE'), (1165, 'AUR')) AS V ([OperatorID], [Logo])
           INNER JOIN #Selected AS X
                   ON  X.[Code] = 'Operators'
                   AND X.[ID] = V.[OperatorID]
    WHERE (SELECT COUNT(*) FROM #Selected AS S WHERE S.[Code] = 'Operators') = 1;

    -- Bölüm (Page), bölümdeki sıra (görev, uçuş, bölge), bloğu ve bloğun satırı.
    CREATE TABLE #Lines
    (
        [Section] int           NOT NULL,
        [TaskRow] int           NOT NULL,
        [Block]   int           NOT NULL,
        [Line]    int           NOT NULL,
        [Kind]    varchar(10)   NOT NULL,
        [Cells]   nvarchar(max) NOT NULL,
        PRIMARY KEY ([Section], [TaskRow], [Block], [Line])
    );

    IF @ReportID IN (30001, 30002, 30004)
        EXECUTE [operation].[FillTransferTaskPrint] @ReportID, @Title, @Culture, @DateFrom, @DateTo;
    ELSE
        EXECUTE [operation].[FillTransferGuestPrint] @ReportID, @Title, @Culture;

    -- Boş raporun çıktısı yoktur.
    INSERT INTO #Lines ([Section], [TaskRow], [Block], [Line], [Kind], [Cells])
    SELECT 0, 0, 0, 0, 'Layout', JSON_MODIFY(@Layout, '$.Logo', @Logo)
    WHERE  EXISTS (SELECT 1 FROM #Lines);

    SELECT L.[Kind], L.[Cells], COUNT(*) OVER () AS [TotalCount]
    FROM   #Lines AS L
    ORDER BY L.[Section], L.[TaskRow], L.[Block], L.[Line]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;
END
GO

/* Listeler ve kontroller. [GetTransferReportCenterList] çağırır: #Names, #Selected, #Moves ve #Tasks hazırdır, yetki
   sorulmuştur. */
CREATE OR ALTER PROCEDURE [operation].[GetTransferListRows]
(
    @ReportID int,
    @Language varchar(3),
    @DateFrom date,
    @DateTo   date,
    @Skip     bigint,
    @Size     int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @ReportID IN (30001, 30004)
    BEGIN
        /* Görevler ve Araç Sipariş: her görev bir satır. Siparişe, tipinin görev başına çalışan (14348) aracı olan
           görevler girer; sıra taşıyıcıya göredir. */
        WITH Paxes AS
        (
            SELECT M.[TransferTaskID], SUM(M.[Adult]) AS [Adult], SUM(M.[Child]) AS [Child],
                   SUM(M.[Infant]) AS [Infant]
            FROM   #Moves AS M
            GROUP BY M.[TransferTaskID]
        ),
        Codes AS
        (
            SELECT C.[TransferTaskID], STRING_AGG(C.[FlightCode], ', ') WITHIN GROUP (ORDER BY C.[FlightCode])
                       AS [FlightCodes]
            FROM  (SELECT DISTINCT M.[TransferTaskID], M.[FlightCode] FROM #Moves AS M
                   WHERE  M.[FlightCode] <> '') AS C
            GROUP BY C.[TransferTaskID]
        )
        SELECT CONVERT(varchar(10), T.[TaskDate], 23) AS [MoveDate], NY.[Name] AS [DirectionName], T.[TaskNo],
               T.[PlanCode], S1.[Text] AS [StartTime], S2.[Text] AS [EndTime],
               ISNULL(A.[GeographicCode], N'') AS [AirportCode], ISNULL(NK.[Name], N'') AS [TerminalName],
               ISNULL(NR.[Name], N'') AS [RegionName], ISNULL(NL.[Name], N'') AS [ClassName],
               ISNULL(NV.[Name], N'') AS [VehicleTypeName], ISNULL(V.[Code], '') AS [VehicleCode], T.[Plate],
               ISNULL(NC.[Name], N'') AS [CarrierName], ISNULL(PD.[Name], N'') AS [DriverName],
               ISNULL(PT.[Name], N'') AS [TransferistName], T.[MeetingPoint],
               ISNULL(Q.[FlightCodes], '') AS [FlightCodes], ISNULL(X.[Adult], 0) AS [Adult],
               ISNULL(X.[Child], 0) AS [Child], ISNULL(X.[Infant], 0) AS [Infant],
               ISNULL(X.[Adult] + X.[Child], 0) AS [TotalPax], ISNULL(O.[Order], 0) AS [Seats],
               T.[Kilometer], T.[TransferNotes], COUNT(*) OVER () AS [TotalCount]
        FROM   #Tasks AS K
               INNER JOIN [operation].[TransferTasks] AS T
                       ON T.[TransferTaskID] = K.[TransferTaskID]
               OUTER APPLY [operation].[TaskTimeText](T.[StartAt], T.[TaskDate]) AS S1
               OUTER APPLY [operation].[TaskTimeText](T.[EndAt], T.[TaskDate]) AS S2
               LEFT JOIN Paxes AS X
                      ON X.[TransferTaskID] = T.[TransferTaskID]
               LEFT JOIN Codes AS Q
                      ON Q.[TransferTaskID] = T.[TransferTaskID]
               LEFT JOIN [system].[Geographics] AS A
                      ON A.[GeographicID] = T.[AirportID]
               LEFT JOIN [operation].[Operations] AS O
                      ON O.[OperationID] = T.[VehicleTypeID]
               LEFT JOIN [operation].[Vehicles] AS V
                      ON V.[VehiclesID] = T.[VehicleID]
               LEFT JOIN [operation].[Persons] AS PD
                      ON PD.[PersonID] = T.[DriverID]
               LEFT JOIN [operation].[Persons] AS PT
                      ON PT.[PersonID] = T.[TransferistID]
               LEFT JOIN #Names AS NY ON NY.[Kind] = 'Direction' AND NY.[ID] = T.[TypeID] - 15800
               LEFT JOIN #Names AS NK ON NK.[Kind] = 'Terminal' AND NK.[ID] = T.[TerminalID]
               LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = T.[RegionID]
               LEFT JOIN #Names AS NL ON NL.[Kind] = 'Class' AND NL.[ID] = T.[ClassID]
               LEFT JOIN #Names AS NV ON NV.[Kind] = 'VehicleType' AND NV.[ID] = T.[VehicleTypeID]
               LEFT JOIN #Names AS NC ON NC.[Kind] = 'Carrier' AND NC.[ID] = T.[CarrierID]
        WHERE  @ReportID = 30001
        OR     EXISTS (SELECT 1 FROM [operation].[Vehicles] AS J
                       WHERE  J.[TypeID] = T.[VehicleTypeID] AND J.[OperationID] = 14348 AND J.[Active] = 1)
        ORDER BY IIF(@ReportID = 30004, ISNULL(NC.[Name], N''), N''), T.[TaskDate],
                 ISNULL(T.[StartAt], T.[TaskDate]), T.[TypeID], T.[TaskNo], T.[TransferTaskID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @ReportID IN (30005, 30010, 30011, 30019)
    BEGIN
        -- İsim listeleri: her yolcu bir satır. Uçağa, otele, göreve (30019) göre ya da yalnızca görevsizler (30011).
        SELECT CONVERT(varchar(10), M.[MoveDate], 23) AS [MoveDate], NY.[Name] AS [DirectionName], M.[FlightCode],
               M.[Port], M.[FlightTime], ISNULL(NO.[Name], N'') AS [OperatorName], M.[Voucher],
               M.[GuestName] AS [GuestNames], ISNULL(GN.[GeographicCode], N'') AS [NationalityCode],
               ISNULL(NG.[Name], N'') AS [GenderName], ISNULL(NR.[Name], N'') AS [RegionName],
               ISNULL(NS.[Name], N'') AS [SubRegionName], ISNULL(NH.[Name], N'') AS [HotelName],
               ISNULL(NL.[Name], N'') AS [ClassName], M.[Adult], M.[Child], M.[Infant],
               ISNULL(CONVERT(varchar(10), M.[PickupDate], 23), '') AS [PickupDate],
               ISNULL(CONVERT(varchar(5), M.[PlanTime]), '') AS [PickupTime], T.[TaskNo],
               ISNULL(T.[PlanCode], '') AS [PlanCode], ISNULL(V.[Code], '') AS [VehicleCode],
               ISNULL(PT.[Name], N'') AS [TransferistName], M.[Notes], COUNT(*) OVER () AS [TotalCount]
        FROM   #Moves AS M
               LEFT JOIN [operation].[TransferTasks] AS T
                      ON T.[TransferTaskID] = M.[TransferTaskID]
               LEFT JOIN [operation].[Vehicles] AS V
                      ON V.[VehiclesID] = T.[VehicleID]
               LEFT JOIN [operation].[Persons] AS PT
                      ON PT.[PersonID] = T.[TransferistID]
               LEFT JOIN [system].[Geographics] AS GN
                      ON GN.[GeographicID] = M.[NationalityID]
               LEFT JOIN #Names AS NG ON NG.[Kind] = 'Gender' AND NG.[ID] = M.[Male] + M.[Female] * 2
               LEFT JOIN #Names AS NY ON NY.[Kind] = 'Direction' AND NY.[ID] = M.[Direction]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = M.[OperatorID]
               LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = M.[RegionID]
               LEFT JOIN #Names AS NS ON NS.[Kind] = 'SubRegion' AND NS.[ID] = M.[SubRegionID]
               LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = M.[HotelID]
               LEFT JOIN #Names AS NL ON NL.[Kind] = 'Class' AND NL.[ID] = M.[ClassID]
        WHERE  @ReportID IN (30005, 30010)
        OR    (@ReportID = 30011 AND M.[TransferTaskID] IS NULL)
        OR    (@ReportID = 30019 AND M.[TransferTaskID] IS NOT NULL)
        ORDER BY IIF(@ReportID = 30010, CONCAT(NR.[Name], N'|', NS.[Name], N'|', NH.[Name]), N''), M.[MoveDate],
                 M.[Direction], IIF(@ReportID = 30019, T.[TaskNo], NULL),
                 IIF(@ReportID = 30019, M.[TransferTaskID], NULL), IIF(@ReportID = 30010, M.[PickupDate], NULL),
                 IIF(@ReportID = 30010, M.[PlanTime], NULL), M.[FlightAt], M.[FlightKey], NH.[Name],
                 NO.[Name], M.[Voucher], M.[BookingID], M.[BookingGuestID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @ReportID IN (30008, 30009, 30014)
    BEGIN
        -- Uçak Özet, Otel Özet ve Günlük Uçak - Operatör: raporun kullanmadığı boyut 0'dır.
        WITH Lines AS
        (
            SELECT M.[MoveDate], M.[Direction], X.[FlightKey], X.[HotelID], X.[OperatorID],
                   MAX(M.[FlightCode]) AS [FlightCode], MAX(M.[PortFrom]) AS [PortFrom], MAX(M.[PortTo]) AS [PortTo],
                   MAX(M.[Port]) AS [Port], MAX(M.[TakeOff]) AS [TakeOff], MAX(M.[Landing]) AS [Landing],
                   MAX(M.[FlightTime]) AS [FlightTime], MIN(M.[FlightAt]) AS [FlightAt], MAX(M.[AirlineID])
                       AS [AirlineID], ISNULL(MAX(IIF(M.[TransferTaskID] IS NULL, NULL, M.[TerminalID])),
                                              MAX(M.[TerminalID])) AS [TerminalID], MAX(M.[RegionID]) AS [RegionID],
                   MAX(M.[SubRegionID]) AS [SubRegionID], SUM(M.[Adult]) AS [Adult], SUM(M.[Child]) AS [Child],
                   SUM(M.[Infant]) AS [Infant], SUM(M.[Adult] + M.[Child]) AS [TotalPax],
                   SUM(IIF(M.[TransferTaskID] IS NULL, 0, M.[Adult] + M.[Child])) AS [Planned],
                   COUNT(DISTINCT M.[BookingID]) AS [Bookings], COUNT(DISTINCT M.[HotelID]) AS [Hotels],
                   COUNT(DISTINCT M.[TransferTaskID]) AS [Tasks],
                   COUNT(DISTINCT NULLIF(M.[FlightKey], '')) AS [Flights]
            FROM   #Moves AS M
                   CROSS APPLY (SELECT IIF(@ReportID = 30009, '', M.[FlightKey]) AS [FlightKey],
                                       IIF(@ReportID = 30009, ISNULL(M.[HotelID], 0), 0) AS [HotelID],
                                       IIF(@ReportID = 30014, ISNULL(M.[OperatorID], 0), 0) AS [OperatorID]) AS X
            -- Ara transferin uçağı yoktur.
            WHERE  @ReportID = 30009
            OR     M.[Direction] < 3
            GROUP BY M.[MoveDate], M.[Direction], X.[FlightKey], X.[HotelID], X.[OperatorID]
        )
        SELECT CONVERT(varchar(10), L.[MoveDate], 23) AS [MoveDate], NY.[Name] AS [DirectionName], L.[FlightCode],
               ISNULL(NA.[Name], N'') AS [AirlineName], L.[PortFrom], L.[PortTo], L.[Port], L.[TakeOff], L.[Landing],
               L.[FlightTime], ISNULL(NK.[Name], N'') AS [TerminalName], ISNULL(NO.[Name], N'') AS [OperatorName],
               ISNULL(NR.[Name], N'') AS [RegionName], ISNULL(NS.[Name], N'') AS [SubRegionName],
               ISNULL(NH.[Name], N'') AS [HotelName], L.[Flights], L.[Bookings], L.[Hotels], L.[Adult], L.[Child],
               L.[Infant], L.[TotalPax], L.[Planned], L.[TotalPax] - L.[Planned] AS [Unplanned], L.[Tasks],
               COUNT(*) OVER () AS [TotalCount]
        FROM   Lines AS L
               LEFT JOIN #Names AS NY ON NY.[Kind] = 'Direction' AND NY.[ID] = L.[Direction]
               LEFT JOIN #Names AS NA ON NA.[Kind] = 'Airline' AND NA.[ID] = L.[AirlineID]
               LEFT JOIN #Names AS NK ON NK.[Kind] = 'Terminal' AND NK.[ID] = L.[TerminalID]
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = L.[OperatorID]
               LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = L.[RegionID]
               LEFT JOIN #Names AS NS ON NS.[Kind] = 'SubRegion' AND NS.[ID] = L.[SubRegionID]
               LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = L.[HotelID]
        ORDER BY L.[MoveDate], L.[Direction], IIF(@ReportID = 30009, NULL, L.[FlightAt]), L.[FlightKey],
                 IIF(@ReportID = 30009, CONCAT(NR.[Name], N'|', NS.[Name], N'|', NH.[Name]), N''), NO.[Name],
                 L.[HotelID], L.[OperatorID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @ReportID = 30023
    BEGIN
        /* Çakışan Uçaklar: aynı gün ve yönde aynı kodla girilmiş, limanı ya da saati farklı uçuşlar. [Voucher] o
           biçimde girilmiş ilk rezervasyonlardır. */
        WITH Flights AS
        (
            SELECT M.[MoveDate], M.[Direction], M.[FlightCode], M.[FlightKey], M.[PortFrom], M.[PortTo],
                   M.[TakeOff], M.[Landing], COUNT(DISTINCT M.[BookingID]) AS [Bookings],
                   SUM(M.[Adult] + M.[Child]) AS [TotalPax],
                   COUNT(*) OVER (PARTITION BY M.[MoveDate], M.[Direction], M.[FlightCode]) AS [Forms]
            FROM   #Moves AS M
            WHERE  M.[Direction] < 3
            AND    M.[FlightCode] <> ''
            GROUP BY M.[MoveDate], M.[Direction], M.[FlightCode], M.[FlightKey], M.[PortFrom], M.[PortTo],
                     M.[TakeOff], M.[Landing]
        )
        SELECT CONVERT(varchar(10), F.[MoveDate], 23) AS [MoveDate], NY.[Name] AS [DirectionName], F.[FlightCode],
               F.[PortFrom], F.[PortTo], F.[TakeOff], F.[Landing], F.[Bookings], F.[TotalPax],
               ISNULL(X.[Voucher], '') AS [Voucher], COUNT(*) OVER () AS [TotalCount]
        FROM   Flights AS F
               LEFT JOIN #Names AS NY ON NY.[Kind] = 'Direction' AND NY.[ID] = F.[Direction]
               OUTER APPLY (SELECT STRING_AGG(B.[Voucher], ', ') WITHIN GROUP (ORDER BY B.[Voucher]) AS [Voucher]
                            FROM  (SELECT DISTINCT TOP (5) M.[Voucher]
                                   FROM   #Moves AS M
                                   WHERE  M.[MoveDate] = F.[MoveDate]
                                   AND    M.[Direction] = F.[Direction]
                                   AND    M.[FlightKey] = F.[FlightKey]
                                   ORDER BY M.[Voucher]) AS B) AS X
        WHERE  F.[Forms] > 1
        ORDER BY F.[MoveDate], F.[Direction], F.[FlightCode], F.[TotalPax] DESC, F.[FlightKey]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @ReportID = 30024
    BEGIN
        /* Çakışan Oteller: aynı rezervasyonda aynı yolcunun iki konaklaması üst üste biniyor. Bir otelden ayrıldığı gün
           ötekine giren yolcu çakışma değildir. Konaklamalardan birinin giriş ya da çıkışı aralıkta olmalıdır. Her
           konaklama bir satırdır; süzgeçler çakışmanın herhangi bir satırına uyarsa bütün satırları gelir. */
        WITH Near AS
        (
            SELECT R.[BookingRoomID], R.[BookingID], R.[ArrivalDate], R.[DepartureDate]
            FROM   [booking].[BookingRooms] AS R
            WHERE  R.[Active] = 1
            AND    R.[Status] = 1
            AND   (R.[ArrivalDate] BETWEEN @DateFrom AND @DateTo OR R.[DepartureDate] BETWEEN @DateFrom AND @DateTo)
        )
        SELECT DISTINCT N.[BookingID], G.[BookingGuestID], V.[BookingRoomID]
        INTO   #Conflicts
        FROM   Near AS N
               INNER JOIN [booking].[Bookings] AS B
                       ON  B.[BookingID] = N.[BookingID]
                       AND B.[Active] = 1
                       AND B.[Status] = 1
                       AND B.[ServiceID] <> 100541
               INNER JOIN [booking].[BookingRooms] AS O
                       ON  O.[BookingID] = N.[BookingID]
                       AND O.[BookingRoomID] <> N.[BookingRoomID]
                       AND O.[Active] = 1
                       AND O.[Status] = 1
                       AND O.[ArrivalDate] < N.[DepartureDate]
                       AND N.[ArrivalDate] < O.[DepartureDate]
               INNER JOIN [booking].[BookingRoomGuests] AS G
                       ON G.[BookingRoomID] = N.[BookingRoomID]
               INNER JOIN [booking].[BookingRoomGuests] AS H
                       ON  H.[BookingRoomID] = O.[BookingRoomID]
                       AND H.[BookingGuestID] = G.[BookingGuestID]
               CROSS APPLY (VALUES (N.[BookingRoomID]), (O.[BookingRoomID])) AS V ([BookingRoomID])
        OPTION (RECOMPILE);

        SELECT R.[BookingID], R.[BookingRoomID], R.[HotelID], R.[ArrivalDate], R.[DepartureDate], S.[GuestNames],
               S.[Adult], S.[Child], S.[Infant], ISNULL(B.[OperatorID], -B.[CompanyID]) AS [OperatorID], B.[Voucher],
               G.[GeographicID] AS [SubRegionID], G.[UpperID] AS [RegionID]
        INTO   #Stays
        FROM  (SELECT C.[BookingRoomID],
                      STRING_AGG(CONVERT(nvarchar(max), LTRIM(CONCAT(P.[LastName], N' ', P.[FirstName]))), N', ')
                          WITHIN GROUP (ORDER BY P.[GuestNo], P.[BookingGuestID]) AS [GuestNames],
                      SUM(IIF(P.[GuestType] = 1, 1, 0)) AS [Adult], SUM(IIF(P.[GuestType] = 2, 1, 0)) AS [Child],
                      SUM(IIF(P.[GuestType] = 3, 1, 0)) AS [Infant]
               FROM   #Conflicts AS C
                      INNER JOIN [booking].[BookingGuests] AS P
                              ON  P.[BookingGuestID] = C.[BookingGuestID]
                              AND P.[Active] = 1
               GROUP BY C.[BookingRoomID]) AS S
               INNER JOIN [booking].[BookingRooms] AS R
                       ON R.[BookingRoomID] = S.[BookingRoomID]
               INNER JOIN [booking].[Bookings] AS B
                       ON B.[BookingID] = R.[BookingID]
               INNER JOIN [common].[Hotels] AS H
                       ON H.[HotelID] = R.[HotelID]
               LEFT JOIN [system].[Geographics] AS G
                      ON G.[GeographicID] = H.[SubRegionID];

        INSERT INTO #Names ([Kind], [ID], [Code], [Name], [Sort], [IsChoice])
        SELECT 'Hotel', H.[HotelID], N'', LEFT(COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                                                        H.[HotelCode], N''), 400), 0, 0
        FROM   [common].[Hotels] AS H
               OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS N
        WHERE  H.[HotelID] IN (SELECT S.[HotelID] FROM #Stays AS S);

        SELECT S.[Voucher], ISNULL(NO.[Name], N'') AS [OperatorName], S.[GuestNames], S.[Adult], S.[Child],
               S.[Infant], ISNULL(NH.[Name], N'') AS [HotelName], ISNULL(NS.[Name], N'') AS [SubRegionName],
               CONVERT(varchar(10), S.[ArrivalDate], 23) AS [ArrivalDate],
               CONVERT(varchar(10), S.[DepartureDate], 23) AS [DepartureDate],
               ISNULL(F.[ArrivalFlight], '') AS [ArrivalFlight], ISNULL(F.[DepartureFlight], '') AS [DepartureFlight],
               COUNT(*) OVER () AS [TotalCount]
        FROM   #Stays AS S
               -- Yalnızca satırdaki yolcuların uçuşları: gelişte iniş, dönüşte kalkış saatiyle.
               OUTER APPLY (SELECT STRING_AGG(IIF(X.[Direction] = 1, X.[Flight], NULL), ', ') AS [ArrivalFlight],
                                   STRING_AGG(IIF(X.[Direction] = 2, X.[Flight], NULL), ', ') AS [DepartureFlight]
                            FROM  (SELECT DISTINCT F.[Direction], CONCAT(F.[FlightCode], ' ',
                                          CONVERT(varchar(5), IIF(F.[Direction] = 1, F.[Landing], F.[TakeOff])))
                                              AS [Flight]
                                   FROM   #Conflicts AS C
                                          INNER JOIN [booking].[BookingFlightGuests] AS P
                                                  ON  P.[BookingGuestID] = C.[BookingGuestID]
                                                  AND P.[Status] = 1
                                          INNER JOIN [booking].[BookingFlights] AS F
                                                  ON  F.[BookingFlightID] = P.[BookingFlightID]
                                                  AND F.[Active] = 1
                                                  AND F.[Status] = 1
                                   WHERE  C.[BookingRoomID] = S.[BookingRoomID]) AS X) AS F
               LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = S.[OperatorID]
               LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = S.[HotelID]
               LEFT JOIN #Names AS NS ON NS.[Kind] = 'SubRegion' AND NS.[ID] = S.[SubRegionID]
        WHERE (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Operators')
               OR S.[OperatorID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Operators'))
        AND    S.[BookingID] IN
              (SELECT Z.[BookingID]
               FROM   #Stays AS Z
               WHERE (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Regions')
                      OR Z.[RegionID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Regions'))
               AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'SubRegions')
                      OR Z.[SubRegionID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'SubRegions'))
               AND   (NOT EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Hotels')
                      OR Z.[HotelID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Hotels')))
        ORDER BY S.[Voucher], S.[BookingID], S.[ArrivalDate], S.[DepartureDate], S.[BookingRoomID]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    /* Rezervasyon satırları: aynı rezervasyonun aynı uçuş, otel, sınıf, görev ve saatteki yolcuları tek satırdır.
         30002 Görev İsim Listesi: görevi olanlar, göreve göre     30025 Görevsizler: görevi olmayanlar
         30003 Günlük Transfer Planı: rezervasyona bölünmez        30026 Özel Misafirler: Private ve VIP
         30006 Dönüş Yolcu Bilgilendirme: otel panosu içindir, yalnızca ilk yolcunun maskeli adı yazılır
         30018 Pas Transferler: alınan (rezervasyonu firma göndermiş) ve verilen (araç tipi Pas, 23256) */
    WITH Lines AS
    (
        SELECT M.[MoveDate], M.[Direction], M.[FlightKey], MAX(M.[FlightCode]) AS [FlightCode],
               MAX(M.[PortFrom]) AS [PortFrom], MAX(M.[PortTo]) AS [PortTo], MAX(M.[Port]) AS [Port],
               MAX(M.[TakeOff]) AS [TakeOff], MAX(M.[Landing]) AS [Landing], MAX(M.[FlightTime]) AS [FlightTime],
               MIN(M.[FlightAt]) AS [FlightAt], M.[HotelID], M.[TargetHotelID], MAX(M.[RegionID]) AS [RegionID],
               MAX(M.[SubRegionID]) AS [SubRegionID], M.[ClassID], M.[TransferTaskID], M.[PlanTime], M.[PickupDate],
               MAX(M.[TerminalID]) AS [TerminalID], IIF(@ReportID = 30003, 0, M.[BookingID]) AS [BookingID],
               MAX(IIF(@ReportID = 30003, NULL, M.[OperatorID])) AS [OperatorID],
               MAX(IIF(@ReportID = 30003, '', M.[Voucher])) AS [Voucher], J.[Pas],
               IIF(@ReportID = 30003, N'', STRING_AGG(CONVERT(nvarchar(max), M.[GuestName]), N', ')
                                               WITHIN GROUP (ORDER BY M.[BookingGuestID])) AS [GuestNames],
               MIN(M.[BookingGuestID]) AS [FirstGuestID],
               -- Yolcuların farklı notları yan yana yazılır.
               IIF(@ReportID = 30003, N'',
                   ISNULL(STRING_AGG(IIF(M.[NoteNo] = 1, CONVERT(nvarchar(max), NULLIF(M.[Notes], N'')), NULL), N' / ')
                              WITHIN GROUP (ORDER BY M.[BookingGuestID]), N'')) AS [Notes],
               SUM(M.[Adult]) AS [Adult], SUM(M.[Child]) AS [Child], SUM(M.[Infant]) AS [Infant]
        FROM  (SELECT X.*, ROW_NUMBER() OVER (PARTITION BY X.[MoveDate], X.[Direction], X.[FlightKey], X.[BookingID],
                                                           X.[HotelID], X.[TargetHotelID], X.[ClassID],
                                                           X.[TransferTaskID], X.[PlanTime], X.[PickupDate], X.[Notes]
                                              ORDER BY X.[BookingGuestID]) AS [NoteNo]
               FROM   #Moves AS X) AS M
               LEFT JOIN [operation].[TransferTasks] AS K
                      ON K.[TransferTaskID] = M.[TransferTaskID]
               LEFT JOIN [operation].[Operations] AS O
                      ON O.[OperationID] = K.[VehicleTypeID]
               CROSS APPLY (SELECT 0 AS [Pas] WHERE @ReportID <> 30018
                            UNION ALL
                            SELECT 1 WHERE @ReportID = 30018 AND M.[OperatorID] < 0
                            UNION ALL
                            SELECT 2 WHERE @ReportID = 30018 AND O.[OptionsID] = 23256) AS J
        WHERE (@ReportID <> 30002 OR M.[TransferTaskID] IS NOT NULL)
        AND   (@ReportID <> 30025 OR M.[TransferTaskID] IS NULL)
        AND   (@ReportID <> 30026 OR M.[ClassID] IN (15824, 15825))
        GROUP BY M.[MoveDate], M.[Direction], M.[FlightKey], M.[HotelID], M.[TargetHotelID], M.[ClassID],
                 M.[TransferTaskID], M.[PlanTime], M.[PickupDate], IIF(@ReportID = 30003, 0, M.[BookingID]), J.[Pas]
    )
    SELECT CONVERT(varchar(10), L.[MoveDate], 23) AS [MoveDate], NY.[Name] AS [DirectionName], L.[FlightCode],
           L.[PortFrom], L.[PortTo], L.[Port], L.[TakeOff], L.[Landing], L.[FlightTime],
           ISNULL(NK.[Name], N'') AS [TerminalName], ISNULL(NO.[Name], N'') AS [OperatorName], L.[Voucher],
           IIF(@ReportID = 30006, N'', L.[GuestNames]) AS [GuestNames], ISNULL(W.[MaskedName], N'') AS [MaskedName],
           ISNULL(NR.[Name], N'') AS [RegionName], ISNULL(NS.[Name], N'') AS [SubRegionName],
           ISNULL(NH.[Name], N'') AS [HotelName], ISNULL(NT.[Name], N'') AS [TargetName],
           ISNULL(NL.[Name], N'') AS [ClassName], ISNULL(CONVERT(varchar(10), L.[PickupDate], 23), '')
               AS [PickupDate], ISNULL(CONVERT(varchar(5), L.[PlanTime]), '') AS [PickupTime], T.[TaskNo],
           ISNULL(T.[PlanCode], '') AS [PlanCode], ISNULL(S1.[Text], '') AS [StartTime],
           ISNULL(NV.[Name], N'') AS [VehicleTypeName], ISNULL(V.[Code], '') AS [VehicleCode],
           ISNULL(T.[Plate], '') AS [Plate], ISNULL(NC.[Name], N'') AS [CarrierName],
           ISNULL(PD.[Name], N'') AS [DriverName], ISNULL(PT.[Name], N'') AS [TransferistName],
           ISNULL(T.[MeetingPoint], N'') AS [MeetingPoint], ISNULL(NP.[Name], N'') AS [PasName], L.[Notes],
           ISNULL(T.[TransferNotes], N'') AS [TransferNotes],
           L.[Adult], L.[Child], L.[Infant], L.[Adult] + L.[Child] AS [TotalPax],
           COUNT(*) OVER () AS [TotalCount]
    FROM   Lines AS L
           LEFT JOIN [operation].[TransferTasks] AS T
                  ON T.[TransferTaskID] = L.[TransferTaskID]
           OUTER APPLY [operation].[TaskTimeText](T.[StartAt], T.[TaskDate]) AS S1
           LEFT JOIN [operation].[Vehicles] AS V
                  ON V.[VehiclesID] = T.[VehicleID]
           LEFT JOIN [operation].[Persons] AS PD
                  ON PD.[PersonID] = T.[DriverID]
           LEFT JOIN [operation].[Persons] AS PT
                  ON PT.[PersonID] = T.[TransferistID]
           -- Her sözcüğün ilk iki harfi kalır.
           OUTER APPLY (SELECT STRING_AGG(CONCAT(LEFT(X.[value], 2), REPLICATE(N'*', LEN(X.[value]) - 2)), N' ')
                                   WITHIN GROUP (ORDER BY X.[ordinal]) AS [MaskedName]
                        FROM   #Moves AS M
                               CROSS APPLY STRING_SPLIT(M.[GuestName], N' ', 1) AS X
                        WHERE  @ReportID = 30006
                        AND    M.[BookingGuestID] = L.[FirstGuestID]
                        AND    M.[MoveDate] = L.[MoveDate]
                        AND    M.[FlightKey] = L.[FlightKey]
                        AND    X.[value] <> N'') AS W
           LEFT JOIN #Names AS NY ON NY.[Kind] = 'Direction' AND NY.[ID] = L.[Direction]
           LEFT JOIN #Names AS NK ON NK.[Kind] = 'Terminal' AND NK.[ID] = L.[TerminalID]
           LEFT JOIN #Names AS NO ON NO.[Kind] = 'Operator' AND NO.[ID] = L.[OperatorID]
           LEFT JOIN #Names AS NR ON NR.[Kind] = 'Region' AND NR.[ID] = L.[RegionID]
           LEFT JOIN #Names AS NS ON NS.[Kind] = 'SubRegion' AND NS.[ID] = L.[SubRegionID]
           LEFT JOIN #Names AS NH ON NH.[Kind] = 'Hotel' AND NH.[ID] = L.[HotelID]
           LEFT JOIN #Names AS NT ON NT.[Kind] = 'Hotel' AND NT.[ID] = L.[TargetHotelID]
           LEFT JOIN #Names AS NL ON NL.[Kind] = 'Class' AND NL.[ID] = L.[ClassID]
           LEFT JOIN #Names AS NV ON NV.[Kind] = 'VehicleType' AND NV.[ID] = T.[VehicleTypeID]
           LEFT JOIN #Names AS NC ON NC.[Kind] = 'Carrier' AND NC.[ID] = T.[CarrierID]
           LEFT JOIN #Names AS NP ON NP.[Kind] = 'Pas' AND NP.[ID] = L.[Pas]
    ORDER BY L.[Pas], IIF(@ReportID = 30006, NH.[Name], N''), L.[MoveDate], L.[Direction],
             IIF(@ReportID = 30002, ISNULL(T.[StartAt], T.[TaskDate]), NULL),
             IIF(@ReportID = 30002, T.[TaskNo], NULL), IIF(@ReportID = 30002, L.[TransferTaskID], NULL),
             -- Gece yarısını geçen turda önce bir önceki günün saatleri gelir.
             IIF(@ReportID = 30002, L.[PickupDate], NULL),
             IIF(@ReportID = 30002 AND L.[Direction] <> 2 AND L.[PlanTime] < CONVERT(time(0), T.[StartAt]), 1, 0),
             IIF(@ReportID = 30002, L.[PlanTime], NULL),
             IIF(@ReportID = 30003, CONCAT(NR.[Name], N'|', NS.[Name], N'|', NH.[Name]), N''), L.[FlightAt],
             L.[FlightKey], NH.[Name], L.[Voucher], L.[FirstGuestID]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
    -- Birleşen uzun metinler için sunucu gereğinden çok bellek ayırır, aynı anda açılan raporlar birbirini bekler.
    OPTION (RECOMPILE, MAX_GRANT_PERCENT = 5);
END
GO

/* Toplamlar ve istatistikler. [GetTransferReportCenterList] çağırır: #Names, #Selected, #Moves ve #Tasks hazırdır.
   Transferde bebek koltuk tutmaz: kişi toplamları bütün raporlarda yetişkin ve çocuktur, bebek kendi kolonundadır. */
CREATE OR ALTER PROCEDURE [operation].[GetTransferFigureRows]
(
    @ReportID int,
    @Skip     bigint,
    @Size     int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Total nvarchar(400) = (SELECT N.[Name] FROM #Names AS N WHERE N.[Kind] = 'Total');

    IF @ReportID = 30016
    BEGIN
        -- Gün Özeti: yolcusu olan her gün bir satır. Görev, süzgeçlere uyan yolcusu varsa sayılır.
        SELECT IIF(GROUPING(M.[MoveDate]) = 1, @Total, CONVERT(nvarchar(10), M.[MoveDate], 23)) AS [MoveDate],
               COUNT(DISTINCT IIF(M.[Direction] = 1, CONCAT(M.[MoveDate], M.[FlightKey]), NULL)) AS [ArrFlights],
               SUM(IIF(M.[Direction] = 1, P.[Pax], 0)) AS [ArrPax],
               SUM(IIF(M.[Direction] = 1 AND M.[TransferTaskID] IS NULL, P.[Pax], 0)) AS [ArrUnplanned],
               COUNT(DISTINCT IIF(M.[Direction] = 1, M.[TransferTaskID], NULL)) AS [ArrTasks],
               COUNT(DISTINCT IIF(M.[Direction] = 2, CONCAT(M.[MoveDate], M.[FlightKey]), NULL)) AS [DepFlights],
               SUM(IIF(M.[Direction] = 2, P.[Pax], 0)) AS [DepPax],
               SUM(IIF(M.[Direction] = 2 AND M.[TransferTaskID] IS NULL, P.[Pax], 0)) AS [DepUnplanned],
               COUNT(DISTINCT IIF(M.[Direction] = 2, M.[TransferTaskID], NULL)) AS [DepTasks],
               SUM(IIF(M.[Direction] = 3, P.[Pax], 0)) AS [SubPax],
               COUNT(DISTINCT IIF(M.[Direction] = 3, M.[TransferTaskID], NULL)) AS [SubTasks],
               SUM(P.[Pax]) AS [TotalPax], IIF(GROUPING(M.[MoveDate]) = 1, 1, NULL) AS [RowKind],
               COUNT(*) OVER () AS [TotalCount]
        FROM   #Moves AS M
               CROSS APPLY (SELECT M.[Adult] + M.[Child] AS [Pax]) AS P
        GROUP BY GROUPING SETS ((M.[MoveDate]), ())
        HAVING COUNT(*) > 0
        ORDER BY GROUPING(M.[MoveDate]) DESC, M.[MoveDate]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY;

        RETURN;
    END;

    /* Gruplar. Operatör karşılaştırmasında grup operatör, Haftalık Detay'da ilk grup gündür. */
    DECLARE @IsTasks bit = IIF(@ReportID IN (30007, 30022), 1, 0);
    DECLARE @G1      int = CASE @ReportID WHEN 30015 THEN 1 WHEN 30017 THEN 10 END;
    DECLARE @G2      int = 0;

    IF @G1 IS NULL
        SELECT @G1 = MIN(X.[ID]) FROM #Selected AS X WHERE X.[Code] IN ('Groupings', 'TaskGroupings');
    IF @ReportID <> 30015
        SELECT @G2 = ISNULL(MAX(X.[ID]), 0)
        FROM   #Selected AS X
        WHERE  X.[Code] IN ('Groupings', 'TaskGroupings')
        AND    X.[ID] <> @G1;
    -- Gün ve ay her zaman, uçuş şirketi toplamlarında da şirket ilk gruptur.
    IF @ReportID <> 30017 AND (@G2 IN (10, 11) OR (@ReportID = 30013 AND @G2 = 6))
    BEGIN
        DECLARE @First int = @G2;
        SET @G2 = @G1;
        SET @G1 = @First;
    END;

    /* Grup değeri kayıt numarasıdır; ayda yyyymm, günde yyyymmdd. [TaskID] yalnızca görev raporlarında doludur: görev,
       grubunda bir kez sayılır; iki operatörün yolcusunu taşıyan görev ikisinde de görünür, toplamda tektir. */
    CREATE TABLE #Keys
    (
        [IsLast]    int NOT NULL,
        [Direction] int NOT NULL,
        [K1]        int NOT NULL,
        [K2]        int NOT NULL,
        [TaskID]    int NULL,
        [Adult]     int NOT NULL,
        [Child]     int NOT NULL,
        [Infant]    int NOT NULL,
        [Male]      int NOT NULL,
        [Female]    int NOT NULL,
        [Open]      int NOT NULL
    );

    IF @IsTasks = 0
        INSERT INTO #Keys
        SELECT M.[IsLast], M.[Direction], V.[K1], V.[K2], NULL, SUM(M.[Adult]), SUM(M.[Child]), SUM(M.[Infant]),
               SUM(M.[Male]), SUM(M.[Female]),
               SUM(IIF(M.[TransferTaskID] IS NULL, M.[Adult] + M.[Child], 0))
        FROM   #Moves AS M
               CROSS APPLY (SELECT ISNULL(MAX(IIF(D.[No] = 1, X.[Value], NULL)), 0) AS [K1],
                                   ISNULL(MAX(IIF(D.[No] = 2, X.[Value], NULL)), 0) AS [K2]
                            FROM  (VALUES (1, @G1), (2, @G2)) AS D ([No], [Dimension])
                                  CROSS APPLY (SELECT CASE D.[Dimension]
                                                          WHEN 1 THEN M.[OperatorID]
                                                          WHEN 2 THEN M.[RegionID]
                                                          WHEN 3 THEN M.[SubRegionID]
                                                          WHEN 4 THEN M.[HotelID]
                                                          WHEN 5 THEN M.[ClassID]
                                                          WHEN 6 THEN M.[AirlineID]
                                                          WHEN 7 THEN M.[PortID]
                                                          WHEN 8 THEN M.[AirportID]
                                                          WHEN 9 THEN M.[CountryID]
                                                          WHEN 10 THEN CONVERT(int, CONVERT(char(8),
                                                                       DATEADD(YEAR, M.[IsLast], M.[MoveDate]), 112))
                                                          WHEN 11 THEN (YEAR(M.[MoveDate]) + M.[IsLast]) * 100
                                                                       + MONTH(M.[MoveDate]) END AS [Value]) AS X) AS V
        GROUP BY M.[IsLast], M.[Direction], V.[K1], V.[K2]
        OPTION (RECOMPILE);
    ELSE
        INSERT INTO #Keys
        SELECT 0, T.[TypeID] - 15800, V.[K1], V.[K2], T.[TransferTaskID], SUM(ISNULL(M.[Adult], 0)),
               SUM(ISNULL(M.[Child], 0)), SUM(ISNULL(M.[Infant], 0)), 0, 0, 0
        FROM   #Tasks AS K
               INNER JOIN [operation].[TransferTasks] AS T
                       ON T.[TransferTaskID] = K.[TransferTaskID]
               LEFT JOIN #Moves AS M
                      ON M.[TransferTaskID] = T.[TransferTaskID]
               CROSS APPLY (SELECT ISNULL(MAX(IIF(D.[No] = 1, X.[Value], NULL)), 0) AS [K1],
                                   ISNULL(MAX(IIF(D.[No] = 2, X.[Value], NULL)), 0) AS [K2]
                            FROM  (VALUES (1, @G1), (2, @G2)) AS D ([No], [Dimension])
                                  CROSS APPLY (SELECT CASE D.[Dimension]
                                                          WHEN 1 THEN M.[OperatorID]
                                                          WHEN 2 THEN T.[RegionID]
                                                          WHEN 3 THEN T.[SubRegionID]
                                                          WHEN 4 THEN M.[HotelID]
                                                          WHEN 5 THEN T.[ClassID]
                                                          WHEN 8 THEN T.[AirportID]
                                                          WHEN 10 THEN CONVERT(int, CONVERT(char(8), T.[TaskDate],
                                                                                            112))
                                                          WHEN 11 THEN YEAR(T.[TaskDate]) * 100 + MONTH(T.[TaskDate])
                                                          WHEN 12 THEN T.[CarrierID]
                                                          WHEN 13 THEN T.[VehicleTypeID]
                                                          WHEN 14 THEN T.[VehicleID]
                                                          WHEN 15 THEN T.[TransferistID]
                                                          WHEN 16 THEN T.[RouteID]
                                                          WHEN 17 THEN T.[DriverID] END AS [Value]) AS X) AS V
        GROUP BY T.[TypeID], V.[K1], V.[K2], T.[TransferTaskID]
        OPTION (RECOMPILE);

    /* Grupların adı: ay yyyy-mm, gün yyyy-mm-dd. Numarası olmayan (ör. şirketi bilinmeyen) grup "-" altındadır. */
    CREATE TABLE #GroupNames ([No] tinyint NOT NULL, [ID] int NOT NULL,
                              [Name] nvarchar(400) COLLATE DATABASE_DEFAULT NOT NULL, PRIMARY KEY ([No], [ID]));
    INSERT INTO #GroupNames ([No], [ID], [Name])
    SELECT D.[No], K.[ID],
           CASE WHEN D.[Dimension] = 11 THEN CONCAT(K.[ID] / 100, N'-', RIGHT(CONCAT('0', K.[ID] % 100), 2))
                WHEN D.[Dimension] = 10 THEN CONVERT(nvarchar(10), CONVERT(date, CONVERT(char(8), K.[ID])), 23)
                ELSE ISNULL(NULLIF(N.[Name], N''), N'-') END
    FROM  (VALUES (1, @G1), (2, @G2)) AS D ([No], [Dimension])
           INNER JOIN (SELECT DISTINCT 1 AS [No], X.[K1] AS [ID] FROM #Keys AS X
                       UNION ALL
                       SELECT DISTINCT 2, X.[K2] FROM #Keys AS X) AS K
                   ON K.[No] = D.[No]
           LEFT JOIN [operation].[TransferReportOptions]() AS O
                  ON  O.[Kind] = IIF(@IsTasks = 1, 'TaskGrouping', 'Grouping')
                  AND O.[ID] = D.[Dimension]
           LEFT JOIN #Names AS N
                  ON  N.[Kind] = O.[NameKind] COLLATE DATABASE_DEFAULT
                  AND N.[ID] = K.[ID]
    WHERE  D.[Dimension] > 0;

    IF @IsTasks = 1
    BEGIN
        -- Koltuk, yolcusu yetişkin ve çocuk olan doluluk içindir; kilometre ve koltuk görevden bir kez alınır.
        WITH Cars AS
        (
            SELECT X.[K1], X.[K2], X.[IsTotal], X.[Direction], X.[TaskID], MAX(T.[Kilometer]) AS [Kilometer],
                   MAX(ISNULL(O.[Order], 0)) AS [Seats], SUM(X.[Adult]) AS [Adult], SUM(X.[Child]) AS [Child],
                   SUM(X.[Infant]) AS [Infant]
            FROM  (SELECT K.[K1], K.[K2], 0 AS [IsTotal], K.[Direction], K.[TaskID], K.[Adult], K.[Child], K.[Infant]
                   FROM   #Keys AS K
                   UNION ALL
                   SELECT 0, 0, 1, K.[Direction], K.[TaskID], K.[Adult], K.[Child], K.[Infant]
                   FROM   #Keys AS K) AS X
                   INNER JOIN [operation].[TransferTasks] AS T
                           ON T.[TransferTaskID] = X.[TaskID]
                   LEFT JOIN [operation].[Operations] AS O
                          ON O.[OperationID] = T.[VehicleTypeID]
            GROUP BY X.[K1], X.[K2], X.[IsTotal], X.[Direction], X.[TaskID]
        ),
        Flights AS
        (
            SELECT C.[K1], C.[K2], C.[IsTotal], COUNT(DISTINCT CONCAT(M.[MoveDate], M.[Direction], M.[FlightKey]))
                       AS [Flights]
            FROM   Cars AS C
                   INNER JOIN #Moves AS M
                           ON  M.[TransferTaskID] = C.[TaskID]
                           AND M.[FlightKey] <> ''
            WHERE  @ReportID = 30007
            -- Operatör ve otel yolcudan gelir: yalnızca o grubun yolcusu olan uçuş sayılır.
            AND   (C.[IsTotal] = 1
                   OR ((@G1 <> 1 OR ISNULL(M.[OperatorID], 0) = C.[K1])
                       AND (@G1 <> 4 OR ISNULL(M.[HotelID], 0) = C.[K1])
                       AND (@G2 <> 1 OR ISNULL(M.[OperatorID], 0) = C.[K2])
                       AND (@G2 <> 4 OR ISNULL(M.[HotelID], 0) = C.[K2])))
            GROUP BY C.[K1], C.[K2], C.[IsTotal]
        )
        SELECT IIF(C.[IsTotal] = 1, @Total, N1.[Name]) AS [Group1], IIF(C.[IsTotal] = 1, N'', ISNULL(N2.[Name], N''))
                   AS [Group2], COUNT(*) AS [Tasks], ISNULL(MAX(F.[Flights]), 0) AS [Flights],
               SUM(C.[Adult]) AS [Adult], SUM(C.[Child]) AS [Child], SUM(C.[Infant]) AS [Infant],
               SUM(C.[Adult] + C.[Child]) AS [TotalPax], SUM(C.[Seats]) AS [Seats],
               100.0 * SUM(IIF(C.[Seats] > 0, C.[Adult] + C.[Child], 0)) / NULLIF(SUM(C.[Seats]), 0) AS [Occupancy],
               SUM(C.[Kilometer]) AS [Kilometer],
               SUM(IIF(C.[Direction] = 1, 1, 0)) AS [ArrTasks],
               SUM(IIF(C.[Direction] = 1, C.[Adult], 0)) AS [ArrAdult],
               SUM(IIF(C.[Direction] = 1, C.[Child], 0)) AS [ArrChild],
               SUM(IIF(C.[Direction] = 1, C.[Infant], 0)) AS [ArrInfant],
               SUM(IIF(C.[Direction] = 1, C.[Adult] + C.[Child], 0)) AS [ArrPax],
               SUM(IIF(C.[Direction] = 1, C.[Kilometer], NULL)) AS [ArrKilometer],
               SUM(IIF(C.[Direction] = 2, 1, 0)) AS [DepTasks],
               SUM(IIF(C.[Direction] = 2, C.[Adult], 0)) AS [DepAdult],
               SUM(IIF(C.[Direction] = 2, C.[Child], 0)) AS [DepChild],
               SUM(IIF(C.[Direction] = 2, C.[Infant], 0)) AS [DepInfant],
               SUM(IIF(C.[Direction] = 2, C.[Adult] + C.[Child], 0)) AS [DepPax],
               SUM(IIF(C.[Direction] = 2, C.[Kilometer], NULL)) AS [DepKilometer],
               SUM(IIF(C.[Direction] = 3, 1, 0)) AS [SubTasks],
               SUM(IIF(C.[Direction] = 3, C.[Adult] + C.[Child], 0)) AS [SubPax],
               IIF(C.[IsTotal] = 1, 1, NULL) AS [RowKind], COUNT(*) OVER () AS [TotalCount]
        FROM   Cars AS C
               LEFT JOIN Flights AS F
                      ON  F.[K1] = C.[K1]
                      AND F.[K2] = C.[K2]
                      AND F.[IsTotal] = C.[IsTotal]
               LEFT JOIN #GroupNames AS N1 ON N1.[No] = 1 AND N1.[ID] = C.[K1]
               LEFT JOIN #GroupNames AS N2 ON N2.[No] = 2 AND N2.[ID] = C.[K2]
        GROUP BY C.[IsTotal], C.[K1], C.[K2], N1.[Name], N2.[Name]
        ORDER BY C.[IsTotal] DESC, N1.[Name], C.[K1], N2.[Name], C.[K2]
        OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
        OPTION (RECOMPILE);

        RETURN;
    END;

    -- Yolcu toplamları. Operatör karşılaştırması kişiye, ötekiler ada göre sıralanır.
    WITH Sums AS
    (
        SELECT K.[K1], K.[K2], GROUPING(K.[K1]) AS [IsTotal],
               SUM(IIF(K.[IsLast] = 0, K.[Adult], 0)) AS [Adult], SUM(IIF(K.[IsLast] = 0, K.[Child], 0)) AS [Child],
               SUM(IIF(K.[IsLast] = 0, K.[Infant], 0)) AS [Infant],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 1, K.[Adult], 0)) AS [ArrAdult],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 1, K.[Child], 0)) AS [ArrChild],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 1, K.[Infant], 0)) AS [ArrInfant],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 1, K.[Male], 0)) AS [ArrMale],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 1, K.[Female], 0)) AS [ArrFemale],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 2, K.[Adult], 0)) AS [DepAdult],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 2, K.[Child], 0)) AS [DepChild],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 2, K.[Infant], 0)) AS [DepInfant],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 2, K.[Male], 0)) AS [DepMale],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 2, K.[Female], 0)) AS [DepFemale],
               SUM(IIF(K.[IsLast] = 0 AND K.[Direction] = 3, K.[Adult] + K.[Child], 0)) AS [SubPax],
               SUM(IIF(K.[IsLast] = 0, K.[Open], 0)) AS [Unplanned],
               SUM(IIF(K.[IsLast] = 1, K.[Adult] + K.[Child], 0)) AS [LastPax]
        FROM   #Keys AS K
        GROUP BY GROUPING SETS ((K.[K1], K.[K2]), ())
        HAVING COUNT(*) > 0
    )
    SELECT IIF(S.[IsTotal] = 1, @Total, N1.[Name]) AS [Group1], ISNULL(N2.[Name], N'') AS [Group2], S.[Adult],
           S.[Child], S.[Infant], P.[TotalPax], S.[ArrAdult], S.[ArrChild], S.[ArrInfant],
           S.[ArrAdult] + S.[ArrChild] AS [ArrPax], S.[ArrMale], S.[ArrFemale], S.[DepAdult],
           S.[DepChild], S.[DepInfant], S.[DepAdult] + S.[DepChild] AS [DepPax], S.[DepMale],
           S.[DepFemale], S.[SubPax], S.[Unplanned],
           100.0 * P.[TotalPax] / NULLIF(SUM(IIF(S.[IsTotal] = 1, P.[TotalPax], 0)) OVER (), 0) AS [SharePercent],
           S.[LastPax], 100.0 * (P.[TotalPax] - S.[LastPax]) / NULLIF(S.[LastPax], 0) AS [PaxChange],
           IIF(S.[IsTotal] = 1, 1, NULL) AS [RowKind], COUNT(*) OVER () AS [TotalCount]
    FROM   Sums AS S
           CROSS APPLY (SELECT S.[Adult] + S.[Child] AS [TotalPax]) AS P
           LEFT JOIN #GroupNames AS N1 ON N1.[No] = 1 AND N1.[ID] = S.[K1]
           LEFT JOIN #GroupNames AS N2 ON N2.[No] = 2 AND N2.[ID] = S.[K2]
    ORDER BY S.[IsTotal] DESC, IIF(@ReportID = 30015, P.[TotalPax], 0) DESC, N1.[Name], S.[K1], N2.[Name], S.[K2]
    OFFSET @Skip ROWS FETCH NEXT @Size ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Transfer operasyonunun kontrol ekranları, istatistikleri ve raporları. Yetki: raporun formunda Read (10444).
   @ReportID = 0: @Type formunun tanımları. [Kind] Report, Filter (Format: Date ya da seçim listesinin türü), Column;
                  diğer satırlar seçim listeleridir
   @ReportID > 0: raporun satırları (@Type'a bakılmaz). @Filters örneği: {"Hotels":[1646],"DateFrom":"2026-07-01"}; boş
                  ya da verilmeyen süzgeç uygulanmaz. Sayfa en çok 5000 satırdır, [TotalCount] bütün satırlardır,
                  {"Print":"1"} satırların yerine çıktıyı verir (GetTransferPrintRows); raporun çıktısı varsa tanımında
                  Report satırının [Value]'su Print'tir. [RowKind] 1 toplam satırıdır. Gün uçuşun günüdür; en uzun
                  aralık raporun [MaxDays]'idir */
CREATE OR ALTER PROCEDURE [operation].[GetTransferReportCenterList]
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

    DECLARE @Today   date = CONVERT(date, SYSDATETIME());
    DECLARE @Family  tinyint;
    DECLARE @Source  tinyint;
    DECLARE @MaxDays int;

    SET @ReportID = ISNULL(@ReportID, 0);
    SET @Type     = ISNULL(@Type, 0);
    SET @Filters  = IIF(ISNULL(ISJSON(@Filters), 0) = 1 AND LEFT(LTRIM(@Filters), 1) = N'{', @Filters, N'{}');

    SELECT @Family = D.[Family], @Source = D.[Source], @MaxDays = D.[MaxDays], @Type = D.[Type]
    FROM   [operation].[TransferReportDefinitions]() AS D
           INNER JOIN [system].[ReportCatalog] AS C
                   ON  C.[ReportID] = D.[ReportID]
                   AND C.[Active] = 1
    WHERE  D.[ReportID] = @ReportID;

    -- Bilinmeyen tür, eşlemede 0'ın formuna düşmesin.
    DECLARE @FormID int = IIF(@Type BETWEEN 0 AND 5, [system].[EntityFormID]('TransferReportCenter', @Type), 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @ReportID <> 0 AND @Family IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'The report is not valid.';

    -- Uzun liste tek çağrıda okunur: her sayfa raporu baştan çalıştırır.
    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) BETWEEN 1 AND 20000, @PageSize, 5000);
    DECLARE @Skip bigint = IIF(ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);

    CREATE TABLE #Selected ([Code] varchar(20) COLLATE DATABASE_DEFAULT NOT NULL, [ID] int NOT NULL,
                            PRIMARY KEY ([Code], [ID]));
    INSERT INTO #Selected ([Code], [ID])
    SELECT DISTINCT CONVERT(varchar(20), J.[key]), TRY_CONVERT(int, V.[value])
    FROM   OPENJSON(@Filters) AS J
           CROSS APPLY OPENJSON(IIF(J.[type] = 4, J.[value], N'[]')) AS V
    WHERE  TRY_CONVERT(int, V.[value]) IS NOT NULL;

    -- Seçim listesinde olmayan grup sayılmaz.
    DELETE X
    FROM   #Selected AS X
    WHERE  X.[Code] IN ('Groupings', 'TaskGroupings')
    AND    NOT EXISTS (SELECT 1 FROM [operation].[TransferReportOptions]() AS O
                       WHERE  O.[Kind] + 's' = X.[Code] COLLATE DATABASE_DEFAULT
                       AND    O.[ID] = X.[ID]);

    DECLARE @FlightCode varchar(12) = REPLACE(ISNULL(JSON_VALUE(@Filters, '$.FlightCode'), N''), N' ', N'');
    DECLARE @DateFrom date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.DateFrom'), N''));
    DECLARE @DateTo   date = TRY_CONVERT(date, NULLIF(JSON_VALUE(@Filters, '$.DateTo'), N''));
    DECLARE @Text     nvarchar(200);

    IF @ReportID > 0 AND ISNULL(DATEDIFF(DAY, @DateFrom, @DateTo), -1) NOT BETWEEN 0 AND @MaxDays - 1
    BEGIN
        SET @Text = CONCAT(N'Enter a date range of at most ', @MaxDays, N' days.');
        EXECUTE [system].[RaiseError] 400, 0, @Text;
    END;

    -- Haftalık Detay'da ilk grup gündür; yanına bir grup daha seçilir.
    IF @ReportID = 30017
       AND ISNULL((SELECT SUM(IIF(X.[ID] IN (10, 11), 2, 1)) FROM #Selected AS X
                   WHERE X.[Code] = 'Groupings'), 0) <> 1
        EXECUTE [system].[RaiseError] 400, 0, N'Select one grouping other than day and month.';

    IF (@ReportID IN (30012, 30013, 30021)
        AND (SELECT COUNT(*) FROM #Selected AS X WHERE X.[Code] = 'Groupings') NOT BETWEEN 1 AND 2)
       OR (@ReportID IN (30007, 30022)
           AND (SELECT COUNT(*) FROM #Selected AS X WHERE X.[Code] = 'TaskGroupings') NOT BETWEEN 1 AND 2)
        EXECUTE [system].[RaiseError] 400, 0, N'Select one or two groupings.';

    IF JSON_VALUE(@Filters, '$.Print') = N'1'
       AND NOT EXISTS (SELECT 1 FROM [operation].[TransferReportPrints]() AS P WHERE P.[ReportID] = @ReportID)
        EXECUTE [system].[RaiseError] 400, 0, N'The report has no printout.';

    -- Seçimi olmayan süzgeç uygulanmaz. Bir kez bakılır: satır başına bakmak bir yılın raporunu yavaşlatıyordu.
    DECLARE @AllDirections bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Directions'), 0, 1),
            @AllOperators bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Operators'), 0, 1),
            @AllHotels bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Hotels'), 0, 1),
            @AllTerminals bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Terminals'), 0, 1),
            @AllRoutes bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Routes'), 0, 1),
            @AllAirports bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Airports'), 0, 1),
            @AllAirlines bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Airlines'), 0, 1),
            @AllRegions bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Regions'), 0, 1),
            @AllSubRegions bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'SubRegions'), 0, 1),
            @AllClasses bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Classes'), 0, 1),
            @AllCarriers bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Carriers'), 0, 1),
            @AllVehicleTypes bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'VehicleTypes'), 0, 1),
            @AllTransferists bit = IIF(EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Transferists'), 0, 1);

    /* Toplamlar yalnızca raporun kullandığı ayrıntıda okunur; kullanılmayan boyut boş bırakılır ki yüz binlerce yolcu
       birkaç bin satıra insin. Gün gerekmiyorsa ayın ilk günü, görev gerekmiyorsa yalnızca var (0) ya da yok (NULL). */
    DECLARE @HasGroup table ([ID] int NOT NULL PRIMARY KEY);
    INSERT INTO @HasGroup ([ID])
    SELECT DISTINCT X.[ID] FROM #Selected AS X WHERE X.[Code] IN ('Groupings', 'TaskGroupings');

    DECLARE @ByDay    bit = IIF(@ReportID IN (30007, 30016, 30017)
                                OR EXISTS (SELECT 1 FROM @HasGroup AS H WHERE H.[ID] = 10), 1, 0);
    DECLARE @ByFlight bit = IIF(@ReportID IN (30007, 30016), 1, 0);
    DECLARE @ByTask   bit = IIF(@Source = 2 OR @ReportID = 30016 OR @AllTerminals = 0 OR @AllRoutes = 0
                                OR @AllCarriers = 0 OR @AllVehicleTypes = 0 OR @AllTransferists = 0, 1, 0);
    DECLARE @ByHotel  bit = IIF(@AllHotels = 0 OR @AllRegions = 0 OR @AllSubRegions = 0
                                OR EXISTS (SELECT 1 FROM @HasGroup AS H WHERE H.[ID] IN (2, 3, 4)), 1, 0);
    DECLARE @ByPort   bit = IIF(@ByFlight = 1 OR @FlightCode <> '' OR @AllTerminals = 0 OR @AllAirports = 0
                                OR @AllAirlines = 0
                                OR EXISTS (SELECT 1 FROM @HasGroup AS H WHERE H.[ID] IN (6, 7, 8, 9)), 1, 0);

    CREATE TABLE #Tasks ([TransferTaskID] int NOT NULL PRIMARY KEY);
    CREATE TABLE #Raw
    (
        [IsLast]         int            NOT NULL,      -- 1: geçen yılın aynı günleri
        [MoveDate]       date           NOT NULL,
        [Direction]      tinyint        NOT NULL,
        [FlightKey]      varchar(60)    COLLATE DATABASE_DEFAULT NOT NULL,
        [FlightCode]     varchar(12)    COLLATE DATABASE_DEFAULT NOT NULL,
        [PortFrom]       varchar(4)     COLLATE DATABASE_DEFAULT NOT NULL,
        [PortTo]         varchar(4)     COLLATE DATABASE_DEFAULT NOT NULL,
        [TakeOff]        time(0)        NULL,
        [Landing]        time(0)        NULL,
        [IsNextDay]      tinyint        NOT NULL,
        [BookingID]      int            NOT NULL,
        [BookingGuestID] int            NOT NULL,
        [OperatorID]     int            NULL,
        [Voucher]        varchar(40)    COLLATE DATABASE_DEFAULT NOT NULL,
        [HotelID]        int            NULL,
        [TargetHotelID]  int            NULL,
        [ClassID]        int            NULL,
        [TransferTaskID] int            NULL,
        [PlanTime]       time(0)        NULL,
        [Notes]          nvarchar(1200) COLLATE DATABASE_DEFAULT NOT NULL,
        [Adult]          int            NOT NULL,
        [Child]          int            NOT NULL,
        [Infant]         int            NOT NULL,
        [Male]           int            NOT NULL,
        [Female]         int            NOT NULL
    );
    -- Listelerde her yolcu bir satır, toplamlarda ([Family] 2) gruplanmış yolculardır.
    CREATE TABLE #Moves
    (
        [IsLast]         int            NOT NULL,
        [MoveDate]       date           NOT NULL,
        [Direction]      tinyint        NOT NULL,      -- 1 geliş, 2 dönüş, 3 ara transfer
        [FlightKey]      varchar(60)    COLLATE DATABASE_DEFAULT NOT NULL,
        [FlightCode]     varchar(12)    COLLATE DATABASE_DEFAULT NOT NULL,
        [PortFrom]       varchar(4)     COLLATE DATABASE_DEFAULT NOT NULL,
        [PortTo]         varchar(4)     COLLATE DATABASE_DEFAULT NOT NULL,
        [Port]           varchar(4)     COLLATE DATABASE_DEFAULT NOT NULL,      -- karşı liman
        [TakeOff]        varchar(8)     COLLATE DATABASE_DEFAULT NOT NULL,
        [Landing]        varchar(8)     COLLATE DATABASE_DEFAULT NOT NULL,
        [FlightTime]     varchar(8)     COLLATE DATABASE_DEFAULT NOT NULL,      -- gelişte iniş, dönüşte kalkış
        [FlightAt]       int            NULL,                                   -- o saatin dakikası; sıralama için
        [BookingID]      int            NOT NULL,
        [BookingGuestID] int            NOT NULL,
        [GuestName]      nvarchar(170)  COLLATE DATABASE_DEFAULT NOT NULL,
        [NationalityID]  int            NULL,
        [OperatorID]     int            NULL,
        [Voucher]        varchar(40)    COLLATE DATABASE_DEFAULT NOT NULL,
        [HotelID]        int            NULL,
        [TargetHotelID]  int            NULL,
        [SubRegionID]    int            NULL,
        [RegionID]       int            NULL,
        [ClassID]        int            NULL,
        [TransferTaskID] int            NULL,
        [PlanTime]       time(0)        NULL,
        [PickupDate]     date           NULL,
        [AirlineID]      int            NULL,
        [TerminalID]     int            NULL,
        [AirportID]      int            NULL,
        [PortID]         int            NULL,
        [CountryID]      int            NULL,
        [Notes]          nvarchar(1200) COLLATE DATABASE_DEFAULT NOT NULL,
        [Adult]          int            NOT NULL,
        [Child]          int            NOT NULL,
        [Infant]         int            NOT NULL,
        [Male]           int            NOT NULL,
        [Female]         int            NOT NULL
    );

    -- Çakışan Oteller konaklamalardan okunur; yolcu ve görev gerekmez.
    IF @Source > 0
    BEGIN
        -- Geçen yılın aynı günleri; karşılaştırması olmayan raporda NULL'dur ve hiçbir satıra uymaz.
        DECLARE @LastFrom date = IIF(@ReportID IN (30015, 30021), DATEADD(YEAR, -1, @DateFrom), NULL);
        DECLARE @LastTo   date = IIF(@ReportID IN (30015, 30021), DATEADD(YEAR, -1, @DateTo), NULL);

        /* Görev raporlarında görevsiz yolcu alınmaz, süzgeçler göreve uygulanır. Toplamlarda kişi gerekmez: bir yılın
           yüz binlerce yolcusu okunurken gruplanır, [BookingGuestID] 0'dır. Cinsiyet yalnızca istatistikte okunur. */
        IF @Family = 1
            INSERT INTO #Raw
            SELECT 0, R.[FlightDate], R.[Direction], R.[FlightKey], R.[FlightCode], R.[PortFrom], R.[PortTo],
                   R.[TakeOff], R.[Landing], R.[IsNextDay], R.[BookingID], R.[BookingGuestID],
                   ISNULL(R.[OperatorID], -R.[CompanyID]), R.[Voucher], R.[HotelID], NULL, R.[ClassID],
                   R.[TransferTaskID], R.[PlanTime], R.[Notes], R.[Adult], R.[Child], R.[Infant], 0, 0
            FROM   [operation].[TransferRows]() AS R
            WHERE  R.[FlightDate] BETWEEN @DateFrom AND @DateTo
            AND   (@ReportID <> 30006 OR R.[Direction] = 2)
            AND   (@Source = 1 OR R.[TransferTaskID] IS NOT NULL)
            AND   (@AllDirections = 1
                   OR R.[Direction] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Directions'))
            OPTION (RECOMPILE);
        ELSE
            INSERT INTO #Raw
            SELECT Y.[IsLast], O.[MoveDate], R.[Direction], O.[FlightKey], O.[FlightCode], O.[PortFrom], O.[PortTo],
                   NULL, NULL, 0, 0, 0, O.[OperatorID], '', O.[HotelID], NULL, R.[ClassID], O.[TransferTaskID], NULL,
                   N'', SUM(R.[Adult]), SUM(R.[Child]), SUM(R.[Infant]), SUM(IIF(P.[TitleID] = 13078, 1, 0)),
                   SUM(IIF(P.[TitleID] = 13079, 1, 0))
            FROM   [operation].[TransferRows]() AS R
                   CROSS APPLY (SELECT 0 AS [IsLast] WHERE R.[FlightDate] BETWEEN @DateFrom AND @DateTo
                                UNION ALL
                                SELECT 1 WHERE R.[FlightDate] BETWEEN @LastFrom AND @LastTo) AS Y
                   CROSS APPLY (SELECT ISNULL(R.[OperatorID], -R.[CompanyID]) AS [OperatorID],
                                       IIF(@ByDay = 1, R.[FlightDate], DATEADD(DAY, 1 - DAY(R.[FlightDate]),
                                                                               R.[FlightDate])) AS [MoveDate],
                                       IIF(@ByFlight = 1, R.[FlightKey], '') AS [FlightKey],
                                       IIF(@ByPort = 1, R.[FlightCode], '') AS [FlightCode],
                                       IIF(@ByPort = 1, R.[PortFrom], '') AS [PortFrom],
                                       IIF(@ByPort = 1, R.[PortTo], '') AS [PortTo],
                                       IIF(@ByHotel = 1, R.[HotelID], NULL) AS [HotelID],
                                       IIF(@ByTask = 1 OR R.[TransferTaskID] IS NULL, R.[TransferTaskID], 0)
                                           AS [TransferTaskID]) AS O
                   LEFT JOIN [booking].[BookingGuests] AS P
                          ON  P.[BookingGuestID] = R.[BookingGuestID]
                          AND @ReportID = 30021
            WHERE (R.[FlightDate] BETWEEN @DateFrom AND @DateTo OR R.[FlightDate] BETWEEN @LastFrom AND @LastTo)
            AND   (@Source = 1 OR R.[TransferTaskID] IS NOT NULL)
            AND   (@AllDirections = 1
                   OR R.[Direction] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Directions'))
            GROUP BY Y.[IsLast], O.[MoveDate], R.[Direction], O.[FlightKey], O.[FlightCode], O.[PortFrom],
                     O.[PortTo], O.[OperatorID], O.[HotelID], R.[ClassID], O.[TransferTaskID]
            OPTION (RECOMPILE);

        -- Ara transferin uçağı yoktur; uçağa göre raporlara girmez.
        IF @ReportID NOT IN (30005, 30006, 30008, 30013, 30014, 30021, 30023)
           AND @FlightCode = ''
           AND (@AllDirections = 1
                OR EXISTS (SELECT 1 FROM #Selected AS X WHERE X.[Code] = 'Directions' AND X.[ID] = 3))
            INSERT INTO #Raw
            SELECT Y.[IsLast], R.[TransferDate], 3, '', '', '', '', NULL, NULL, 0, R.[BookingID], R.[BookingGuestID],
                   ISNULL(R.[OperatorID], -R.[CompanyID]), R.[Voucher], R.[HotelID], R.[TargetHotelID], R.[ClassID],
                   R.[TransferTaskID], R.[PlanTime], IIF(@Family = 1, R.[Notes], N''), R.[Adult], R.[Child],
                   R.[Infant], IIF(P.[TitleID] = 13078, 1, 0), IIF(P.[TitleID] = 13079, 1, 0)
            FROM   [operation].[SubTransferRows]() AS R
                   CROSS APPLY (SELECT 0 AS [IsLast] WHERE R.[TransferDate] BETWEEN @DateFrom AND @DateTo
                                UNION ALL
                                SELECT 1 WHERE R.[TransferDate] BETWEEN @LastFrom AND @LastTo) AS Y
                   INNER JOIN [booking].[BookingGuests] AS P
                           ON P.[BookingGuestID] = R.[BookingGuestID]
            WHERE (R.[TransferDate] BETWEEN @DateFrom AND @DateTo OR R.[TransferDate] BETWEEN @LastFrom AND @LastTo)
            AND   (@Source = 1 OR R.[TransferTaskID] IS NOT NULL)
            OPTION (RECOMPILE);

        -- Uçuş şirketi uçuş kodunun başındaki koddan bulunur; terminal, görevde yoksa şirketin terminalidir.
        SELECT C.[FlightCode], A.[CompanyID] AS [AirlineID], K.[GeographicID] AS [TerminalID]
        INTO   #Airlines
        FROM  (SELECT DISTINCT R.[FlightCode] FROM #Raw AS R WHERE R.[FlightCode] <> '') AS C
               CROSS APPLY (SELECT TOP (1) P.[CompanyID], P.[ReferenceID]
                            FROM   [common].[Company] AS P
                            WHERE  P.[Category] = 6
                            AND    P.[Active] = 1
                            AND    P.[CompanyCode] IN (RTRIM(LEFT(C.[FlightCode], 3)), LEFT(C.[FlightCode], 2))
                            ORDER BY LEN(P.[CompanyCode]) DESC, P.[CompanyID]) AS A
               LEFT JOIN [system].[Geographics] AS K
                      ON  K.[GeographicID] = A.[ReferenceID]
                      AND K.[GeographicType] = 1120;

        SELECT P.[Code], G.[GeographicID] AS [PortID], U.[UpperID] AS [CountryID]
        INTO   #Ports
        FROM  (SELECT R.[PortFrom] AS [Code] FROM #Raw AS R UNION SELECT R.[PortTo] FROM #Raw AS R) AS P
               CROSS APPLY (SELECT TOP (1) X.[GeographicID], X.[UpperID]
                            FROM   [system].[Geographics] AS X
                            WHERE  X.[GeographicType] = 1116
                            AND    X.[GeographicCode] = P.[Code]
                            AND    X.[Active] = 1
                            ORDER BY X.[GeographicID]) AS G
               LEFT JOIN [system].[Geographics] AS U
                      ON  U.[GeographicID] = G.[UpperID]
                      AND U.[GeographicType] = 1113
        WHERE  P.[Code] <> '';

        INSERT INTO #Moves
        SELECT R.[IsLast], R.[MoveDate], R.[Direction], R.[FlightKey], R.[FlightCode], R.[PortFrom], R.[PortTo],
               IIF(R.[Direction] = 1, R.[PortFrom], R.[PortTo]), ISNULL(CONVERT(varchar(5), R.[TakeOff]), ''),
               V.[Landing], IIF(R.[Direction] = 1, V.[Landing], ISNULL(CONVERT(varchar(5), R.[TakeOff]), '')),
               IIF(R.[Direction] = 1, DATEDIFF(MINUTE, '00:00', R.[Landing]) + R.[IsNextDay] * 1440,
                   DATEDIFF(MINUTE, '00:00', R.[TakeOff])), R.[BookingID], R.[BookingGuestID],
               IIF(@Family = 1 AND @Source = 1, LTRIM(CONCAT(P.[LastName], N' ', P.[FirstName])), N''),
               P.[NationalityID], R.[OperatorID], R.[Voucher], R.[HotelID], R.[TargetHotelID], G.[GeographicID],
               U.[GeographicID], R.[ClassID], R.[TransferTaskID], R.[PlanTime],
               -- Gece uçağının yolcusu bir gün önce alınır: alınış saati kalkıştan sonraysa gün öncekidir.
               IIF(R.[Direction] = 1 OR R.[PlanTime] IS NULL, NULL,
                   DATEADD(DAY, IIF(R.[PlanTime] > R.[TakeOff], -1, 0), R.[MoveDate])),
               L.[AirlineID], ISNULL(T.[TerminalID], L.[TerminalID]),
               IIF(R.[Direction] = 1, PT.[PortID], PF.[PortID]), IIF(R.[Direction] = 1, PF.[PortID], PT.[PortID]),
               IIF(R.[Direction] = 1, PF.[CountryID], PT.[CountryID]), R.[Notes], R.[Adult], R.[Child], R.[Infant],
               IIF(@Family = 2, R.[Male], IIF(P.[TitleID] = 13078, 1, 0)),
               IIF(@Family = 2, R.[Female], IIF(P.[TitleID] = 13079, 1, 0))
        FROM   #Raw AS R
               LEFT JOIN [booking].[BookingGuests] AS P
                      ON  P.[BookingGuestID] = R.[BookingGuestID]
                      AND @Family = 1
               CROSS APPLY (SELECT ISNULL(CONVERT(varchar(5), R.[Landing]) + IIF(R.[IsNextDay] = 1, ' +1', ''), '')
                                       AS [Landing]) AS V
               LEFT JOIN [common].[Hotels] AS H
                      ON H.[HotelID] = R.[HotelID]
               LEFT JOIN [system].[Geographics] AS G
                      ON  G.[GeographicID] = H.[SubRegionID]
                      AND G.[GeographicType] = 1115
               LEFT JOIN [system].[Geographics] AS U
                      ON  U.[GeographicID] = G.[UpperID]
                      AND U.[GeographicType] = 1114
               LEFT JOIN [operation].[TransferTasks] AS T
                      ON T.[TransferTaskID] = R.[TransferTaskID]
               LEFT JOIN #Airlines AS L
                      ON L.[FlightCode] = R.[FlightCode]
               LEFT JOIN #Ports AS PF
                      ON PF.[Code] = R.[PortFrom]
               LEFT JOIN #Ports AS PT
                      ON PT.[Code] = R.[PortTo]
        WHERE  @Source = 2
        OR    ((@FlightCode = '' OR LEFT(R.[FlightCode], LEN(@FlightCode)) = @FlightCode)
        AND    (@AllTerminals = 1
                OR ISNULL(T.[TerminalID], L.[TerminalID]) IN (SELECT X.[ID] FROM #Selected AS X
                                                              WHERE X.[Code] = 'Terminals'))
        AND    (@AllRoutes = 1
                OR T.[RouteID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Routes'))
        AND    (@AllAirports = 1 OR R.[Direction] = 3
                OR IIF(R.[Direction] = 1, PT.[PortID], PF.[PortID])
                   IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Airports'))
        AND    (@AllOperators = 1
                OR R.[OperatorID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Operators'))
        AND    (@AllAirlines = 1
                OR L.[AirlineID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Airlines'))
        AND    (@AllRegions = 1
                OR U.[GeographicID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Regions'))
        AND    (@AllSubRegions = 1
                OR G.[GeographicID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'SubRegions'))
        AND    (@AllHotels = 1
                OR EXISTS (SELECT 1 FROM #Selected AS X
                           WHERE X.[Code] = 'Hotels' AND X.[ID] IN (R.[HotelID], R.[TargetHotelID])))
        AND    (@AllClasses = 1
                OR R.[ClassID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Classes'))
        AND    (@AllCarriers = 1
                OR T.[CarrierID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Carriers'))
        AND    (@AllVehicleTypes = 1
                OR T.[VehicleTypeID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'VehicleTypes'))
        AND    (@AllTransferists = 1
                OR T.[TransferistID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Transferists')))
        OPTION (RECOMPILE);
    END;

    IF @Source = 2
        INSERT INTO #Tasks ([TransferTaskID])
        SELECT T.[TransferTaskID]
        FROM   [operation].[TransferTasks] AS T
        WHERE  T.[Active] = 1
        AND    T.[TaskDate] BETWEEN @DateFrom AND @DateTo
        AND   (@AllDirections = 1
               OR T.[TypeID] - 15800 IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Directions'))
        AND   (@AllAirports = 1 OR T.[TypeID] = 15803
               OR T.[AirportID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Airports'))
        AND   (@AllCarriers = 1
               OR T.[CarrierID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Carriers'))
        AND   (@AllVehicleTypes = 1
               OR T.[VehicleTypeID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'VehicleTypes'))
        AND   (@AllTransferists = 1
               OR T.[TransferistID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Transferists'))
        AND   (@AllRoutes = 1
               OR T.[RouteID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Routes'))
        AND   (@AllRegions = 1
               OR T.[RegionID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Regions'))
        AND   (@AllSubRegions = 1
               OR T.[SubRegionID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'SubRegions'))
        AND   (@AllClasses = 1
               OR T.[ClassID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Classes'))
        AND   (@AllTerminals = 1
               OR T.[TerminalID] IN (SELECT X.[ID] FROM #Selected AS X WHERE X.[Code] = 'Terminals'))
        -- Yolcusu kalmamış görev yalnızca Görevler'de görünür. Uçuş, operatör ve otel: en az bir yolcusu uyan görev,
        -- bütün yolcularıyla gelir.
        AND  ((@ReportID = 30001 AND @FlightCode = ''
               AND @AllOperators = 1 AND @AllHotels = 1)
               OR EXISTS (SELECT 1 FROM #Moves AS M
                          WHERE  M.[TransferTaskID] = T.[TransferTaskID]
                          AND   (@FlightCode = '' OR LEFT(M.[FlightCode], LEN(@FlightCode)) = @FlightCode)
                          AND   (@AllOperators = 1
                                 OR M.[OperatorID] IN (SELECT X.[ID] FROM #Selected AS X
                                                       WHERE X.[Code] = 'Operators'))
                          AND   (@AllHotels = 1
                                 OR EXISTS (SELECT 1 FROM #Selected AS X
                                            WHERE  X.[Code] = 'Hotels'
                                            AND    X.[ID] IN (M.[HotelID], M.[TargetHotelID])))))
        OPTION (RECOMPILE);

    /* Binlerce otelin dilli adını çözmek bir saniyeden uzun sürer: yalnızca rapora girenler okunur. Çakışan Oteller
       kendi otellerini satırları bulunca ekler (GetTransferListRows). */
    SELECT DISTINCT V.[HotelID]
    INTO   #Hotels
    FROM   #Moves AS M
           CROSS APPLY (VALUES (M.[HotelID]), (M.[TargetHotelID])) AS V ([HotelID])
    WHERE  V.[HotelID] IS NOT NULL;

    /* Seçim listeleri ve satırlardaki adlar. [IsChoice] 0: artık seçilemeyen (pasif) kayıt. Pas Transfer'i gönderen
       firma operatör yerine geçer; numarası eksilidir. */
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

    -- Görevlerde geçen karşılayıcı ve şoförler.
    SELECT 'Transferist' AS [Kind], V.[PersonID]
    INTO   #People
    FROM  (SELECT DISTINCT T.[TransferistID] AS [PersonID] FROM [operation].[TransferTasks] AS T) AS V
    WHERE  V.[PersonID] > 0
    UNION ALL
    SELECT 'Driver', V.[PersonID]
    FROM  (SELECT DISTINCT T.[DriverID] AS [PersonID] FROM [operation].[TransferTasks] AS T) AS V
    WHERE  V.[PersonID] > 0;

    INSERT INTO #Names ([Kind], [ID], [Code], [Name], [Sort], [IsChoice])
    SELECT X.[Kind], X.[ID], X.[Code],
           LEFT(COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), NULLIF(X.[Text], N''), X.[Code]), 400),
           X.[Sort], X.[IsChoice]
    FROM  (SELECT 'Operator' AS [Kind], O.[OperatorID] AS [ID],
                  ISNULL(CONVERT(nvarchar(100), O.[OperatorCode]), N'') AS [Code], O.[OperatorName] AS [Json],
                  CONVERT(nvarchar(400), N'') AS [Text], 0 AS [Sort],
                  IIF(O.[Active] = 1 AND O.[Status] = 1, 1, 0) AS [IsChoice]
           FROM   [common].[Operators] AS O
           UNION ALL
           SELECT K.[Kind], IIF(K.[Kind] = 'Operator', -C.[CompanyID], C.[CompanyID]), N'', N'',
                  CONVERT(nvarchar(400), C.[CompanyName]), 0, IIF(C.[Active] = 1 AND C.[Status] = 1, 1, 0)
           FROM   [common].[Company] AS C
                  CROSS JOIN (VALUES ('Carrier'), ('Airline'), ('Operator')) AS K ([Kind])
           WHERE (K.[Kind] = 'Carrier' AND C.[Category] = 5)
           OR    (K.[Kind] = 'Airline' AND C.[Category] = 6)
           OR    (K.[Kind] = 'Operator' AND EXISTS (SELECT 1 FROM [booking].[Bookings] AS B
                                                    WHERE B.[CompanyID] = C.[CompanyID]))
           UNION ALL
           SELECT 'Hotel', H.[HotelID], ISNULL(CONVERT(nvarchar(100), H.[HotelCode]), N''), H.[HotelName], N'', 0,
                  IIF(EXISTS (SELECT 1 FROM [booking].[BookingRooms] AS R WHERE R.[HotelID] = H.[HotelID]), 1, 0)
           FROM   [common].[Hotels] AS H
           WHERE  @ReportID = 0
           OR     H.[HotelID] IN (SELECT U.[HotelID] FROM #Hotels AS U)
           UNION ALL
           SELECT CASE G.[GeographicType] WHEN 1114 THEN 'Region' WHEN 1115 THEN 'SubRegion' WHEN 1117 THEN 'Route'
                                          ELSE 'Terminal' END, G.[GeographicID],
                  ISNULL(CONVERT(nvarchar(100), G.[GeographicCode]), N''), G.[GeographicName], N'', 0,
                  IIF(G.[Active] = 1 AND G.[Status] = 1
                      AND (G.[GeographicType] IN (1117, 1120)
                           OR G.[GeographicID] IN (SELECT V.[ID]
                                                   FROM   [common].[Hotels] AS H
                                                          INNER JOIN [system].[Geographics] AS A
                                                                  ON A.[GeographicID] = H.[SubRegionID]
                                                          CROSS APPLY (VALUES (A.[GeographicID]), (A.[UpperID]))
                                                                      AS V ([ID]))), 1, 0)
           FROM   [system].[Geographics] AS G
           WHERE  G.[GeographicType] IN (1114, 1115, 1117, 1120)
           UNION ALL
           SELECT 'Airport', G.[GeographicID], N'', N'', CONVERT(nvarchar(400), G.[GeographicCode]), 0, 1
           FROM   [system].[Geographics] AS G
           WHERE  G.[GeographicType] = 1116
           AND    G.[GeographicID] IN (SELECT T.[AirportID] FROM [operation].[TransferTasks] AS T)
           UNION ALL
           SELECT K.[Kind], P.[PersonID], N'', N'', CONVERT(nvarchar(400), P.[Name]), 0,
                  IIF(P.[Active] = 1 AND P.[Status] = 1, 1, 0)
           FROM   [operation].[Persons] AS P
                  INNER JOIN #People AS K
                          ON K.[PersonID] = P.[PersonID]
           UNION ALL
           SELECT 'VehicleType', O.[OperationID], N'', O.[Name], N'', IIF(O.[Order] = 0, 999, O.[Order]),
                  IIF(O.[Active] = 1 AND O.[Status] = 1, 1, 0)
           FROM   [operation].[Operations] AS O
           WHERE  O.[Types] = 1633
           UNION ALL
           SELECT 'Vehicle', V.[VehiclesID], N'', N'', CONVERT(nvarchar(400), V.[Code]), 0, 0
           FROM   [operation].[Vehicles] AS V
           UNION ALL
           SELECT O.[Kind], O.[ID], N'', T.[CaptionName], IIF(@Language = 'TR', O.[TextTR], O.[TextEN]), O.[ID], 1
           FROM   [operation].[TransferReportOptions]() AS O
                  LEFT JOIN [system].[Captions] AS T
                         ON T.[CaptionID] = O.[CaptionID]) AS X
           OUTER APPLY [system].[CaptionTexts](X.[Json], @Language) AS N
    WHERE  @ReportID > 0
    OR     X.[IsChoice] = 1
    OPTION (RECOMPILE);

    IF @ReportID = 0
    BEGIN
        WITH Definitions AS
        (
            SELECT D.*
            FROM   [operation].[TransferReportDefinitions]() AS D
                   INNER JOIN [system].[ReportCatalog] AS C
                           ON  C.[ReportID] = D.[ReportID]
                           AND C.[Active] = 1
            WHERE  D.[Type] = @Type
        ),
        Periods AS
        (
            SELECT V.[Period], V.[DateFrom], V.[DateTo]
            FROM  (SELECT DATEADD(DAY, -(DATEDIFF(DAY, '19000101', @Today) % 7), @Today) AS [Monday]) AS W
                  CROSS APPLY (VALUES ('T', @Today, @Today), ('W', DATEADD(DAY, -6, @Today), @Today),
                                      ('N', @Today, DATEADD(DAY, 6, @Today)),
                                      ('C', W.[Monday], DATEADD(DAY, 6, W.[Monday])),
                                      ('M', DATEFROMPARTS(YEAR(@Today), MONTH(@Today), 1), @Today))
                              AS V ([Period], [DateFrom], [DateTo])
        ),
        Filters AS
        (
            SELECT D.[ReportID], D.[Order], P.[DateFrom], P.[DateTo], CONVERT(int, J.[key]) AS [No],
                   IIF(J.[value] LIKE N'%!', 1, 0) AS [IsRequired], F.[FilterKey], F.[Kind], F.[CaptionID], F.[TextEN],
                   F.[TextTR]
            FROM   Definitions AS D
                   INNER JOIN Periods AS P
                           ON P.[Period] = D.[Period] COLLATE DATABASE_DEFAULT
                   CROSS APPLY OPENJSON(N'["' + REPLACE(D.[Filters], ',', '","') + N'"]') AS J
                   INNER JOIN [operation].[TransferReportFilters]() AS F
                           ON F.[FilterKey] = REPLACE(J.[value], N'!', N'') COLLATE DATABASE_DEFAULT
        )
        SELECT L.[Kind], L.[ReportID], L.[ID], L.[Code], L.[Name], L.[GroupName], L.[Format], L.[Width], L.[IsRequired],
               L.[Value]
        FROM  (SELECT 1 AS [Part], 'Report' AS [Kind], D.[ReportID], D.[ReportID] AS [ID],
                      CONVERT(nvarchar(100), C.[ReportCode]) AS [Code],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                               NULLIF(IIF(@Language = 'TR', D.[NameTR], D.[NameEN]), N''), C.[Caption]) AS [Name],
                      IIF(@Language = 'TR', D.[GroupTR], D.[GroupEN]) AS [GroupName], '' AS [Format], 0 AS [Width],
                      0 AS [IsRequired],
                      IIF(D.[ReportID] IN (SELECT P.[ReportID] FROM [operation].[TransferReportPrints]() AS P),
                          N'Print', N'') AS [Value], D.[Order] AS [Sort]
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
                      CASE F.[FilterKey]
                          WHEN 'Groupings' THEN CASE F.[ReportID] WHEN 30012 THEN N'[1,2]' WHEN 30013 THEN N'[6]'
                                                                  WHEN 30021 THEN N'[5]' ELSE N'[2]' END
                          WHEN 'TaskGroupings' THEN IIF(F.[ReportID] = 30007, N'[13]', N'[12]')
                          WHEN 'DateFrom' THEN CONVERT(nvarchar(10), F.[DateFrom], 23)
                          WHEN 'DateTo' THEN CONVERT(nvarchar(10), F.[DateTo], 23)
                          ELSE N'' END, F.[Order] * 100 + F.[No]
               FROM   Filters AS F
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = F.[CaptionID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
               UNION ALL
               SELECT 3, 'Column', D.[ReportID], CONVERT(int, J.[key]) + 1, F.[FieldKey],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                               IIF(@Language = 'TR', F.[TextTR], F.[TextEN])),
                      N'', F.[Format], F.[Width], 0, N'', D.[Order] * 100 + CONVERT(int, J.[key])
               FROM   Definitions AS D
                      CROSS APPLY OPENJSON(N'["' + REPLACE(D.[Fields], ',', '","') + N'"]') AS J
                      INNER JOIN [operation].[TransferReportFields]() AS F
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

    -- Limanlar ve ülkeler yalnızca gruplamada görünür; liman koduyla yazılır.
    IF @Family = 2 AND @Source > 0
        INSERT INTO #Names ([Kind], [ID], [Code], [Name], [Sort], [IsChoice])
        SELECT X.[Kind], G.[GeographicID], N'',
               IIF(X.[Kind] = 'Port', ISNULL(CONVERT(nvarchar(400), G.[GeographicCode]), N''),
                   LEFT(COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), G.[GeographicCode], N''), 400)),
               0, 0
        FROM  (SELECT 'Port' AS [Kind], P.[PortID] AS [ID] FROM #Ports AS P
               UNION
               SELECT 'Port', A.[ID] FROM #Names AS A WHERE A.[Kind] = 'Airport'
               UNION
               SELECT 'Country', P.[CountryID] FROM #Ports AS P) AS X
               INNER JOIN [system].[Geographics] AS G
                       ON G.[GeographicID] = X.[ID]
               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N;

    IF JSON_VALUE(@Filters, '$.Print') = N'1'
        EXECUTE [operation].[GetTransferPrintRows] @ReportID, @Language, @DateFrom, @DateTo, @Skip, @Size;
    ELSE IF @Family = 1
        EXECUTE [operation].[GetTransferListRows] @ReportID, @Language, @DateFrom, @DateTo, @Skip, @Size;
    ELSE
        EXECUTE [operation].[GetTransferFigureRows] @ReportID, @Skip, @Size;
END
GO

/* Kontrol: menü kayıtları ve yetki satırları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = S.[SystemID] AND G.[Active] = 1) AS [Grants]
FROM   [system].[System] AS S
WHERE  S.[SystemID] IN (10330, 10334, 12265, 12266, 12267, 12268)
ORDER BY S.[SystemID];
GO
