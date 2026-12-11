/* ============================================================================
   HappyVerse - SQL kabul testi T003: operasyon sözlüğü ([operation].[Operations], Sql\051)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T003_operation_operations.sql
   Kapsam:
     - [operation].[OperationTypes]  : altı tür, üst tür ve kişi aralığı bayrakları
     - [system].[EntityFormID]       : türün formu; genel satır yok (türsüz istek kapalı)
     - [operation].[CrudOperations]  : geçersiz Request 400, yetkisiz kullanıcı 403 (kayıt yazılmaz)
     - [operation].[GetEntityTypeCounts] / [system].[GetEntityTypeCounts]: 'Operations' sonuç kolonları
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

/* ---------- OperationTypes ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'OperationTypes(', E.[Types], N')'),
       CONCAT(E.[ParentType], N'/', E.[PaxRange], N'/', E.[GroupNo]),
       ISNULL(CONCAT(T.[ParentType], N'/', T.[PaxRange], N'/', T.[GroupNo]), N'(missing)'),
       IIF(T.[ParentType] = E.[ParentType] AND T.[PaxRange] = E.[PaxRange] AND T.[GroupNo] = E.[GroupNo], 1, 0)
FROM   (VALUES (1611,    0, 0, 1610),
               (1612, 1611, 0, 1610),
               (1631,    0, 0, 1630),
               (1632, 1631, 1, 1630),
               (1633, 1632, 1, 1630),
               (1634,    0, 0, 1630)) AS E ([Types], [ParentType], [PaxRange], [GroupNo])
       LEFT JOIN [operation].[OperationTypes]() AS T
              ON T.[Types] = E.[Types];

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'OperationTypes: count', N'6', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 6, 1, 0)
FROM   [operation].[OperationTypes]();

/* ---------- EntityFormID ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'EntityFormID(Operations, ', T.[Type], N')'),
       CONVERT(nvarchar(20), T.[Expected]),
       CONVERT(nvarchar(20), [system].[EntityFormID]('Operations', T.[Type])),
       IIF([system].[EntityFormID]('Operations', T.[Type]) = T.[Expected], 1, 0)
FROM   (VALUES (1611, 11251), (1612, 11252), (1631, 11244), (1632, 11245), (1633, 11246), (1634, 11247),
               (0, 0),          -- genel satır yok
               (1630, 0)) AS T ([Type], [Expected]);

/* ---------- CrudOperations ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudOperations] @OperationID = 0, @Language = 'EN', @NameEN = N'T003', @NameTR = N'',
        @NameUser = N'', @HintEN = N'', @HintTR = N'', @HintUser = N'', @Types = 1631, @Code = N'', @GroupCode = N'',
        @AlterCode = N'', @Notes = N'', @Details = N'{}', @Lines = 0, @Order = 0, @TruvaID = 0, @ReferenceID = 0,
        @OptionsID = 0, @DateFrom = NULL, @DateTo = NULL, @Category = 1, @Level = 1, @Status = 1, @IconID = 188,
        @UserId = -1, @UserTerminal = N'T003', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudOperations invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudOperations] @OperationID = 0, @Language = 'EN', @NameEN = N'T003', @NameTR = N'',
        @NameUser = N'', @HintEN = N'', @HintTR = N'', @HintUser = N'', @Types = 1631, @Code = N'', @GroupCode = N'',
        @AlterCode = N'', @Notes = N'', @Details = N'{}', @Lines = 0, @Order = 0, @TruvaID = 0, @ReferenceID = 0,
        @OptionsID = 0, @DateFrom = NULL, @DateTo = NULL, @Category = 1, @Level = 1, @Status = 1, @IconID = 188,
        @UserId = -1, @UserTerminal = N'T003', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudOperations unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudOperations] @OperationID = 0, @Language = 'EN', @NameEN = N'T003', @NameTR = N'',
        @NameUser = N'', @HintEN = N'', @HintTR = N'', @HintUser = N'', @Types = 1631, @Code = N'', @GroupCode = N'',
        @AlterCode = N'', @Notes = N'', @Details = N'{}', @Lines = 0, @Order = 0, @TruvaID = 0, @ReferenceID = 0,
        @OptionsID = 0, @DateFrom = '20261231', @DateTo = '20260101', @Category = 1, @Level = 1, @Status = 1,
        @IconID = 188, @UserId = -1, @UserTerminal = N'T003', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudOperations DateTo < DateFrom -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

/* ---------- GetEntityTypeCounts ---------- */
DECLARE @Counts TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @Counts ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'Operations', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(Operations) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Operations) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[Operations] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @Counts) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T003: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T003: all ', @Total, N' tests passed.');
GO
