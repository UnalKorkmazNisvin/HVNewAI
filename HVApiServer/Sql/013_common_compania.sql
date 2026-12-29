/* ============================================================================
   HappyVerse - [common].[Compania]: işyeri (kendi şirketlerimiz) ve muhasebe ayarları kartları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-011 script'leri çalışmış olmalıdır.

   Yordamlar: GetCompaniaList, GetCompaniaItem, CrudCompania (eski CrudCompania'nın yerini alır).
   Anahtar : [CompanyID] (tablonun kendi kolon adı). Yeni numara [common].[CompaniaID] sequence'inden alınır
             (kullanıcı kararı 01.12.2026; kolonun varsayılanındaki [common].[CompanyID] kullanılmaz).
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Compania', 0) satırından gelir
             ([system].[EntityFormID]). Satır yoksa ya da FormID 0 ise işlemler tam yetkili profil dışında
             herkese kapalıdır; satır System > Entities ekranından girilir.
             Liste ve tek kayıt Read (10444) ister: kart ticari veridir (vergi no, hesap kodları, adres).
   Adlar   : CompanyName / OfficialName düz metindir (çok dilli JSON değildir).
   İletişim: [Commons] kolonundaki JSON (iletişim detayları) esastır; aynı bilgiyi taşıyan kolonlar
             (PostalAddress, TaxNo, TaxOffice, Email, EInvoiceEmail, Phone, Fax, Www) kaydederken JSON'dan yazılır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Aktif kartlar. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. */
CREATE OR ALTER PROCEDURE [common].[GetCompaniaList]
(
    @UserId    int,
    @CountryID int      = 0,
    @Status    smallint = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Compania', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[CompanyID], C.[CompanyCode], C.[CompanyName], C.[OfficialName], C.[MainID], C.[CountryID],
           C.[LocalCurrency], C.[TaxNo], C.[TaxOffice], C.[Email], C.[Phone], C.[DateFrom], C.[DateTo], C.[Category],
           C.[Level], C.[Status], CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault], C.[IconID]
    FROM   [common].[Compania] AS C
    WHERE  C.[Active] = 1
    AND    (ISNULL(@CountryID, 0) <= 0 OR C.[CountryID] = @CountryID)
    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    ORDER BY C.[CompanyName], C.[DateFrom] DESC, C.[CompanyID]
    OPTION (RECOMPILE);
END
GO

/* Tek kartın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[GetCompaniaItem]
(
    @UserId    int,
    @CompanyID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Compania', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[CompanyID], C.[CompanyCode], C.[CompanyName], C.[OfficialName], C.[Commons], C.[MainID], C.[CountryID],
           C.[NextID], C.[PreviousID], C.[ReceiptFormat], C.[ReceiptOrdering], C.[LocalCurrency], C.[FirstCurrency],
           C.[SecondCurrency], C.[ThirdCurrency], C.[CurrencyRateBank], C.[CurrencyRateType], C.[DateControlMethod],
           C.[OperationID], C.[ReferenceID], C.[TruvaID], C.[GroupCode], C.[AlterCode], C.[PaymentMethod],
           C.[PaymentDayType], C.[PaymentDay], C.[PaymentCurrency], C.[AccountCash], C.[AccountVat],
           C.[AccountCalculatedVat], C.[AccountsFormat], C.[AccountsSeparator], C.[AccountsCheck], C.[LogoID],
           C.[RegistrationID], C.[TaxNo], C.[TaxOffice], C.[EInvoiceEmail],
           CAST(IIF(C.[IsEInvoice] = 1, 1, 0) AS bit) AS [IsEInvoice],
           CAST(IIF(C.[IsReceiptCheck] = 1, 1, 0) AS bit) AS [IsReceiptCheck],
           CAST(IIF(C.[IsCashAccountUse] = 1, 1, 0) AS bit) AS [IsCashAccountUse],
           CAST(IIF(C.[IsReceiptNumbering] = 1, 1, 0) AS bit) AS [IsReceiptNumbering],
           CAST(IIF(C.[IsCashReceipt] = 1, 1, 0) AS bit) AS [IsCashReceipt],
           CAST(IIF(C.[IsCashAccountSelection] = 1, 1, 0) AS bit) AS [IsCashAccountSelection],
           CAST(IIF(C.[IsReceiptA4Size] = 1, 1, 0) AS bit) AS [IsReceiptA4Size],
           CAST(IIF(C.[IsDateAproved] = 1, 1, 0) AS bit) AS [IsDateAproved],
           CAST(IIF(C.[IsEBookAproved] = 1, 1, 0) AS bit) AS [IsEBookAproved], C.[PostalAddress], C.[DeliveryAddress],
           C.[Email], C.[Phone], C.[Fax], C.[Www], C.[DateFrom], C.[DateTo], C.[DateApproved], C.[DateChecked],
           C.[DateEBook], C.[WarningLine], C.[WarningReceipt], C.[Category], C.[Level], C.[Points], C.[Status],
           CAST(IIF(C.[IsPermitable] = 1, 1, 0) AS bit) AS [IsPermitable],
           CAST(IIF(C.[IsBlacklist] = 1, 1, 0) AS bit) AS [IsBlacklist],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], C.[IconID], C.[CreatedBy], C.[CreatedTerminal],
           C.[CreatedAt], C.[UpdatedBy], C.[UpdatedTerminal], C.[UpdatedAt]
    FROM   [common].[Compania] AS C
    WHERE  C.[CompanyID] = @CompanyID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Compania formu (Create 10443, Update 10442, Delete 10441).
   - CompanyName zorunludur. CompanyName ve (boş değilse) CompanyCode aktif kartlar arasında tekildir (409).
   - DateFrom ve DateTo birlikte verilmişse DateTo, DateFrom'dan önce olamaz (400).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır: metin '', sayı 0, Level / Status /
     IsPermitable 1. Tarihler boş (NULL) kalabilir.
   - İletişim detayları (@Commons JSON'ı) esastır: PostalAddress, TaxNo, TaxOffice, Email, EInvoiceEmail, Phone,
     Fax ve Www kolonları JSON'daki değerlerle yazılır (commonaddress altındaki address, taxno, taxoffice,
     email.main, email.eInvoice, phone.main, other.main, www). JSON'da olmayan anahtarın kolonu gönderilen
     değerle kalır; metinler kolon uzunluğuna kesilir.
   - DELETE kartı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudCompania]
(
    @CompanyID               int,
    @CompanyCode             nvarchar(10),
    @CompanyName             nvarchar(80),
    @OfficialName            nvarchar(120),
    @Commons                 nvarchar(4000),
    @MainID                  int,
    @CountryID               int,
    @NextID                  int,
    @PreviousID              int,
    @ReceiptFormat           int,
    @ReceiptOrdering         int,
    @LocalCurrency           int,
    @FirstCurrency           int,
    @SecondCurrency          int,
    @ThirdCurrency           int,
    @CurrencyRateBank        int,
    @CurrencyRateType        int,
    @DateControlMethod       int,
    @OperationID             int,
    @ReferenceID             int,
    @TruvaID                 int,
    @GroupCode               nvarchar(20),
    @AlterCode               nvarchar(20),
    @PaymentMethod           int,
    @PaymentDayType          int,
    @PaymentDay              smallint,
    @PaymentCurrency         smallint,
    @AccountCash             varchar(20),
    @AccountVat              varchar(20),
    @AccountCalculatedVat    varchar(20),
    @AccountsFormat          varchar(40),
    @AccountsSeparator       varchar(40),
    @AccountsCheck           varchar(40),
    @LogoID                  varchar(30),
    @RegistrationID          varchar(30),
    @TaxNo                   varchar(20),
    @TaxOffice               varchar(60),
    @EInvoiceEmail           varchar(120),
    @IsEInvoice              tinyint,
    @IsReceiptCheck          tinyint,
    @IsCashAccountUse        tinyint,
    @IsReceiptNumbering      tinyint,
    @IsCashReceipt           tinyint,
    @IsCashAccountSelection  tinyint,
    @IsReceiptA4Size         tinyint,
    @IsDateAproved           tinyint,
    @IsEBookAproved          tinyint,
    @PostalAddress           nvarchar(300),
    @DeliveryAddress         nvarchar(300),
    @Email                   varchar(120),
    @Phone                   varchar(60),
    @Fax                     varchar(60),
    @Www                     varchar(60),
    @DateFrom                date,
    @DateTo                  date,
    @DateApproved            date,
    @DateChecked             date,
    @DateEBook               date,
    @WarningLine             decimal(18, 2),
    @WarningReceipt          decimal(18, 2),
    @Category                tinyint,
    @Level                   tinyint,
    @Points                  tinyint,
    @Status                  tinyint,
    @IsPermitable            tinyint,
    @IsBlacklist             tinyint,
    @IsDefault               tinyint,
    @IsSpecial               tinyint,
    @IconID                  int,
    @UserId                  int,
    @UserTerminal            nvarchar(60),
    @Request                 varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int = [system].[EntityFormID]('Compania', 0);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @CompanyName = LTRIM(RTRIM(ISNULL(@CompanyName, N'')));
            SET @CompanyCode = LTRIM(RTRIM(ISNULL(@CompanyCode, N'')));

            IF @CompanyName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The company name is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT
                   @OfficialName            = ISNULL(@OfficialName, N''),
                   @Commons                 = ISNULL(@Commons, N''),
                   @MainID                  = ISNULL(@MainID, 0),
                   @CountryID               = ISNULL(@CountryID, 0),
                   @NextID                  = ISNULL(@NextID, 0),
                   @PreviousID              = ISNULL(@PreviousID, 0),
                   @ReceiptFormat           = ISNULL(@ReceiptFormat, 0),
                   @ReceiptOrdering         = ISNULL(@ReceiptOrdering, 0),
                   @LocalCurrency           = ISNULL(@LocalCurrency, 0),
                   @FirstCurrency           = ISNULL(@FirstCurrency, 0),
                   @SecondCurrency          = ISNULL(@SecondCurrency, 0),
                   @ThirdCurrency           = ISNULL(@ThirdCurrency, 0),
                   @CurrencyRateBank        = ISNULL(@CurrencyRateBank, 0),
                   @CurrencyRateType        = ISNULL(@CurrencyRateType, 0),
                   @DateControlMethod       = ISNULL(@DateControlMethod, 0),
                   @OperationID             = ISNULL(@OperationID, 0),
                   @ReferenceID             = ISNULL(@ReferenceID, 0),
                   @TruvaID                 = ISNULL(@TruvaID, 0),
                   @GroupCode               = ISNULL(@GroupCode, N''),
                   @AlterCode               = ISNULL(@AlterCode, N''),
                   @PaymentMethod           = ISNULL(@PaymentMethod, 0),
                   @PaymentDayType          = ISNULL(@PaymentDayType, 0),
                   @PaymentDay              = ISNULL(@PaymentDay, 0),
                   @PaymentCurrency         = ISNULL(@PaymentCurrency, 0),
                   @AccountCash             = ISNULL(@AccountCash, ''),
                   @AccountVat              = ISNULL(@AccountVat, ''),
                   @AccountCalculatedVat    = ISNULL(@AccountCalculatedVat, ''),
                   @AccountsFormat          = ISNULL(@AccountsFormat, ''),
                   @AccountsSeparator       = ISNULL(@AccountsSeparator, ''),
                   @AccountsCheck           = ISNULL(@AccountsCheck, ''),
                   @LogoID                  = ISNULL(@LogoID, ''),
                   @RegistrationID          = ISNULL(@RegistrationID, ''),
                   @TaxNo                   = ISNULL(@TaxNo, ''),
                   @TaxOffice               = ISNULL(@TaxOffice, ''),
                   @EInvoiceEmail           = ISNULL(@EInvoiceEmail, ''),
                   @IsEInvoice              = ISNULL(@IsEInvoice, 0),
                   @IsReceiptCheck          = ISNULL(@IsReceiptCheck, 0),
                   @IsCashAccountUse        = ISNULL(@IsCashAccountUse, 0),
                   @IsReceiptNumbering      = ISNULL(@IsReceiptNumbering, 0),
                   @IsCashReceipt           = ISNULL(@IsCashReceipt, 0),
                   @IsCashAccountSelection  = ISNULL(@IsCashAccountSelection, 0),
                   @IsReceiptA4Size         = ISNULL(@IsReceiptA4Size, 0),
                   @IsDateAproved           = ISNULL(@IsDateAproved, 0),
                   @IsEBookAproved          = ISNULL(@IsEBookAproved, 0),
                   @PostalAddress           = ISNULL(@PostalAddress, N''),
                   @DeliveryAddress         = ISNULL(@DeliveryAddress, N''),
                   @Email                   = ISNULL(@Email, ''),
                   @Phone                   = ISNULL(@Phone, ''),
                   @Fax                     = ISNULL(@Fax, ''),
                   @Www                     = ISNULL(@Www, ''),
                   @WarningLine             = ISNULL(@WarningLine, 0),
                   @WarningReceipt          = ISNULL(@WarningReceipt, 0),
                   @Category                = ISNULL(@Category, 0),
                   @Level                   = ISNULL(@Level, 1),
                   @Points                  = ISNULL(@Points, 0),
                   @Status                  = ISNULL(@Status, 1),
                   @IsPermitable            = ISNULL(@IsPermitable, 1),
                   @IsBlacklist             = ISNULL(@IsBlacklist, 0),
                   @IsDefault               = ISNULL(@IsDefault, 0),
                   @IsSpecial               = ISNULL(@IsSpecial, 0),
                   @IconID                  = ISNULL(@IconID, 0);

            -- İletişim detayları (Commons JSON'ı) esastır: aynı bilgiyi taşıyan kolonlar JSON'dan yazılır.
            -- E-fatura adresi eski kayıtlarda küçük harfli anahtarda (einvoice) durur: yenisi boşsa o yazılır,
            -- ikisi de boşsa kolon boşalır.
            IF ISJSON(@Commons) = 1
                SELECT
                       @PostalAddress =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.address'), 300), @PostalAddress),
                       @TaxNo =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.taxno'), 20), @TaxNo),
                       @TaxOffice =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.taxoffice'), 60), @TaxOffice),
                       @Email =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.email.main'), 120), @Email),
                       @Phone =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.phone.main'), 60), @Phone),
                       @Fax =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.other.main'), 60), @Fax),
                       @Www =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.www'), 60), @Www),
                       @EInvoiceEmail =
                           ISNULL(LEFT(COALESCE(NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'), ''),
                                                NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.einvoice'), ''),
                                                JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'),
                                                JSON_VALUE(@Commons, '$.commonaddress.email.einvoice')), 120),
                                  @EInvoiceEmail);
        END;

        BEGIN TRANSACTION;

        -- Ad ve (boş değilse) kod aktif kartlar arasında tekildir.
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı adı ya da kodu ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            IF EXISTS (SELECT 1
                       FROM   [common].[Compania] AS C WITH (UPDLOCK, HOLDLOCK)
                       WHERE  C.[Active] = 1
                       AND    C.[CompanyName] = @CompanyName
                       AND    (@Request = 'CREATE' OR C.[CompanyID] <> @CompanyID))
                EXECUTE [system].[RaiseError] 409, 0, N'The company name is already in use.';

            IF @CompanyCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [common].[Compania] AS C WITH (UPDLOCK, HOLDLOCK)
                        WHERE  C.[Active] = 1
                        AND    C.[CompanyCode] = @CompanyCode
                        AND    (@Request = 'CREATE' OR C.[CompanyID] <> @CompanyID))
                EXECUTE [system].[RaiseError] 409, 0, N'The company code is already in use.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @CompanyID = NEXT VALUE FOR [common].[CompaniaID];

            INSERT INTO [common].[Compania]
                ([CompanyID], [CompanyCode], [CompanyName], [OfficialName], [Commons], [MainID], [CountryID],
                 [NextID], [PreviousID], [ReceiptFormat], [ReceiptOrdering], [LocalCurrency], [FirstCurrency],
                 [SecondCurrency], [ThirdCurrency], [CurrencyRateBank], [CurrencyRateType], [DateControlMethod],
                 [OperationID], [ReferenceID], [TruvaID], [GroupCode], [AlterCode], [PaymentMethod], [PaymentDayType],
                 [PaymentDay], [PaymentCurrency], [AccountCash], [AccountVat], [AccountCalculatedVat],
                 [AccountsFormat], [AccountsSeparator], [AccountsCheck], [LogoID], [RegistrationID], [TaxNo],
                 [TaxOffice], [EInvoiceEmail], [IsEInvoice], [IsReceiptCheck], [IsCashAccountUse],
                 [IsReceiptNumbering], [IsCashReceipt], [IsCashAccountSelection], [IsReceiptA4Size], [IsDateAproved],
                 [IsEBookAproved], [PostalAddress], [DeliveryAddress], [Email], [Phone], [Fax], [Www], [DateFrom],
                 [DateTo], [DateApproved], [DateChecked], [DateEBook], [WarningLine], [WarningReceipt], [Category],
                 [Level], [Points], [Status], [IsPermitable], [IsBlacklist], [IsDefault], [IsSpecial], [IconID],
                 [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@CompanyID, @CompanyCode, @CompanyName, @OfficialName, @Commons, @MainID, @CountryID, @NextID,
                 @PreviousID, @ReceiptFormat, @ReceiptOrdering, @LocalCurrency, @FirstCurrency, @SecondCurrency,
                 @ThirdCurrency, @CurrencyRateBank, @CurrencyRateType, @DateControlMethod, @OperationID, @ReferenceID,
                 @TruvaID, @GroupCode, @AlterCode, @PaymentMethod, @PaymentDayType, @PaymentDay, @PaymentCurrency,
                 @AccountCash, @AccountVat, @AccountCalculatedVat, @AccountsFormat, @AccountsSeparator,
                 @AccountsCheck, @LogoID, @RegistrationID, @TaxNo, @TaxOffice, @EInvoiceEmail, @IsEInvoice,
                 @IsReceiptCheck, @IsCashAccountUse, @IsReceiptNumbering, @IsCashReceipt, @IsCashAccountSelection,
                 @IsReceiptA4Size, @IsDateAproved, @IsEBookAproved, @PostalAddress, @DeliveryAddress, @Email, @Phone,
                 @Fax, @Www, @DateFrom, @DateTo, @DateApproved, @DateChecked, @DateEBook, @WarningLine,
                 @WarningReceipt, @Category, @Level, @Points, @Status, @IsPermitable, @IsBlacklist, @IsDefault,
                 @IsSpecial, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[Compania]
            SET
                   [CompanyCode]             = @CompanyCode,
                   [CompanyName]             = @CompanyName,
                   [OfficialName]            = @OfficialName,
                   [Commons]                 = @Commons,
                   [MainID]                  = @MainID,
                   [CountryID]               = @CountryID,
                   [NextID]                  = @NextID,
                   [PreviousID]              = @PreviousID,
                   [ReceiptFormat]           = @ReceiptFormat,
                   [ReceiptOrdering]         = @ReceiptOrdering,
                   [LocalCurrency]           = @LocalCurrency,
                   [FirstCurrency]           = @FirstCurrency,
                   [SecondCurrency]          = @SecondCurrency,
                   [ThirdCurrency]           = @ThirdCurrency,
                   [CurrencyRateBank]        = @CurrencyRateBank,
                   [CurrencyRateType]        = @CurrencyRateType,
                   [DateControlMethod]       = @DateControlMethod,
                   [OperationID]             = @OperationID,
                   [ReferenceID]             = @ReferenceID,
                   [TruvaID]                 = @TruvaID,
                   [GroupCode]               = @GroupCode,
                   [AlterCode]               = @AlterCode,
                   [PaymentMethod]           = @PaymentMethod,
                   [PaymentDayType]          = @PaymentDayType,
                   [PaymentDay]              = @PaymentDay,
                   [PaymentCurrency]         = @PaymentCurrency,
                   [AccountCash]             = @AccountCash,
                   [AccountVat]              = @AccountVat,
                   [AccountCalculatedVat]    = @AccountCalculatedVat,
                   [AccountsFormat]          = @AccountsFormat,
                   [AccountsSeparator]       = @AccountsSeparator,
                   [AccountsCheck]           = @AccountsCheck,
                   [LogoID]                  = @LogoID,
                   [RegistrationID]          = @RegistrationID,
                   [TaxNo]                   = @TaxNo,
                   [TaxOffice]               = @TaxOffice,
                   [EInvoiceEmail]           = @EInvoiceEmail,
                   [IsEInvoice]              = @IsEInvoice,
                   [IsReceiptCheck]          = @IsReceiptCheck,
                   [IsCashAccountUse]        = @IsCashAccountUse,
                   [IsReceiptNumbering]      = @IsReceiptNumbering,
                   [IsCashReceipt]           = @IsCashReceipt,
                   [IsCashAccountSelection]  = @IsCashAccountSelection,
                   [IsReceiptA4Size]         = @IsReceiptA4Size,
                   [IsDateAproved]           = @IsDateAproved,
                   [IsEBookAproved]          = @IsEBookAproved,
                   [PostalAddress]           = @PostalAddress,
                   [DeliveryAddress]         = @DeliveryAddress,
                   [Email]                   = @Email,
                   [Phone]                   = @Phone,
                   [Fax]                     = @Fax,
                   [Www]                     = @Www,
                   [DateFrom]                = @DateFrom,
                   [DateTo]                  = @DateTo,
                   [DateApproved]            = @DateApproved,
                   [DateChecked]             = @DateChecked,
                   [DateEBook]               = @DateEBook,
                   [WarningLine]             = @WarningLine,
                   [WarningReceipt]          = @WarningReceipt,
                   [Category]                = @Category,
                   [Level]                   = @Level,
                   [Points]                  = @Points,
                   [Status]                  = @Status,
                   [IsPermitable]            = @IsPermitable,
                   [IsBlacklist]             = @IsBlacklist,
                   [IsDefault]               = @IsDefault,
                   [IsSpecial]               = @IsSpecial,
                   [IconID]                  = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [CompanyID] = @CompanyID
            AND    [Active]    = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [common].[Compania]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [CompanyID] = @CompanyID
            AND    [Active]    = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        COMMIT TRANSACTION;

        SELECT @CompanyID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            BEGIN TRY
                EXECUTE [system].[ErrorLoger];
            END TRY
            BEGIN CATCH
            END CATCH;
        END;
        THROW;
    END CATCH
END
GO
