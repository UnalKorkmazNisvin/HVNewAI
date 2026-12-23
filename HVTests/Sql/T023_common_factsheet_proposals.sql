/* ============================================================================
   HappyVerse - SQL kabul testi T023: FactSheet önerileri ([common].[HotelFactsheetProposals], Sql\092)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T023_common_factsheet_proposals.sql
   Kapsam:
     - [common].[FactsheetProposalHeader / Items / Rooms]: JSON'dan satır; boş, bozuk ve aralık dışı değerler
     - [common].[FactsheetNamesSimilar]: aynı olanağın farklı yazılmış adları
     - Crud / Start yordamları : geçersiz Request 400; yetkisiz kullanıcı 403
     - Get yordamları          : yetkisiz kullanıcı 403
     - [system].[EntityFormID] : HotelFactsheets = 10190 (R001 çalışmış olmalı)
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);

DECLARE @Number  int;
DECLARE @Message nvarchar(4000);
DECLARE @Content nvarchar(max) = N'{
  "document": {"HotelName": "Sea Hotel", "Concept": "Ultra All Inclusive", "TotalRooms": "508", "DateFrom": "2027-04-01", "DateTo": "2027-10-31"},
  "rooms": [
    {"RoomName": "Family Room", "RoomCount": "80", "Area": "45.5", "MaxPax": "4", "Beds": "", "ViewID": 0, "Notes": "", "PageNo": "2", "Quote": ""},
    {"RoomName": " ", "RoomCount": "1", "Area": "", "MaxPax": "", "Beds": "", "ViewID": 0, "Notes": "", "PageNo": "", "Quote": ""}],
  "items": [
    {"Section": 4, "FeatureID": 0, "FeeType": 1, "Reservation": 0, "ItemName": "Infinity Pool", "Quantity": "1", "TimeFrom": "08:00", "TimeTo": "24:00",
     "DateFrom": "", "DateTo": "", "Area": "1250", "DepthFrom": "1.6", "DepthTo": "1.4", "Capacity": "", "AgeFrom": "", "AgeTo": "", "Condition": "", "PageNo": "7", "Quote": "q"},
    {"Section": 9, "FeatureID": -5, "FeeType": 7, "Reservation": 2, "ItemName": "Kids Club", "Quantity": "many", "TimeFrom": "morning", "TimeTo": "",
     "DateFrom": "2027-02-30", "DateTo": "", "Area": "", "DepthFrom": "", "DepthTo": "", "Capacity": "", "AgeFrom": "12", "AgeTo": "4", "Condition": "", "PageNo": "", "Quote": ""},
    {"Section": 1, "FeatureID": 0, "FeeType": 0, "Reservation": 0, "ItemName": "", "Quantity": "", "TimeFrom": "", "TimeTo": "",
     "DateFrom": "", "DateTo": "", "Area": "", "DepthFrom": "", "DepthTo": "", "Capacity": "", "AgeFrom": "", "AgeTo": "", "Condition": "", "PageNo": "", "Quote": ""}]}';

/* ---------- JSON ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Header values', N'Ultra All Inclusive|508|2027-04-01|2027-10-31', H.[Text],
       IIF(H.[Text] = N'Ultra All Inclusive|508|2027-04-01|2027-10-31', 1, 0)
FROM  (SELECT CONCAT(D.[Concept], N'|', D.[TotalRooms], N'|', CONVERT(varchar(10), D.[DateFrom], 23), N'|',
                     CONVERT(varchar(10), D.[DateTo], 23)) AS [Text]
       FROM   [common].[FactsheetProposalHeader](@Content) AS D) AS H;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Season range: ', V.[Name]), V.[Expected], X.[Text], IIF(X.[Text] = V.[Expected], 1, 0)
FROM  (VALUES (N'summer', N'{"document":{"Season":"Summer 2026","SeasonKind":"summer","SeasonYear":"2026"}}', N'2026-06-01|2026-08-31'),
              (N'winter', N'{"document":{"Season":"Winter 2026/27","SeasonKind":"Winter","SeasonYear":"2026"}}', N'2026-12-01|2027-02-28'),
              (N'year without a kind', N'{"document":{"Season":"2027","SeasonKind":"","SeasonYear":"2027"}}', N'2027-01-01|2027-12-31'),
              (N'printed dates win', N'{"document":{"SeasonKind":"summer","SeasonYear":"2026","DateFrom":"2027-04-01","DateTo":"2027-10-15"}}',
                                     N'2027-04-01|2027-10-15'),
              (N'no usable year', N'{"document":{"Season":"Summer","SeasonKind":"summer","SeasonYear":"26"}}', N'|'),
              (N'older reading without a season', N'{"document":{"HotelName":"Sea Hotel"}}', N'|')) AS V ([Name], [Json], [Expected])
       CROSS APPLY (SELECT CONCAT(CONVERT(varchar(10), D.[SeasonFrom], 23), N'|', CONVERT(varchar(10), D.[SeasonTo], 23)) AS [Text]
                    FROM   [common].[FactsheetProposalHeader](V.[Json]) AS D) AS X;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'Similar names: ', V.[NameA], N' / ', V.[NameB]), V.[Expected], S.[Similar], IIF(S.[Similar] = V.[Expected], 1, 0)
FROM  (VALUES (N'Mini Bar Services', N'Mini-bar', 1),
              (N'Minibar', N'MINI BAR', 1),
              (N'Golf transfer service', N'Transfer service to Antalya Golf Club', 1),
              (N'Chess, Okey and Card Games', N'Chess', 1),
              (N'Beach Bar', N'Pool Bar', 0),
              (N'Tennis Court 1', N'Tennis Court 2', 0),
              (N'', N'Sauna', 0)) AS V ([NameA], [NameB], [Expected])
       CROSS APPLY [common].[FactsheetNamesSimilar](V.[NameA], V.[NameB]) AS S;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Invalid JSON gives an empty header and no rows', N'1 / 0 / 0', C.[Text], IIF(C.[Text] = N'1 / 0 / 0', 1, 0)
FROM  (SELECT CONCAT((SELECT COUNT(*) FROM [common].[FactsheetProposalHeader](N'x') AS H WHERE H.[Concept] = N''), N' / ',
                     (SELECT COUNT(*) FROM [common].[FactsheetProposalRooms](N'x')), N' / ',
                     (SELECT COUNT(*) FROM [common].[FactsheetProposalItems](N'x'))) AS [Text]) AS C;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Rooms: a row without a name is left out', N'R0|80|45.50|4', ISNULL(R.[Text], N''), IIF(R.[Text] = N'R0|80|45.50|4', 1, 0)
FROM  (SELECT STRING_AGG(CONCAT(X.[RowKey], N'|', X.[RoomCount], N'|', X.[Area], N'|', X.[MaxPax]), N';') AS [Text]
       FROM   [common].[FactsheetProposalRooms](@Content) AS X) AS R;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Items: a row without a name and a feature is left out', N'I0,I1', ISNULL(I.[Text], N''), IIF(I.[Text] = N'I0,I1', 1, 0)
FROM  (SELECT STRING_AGG(X.[RowKey], ',') WITHIN GROUP (ORDER BY X.[RowNo]) AS [Text]
       FROM   [common].[FactsheetProposalItems](@Content) AS X) AS I;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Items: 24:00 is midnight, a reversed depth is swapped', N'00:00|1.40|1.60', I.[Text], IIF(I.[Text] = N'00:00|1.40|1.60', 1, 0)
FROM  (SELECT MAX(CONCAT(CONVERT(varchar(5), X.[TimeTo], 108), N'|', X.[DepthFrom], N'|', X.[DepthTo])) AS [Text]
       FROM   [common].[FactsheetProposalItems](@Content) AS X
       WHERE  X.[RowKey] = 'I0') AS I;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Items: badly formatted values are left empty', N'1|0|0||||4|12', I.[Text], IIF(I.[Text] = N'1|0|0||||4|12', 1, 0)
FROM  (SELECT MAX(CONCAT(X.[Section], N'|', X.[FeatureID], N'|', X.[FeeType], N'|', X.[Quantity], N'|', X.[TimeFrom], N'|',
                         X.[DateFrom], N'|', X.[AgeFrom], N'|', X.[AgeTo])) AS [Text]
       FROM   [common].[FactsheetProposalItems](@Content) AS X
       WHERE  X.[RowKey] = 'I1') AS I;

/* ---------- Yetki ---------- */
-- 0 ise R001_system_entityformid.sql çalışmamıştır: tam yetkili olmayan herkes 403 alır.
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(HotelFactsheets, 0)', N'10190', CONVERT(nvarchar(20), F.[FormID]), IIF(F.[FormID] = 10190, 1, 0)
FROM  (SELECT [system].[EntityFormID]('HotelFactsheets', 0) AS [FormID]) AS F;

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetProposals] @ProposalID = 0, @UserId = -1, @UserTerminal = 'T023', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetProposals CREATE -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetProposals] @ProposalID = 0, @Rows = 'I0', @UserId = -1, @UserTerminal = 'T023', @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetProposals UPDATE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotelFactsheetProposals] @ProposalID = 0, @UserId = -1, @UserTerminal = 'T023', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotelFactsheetProposals DELETE unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[StartHotelFactsheetProposal] @FactsheetID = 0, @FileID = 0, @UserId = -1, @UserTerminal = 'T023';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'StartHotelFactsheetProposal unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFactsheetProposalsList] @UserId = -1, @FactsheetID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFactsheetProposalsList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFactsheetProposalRowsList] @UserId = -1, @FactsheetID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFactsheetProposalRowsList unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T023: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T023: all ', @Total, N' tests passed.');
GO
