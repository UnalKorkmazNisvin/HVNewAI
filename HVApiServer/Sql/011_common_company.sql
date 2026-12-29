/* ============================================================================
   HappyVerse - [common].[Company]: şirket / cari kartları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-010 script'leri çalışmış olmalıdır.

   Yordamlar: GetCompanyList, GetCompanyItem, CrudCompany (eski CrudCompany'nin yerini alır).
   Tür     : şirketler [Category] alanıyla alt tanımlara ayrılır (ör. transfer, uçak, tur şirketleri).
             Menüdeki alt tanımlar [system].[EntityForms] tablosundaki ('Company', <Category>) satırlarıdır.
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Company', <Category>) satırından, o satır
             yoksa ya da numarası girilmemişse ('Company', 0) satırından gelir ([system].[EntityFormID]).
             Hiçbiri yoksa işlemler tam yetkili profil dışında herkese kapalıdır; satırlar System > Entities
             ekranından girilir.
             Liste ve tek kayıt Read (10444) ister: şirket kartı ticari veridir (vergi no, limit, adres).
   Adlar   : CompanyName / OfficialName düz metindir (çok dilli JSON değildir).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Aktif şirketler. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @Category: alt tanımın türü (menüdeki satır). Yetki o türün formuna göre denetlenir; 0 ise tüm şirketler
   listelenir ve yetki tablonun genel formundan ('Company', 0) istenir. */
CREATE OR ALTER PROCEDURE [common].[GetCompanyList]
(
    @UserId     int,
    @CategoryID int      = 0,
    @CountryID  int      = 0,
    @Status     smallint = -1,
    @Category   int      = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Category = IIF(ISNULL(@Category, 0) < 0, 0, ISNULL(@Category, 0));

    DECLARE @FormID int = [system].[EntityFormID]('Company', @Category);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[CompanyID], C.[CompanyCode], C.[CompanyName], C.[OfficialName], C.[CategoryID], C.[MainID],
           C.[CountryID], C.[TruvaID], C.[GroupCode], C.[AlterCode], C.[TaxNo], C.[TaxOffice], C.[Email],
           C.[Phone], C.[Category], C.[Level], C.[Status], C.[Points],
           CAST(IIF(C.[IsBlacklist] = 1, 1, 0) AS bit)   AS [IsBlacklist],
           CAST(IIF(C.[IsCompany] = 1, 1, 0) AS bit)     AS [IsCompany],
           CAST(IIF(C.[IsAccounting] = 1, 1, 0) AS bit)  AS [IsAccounting],
           CAST(IIF(C.[IsOperational] = 1, 1, 0) AS bit) AS [IsOperational],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit)     AS [IsDefault],
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit)     AS [IsSpecial],
           C.[IconID]
    FROM   [common].[Company] AS C
    WHERE  C.[Active] = 1
    AND    (@Category = 0 OR C.[Category] = @Category)
    AND    (ISNULL(@CategoryID, 0) <= 0 OR C.[CategoryID] = @CategoryID)
    AND    (ISNULL(@CountryID, 0) <= 0 OR C.[CountryID] = @CountryID)
    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    ORDER BY C.[CompanyName], C.[CompanyID]
    OPTION (RECOMPILE);
END
GO

/* Tek şirketin tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez.
   Yetki kaydın türünün (Category) formuna göre denetlenir. */
CREATE OR ALTER PROCEDURE [common].[GetCompanyItem]
(
    @UserId    int,
    @CompanyID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Category int = ISNULL((SELECT C.[Category]
                                    FROM   [common].[Company] AS C
                                    WHERE  C.[CompanyID] = @CompanyID
                                    AND    C.[Active] = 1), 0);
    DECLARE @FormID   int = [system].[EntityFormID]('Company', @Category);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[CompanyID], C.[CompanyCode], C.[CompanyName], C.[OfficialName], C.[Commons], C.[Comments],
           C.[CategoryID], C.[MainID], C.[ReferenceID], C.[NextID], C.[PreviousID], C.[CountryID], C.[TruvaID],
           C.[GroupCode], C.[AlterCode], C.[PaymentMethod], C.[PaymentDayType], C.[PaymentDay],
           C.[PaymentCurrency], C.[CreditLimit], C.[PostalAddress], C.[DeliveryAddress], C.[TaxNo],
           C.[TaxOffice], C.[EInvoice], C.[EInvEmail], C.[Email], C.[Phone], C.[Fax], C.[Www], C.[OpenedDate],
           C.[ClosedDate], C.[Category], C.[Level], C.[Status], C.[Points],
           CAST(IIF(C.[IsPermitable] = 1, 1, 0) AS bit)  AS [IsPermitable],
           CAST(IIF(C.[IsBlacklist] = 1, 1, 0) AS bit)   AS [IsBlacklist],
           CAST(IIF(C.[IsCompany] = 1, 1, 0) AS bit)     AS [IsCompany],
           CAST(IIF(C.[IsAccounting] = 1, 1, 0) AS bit)  AS [IsAccounting],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit)     AS [IsDefault],
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit)     AS [IsSpecial],
           CAST(IIF(C.[IsOperational] = 1, 1, 0) AS bit) AS [IsOperational],
           C.[IconID], C.[CreatedBy], C.[CreatedTerminal], C.[CreatedAt], C.[UpdatedBy], C.[UpdatedTerminal],
           C.[UpdatedAt]
    FROM   [common].[Company] AS C
    WHERE  C.[CompanyID] = @CompanyID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün (Category) formu (Create 10443, Update 10442,
   Delete 10441); tür güncelleme ve silmede kayıttan gelir.
   - Kaydın türü (Category) sonradan değiştirilemez (422).
   - CompanyName zorunludur. CompanyName ve (boş değilse) CompanyCode aynı türdeki (Category) aktif şirketler
     arasında tekildir (409).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır: metin '', sayı 0, Category / Level /
     Status 1, EInvoice 1. OpenedDate ve ClosedDate boş (NULL) kalabilir.
   - İletişim detayları (@Commons JSON'ı) esastır: PostalAddress, TaxNo, TaxOffice, Email, EInvEmail, Phone, Fax
     ve Www kolonları JSON'daki değerlerle yazılır (commonaddress altındaki address, taxno, taxoffice,
     email.main, email.eInvoice, phone.main, other.main, www). JSON'da olmayan anahtarın kolonu gönderilen
     değerle kalır. Var olan kayıtların eşitlenmesi: 012_common_company_sync.sql.
   - DELETE şirketi silinmiş işaretler (Active = 9).
   - Yeni numara [common].[CompanyID] sequence'inden alınır.
   - Yazmadan sonra kartın iletişim detayları rehbere eşitlenir: [workspace].[SyncContacts]
     (017_workspace_contacts.sql; bu dosyadan önce çalıştırılmış olmalı).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudCompany]
(
    @CompanyID       int,
    @CompanyCode     nvarchar(10),
    @CompanyName     nvarchar(80),
    @OfficialName    nvarchar(120),
    @Commons         nvarchar(4000),
    @Comments        nvarchar(4000),
    @CategoryID      int,
    @MainID          int,
    @ReferenceID     int,
    @NextID          int,
    @PreviousID      int,
    @CountryID       int,
    @TruvaID         int,
    @GroupCode       nvarchar(20),
    @AlterCode       nvarchar(20),
    @PaymentMethod   int,
    @PaymentDayType  int,
    @PaymentDay      smallint,
    @PaymentCurrency smallint,
    @CreditLimit     decimal(18, 2),
    @PostalAddress   nvarchar(300),
    @DeliveryAddress nvarchar(300),
    @TaxNo           varchar(20),
    @TaxOffice       varchar(60),
    @EInvoice        tinyint,
    @EInvEmail       varchar(120),
    @Email           varchar(120),
    @Phone           varchar(60),
    @Fax             varchar(60),
    @Www             varchar(60),
    @OpenedDate      date,
    @ClosedDate      date,
    @Category        tinyint,
    @Level           tinyint,
    @Status          tinyint,
    @Points          tinyint,
    @IsPermitable    tinyint,
    @IsBlacklist     tinyint,
    @IsCompany       tinyint,
    @IsAccounting    tinyint,
    @IsDefault       tinyint,
    @IsSpecial       tinyint,
    @IsOperational   tinyint,
    @IconID          int,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel  int;
    DECLARE @FormID      int;
    DECLARE @Found       bit     = 0;
    DECLARE @RowCategory tinyint;
    -- Gönderilen tür: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).
    DECLARE @CategoryIn  tinyint = @Category;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @CompanyName = LTRIM(RTRIM(ISNULL(@CompanyName, N'')));
            SET @CompanyCode = LTRIM(RTRIM(ISNULL(@CompanyCode, N'')));

            IF @CompanyName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The company name is required.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT @OfficialName    = ISNULL(@OfficialName, N''),
                   @Commons         = ISNULL(@Commons, N''),
                   @Comments        = ISNULL(@Comments, N''),
                   @CategoryID      = ISNULL(@CategoryID, 0),
                   @MainID          = ISNULL(@MainID, 0),
                   @ReferenceID     = ISNULL(@ReferenceID, 0),
                   @NextID          = ISNULL(@NextID, 0),
                   @PreviousID      = ISNULL(@PreviousID, 0),
                   @CountryID       = ISNULL(@CountryID, 0),
                   @TruvaID         = ISNULL(@TruvaID, 0),
                   @GroupCode       = ISNULL(@GroupCode, N''),
                   @AlterCode       = ISNULL(@AlterCode, N''),
                   @PaymentMethod   = ISNULL(@PaymentMethod, 0),
                   @PaymentDayType  = ISNULL(@PaymentDayType, 0),
                   @PaymentDay      = ISNULL(@PaymentDay, 0),
                   @PaymentCurrency = ISNULL(@PaymentCurrency, 0),
                   @CreditLimit     = ISNULL(@CreditLimit, 0),
                   @PostalAddress   = ISNULL(@PostalAddress, N''),
                   @DeliveryAddress = ISNULL(@DeliveryAddress, N''),
                   @TaxNo           = ISNULL(@TaxNo, ''),
                   @TaxOffice       = ISNULL(@TaxOffice, ''),
                   @EInvoice        = ISNULL(@EInvoice, 1),
                   @EInvEmail       = ISNULL(@EInvEmail, ''),
                   @Email           = ISNULL(@Email, ''),
                   @Phone           = ISNULL(@Phone, ''),
                   @Fax             = ISNULL(@Fax, ''),
                   @Www             = ISNULL(@Www, ''),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1),
                   @Points          = ISNULL(@Points, 0),
                   @IsPermitable    = ISNULL(@IsPermitable, 0),
                   @IsBlacklist     = ISNULL(@IsBlacklist, 0),
                   @IsCompany       = ISNULL(@IsCompany, 0),
                   @IsAccounting    = ISNULL(@IsAccounting, 0),
                   @IsDefault       = ISNULL(@IsDefault, 0),
                   @IsSpecial       = ISNULL(@IsSpecial, 0),
                   @IsOperational   = ISNULL(@IsOperational, 0),
                   @IconID          = ISNULL(@IconID, 0);

            -- İletişim detayları (Commons JSON'ı) esastır: aynı bilgiyi taşıyan kolonlar JSON'dan yazılır.
            -- JSON'da bulunmayan anahtarın kolonu gönderilen değerle kalır; metinler kolon uzunluğuna kesilir.
            -- E-fatura adresi eski kayıtlarda küçük harfli anahtarda (einvoice) durur: yenisi boşsa o yazılır,
            -- ikisi de boşsa kolon boşalır.
            IF ISJSON(@Commons) = 1
                SELECT @PostalAddress =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.address'), 300), @PostalAddress),
                       @TaxNo =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.taxno'), 20), @TaxNo),
                       @TaxOffice =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.taxoffice'), 60), @TaxOffice),
                       @Email =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.email.main'), 120), @Email),
                       @EInvEmail =
                           ISNULL(LEFT(COALESCE(NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'), ''),
                                                NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.einvoice'), ''),
                                                JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'),
                                                JSON_VALUE(@Commons, '$.commonaddress.email.einvoice')), 120),
                                  @EInvEmail),
                       @Phone =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.phone.main'), 60), @Phone),
                       @Fax =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.other.main'), 60), @Fax),
                       @Www =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.www'), 60), @Www);
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found       = 1,
                   @RowCategory = C.[Category]
            FROM   [common].[Company] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[CompanyID] = @CompanyID
            AND    C.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@CategoryIn, @RowCategory) <> @RowCategory
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @Category = @RowCategory;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Company', ISNULL(@Category, 1));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        -- Ad ve (boş değilse) kod, aynı türdeki (Category) aktif şirketler arasında tekildir: aynı ad farklı
        -- türlerde (ör. hem transfer hem tur şirketi) açılabilir. @Category bu noktada kaydın türüdür.
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı adı ya da kodu ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            IF EXISTS (SELECT 1
                       FROM   [common].[Company] AS C WITH (UPDLOCK, HOLDLOCK)
                       WHERE  C.[Active] = 1
                       AND    C.[Category] = @Category
                       AND    C.[CompanyName] = @CompanyName
                       AND    (@Request = 'CREATE' OR C.[CompanyID] <> @CompanyID))
                EXECUTE [system].[RaiseError] 409, 0, N'The company name is already in use.';

            IF @CompanyCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [common].[Company] AS C WITH (UPDLOCK, HOLDLOCK)
                        WHERE  C.[Active] = 1
                        AND    C.[Category] = @Category
                        AND    C.[CompanyCode] = @CompanyCode
                        AND    (@Request = 'CREATE' OR C.[CompanyID] <> @CompanyID))
                EXECUTE [system].[RaiseError] 409, 0, N'The company code is already in use.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @CompanyID = NEXT VALUE FOR [common].[CompanyID];

            INSERT INTO [common].[Company]
                ([CompanyID], [CompanyCode], [CompanyName], [OfficialName], [Commons], [Comments], [CategoryID],
                 [MainID], [ReferenceID], [NextID], [PreviousID], [CountryID], [TruvaID], [GroupCode], [AlterCode],
                 [PaymentMethod], [PaymentDayType], [PaymentDay], [PaymentCurrency], [CreditLimit],
                 [PostalAddress], [DeliveryAddress], [TaxNo], [TaxOffice], [EInvoice], [EInvEmail], [Email],
                 [Phone], [Fax], [Www], [OpenedDate], [ClosedDate], [Category], [Level], [Status], [Points],
                 [IsPermitable], [IsBlacklist], [IsCompany], [IsAccounting], [IsDefault], [IsSpecial],
                 [IsOperational], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@CompanyID, @CompanyCode, @CompanyName, @OfficialName, @Commons, @Comments, @CategoryID,
                 @MainID, @ReferenceID, @NextID, @PreviousID, @CountryID, @TruvaID, @GroupCode, @AlterCode,
                 @PaymentMethod, @PaymentDayType, @PaymentDay, @PaymentCurrency, @CreditLimit,
                 @PostalAddress, @DeliveryAddress, @TaxNo, @TaxOffice, @EInvoice, @EInvEmail, @Email,
                 @Phone, @Fax, @Www, @OpenedDate, @ClosedDate, @Category, @Level, @Status, @Points,
                 @IsPermitable, @IsBlacklist, @IsCompany, @IsAccounting, @IsDefault, @IsSpecial,
                 @IsOperational, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[Company]
            SET    [CompanyCode]     = @CompanyCode,
                   [CompanyName]     = @CompanyName,
                   [OfficialName]    = @OfficialName,
                   [Commons]         = @Commons,
                   [Comments]        = @Comments,
                   [CategoryID]      = @CategoryID,
                   [MainID]          = @MainID,
                   [ReferenceID]     = @ReferenceID,
                   [NextID]          = @NextID,
                   [PreviousID]      = @PreviousID,
                   [CountryID]       = @CountryID,
                   [TruvaID]         = @TruvaID,
                   [GroupCode]       = @GroupCode,
                   [AlterCode]       = @AlterCode,
                   [PaymentMethod]   = @PaymentMethod,
                   [PaymentDayType]  = @PaymentDayType,
                   [PaymentDay]      = @PaymentDay,
                   [PaymentCurrency] = @PaymentCurrency,
                   [CreditLimit]     = @CreditLimit,
                   [PostalAddress]   = @PostalAddress,
                   [DeliveryAddress] = @DeliveryAddress,
                   [TaxNo]           = @TaxNo,
                   [TaxOffice]       = @TaxOffice,
                   [EInvoice]        = @EInvoice,
                   [EInvEmail]       = @EInvEmail,
                   [Email]           = @Email,
                   [Phone]           = @Phone,
                   [Fax]             = @Fax,
                   [Www]             = @Www,
                   [OpenedDate]      = @OpenedDate,
                   [ClosedDate]      = @ClosedDate,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [Points]          = @Points,
                   [IsPermitable]    = @IsPermitable,
                   [IsBlacklist]     = @IsBlacklist,
                   [IsCompany]       = @IsCompany,
                   [IsAccounting]    = @IsAccounting,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IsOperational]   = @IsOperational,
                   [IconID]          = @IconID,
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
            UPDATE [common].[Company]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [CompanyID] = @CompanyID
            AND    [Active]    = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        -- İletişim detayları rehbere eşitlenir (silmede kartın rehber satırları da silinmiş işaretlenir).
        EXECUTE [workspace].[SyncContacts] 1, @CompanyID, @UserId, @UserTerminal;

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
