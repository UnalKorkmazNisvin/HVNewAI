/* ============================================================================
   HappyVerse - SQL kabul testi T001: çekirdek kurallar (HAPPYCORES)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T001_core_rules.sql
   Sonuç: her test için bir satır (Passed = 1/0). Başarısız test varsa script sonunda 50000 hatası fırlatır
   (sqlcmd -b ile çıkış kodu 1 olur; RunTests.bat bununla durur).
   Kapsam:
     - [system].[RaiseError]        : 50000 + HTTP numarası, 'CaptionID|metin' biçimi, aralık dışı -> 400
     - [system].[SuperProfileID]    : tam yetkili profil numarası ([system].[SystemParameters] ile aynı)
     - [system].[UserGroupOf]       : profil aralıkları (1031 / 1032 / 1033) sınır değerleri
     - [system].[EntityFormID]      : türün kendi satırı, yoksa Type = 0 satırı, yoksa 0
     - [system].[RequireGrant]      : geçersiz seviye 400, tanımsız form 403, yetkisiz kullanıcı 403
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

/* ---------- RaiseError ---------- */
BEGIN TRY
    EXECUTE [system].[RaiseError] 404, 99999, N'Unit test message';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'RaiseError 404: number', N'50404', CONVERT(nvarchar(20), @Number), IIF(@Number = 50404, 1, 0)),
       (N'RaiseError 404: message', N'99999|Unit test message', @Message,
        IIF(@Message = N'99999|Unit test message', 1, 0));

BEGIN TRY
    EXECUTE [system].[RaiseError] 200, NULL, N'Out of range';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'RaiseError 200 -> 400', N'50400', CONVERT(nvarchar(20), @Number), IIF(@Number = 50400, 1, 0)),
       (N'RaiseError NULL caption -> 0', N'0|Out of range', @Message, IIF(@Message = N'0|Out of range', 1, 0));

/* ---------- SuperProfileID / UserGroupOf (değerler [system].[SystemParameters], 079) ---------- */
DECLARE @Super      int;
DECLARE @PortalFrom int;
DECLARE @PortalTo   int;
DECLARE @ApiFrom    int;
DECLARE @ApiTo      int;

SELECT @Super      = MAX(CASE WHEN P.[Code] = 'SuperProfileID'  THEN P.[IntValue] END),
       @PortalFrom = MAX(CASE WHEN P.[Code] = 'UserGroupPortal' THEN P.[IntValue] END),
       @PortalTo   = MAX(CASE WHEN P.[Code] = 'UserGroupPortal' THEN ISNULL(P.[IntValueTo], P.[IntValue]) END),
       @ApiFrom    = MAX(CASE WHEN P.[Code] = 'UserGroupApi'    THEN P.[IntValue] END),
       @ApiTo      = MAX(CASE WHEN P.[Code] = 'UserGroupApi'    THEN ISNULL(P.[IntValueTo], P.[IntValue]) END)
FROM   [system].[SystemParameters] AS P;

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'SystemParameters rows', N'SuperProfileID, UserGroupPortal, UserGroupApi',
       CONCAT(@Super, N' / ', @PortalFrom, N'-', @PortalTo, N' / ', @ApiFrom, N'-', @ApiTo),
       IIF(@Super IS NOT NULL AND @PortalFrom IS NOT NULL AND @ApiFrom IS NOT NULL, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'SuperProfileID', CONVERT(nvarchar(20), @Super), CONVERT(nvarchar(20), [system].[SuperProfileID]()),
       IIF([system].[SuperProfileID]() = @Super, 1, 0);

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'UserGroupOf(', ISNULL(CONVERT(nvarchar(20), T.[ProfileID]), N'NULL'), N')'),
       CONVERT(nvarchar(20), T.[Expected]),
       CONVERT(nvarchar(20), [system].[UserGroupOf](T.[ProfileID])),
       IIF([system].[UserGroupOf](T.[ProfileID]) = T.[Expected], 1, 0)
FROM   (VALUES (@PortalFrom - 1, IIF(@PortalFrom - 1 BETWEEN @ApiFrom AND @ApiTo, 1033, 1031)),
               (@PortalFrom, 1032), (@PortalTo, 1032), (@ApiFrom, 1033), (@ApiTo, 1033),
               (@ApiTo + 1, IIF(@ApiTo + 1 BETWEEN @PortalFrom AND @PortalTo, 1032, 1031)),
               (@Super, 1031), (CONVERT(int, NULL), 1031)) AS T ([ProfileID], [Expected]);

/* ---------- EntityFormID ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(', T.[Entity], N', ', ISNULL(CONVERT(nvarchar(20), T.[Type]), N'NULL'), N')'),
       CONVERT(nvarchar(20), T.[Expected]),
       CONVERT(nvarchar(20), [system].[EntityFormID](T.[Entity], T.[Type])),
       IIF([system].[EntityFormID](T.[Entity], T.[Type]) = T.[Expected], 1, 0)
FROM   (VALUES ('Hotels', 0, 10183),            -- liste formu (10181 dashboard değil)
               ('Operators', 0, 10174),
               ('Rooms', 0, 10184),
               ('MappsRoom', 0, 10187),
               ('RecordNotes', 101, 10183),     -- otel notu: sahibin formu
               ('RecordNotes', 201, 10174),     -- operatör notu
               ('Users', 1032, 10477),          -- türün kendi satırı
               ('Users', 9999, 10475),          -- tanımsız tür -> Type = 0 satırı
               ('Users', CONVERT(int, NULL), 10475),
               ('Persons', 10345, 10206),
               ('Persons', 10348, 12242),
               ('Commons', 1159, 10236),
               ('EntityForms', 0, 0),           -- kapalı ekran (05.12.2026)
               ('Unknown', 0, 0)) AS T ([Entity], [Type], [Expected]);

/* ---------- RequireGrant ---------- */
BEGIN TRY
    EXECUTE [system].[RequireGrant] -1, 10183, 10450;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'RequireGrant invalid level -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [system].[RequireGrant] -1, 0, 10444;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'RequireGrant undefined form -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [system].[RequireGrant] -1, 10183, 10444;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'RequireGrant unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T001: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T001: all ', @Total, N' tests passed.');
GO
