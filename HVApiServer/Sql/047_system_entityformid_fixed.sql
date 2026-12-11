/* ============================================================================
   HappyVerse - [system].[EntityFormID]: sabit eşleme, [system].[EntityForms] devre dışı (05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER).

   Kullanıcı kararı 05.12.2026: menü ve ekranlar yalnızca [system].[System] (modüller 1012, formlar 1013)
   kayıtlarından kurulur; [system].[EntityForms] tablosu kullanılmaz. İstemci tabloyu zaten okumuyordu
   (HVDesktop uFormPages.C_PAGES). Sunucuda tek bağımlılık yetki kontrolüydü: [system].[RequireGrant] formu
   bu fonksiyondan alır. Eşleme artık burada sabittir; tablo silinmez, yalnızca okunmaz ve yazılmaz.
     - Değerler 05.12.2026'daki tablo satırlarıdır (114 satır), şu farklarla:
       Operators -> 10174, Hotels -> 10183. Order = 0 kayıtlar (10172, 10181) modülün dashboard'u ve grup
       başlığıdır, ekran açmaz (kullanıcı kararı 05.12.2026).
     - Yeni ekran: satır buraya ve uFormPages.C_PAGES listesine eklenir.
     - 'EntityForms' satırı alınmadı: System > Entities ekranı ve tablonun yordamları kapalıdır (0).
     - 'RecordNotes' tabloda yoktu (Sql\048, kayda bağlı notlar): tür = NotesType, form = sahibin listesi.
     - 007 bu fonksiyonu yalnızca yoksa (boş gövdeyle) oluşturur; 007 yeniden çalışırsa bu tanım ezilmez.
   Kural değişmedi: türün kendi satırı varsa o, yoksa tablonun Type = 0 satırı; hiçbiri yoksa 0 (işlem kapalı).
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
                     ('Captions', 0, 10463),
                     ('Captions', 1003, 11300),
                     ('Captions', 1005, 11301),
                     ('Channels', 0, 10228),
                     ('Channels', 1, 10221),
                     ('Channels', 2, 10222),
                     ('Channels', 3, 11242),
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
                     ('Events', 0, 10230),
                     ('Events', 1, 10212),
                     ('Events', 2, 10213),
                     ('Events', 3, 10214),
                     ('Events', 4, 10215),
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
                     ('Notifications', 0, 10211),
                     ('NotificationSettings', 0, 10170),
                     ('Operators', 0, 10174),               -- Tour Operators (liste; 10172 dashboard)
                     ('Persons', 0, 12241),
                     ('Persons', 10345, 10206),
                     ('Persons', 10346, 10206),
                     ('Persons', 10347, 12241),
                     ('Persons', 10348, 12242),
                     ('RecordNotes', 101, 10183),           -- kayda bağlı notlar (Sql\048): otel
                     ('RecordNotes', 103, 10183),
                     ('RecordNotes', 201, 10174),           -- operatör
                     ('RecordNotes', 203, 10174),
                     ('Rooms', 0, 10184),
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
                     ('Users', 0, 10475),
                     ('Users', 1031, 10475),
                     ('Users', 1032, 10477),
                     ('Users', 1033, 10478),
                     ('UsersGrants', 0, 10475),
                     ('UsersGrants', 1021, 10474),
                     ('UsersGrants', 1031, 10476)
                         ) AS V ([Entity], [Type], [FormID])
                   WHERE  V.[Entity] = @Entity
                   AND    V.[Type] IN (ISNULL(@Type, 0), 0)
                   ORDER BY V.[Type] DESC), 0);
END
GO

/* Kontrol: birkaç eşleme (beklenen 10183, 10174, 10187, 10183, 0). */
SELECT [system].[EntityFormID]('Hotels', 0)        AS [Hotels],
       [system].[EntityFormID]('Operators', 0)     AS [Operators],
       [system].[EntityFormID]('MappsRoom', 0)     AS [MappsRoom],
       [system].[EntityFormID]('RecordNotes', 101) AS [RecordNotes101],
       [system].[EntityFormID]('Unknown', 0)       AS [Unknown];
GO
