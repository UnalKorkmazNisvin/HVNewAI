/* ============================================================================
   HappyVerse - SQL kabul testi T006: uçuş kodları ([operation].[Flights], Sql\054)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T006_operation_flights.sql
   Kapsam:
     - [system].[EntityFormID]       : Flights 1614 = 11254
     - [operation].[CrudFlights]     : geçersiz Request 400, boş kod 400, hatalı saat 400, yetkisiz kullanıcı 403
     - Veri: aktif kayıtlarda tür + kod tekrarı yok
     - [system].[GetEntityTypeCounts]: 'Flights' toplamı = aktif kayıt sayısı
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

/* ---------- EntityFormID ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'EntityFormID(Flights, 1614)', N'11254', CONVERT(nvarchar(20), [system].[EntityFormID]('Flights', 1614)),
       IIF([system].[EntityFormID]('Flights', 1614) = 11254, 1, 0);

/* ---------- Veri ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'Flights: duplicate codes', N'0', CONVERT(nvarchar(20), COUNT(*)), IIF(COUNT(*) = 0, 1, 0)
FROM   (SELECT F.[Types], F.[Code]
        FROM   [operation].[Flights] AS F
        WHERE  F.[Active] = 1
        GROUP BY F.[Types], F.[Code]
        HAVING COUNT(*) > 1) AS D;

/* ---------- CrudFlights ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudFlights] @FlightsID = 0, @Types = 1614, @Code = 'T006', @Name = '', @Order = 0,
        @Connection = '', @AlterCode = '', @IATACode = '', @Notes = N'', @Details = '{}', @PortFrom = '',
        @TakeOff = '10:30', @PortTo = '', @Landing = '13:45', @PortTransfer = '', @TransferLanding = '',
        @TransferTakeOff = '', @Count = 0, @Seats = 0, @SeatsMax = 0, @TakeOffID = 0, @LandingID = 0, @TransferID = 0,
        @ConnectionID = 0, @ReturnID = 0, @AircraftID = 0, @CarrierID = 0, @TruvaID = 0, @ReferenceID = 0,
        @OptionsID = 0, @DateFrom = NULL, @DateTo = NULL, @Category = 1, @Level = 1, @Status = 1, @IconID = 0,
        @UserId = -1, @UserTerminal = N'T006', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudFlights invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudFlights] @FlightsID = 0, @Types = 1614, @Code = '', @Name = '', @Order = 0,
        @Connection = '', @AlterCode = '', @IATACode = '', @Notes = N'', @Details = '{}', @PortFrom = '',
        @TakeOff = '10:30', @PortTo = '', @Landing = '13:45', @PortTransfer = '', @TransferLanding = '',
        @TransferTakeOff = '', @Count = 0, @Seats = 0, @SeatsMax = 0, @TakeOffID = 0, @LandingID = 0, @TransferID = 0,
        @ConnectionID = 0, @ReturnID = 0, @AircraftID = 0, @CarrierID = 0, @TruvaID = 0, @ReferenceID = 0,
        @OptionsID = 0, @DateFrom = NULL, @DateTo = NULL, @Category = 1, @Level = 1, @Status = 1, @IconID = 0,
        @UserId = -1, @UserTerminal = N'T006', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudFlights empty code -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudFlights] @FlightsID = 0, @Types = 1614, @Code = 'T006', @Name = '', @Order = 0,
        @Connection = '', @AlterCode = '', @IATACode = '', @Notes = N'', @Details = '{}', @PortFrom = '',
        @TakeOff = '25:99', @PortTo = '', @Landing = '13:45', @PortTransfer = '', @TransferLanding = '',
        @TransferTakeOff = '', @Count = 0, @Seats = 0, @SeatsMax = 0, @TakeOffID = 0, @LandingID = 0, @TransferID = 0,
        @ConnectionID = 0, @ReturnID = 0, @AircraftID = 0, @CarrierID = 0, @TruvaID = 0, @ReferenceID = 0,
        @OptionsID = 0, @DateFrom = NULL, @DateTo = NULL, @Category = 1, @Level = 1, @Status = 1, @IconID = 0,
        @UserId = -1, @UserTerminal = N'T006', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudFlights bad time -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudFlights] @FlightsID = 0, @Types = 1614, @Code = 'T006', @Name = '', @Order = 0,
        @Connection = '', @AlterCode = '', @IATACode = '', @Notes = N'', @Details = '{}', @PortFrom = '',
        @TakeOff = '10:30', @PortTo = '', @Landing = '13:45', @PortTransfer = '', @TransferLanding = '',
        @TransferTakeOff = '', @Count = 0, @Seats = 0, @SeatsMax = 0, @TakeOffID = 0, @LandingID = 0, @TransferID = 0,
        @ConnectionID = 0, @ReturnID = 0, @AircraftID = 0, @CarrierID = 0, @TruvaID = 0, @ReferenceID = 0,
        @OptionsID = 0, @DateFrom = NULL, @DateTo = NULL, @Category = 1, @Level = 1, @Status = 1, @IconID = 0,
        @UserId = -1, @UserTerminal = N'T006', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudFlights unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- GetEntityTypeCounts ---------- */
DECLARE @CountsFlights TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @CountsFlights ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'Flights', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(Flights) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Flights) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[Flights] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @CountsFlights) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T006: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T006: all ', @Total, N' tests passed.');
GO
