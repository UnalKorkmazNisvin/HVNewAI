/* ============================================================================
   HappyVerse - [system].[EntityFormID]: tablo + tür -> form numarası (tek tanım)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Numaralı script'lerin TAMAMINDAN SONRA çalışır
   (R = repeatable; HVApiServer\Tools\RunSql.ps1 her çalıştırmada uygular).

   Neden ayrı dosya (11.12.2026): Fonksiyon daha önce 17 modül script'inde baştan yazılıyordu. Eski bir
   script yeniden çalışınca sonraki modüllerin satırları siliniyor, o ekranlar 403 alıyordu. Artık fonksiyon
   yalnızca burada tanımlıdır; numaralı script'ler onu oluşturmaz ve değiştirmez.
     - Yeni ekran: satır buraya ve HVDesktop uFormPages.C_PAGES listesine eklenir
       (HVTests TestFormPagesContract ikisini karşılaştırır).
     - 007, fonksiyon yoksa boş gövdeli bir taslak oluşturur; bu dosya onu tam tanımla değiştirir.
   Kural (05.12.2026 kararı, değişmedi): türün kendi satırı varsa o, yoksa tablonun Type = 0 satırı;
   hiçbiri yoksa 0 (işlem kapalı). Satırlar 069_excursion_cocktails.sql'deki son tanımdan alınmıştır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER FUNCTION [system].[EntityFormID]
(
    @Entity varchar(40),
    @Type   int
)
RETURNS int
AS
BEGIN
    RETURN ISNULL((SELECT TOP (1) V.[FormID]
                   FROM  (VALUES
                     ('AirportRegions', 0, 12260),          -- Airport Region Settings (Sql\056)
                     ('Bookings', 0, 10292),                -- Reservations (Sql\132)
                     ('Bookings', 1, 10293),                -- Reservations Monitor: aynı ekran, toplu işlemlerle
                     ('Bookings', 2, 10294),                -- Reservation Entry: aynı ekran, yeni kayıtla
                     ('Captions', 0, 10463),
                     ('Captions', 1003, 11300),
                     ('Captions', 1005, 11301),
                     ('Channels', 0, 10228),
                     ('Channels', 1, 10221),
                     ('Channels', 2, 10222),
                     ('Channels', 3, 11242),
                     ('Cocktails', 0, 10210),               -- Cocktail Times: rehberin otel kokteyl saatleri (Sql\069)
                     ('Cocktails', 1, 10323),               -- Cocktail Hours (Operations > Tours): aynı ekran (Sql\069)
                     ('Commons', 0, 11220),
                     ('Commons', 1141, 10491),
                     ('Commons', 1143, 10487),
                     ('Commons', 1144, 10492),
                     ('Commons', 1151, 11221),
                     ('Commons', 1152, 11222),
                     ('Commons', 1153, 11223),
                     ('Commons', 1154, 11224),
                     ('Commons', 1155, 11225),
                     ('Commons', 1156, 11226),
                     ('Commons', 1157, 11227),
                     ('Commons', 1158, 11228),
                     ('Commons', 1159, 10236),
                     ('Commons', 1171, 11230),
                     ('Commons', 1172, 11231),
                     ('Commons', 1173, 11232),
                     ('Commons', 1174, 11233),
                     ('Commons', 1175, 11234),
                     ('Commons', 1176, 11235),
                     ('Commons', 1177, 11236),
                     ('Commons', 1178, 11237),
                     ('Commons', 1179, 11238),
                     ('Commons', 1191, 12041),
                     ('Commons', 1192, 12042),
                     ('Commons', 1193, 11931),
                     ('Commons', 1194, 11932),
                     ('Commons', 1195, 11239),
                     ('Commons', 1196, 11240),
                     ('Commons', 1197, 11241),
                     ('Compania', 0, 10484),
                     ('Company', 0, 10484),
                     ('Company', 5, 11248),
                     ('Company', 6, 11253),
                     ('Company', 7, 10209),
                     ('Contacts', 0, 10218),
                     ('Contacts', 1, 10219),
                     ('AllotmentActionItems', 0, 10247),    -- kontenjan ve satış durumu (Sql\107)
                     ('AllotmentActions', 0, 10247),
                     ('ContractActionCombos', 0, 10244),    -- kontratın aksiyonları (Sql\102)
                     ('ContractActionOperators', 0, 10244),
                     ('ContractActionPayments', 0, 10244),
                     ('ContractActionRooms', 0, 10244),
                     ('ContractActions', 0, 10244),
                     ('ContractActions', 1, 10245),         -- Special Offers
                     ('ContractCancellations', 0, 10240),   -- kontratın alt tabloları (Sql\093)
                     ('ContractPeriods', 0, 10242),         -- kontratın dönemleri (Sql\096)
                     ('ContractRatePaxes', 0, 10243),       -- kombinasyon fiyatları (Sql\099)
                     ('ContractRates', 0, 10243),           -- oda x dönem fiyatları (Sql\099)
                     ('ContractReportCenter', 0, 10248),    -- Kontrat Raporları (Sql\147)
                     ('ContractRevisions', 0, 10240),
                     ('ContractRoomPaxes', 0, 10241),       -- kontrat odalarının kombinasyonları
                     ('ContractRooms', 0, 10241),           -- kontratın odaları (Sql\096)
                     ('ContractRoomShares', 0, 10241),      -- odaların operatör payları
                     ('Contracts', 0, 10240),               -- Contract Entry (Sql\093)
                     ('Contracts', 1, 10239),               -- Contract Monitor: yalnızca okuma
                     ('Contracts', 2, 10242),               -- aynı ekran, Periods sekmesiyle
                     ('Contracts', 3, 10241),               -- aynı ekran, Rooms sekmesiyle
                     ('Contracts', 4, 10243),               -- aynı ekran, Rates sekmesiyle
                     ('Contracts', 5, 10244),               -- aynı ekran, Actions sekmesiyle (Sql\102)
                     ('Contracts', 6, 10245),               -- aynı sekme, yalnızca Special Offer
                     ('Contracts', 7, 10247),               -- aynı ekran, Yield sekmesiyle (Sql\107)
                     ('ContractShares', 0, 10240),
                     ('Defaults', 0, 12293),                -- Operation Defaults (Sql\058)
                     ('EdfContracts', 0, 10249),            -- EDF & Giata Control (Sql\146)
                     ('EdfHotels', 0, 10249),
                     ('Events', 0, 10230),
                     ('Events', 1, 10212),
                     ('Events', 2, 10213),
                     ('Events', 3, 10214),
                     ('Events', 4, 10215),
                     ('ExcursionDetails', 0, 10204),        -- Tour Details: turun hizmetleri (Sql\065)
                     ('Excursions', 0, 10198),
                     ('Excursions', 10402, 10199),
                     ('Excursions', 10403, 10201),
                     ('Excursions', 10404, 10202),
                     ('Excursions', 10409, 10203),
                     ('Financials', 0, 11213),
                     ('Financials', 1131, 11214),
                     ('Financials', 1132, 11215),
                     ('Financials', 1133, 11216),
                     ('Financials', 1134, 11217),
                     ('Financials', 1135, 11218),
                     ('Financials', 1136, 11936),
                     ('Financials', 1137, 12046),
                     ('Flights', 1614, 11254),              -- Flight Codes (Sql\054)
                     ('GuideHotels', 0, 10207),             -- Guides Hotels: rehber dönemleri ve otelleri (Sql\067)
                     ('Geographics', 0, 11200),
                     ('Geographics', 1111, 11201),
                     ('Geographics', 1112, 11202),
                     ('Geographics', 1113, 11203),
                     ('Geographics', 1114, 11204),
                     ('Geographics', 1115, 11205),
                     ('Geographics', 1116, 11206),
                     ('Geographics', 1117, 11207),
                     ('Geographics', 1118, 11208),
                     ('Geographics', 1119, 11209),
                     ('Geographics', 1120, 11210),
                     ('Geographics', 1121, 11211),
                     ('Geographics', 1122, 11212),
                     ('Geographics', 1123, 12044),
                     ('Geographics', 1124, 12261),
                     ('HotelFactsheetFiles', 0, 10190),     -- FactSheet ve alt tabloları (Sql\091)
                     ('HotelFactsheetItems', 0, 10190),
                     ('HotelFactsheetRooms', 0, 10190),
                     ('HotelFactsheets', 0, 10190),
                     ('HotelFiles', 0, 10183),              -- otel dosyaları (Sql\049)
                     ('Hotels', 0, 10183),                  -- Hotels (liste; 10181 dashboard)
                     ('Library', 0, 10463),
                     ('Lists', 0, 10220),
                     ('MappsBoard', 0, 10185),
                     ('MappsHotel', 0, 10186),
                     ('MappsRoom', 0, 10187),
                     ('Notes', 0, 10232),
                     ('Notes', 1, 10490),
                     ('Notes', 2, 10460),
                     ('Notes', 3, 10456),
                     ('NotificationSettings', 0, 10170),
                     ('Notifications', 0, 10211),
                     ('OperationTasks', 1, 10327),          -- Transfer operasyonu: Operasyon Monitör (Sql\157)
                     ('OperationTasks', 2, 10328),          -- Transfer operasyonu: Transfer Monitor (Sql\157)
                     ('OperationTasks', 3, 10329),          -- Transfer operasyonu: Uçak İşlemleri (Sql\157)
                     ('OperationTasks', 4, 12250),          -- Transfer operasyonu: Uçuşlar (Sql\157)
                     ('OperationTasks', 5, 12251),          -- Transfer operasyonu: Transfer Detayı (Sql\157)
                     ('OperationTasks', 6, 10331),          -- Transfer operasyonu: Diğer Transferler (Sql\157)
                     ('OperationPlans', 1, 12247),          -- Transfer operasyonu: Transfer Planlama (Sql\159)
                     ('OperationPlans', 2, 12249),          -- Transfer operasyonu: İkili Planlama (Sql\159)
                     ('OperationPlans', 3, 12252),          -- Transfer operasyonu: Ara Transferler (Sql\159)
                     ('Operations', 1611, 11251),           -- Aircraft Brands (Sql\051; operasyon sözlüğü)
                     ('Operations', 1612, 11252),           -- Aircraft Models
                     ('Operations', 1631, 11244),           -- Vehicle Brands
                     ('Operations', 1632, 11245),           -- Vehicle Models
                     ('Operations', 1633, 11246),           -- Vehicle Types
                     ('Operations', 1634, 11247),           -- Vehicle Fuel Types
                     ('Operators', 0, 10174),               -- Tour Operators (liste; 10172 dashboard)
                     ('Parameters', 0, 10226),              -- Operational Settings (Sql\055)
                     ('PickUpTimes', 0, 10205),             -- Pick Up Times: tur alış saatleri (Sql\066)
                     ('Persons', 0, 12241),
                     ('Persons', 10345, 10206),
                     ('Persons', 10346, 10206),
                     ('Persons', 10347, 12241),
                     ('Persons', 10348, 12242),
                     ('RecordNotes', 101, 10183),           -- kayda bağlı notlar (Sql\048): otel
                     ('RecordNotes', 103, 10183),
                     ('RecordNotes', 201, 10174),           -- operatör
                     ('RecordNotes', 203, 10174),
                     ('Regions', 0, 12248),                 -- Region Combinations (Sql\053)
                     ('Rooms', 0, 10184),
                     ('RouteHotels', 0, 10225),             -- Hotel Settings (Sql\057)
                     ('RouteHotels', 101, 10224),           -- Rota Ayarları: oteller (Sql\060)
                     ('RouteHotels', 103, 12260),           -- Havaalanı Bölge Ayarları: oteller (Sql\059)
                     ('RouteRegions', 0, 10224),            -- Route Settings (Sql\057)
                     ('RouteRegions', 101, 10224),          -- Rota Ayarları: bölgeler (Sql\060)
                     ('RouteRegions', 103, 12260),          -- Havaalanı Bölge Ayarları: bölgeler (Sql\059)
                     ('RouteSubRegions', 0, 12295),         -- Route Sub Region Settings (Sql\058)
                     ('RouteSubRegions', 101, 10224),       -- Rota Ayarları: alt bölgeler (Sql\060)
                     ('RouteSubRegions', 103, 12260),       -- Havaalanı Bölge Ayarları: alt bölgeler (Sql\059)
                     ('Stops', 0, 10208),                   -- Sales Parameters: tur x gün satış durdurma (Sql\068)
                     ('SubRegions', 0, 12248),              -- Bölge Kombinasyonları: alt bölge tablosu (Sql\062)
                     ('System', 0, 10464),
                     ('System', 1011, 11302),
                     ('System', 1012, 11303),
                     ('System', 1013, 11304),
                     ('System', 1014, 11305),
                     ('System', 1021, 10473),
                     ('Tasks', 0, 10231),
                     ('Tasks', 1, 10216),
                     ('Tasks', 2, 10488),
                     ('Tasks', 3, 10485),
                     ('Tasks', 4, 10486),
                     ('TicketBooklets', 0, 10320),          -- Bilet koçanları (Sql\152)
                     ('TicketPlans', 0, 10319),             -- Biletlerin transfer planı (Sql\154)
                     ('TicketSales', 0, 10318),             -- Tur satışları: Satış (Sql\152)
                     ('TicketSales', 1, 10317),             -- Tur satışları: Turlar Gezgini (Sql\152)
                     ('TourContracts', 1, 10254),           -- Tur alış kontratları ve fiyatları (Sql\150)
                     ('TourContracts', 2, 10257),           -- Tur satış kontratları ve fiyatları (Sql\150)
                     ('TourDayLocks', 0, 10319),            -- Tur günü kilitleri (Sql\154)
                     ('TourReportCenter', 0, 10324),        -- Turlar: Raporlar (Sql\156)
                     ('TourReportCenter', 1, 10321),        -- Turlar: İstatistikler (Sql\156)
                     ('TourReportCenter', 2, 10322),        -- Turlar: Fiyat Kontrol (Sql\156)
                     ('TourReportCenter', 3, 12270),        -- Turlar: Maliyet Fiyatları (Sql\156)
                     ('TourReportCenter', 4, 12271),        -- Turlar: Transfer Fiyatları (Sql\156)
                     ('TourReportCenter', 5, 12272),        -- Turlar: Maliyet Kontrol (Sql\156)
                     ('TourReportCenter', 6, 12273),        -- Turlar: Satış Performansları (Sql\156)
                     ('TourReportCenter', 7, 12275),        -- Turlar: Satış Fiyatları (Sql\156)
                     ('TransferReportCenter', 0, 10334),    -- Transfer operasyonu: Raporlar (Sql\161)
                     ('TransferReportCenter', 1, 12265),    -- Transfer operasyonu: Çakışan Uçaklar (Sql\161)
                     ('TransferReportCenter', 2, 12266),    -- Transfer operasyonu: Çakışan Oteller (Sql\161)
                     ('TransferReportCenter', 3, 12267),    -- Transfer operasyonu: Görevsizler (Sql\161)
                     ('TransferReportCenter', 4, 12268),    -- Transfer operasyonu: Özel Misafirler (Sql\161)
                     ('TransferReportCenter', 5, 10330),    -- Transfer operasyonu: İstatistikler (Sql\161)
                     ('TransferTasks', 0, 10319),           -- Tur transferlerinin araç görevleri (Sql\154)
                     ('Users', 0, 10475),
                     ('Users', 1031, 10475),
                     ('Users', 1032, 10477),
                     ('Users', 1033, 10478),
                     ('UsersGrants', 0, 10475),
                     ('UsersGrants', 1021, 10474),
                     ('UsersGrants', 1031, 10476),
                     ('Vehicles', 0, 11249),                -- Vehicles (Sql\052; tek ekran)
                     ('YieldNotes', 0, 10247)               -- Yield notları (Sql\124)
                         ) AS V ([Entity], [Type], [FormID])
                   WHERE  V.[Entity] = @Entity
                   AND    V.[Type] IN (ISNULL(@Type, 0), 0)
                   ORDER BY V.[Type] DESC), 0);
END
GO

