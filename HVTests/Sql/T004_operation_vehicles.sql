/* ============================================================================
   HappyVerse - SQL kabul testi T004: araçlar ([operation].[Vehicles], Sql\052)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca fonksiyonları ve hata fırlatan yordamları çağırır.
   Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T004_operation_vehicles.sql
   Kapsam:
     - [system].[EntityFormID]       : Vehicles = 11249 (tek ekran)
     - [operation].[CrudVehicles]    : geçersiz Request 400, zorunlu alanlar 400, tarih sırası 400,
                                       yetkisiz kullanıcı 403 (kayıt yazılmaz)
     - [system].[GetEntityTypeCounts]: 'Vehicles' toplamı = aktif kayıt sayısı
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
SELECT N'EntityFormID(Vehicles, 0)', N'11249', CONVERT(nvarchar(20), [system].[EntityFormID]('Vehicles', 0)),
       IIF([system].[EntityFormID]('Vehicles', 0) = 11249, 1, 0);

/* ---------- CrudVehicles ---------- */
BEGIN TRY
    EXECUTE [operation].[CrudVehicles] @VehiclesID = 0, @Code = N'T004', @Plate = '', @Names = N'T004', @NumberTag = '',
        @Order = 0, @BrandID = 0, @ModelID = 0, @TypeID = 0, @FuelID = 0, @OperationID = 0, @ProviderID = 0,
        @ReferenceID = 0, @TruvaID = 0, @OptionsID = 0, @DriverID = 0, @GroupCode = N'', @AlterCode = N'', @Phone = '',
        @RFID = '', @NetID = '', @TagID = '', @Barcode = '', @Notes = N'', @Details = N'{}', @Group = 0, @Lines = 0,
        @Seats = 0, @SeatsMin = 0, @SeatsMax = 0, @Kilometer = 0, @KilometerFrom = 0, @KilometerTo = 0,
        @Consumption = 0, @TankTotal = 0, @Total = 0, @DateFrom = NULL, @DateTo = NULL, @DateTraffic = NULL,
        @DateInsurance = NULL, @DateInspection = NULL, @Date = NULL, @Inspection = 0, @Inspected = 0, @Category = 1,
        @Level = 1, @Status = 1, @IconID = 188, @UserId = -1, @UserTerminal = N'T004', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudVehicles invalid request -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudVehicles] @VehiclesID = 0, @Code = N'', @Plate = '', @Names = N'T004', @NumberTag = '',
        @Order = 0, @BrandID = 0, @ModelID = 0, @TypeID = 0, @FuelID = 0, @OperationID = 0, @ProviderID = 0,
        @ReferenceID = 0, @TruvaID = 0, @OptionsID = 0, @DriverID = 0, @GroupCode = N'', @AlterCode = N'', @Phone = '',
        @RFID = '', @NetID = '', @TagID = '', @Barcode = '', @Notes = N'', @Details = N'{}', @Group = 0, @Lines = 0,
        @Seats = 0, @SeatsMin = 0, @SeatsMax = 0, @Kilometer = 0, @KilometerFrom = 0, @KilometerTo = 0,
        @Consumption = 0, @TankTotal = 0, @Total = 0, @DateFrom = NULL, @DateTo = NULL, @DateTraffic = NULL,
        @DateInsurance = NULL, @DateInspection = NULL, @Date = NULL, @Inspection = 0, @Inspected = 0, @Category = 1,
        @Level = 1, @Status = 1, @IconID = 188, @UserId = -1, @UserTerminal = N'T004', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudVehicles missing code -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudVehicles] @VehiclesID = 0, @Code = N'T004', @Plate = '', @Names = N'', @NumberTag = '',
        @Order = 0, @BrandID = 0, @ModelID = 0, @TypeID = 0, @FuelID = 0, @OperationID = 0, @ProviderID = 0,
        @ReferenceID = 0, @TruvaID = 0, @OptionsID = 0, @DriverID = 0, @GroupCode = N'', @AlterCode = N'', @Phone = '',
        @RFID = '', @NetID = '', @TagID = '', @Barcode = '', @Notes = N'', @Details = N'{}', @Group = 0, @Lines = 0,
        @Seats = 0, @SeatsMin = 0, @SeatsMax = 0, @Kilometer = 0, @KilometerFrom = 0, @KilometerTo = 0,
        @Consumption = 0, @TankTotal = 0, @Total = 0, @DateFrom = NULL, @DateTo = NULL, @DateTraffic = NULL,
        @DateInsurance = NULL, @DateInspection = NULL, @Date = NULL, @Inspection = 0, @Inspected = 0, @Category = 1,
        @Level = 1, @Status = 1, @IconID = 188, @UserId = -1, @UserTerminal = N'T004', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudVehicles missing name -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudVehicles] @VehiclesID = 0, @Code = N'T004', @Plate = '', @Names = N'T004', @NumberTag = '',
        @Order = 0, @BrandID = 0, @ModelID = 0, @TypeID = 0, @FuelID = 0, @OperationID = 0, @ProviderID = 0,
        @ReferenceID = 0, @TruvaID = 0, @OptionsID = 0, @DriverID = 0, @GroupCode = N'', @AlterCode = N'', @Phone = '',
        @RFID = '', @NetID = '', @TagID = '', @Barcode = '', @Notes = N'', @Details = N'{}', @Group = 0, @Lines = 0,
        @Seats = 0, @SeatsMin = 0, @SeatsMax = 0, @Kilometer = 0, @KilometerFrom = 0, @KilometerTo = 0,
        @Consumption = 0, @TankTotal = 0, @Total = 0, @DateFrom = '20261231', @DateTo = '20260101', @DateTraffic = NULL,
        @DateInsurance = NULL, @DateInspection = NULL, @Date = NULL, @Inspection = 0, @Inspected = 0, @Category = 1,
        @Level = 1, @Status = 1, @IconID = 188, @UserId = -1, @UserTerminal = N'T004', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudVehicles DateTo < DateFrom -> 400', N'50400', CONCAT(@Number, N' ', @Message), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [operation].[CrudVehicles] @VehiclesID = 0, @Code = N'T004', @Plate = '', @Names = N'T004', @NumberTag = '',
        @Order = 0, @BrandID = 0, @ModelID = 0, @TypeID = 0, @FuelID = 0, @OperationID = 0, @ProviderID = 0,
        @ReferenceID = 0, @TruvaID = 0, @OptionsID = 0, @DriverID = 0, @GroupCode = N'', @AlterCode = N'', @Phone = '',
        @RFID = '', @NetID = '', @TagID = '', @Barcode = '', @Notes = N'', @Details = N'{}', @Group = 0, @Lines = 0,
        @Seats = 0, @SeatsMin = 0, @SeatsMax = 0, @Kilometer = 0, @KilometerFrom = 0, @KilometerTo = 0,
        @Consumption = 0, @TankTotal = 0, @Total = 0, @DateFrom = NULL, @DateTo = NULL, @DateTraffic = NULL,
        @DateInsurance = NULL, @DateInspection = NULL, @Date = NULL, @Inspection = 0, @Inspected = 0, @Category = 1,
        @Level = 1, @Status = 1, @IconID = 188, @UserId = -1, @UserTerminal = N'T004', @Request = 'CREATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudVehicles unknown user -> 403', N'50403', CONCAT(@Number, N' ', @Message), IIF(@Number = 50403, 1, 0));

/* ---------- GetEntityTypeCounts ---------- */
DECLARE @Counts TABLE ([Type] int NOT NULL, [RecordCount] bigint NOT NULL);
BEGIN TRY
    INSERT @Counts ([Type], [RecordCount])
    EXECUTE [system].[GetEntityTypeCounts] 'Vehicles', 0;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEntityTypeCounts(Vehicles) runs', N'0', CONCAT(@Number, N' ', @Message), IIF(@Number = 0, 1, 0));

INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT N'GetEntityTypeCounts(Vehicles) = table', CONVERT(nvarchar(20), A.[Expected]),
       CONVERT(nvarchar(20), A.[Actual]), IIF(A.[Expected] = A.[Actual], 1, 0)
FROM   (SELECT (SELECT COUNT_BIG(*) FROM [operation].[Vehicles] WHERE [Active] = 1) AS [Expected],
               (SELECT ISNULL(SUM([RecordCount]), 0) FROM @Counts) AS [Actual]) AS A;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T004: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T004: all ', @Total, N' tests passed.');
GO
