/* ============================================================================
   HappyVerse - SQL kabul testi T020: Common yordamları ve tabloları (İ12)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca katalogu ve tabloları okur, hata fırlatan yordamları
   ve (süper kullanıcıyla) okuma yordamlarını çağırır. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T020_common_entities.sql
   Kapsam:
     - Şema: ana tablolar temporal ve rowversion (Version) kolonlu; Crud'u eşzamanlılık denetleyen
       tabloların (Hotels, Rooms, Operators, Excursions) yordamında @RowVersion parametresi var (K3)
     - Crud yordamları: geçersiz Request 400; yetkisiz kullanıcı 403
     - Get yordamları: yetkisiz kullanıcı 403
     - Sayfalı liste ([common].[GetHotelsList], süper kullanıcıyla): sayfa boyutu, TotalCount, sayfalar
       çakışmıyor, sayfa boyutu üst sınırı 500, arama metnindeki % düz metin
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
DECLARE @Count   int;
DECLARE @Super   int = (SELECT TOP (1) U.[UsersID]
                        FROM   [system].[Users] AS U
                        WHERE  U.[ProfileID] = [system].[SuperProfileID]()
                        AND    U.[Active] = 1
                        AND    U.[Status] = 1
                        ORDER BY U.[UsersID]);

/* ---------- Şema: temporal tablo ve satır sürümü (Ö5, K3) ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'common.', E.[Name], N' is system-versioned with a rowversion column'), N'temporal 2, rowversion',
       CONCAT(N'temporal ', ISNULL(CONVERT(int, T.[temporal_type]), -1), N', ',
              IIF(EXISTS (SELECT 1 FROM sys.columns AS C WHERE C.[object_id] = T.[object_id] AND C.[system_type_id] = 189),
                  N'rowversion', N'no rowversion')),
       IIF(T.[temporal_type] = 2
           AND EXISTS (SELECT 1 FROM sys.columns AS C WHERE C.[object_id] = T.[object_id] AND C.[system_type_id] = 189), 1, 0)
FROM   (VALUES (N'Compania'), (N'Company'), (N'Excursions'), (N'HotelFiles'), (N'Hotels'), (N'MappsBoard'), (N'MappsHotel'), (N'MappsRoom'), (N'Notes'), (N'Operators'), (N'RoomPaxes'), (N'Rooms')) AS E ([Name])
LEFT JOIN sys.tables AS T ON T.[object_id] = OBJECT_ID(QUOTENAME(N'common') + N'.' + QUOTENAME(E.[Name]));

/* ---------- Eşzamanlılık parametresi (K3) ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(E.[Proc], N' has @RowVersion'), N'yes', IIF(P.[parameter_id] IS NULL, N'no', N'yes'),
       IIF(P.[parameter_id] IS NULL, 0, 1)
FROM   (VALUES (N'CrudHotels'), (N'CrudRooms'), (N'CrudOperators'), (N'CrudExcursions')) AS E ([Proc])
LEFT JOIN sys.parameters AS P
       ON P.[object_id] = OBJECT_ID(N'[common].' + QUOTENAME(E.[Proc])) AND P.[name] = N'@RowVersion';

/* ---------- Crud yordamları: geçersiz Request 400 ---------- */
BEGIN TRY
    EXECUTE [common].[CrudCompania] @CompanyID = 0, @CompanyCode = NULL, @CompanyName = NULL, @OfficialName = NULL, @Commons = NULL, @MainID = NULL, @CountryID = NULL, @NextID = NULL, @PreviousID = NULL, @ReceiptFormat = NULL, @ReceiptOrdering = NULL, @LocalCurrency = NULL, @FirstCurrency = NULL, @SecondCurrency = NULL, @ThirdCurrency = NULL, @CurrencyRateBank = NULL, @CurrencyRateType = NULL, @DateControlMethod = NULL, @OperationID = NULL, @ReferenceID = NULL, @TruvaID = NULL, @GroupCode = NULL, @AlterCode = NULL, @PaymentMethod = NULL, @PaymentDayType = NULL, @PaymentDay = NULL, @PaymentCurrency = NULL, @AccountCash = NULL, @AccountVat = NULL, @AccountCalculatedVat = NULL, @AccountsFormat = NULL, @AccountsSeparator = NULL, @AccountsCheck = NULL, @LogoID = NULL, @RegistrationID = NULL, @TaxNo = NULL, @TaxOffice = NULL, @EInvoiceEmail = NULL, @IsEInvoice = NULL, @IsReceiptCheck = NULL, @IsCashAccountUse = NULL, @IsReceiptNumbering = NULL, @IsCashReceipt = NULL, @IsCashAccountSelection = NULL, @IsReceiptA4Size = NULL, @IsDateAproved = NULL, @IsEBookAproved = NULL, @PostalAddress = NULL, @DeliveryAddress = NULL, @Email = NULL, @Phone = NULL, @Fax = NULL, @Www = NULL, @DateFrom = NULL, @DateTo = NULL, @DateApproved = NULL, @DateChecked = NULL, @DateEBook = NULL, @WarningLine = NULL, @WarningReceipt = NULL, @Category = NULL, @Level = NULL, @Points = NULL, @Status = NULL, @IsPermitable = NULL, @IsBlacklist = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudCompania invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudCompany] @CompanyID = 0, @CompanyCode = NULL, @CompanyName = NULL, @OfficialName = NULL, @Commons = NULL, @Comments = NULL, @CategoryID = NULL, @MainID = NULL, @ReferenceID = NULL, @NextID = NULL, @PreviousID = NULL, @CountryID = NULL, @TruvaID = NULL, @GroupCode = NULL, @AlterCode = NULL, @PaymentMethod = NULL, @PaymentDayType = NULL, @PaymentDay = NULL, @PaymentCurrency = NULL, @CreditLimit = NULL, @PostalAddress = NULL, @DeliveryAddress = NULL, @TaxNo = NULL, @TaxOffice = NULL, @EInvoice = NULL, @EInvEmail = NULL, @Email = NULL, @Phone = NULL, @Fax = NULL, @Www = NULL, @OpenedDate = NULL, @ClosedDate = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @Points = NULL, @IsPermitable = NULL, @IsBlacklist = NULL, @IsCompany = NULL, @IsAccounting = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IsOperational = NULL, @IconID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudCompany invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudExcursions] @ExcursionID = 0, @Language = 'EN', @NameEN = NULL, @NameTR = NULL, @NameUser = NULL, @HintEN = NULL, @HintTR = NULL, @HintUser = NULL, @NamesJson = NULL, @HintsJson = NULL, @ExcursionCode = NULL, @Commons = NULL, @Details = NULL, @CategoryID = NULL, @ClassID = NULL, @RegionFromID = NULL, @RegionToID = NULL, @RegionID = NULL, @InvoicingID = NULL, @PaymentID = NULL, @GroupID = NULL, @BranchID = NULL, @ReferenceID = NULL, @TruvaID = NULL, @Order = NULL, @GiataCode = NULL, @AlterCode = NULL, @GroupCode = NULL, @RateMin = NULL, @RateMax = NULL, @StayMin = NULL, @StayMax = NULL, @TotalRooms = NULL, @TotalDays = NULL, @TotalHours = NULL, @TotalKilometer = NULL, @DateFrom = NULL, @DateTo = NULL, @DateResigned = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @IsOperational = NULL, @IsCommon = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @RowVersion = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudExcursions invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotels] @HotelID = 0, @Language = 'EN', @NameEN = NULL, @NameTR = NULL, @NameUser = NULL, @HintEN = NULL, @HintTR = NULL, @HintUser = NULL, @NamesJson = NULL, @HintsJson = NULL, @HotelCode = NULL, @Commons = NULL, @Details = NULL, @Factsheet = NULL, @CategoryID = NULL, @ClassID = NULL, @SubRegionID = NULL, @InvoicingID = NULL, @PaymentID = NULL, @PricingID = NULL, @DurationID = NULL, @ChildrenID = NULL, @GroupID = NULL, @BranchID = NULL, @LocationID = NULL, @Order = NULL, @GiataCode = NULL, @AlterCode = NULL, @TaxCode = NULL, @TaxName = NULL, @AcctCode = NULL, @EInvoice = NULL, @EInvMail = NULL, @TruvaID = NULL, @ReferenceID = NULL, @RateMin = NULL, @RateMax = NULL, @StayMin = NULL, @StayMax = NULL, @Points = NULL, @TotalRooms = NULL, @TotalFloors = NULL, @TotalBlocks = NULL, @DistanceToCity = NULL, @MinutesToCity = NULL, @DistanceToAirport = NULL, @MinutesToAirport = NULL, @DateFrom = NULL, @DateTo = NULL, @DateRenovated = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @IsCommon = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @RowVersion = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotels invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudMappsBoard] @MappsID = 0, @OperatorID = NULL, @HotelID = NULL, @SeasonID = NULL, @BoardID = NULL, @BoardNext = NULL, @MappingCode = NULL, @ReferenceID = NULL, @Details = NULL, @DateFrom = NULL, @DateTo = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudMappsBoard invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudMappsHotel] @MappsID = 0, @OperatorID = NULL, @HotelID = NULL, @TypeID = NULL, @MappingCode = NULL, @BranchID = NULL, @ClassID = NULL, @ReferenceID = NULL, @Details = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudMappsHotel invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudMappsRoom] @MappsID = 0, @OperatorID = NULL, @HotelID = NULL, @SeasonID = NULL, @RoomID = NULL, @MappingCode = NULL, @MappingNext = NULL, @ReferenceID = NULL, @Details = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudMappsRoom invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudOperators] @OperatorID = 0, @Language = 'EN', @NameEN = NULL, @NameTR = NULL, @NameUser = NULL, @HintEN = NULL, @HintTR = NULL, @HintUser = NULL, @NamesJson = NULL, @HintsJson = NULL, @OperatorCode = NULL, @Commons = NULL, @Details = NULL, @CategoryID = NULL, @CountryID = NULL, @MarketID = NULL, @InvoicingID = NULL, @PaymentID = NULL, @GroupID = NULL, @OperationID = NULL, @AccountingID = NULL, @LocationID = NULL, @MainOperatorID = NULL, @Order = NULL, @GiataCode = NULL, @AlterCode = NULL, @GroupCode = NULL, @TaxCode = NULL, @TaxName = NULL, @AcctCode = NULL, @EInvoice = NULL, @EInvMail = NULL, @TruvaID = NULL, @ReferenceID = NULL, @RateMin = NULL, @RateMax = NULL, @StayMin = NULL, @StayMax = NULL, @DateFrom = NULL, @DateTo = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @IsCommon = NULL, @IsUnderMain = NULL, @IsVisibleToWeb = NULL, @IsContracting = NULL, @IsPermitable = NULL, @IsBuyingtoMain = NULL, @IsSellingtoMain = NULL, @IsOperational = NULL, @IsIntegrated = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @RowVersion = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudOperators invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudRecordNotes] @NotesID = 0, @NotesType = NULL, @OwnerID = NULL, @ReferenceID = NULL, @NotesTime = NULL, @Notes = NULL, @Details = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRecordNotes invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudRooms] @RoomID = 0, @Language = 'EN', @NameEN = NULL, @NameTR = NULL, @NameUser = NULL, @HintEN = NULL, @HintTR = NULL, @HintUser = NULL, @NamesJson = NULL, @HintsJson = NULL, @HotelID = NULL, @RoomCode = NULL, @Details = NULL, @Features = NULL, @Mappings = NULL, @Notes = NULL, @Order = NULL, @CategoryID = NULL, @ViewID = NULL, @AllotmentID = NULL, @PricingID = NULL, @DurationID = NULL, @ChildrenID = NULL, @BuildingID = NULL, @SellingID = NULL, @BaseID = NULL, @GroupID = NULL, @CommonID = NULL, @GiataCode = NULL, @AlterCode = NULL, @GroupCode = NULL, @HotelCode = NULL, @BaseCode = NULL, @BaseValues = NULL, @TruvaID = NULL, @ReferenceID = NULL, @RateMin = NULL, @RateMax = NULL, @InfantAge = NULL, @ChildAge = NULL, @ChildAges = NULL, @RoomCount = NULL, @BedRooms = NULL, @StandartBed = NULL, @AdultMin = NULL, @AdultMax = NULL, @ChildMin = NULL, @ChildMax = NULL, @InfantMin = NULL, @InfantMax = NULL, @InfantSts = NULL, @TotalBed = NULL, @CalcAdult = NULL, @CalcChild = NULL, @Adult = NULL, @Child = NULL, @MinPax = NULL, @MaxPax = NULL, @RoomMin = NULL, @RoomMax = NULL, @Forecast = NULL, @OneMale = NULL, @TwoMale = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @IsBase = NULL, @IsCommon = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @RowVersion = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRooms invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

/* ---------- Crud yordamları: yetkisiz kullanıcı 403 (yetki denetimi Request denetiminin hemen ardından) ---------- */
BEGIN TRY
    EXECUTE [common].[CrudCompania] @CompanyID = 0, @CompanyCode = NULL, @CompanyName = NULL, @OfficialName = NULL, @Commons = NULL, @MainID = NULL, @CountryID = NULL, @NextID = NULL, @PreviousID = NULL, @ReceiptFormat = NULL, @ReceiptOrdering = NULL, @LocalCurrency = NULL, @FirstCurrency = NULL, @SecondCurrency = NULL, @ThirdCurrency = NULL, @CurrencyRateBank = NULL, @CurrencyRateType = NULL, @DateControlMethod = NULL, @OperationID = NULL, @ReferenceID = NULL, @TruvaID = NULL, @GroupCode = NULL, @AlterCode = NULL, @PaymentMethod = NULL, @PaymentDayType = NULL, @PaymentDay = NULL, @PaymentCurrency = NULL, @AccountCash = NULL, @AccountVat = NULL, @AccountCalculatedVat = NULL, @AccountsFormat = NULL, @AccountsSeparator = NULL, @AccountsCheck = NULL, @LogoID = NULL, @RegistrationID = NULL, @TaxNo = NULL, @TaxOffice = NULL, @EInvoiceEmail = NULL, @IsEInvoice = NULL, @IsReceiptCheck = NULL, @IsCashAccountUse = NULL, @IsReceiptNumbering = NULL, @IsCashReceipt = NULL, @IsCashAccountSelection = NULL, @IsReceiptA4Size = NULL, @IsDateAproved = NULL, @IsEBookAproved = NULL, @PostalAddress = NULL, @DeliveryAddress = NULL, @Email = NULL, @Phone = NULL, @Fax = NULL, @Www = NULL, @DateFrom = NULL, @DateTo = NULL, @DateApproved = NULL, @DateChecked = NULL, @DateEBook = NULL, @WarningLine = NULL, @WarningReceipt = NULL, @Category = NULL, @Level = NULL, @Points = NULL, @Status = NULL, @IsPermitable = NULL, @IsBlacklist = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudCompania DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudHotels] @HotelID = 0, @Language = 'EN', @NameEN = NULL, @NameTR = NULL, @NameUser = NULL, @HintEN = NULL, @HintTR = NULL, @HintUser = NULL, @NamesJson = NULL, @HintsJson = NULL, @HotelCode = NULL, @Commons = NULL, @Details = NULL, @Factsheet = NULL, @CategoryID = NULL, @ClassID = NULL, @SubRegionID = NULL, @InvoicingID = NULL, @PaymentID = NULL, @PricingID = NULL, @DurationID = NULL, @ChildrenID = NULL, @GroupID = NULL, @BranchID = NULL, @LocationID = NULL, @Order = NULL, @GiataCode = NULL, @AlterCode = NULL, @TaxCode = NULL, @TaxName = NULL, @AcctCode = NULL, @EInvoice = NULL, @EInvMail = NULL, @TruvaID = NULL, @ReferenceID = NULL, @RateMin = NULL, @RateMax = NULL, @StayMin = NULL, @StayMax = NULL, @Points = NULL, @TotalRooms = NULL, @TotalFloors = NULL, @TotalBlocks = NULL, @DistanceToCity = NULL, @MinutesToCity = NULL, @DistanceToAirport = NULL, @MinutesToAirport = NULL, @DateFrom = NULL, @DateTo = NULL, @DateRenovated = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @IsCommon = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @RowVersion = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudHotels DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudMappsBoard] @MappsID = 0, @OperatorID = NULL, @HotelID = NULL, @SeasonID = NULL, @BoardID = NULL, @BoardNext = NULL, @MappingCode = NULL, @ReferenceID = NULL, @Details = NULL, @DateFrom = NULL, @DateTo = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudMappsBoard DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudMappsHotel] @MappsID = 0, @OperatorID = NULL, @HotelID = NULL, @TypeID = NULL, @MappingCode = NULL, @BranchID = NULL, @ClassID = NULL, @ReferenceID = NULL, @Details = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudMappsHotel DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudMappsRoom] @MappsID = 0, @OperatorID = NULL, @HotelID = NULL, @SeasonID = NULL, @RoomID = NULL, @MappingCode = NULL, @MappingNext = NULL, @ReferenceID = NULL, @Details = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudMappsRoom DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudOperators] @OperatorID = 0, @Language = 'EN', @NameEN = NULL, @NameTR = NULL, @NameUser = NULL, @HintEN = NULL, @HintTR = NULL, @HintUser = NULL, @NamesJson = NULL, @HintsJson = NULL, @OperatorCode = NULL, @Commons = NULL, @Details = NULL, @CategoryID = NULL, @CountryID = NULL, @MarketID = NULL, @InvoicingID = NULL, @PaymentID = NULL, @GroupID = NULL, @OperationID = NULL, @AccountingID = NULL, @LocationID = NULL, @MainOperatorID = NULL, @Order = NULL, @GiataCode = NULL, @AlterCode = NULL, @GroupCode = NULL, @TaxCode = NULL, @TaxName = NULL, @AcctCode = NULL, @EInvoice = NULL, @EInvMail = NULL, @TruvaID = NULL, @ReferenceID = NULL, @RateMin = NULL, @RateMax = NULL, @StayMin = NULL, @StayMax = NULL, @DateFrom = NULL, @DateTo = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @IsCommon = NULL, @IsUnderMain = NULL, @IsVisibleToWeb = NULL, @IsContracting = NULL, @IsPermitable = NULL, @IsBuyingtoMain = NULL, @IsSellingtoMain = NULL, @IsOperational = NULL, @IsIntegrated = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @RowVersion = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudOperators DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[CrudRooms] @RoomID = 0, @Language = 'EN', @NameEN = NULL, @NameTR = NULL, @NameUser = NULL, @HintEN = NULL, @HintTR = NULL, @HintUser = NULL, @NamesJson = NULL, @HintsJson = NULL, @HotelID = NULL, @RoomCode = NULL, @Details = NULL, @Features = NULL, @Mappings = NULL, @Notes = NULL, @Order = NULL, @CategoryID = NULL, @ViewID = NULL, @AllotmentID = NULL, @PricingID = NULL, @DurationID = NULL, @ChildrenID = NULL, @BuildingID = NULL, @SellingID = NULL, @BaseID = NULL, @GroupID = NULL, @CommonID = NULL, @GiataCode = NULL, @AlterCode = NULL, @GroupCode = NULL, @HotelCode = NULL, @BaseCode = NULL, @BaseValues = NULL, @TruvaID = NULL, @ReferenceID = NULL, @RateMin = NULL, @RateMax = NULL, @InfantAge = NULL, @ChildAge = NULL, @ChildAges = NULL, @RoomCount = NULL, @BedRooms = NULL, @StandartBed = NULL, @AdultMin = NULL, @AdultMax = NULL, @ChildMin = NULL, @ChildMax = NULL, @InfantMin = NULL, @InfantMax = NULL, @InfantSts = NULL, @TotalBed = NULL, @CalcAdult = NULL, @CalcChild = NULL, @Adult = NULL, @Child = NULL, @MinPax = NULL, @MaxPax = NULL, @RoomMin = NULL, @RoomMax = NULL, @Forecast = NULL, @OneMale = NULL, @TwoMale = NULL, @Category = NULL, @Level = NULL, @Status = NULL, @IsBase = NULL, @IsCommon = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @RowVersion = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudRooms DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

/* ---------- Okuma yordamları: yetkisiz kullanıcı 403 ---------- */
BEGIN TRY
    EXECUTE [common].[GetCompaniaItem] @UserId = -1, @CompanyID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetCompaniaItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetCompaniaList] @UserId = -1, @CountryID = NULL, @Status = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetCompaniaList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetCompanyItem] @UserId = -1, @CompanyID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetCompanyItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetCompanyList] @UserId = -1, @CategoryID = NULL, @CountryID = NULL, @Status = NULL, @Category = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetCompanyList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetExcursionsItem] @UserId = -1, @ExcursionID = 1, @Language = 'EN';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetExcursionsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetExcursionsList] @UserId = -1, @Language = 'EN', @CategoryID = NULL, @RegionID = NULL, @Status = NULL, @Search = NULL, @SortBy = NULL, @Page = NULL, @PageSize = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetExcursionsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelsItem] @UserId = -1, @HotelID = 1, @Language = 'EN';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelsList] @UserId = -1, @Language = 'EN', @Category = NULL, @ClassID = NULL, @SubRegionID = NULL, @Status = NULL, @Search = NULL, @SortBy = NULL, @Page = NULL, @PageSize = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetHotelFilesItem] @UserId = -1, @Language = 'EN', @FileID = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetHotelFilesItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetMappsBoardMatrix] @UserId = -1, @Language = 'EN', @HotelID = NULL, @SeasonID = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetMappsBoardMatrix unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetMappsHotelList] @UserId = -1, @Language = 'EN', @OperatorID = NULL, @HotelID = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetMappsHotelList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetMappsHotelMatrix] @UserId = -1, @Language = 'EN', @HotelID = NULL, @ClassID = NULL, @BranchID = NULL, @RegionID = NULL, @GroupID = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetMappsHotelMatrix unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetMappsRoomMatrix] @UserId = -1, @Language = 'EN', @HotelID = NULL, @SeasonID = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetMappsRoomMatrix unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetOperatorsItem] @UserId = -1, @OperatorID = 1, @Language = 'EN';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetOperatorsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetOperatorsList] @UserId = -1, @Language = 'EN', @CategoryID = NULL, @CountryID = NULL, @Status = NULL, @Search = NULL, @SortBy = NULL, @Page = NULL, @PageSize = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetOperatorsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetRecordNotesList] @UserId = -1, @Language = 'EN', @OwnerKind = NULL, @OwnerID = NULL, @NotesType = NULL, @ReferenceID = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetRecordNotesList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetRoomPaxesList] @UserId = -1, @Language = 'EN', @RoomID = NULL, @Level = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetRoomPaxesList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetRoomsItem] @UserId = -1, @RoomID = 1, @Language = 'EN';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetRoomsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [common].[GetRoomsList] @UserId = -1, @Language = 'EN', @HotelID = NULL, @CategoryID = NULL, @Status = NULL, @Search = NULL, @SortBy = NULL, @Page = NULL, @PageSize = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetRoomsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

/* ---------- Sayfalı liste (Ö1): süper kullanıcıyla salt okuma ---------- */
IF OBJECT_ID(N'tempdb..#Page') IS NOT NULL
    DROP TABLE #Page;
CREATE TABLE #Page
(
    [HotelID] int, [HotelCode] varchar(40), [CategoryID] int, [ClassID] int, [SubRegionID] int, [GroupID] int,
    [BranchID] int, [GiataCode] varchar(40), [Order] int, [TotalRooms] int, [Category] int, [Level] int,
    [Status] int, [IconID] int, [NameEN] nvarchar(max), [NameUser] nvarchar(max), [TotalCount] int,
    [PageNo] int NULL
);

IF @Super IS NULL
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'Super user for paging tests', N'an active user in the super profile', N'(none)', 0);
ELSE
BEGIN
    INSERT INTO #Page ([HotelID], [HotelCode], [CategoryID], [ClassID], [SubRegionID], [GroupID], [BranchID],
                       [GiataCode], [Order], [TotalRooms], [Category], [Level], [Status], [IconID], [NameEN],
                       [NameUser], [TotalCount])
    EXECUTE [common].[GetHotelsList] @UserId = @Super, @Language = 'EN', @Category = NULL, @ClassID = NULL,
        @SubRegionID = NULL, @Status = NULL, @Search = NULL, @SortBy = 'ID', @Page = 1, @PageSize = 2;
    UPDATE #Page SET [PageNo] = 1 WHERE [PageNo] IS NULL;

    INSERT INTO #Page ([HotelID], [HotelCode], [CategoryID], [ClassID], [SubRegionID], [GroupID], [BranchID],
                       [GiataCode], [Order], [TotalRooms], [Category], [Level], [Status], [IconID], [NameEN],
                       [NameUser], [TotalCount])
    EXECUTE [common].[GetHotelsList] @UserId = @Super, @Language = 'EN', @Category = NULL, @ClassID = NULL,
        @SubRegionID = NULL, @Status = NULL, @Search = NULL, @SortBy = 'ID', @Page = 2, @PageSize = 2;
    UPDATE #Page SET [PageNo] = 2 WHERE [PageNo] IS NULL;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'GetHotelsList page size 2', N'at most 2 rows per page',
           CONCAT(MAX(X.[Rows]), N' rows at most'), IIF(ISNULL(MAX(X.[Rows]), 0) <= 2, 1, 0)
    FROM   (SELECT [PageNo], COUNT(*) AS [Rows] FROM #Page GROUP BY [PageNo]) AS X;

    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    SELECT N'GetHotelsList TotalCount is the same on every row and >= rows', N'1 distinct value >= rows',
           CONCAT(COUNT(DISTINCT [TotalCount]), N' distinct, total ', MAX([TotalCount]), N', rows ', COUNT(*)),
           IIF(COUNT(*) = 0 OR (COUNT(DISTINCT [TotalCount]) = 1 AND MAX([TotalCount]) >= COUNT(*)), 1, 0)
    FROM   #Page;

    SELECT @Count = COUNT(*) FROM #Page AS A JOIN #Page AS B ON B.[HotelID] = A.[HotelID] AND B.[PageNo] > A.[PageNo];
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'GetHotelsList pages 1 and 2 do not overlap', N'0 shared rows', CONCAT(@Count, N' shared rows'),
            IIF(@Count = 0, 1, 0));

    SELECT @Count = COUNT(*)
    FROM   #Page AS A
    WHERE  A.[PageNo] = 2
    AND    EXISTS (SELECT 1 FROM #Page AS B WHERE B.[PageNo] = 1 AND B.[HotelID] > A.[HotelID]);
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'GetHotelsList SortBy ID continues on page 2', N'0 rows out of order', CONCAT(@Count, N' rows out of order'),
            IIF(@Count = 0, 1, 0));

    TRUNCATE TABLE #Page;
    INSERT INTO #Page ([HotelID], [HotelCode], [CategoryID], [ClassID], [SubRegionID], [GroupID], [BranchID],
                       [GiataCode], [Order], [TotalRooms], [Category], [Level], [Status], [IconID], [NameEN],
                       [NameUser], [TotalCount])
    EXECUTE [common].[GetHotelsList] @UserId = @Super, @Language = 'EN', @Category = NULL, @ClassID = NULL,
        @SubRegionID = NULL, @Status = NULL, @Search = NULL, @SortBy = NULL, @Page = 1, @PageSize = 100000;
    SELECT @Count = COUNT(*) FROM #Page;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'GetHotelsList page size is capped at 500', N'<= 500 rows', CONCAT(@Count, N' rows'),
            IIF(@Count <= 500, 1, 0));

    TRUNCATE TABLE #Page;
    INSERT INTO #Page ([HotelID], [HotelCode], [CategoryID], [ClassID], [SubRegionID], [GroupID], [BranchID],
                       [GiataCode], [Order], [TotalRooms], [Category], [Level], [Status], [IconID], [NameEN],
                       [NameUser], [TotalCount])
    EXECUTE [common].[GetHotelsList] @UserId = @Super, @Language = 'EN', @Category = NULL, @ClassID = NULL,
        @SubRegionID = NULL, @Status = NULL, @Search = N'%', @SortBy = NULL, @Page = 1, @PageSize = 500;
    SELECT @Count = COUNT(*) FROM #Page
    WHERE  CHARINDEX(N'%', CONCAT([NameEN], N'|', [NameUser], N'|', [HotelCode])) = 0;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'GetHotelsList search ''%'' is literal', N'0 rows without %', CONCAT(@Count, N' rows without %'),
            IIF(@Count = 0, 1, 0));
END;

DROP TABLE #Page;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T020: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T020: all ', @Total, N' tests passed.');
GO
