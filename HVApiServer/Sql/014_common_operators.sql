/* ============================================================================
   HappyVerse - [common].[Operators]: tur operatörü kartları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-011 script'leri çalışmış olmalıdır.
   Bu dosya üretilmiştir: HVApiServer\Tools\gen_common_sql.py (spec: Tools\specs). Elle değiştirmeyin.

   Yordamlar: GetOperatorsList, GetOperatorsItem, CrudOperators.
   Anahtar : [OperatorID]; yeni numara [common].[OperatorID] sequence'inden alınır.
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Operators', 0) satırından gelir
             ([system].[EntityFormID]). Satır yoksa ya da FormID 0 ise işlemler tam yetkili profil dışında
             herkese kapalıdır; satır System > Entities ekranından girilir.
             Liste ve tek kayıt Read (10444) ister: kart ticari veridir.
   Adlar   : [OperatorName] / [OperatorHint] çok dilli JSON'dur ({"names":[{"code":"EN","name":".."}]}).
   İletişim: [Commons] kolonundaki JSON (iletişim detayları) esastır; aynı bilgiyi taşıyan kolonlar
             (TaxCode, TaxName, EInvMail) kaydederken JSON'dan yazılır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Aktif kayıtlar. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. Adlar İngilizce ve @Language dilinde gelir.
   Sayfalama (isteğe bağlı; gönderilmezse tüm kayıtlar döner):
     @Search   : İngilizce adda, kullanıcı dilindeki adda ya da kodda geçen parça (joker karakterler düz sayılır).
     @SortBy   : Name (varsayılan), Code, Id; başına '-' azalan sıra. Bilinmeyen değer varsayılan sırayı verir.
     @Page     : 1'den başlar. @PageSize: boş ya da <= 0 ise sayfalama yok; en çok 500.
   TotalCount: süzgeçlere uyan toplam kayıt sayısı (her satırda aynı; API bunu "total" olarak ayırır). */
CREATE OR ALTER PROCEDURE [common].[GetOperatorsList]
(
    @UserId     int,
    @Language   varchar(3),
    @CategoryID int      = 0,
    @CountryID  int      = 0,
    @Status     smallint = -1,
    @Search     nvarchar(100) = NULL,
    @SortBy     varchar(20)   = NULL,
    @Page       int           = NULL,
    @PageSize   int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Operators', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, NULL, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(@Size IS NULL OR ISNULL(@Page, 1) < 1, 0, CAST(@Page - 1 AS bigint) * @Size);
    DECLARE @Sort varchar(20) = UPPER(LTRIM(RTRIM(ISNULL(@SortBy, ''))));
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    SELECT C.[OperatorID], C.[OperatorCode], C.[CategoryID], C.[CountryID], C.[MarketID], C.[MainOperatorID],
           C.[GiataCode], C.[GroupCode], C.[Order], C.[Category], C.[Level], C.[Status], C.[IconID],
           N.TextEN AS NameEN, N.TextUser AS NameUser,
           COUNT(*) OVER () AS [TotalCount]
    FROM   [common].[Operators] AS C
    CROSS APPLY [system].[CaptionTexts](C.[OperatorName], @Language) AS N
    WHERE  C.[Active] = 1
    AND    (ISNULL(@CategoryID, 0) <= 0 OR C.[CategoryID] = @CategoryID)
    AND    (ISNULL(@CountryID, 0) <= 0 OR C.[CountryID] = @CountryID)
    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    AND    (@Like IS NULL OR N.TextEN LIKE @Like ESCAPE N'\' OR N.TextUser LIKE @Like ESCAPE N'\'
            OR C.[OperatorCode] LIKE @Like ESCAPE N'\')
    ORDER BY CASE WHEN @Sort = '-NAME' THEN N.TextEN END DESC,
             CASE WHEN @Sort = 'CODE' THEN C.[OperatorCode] END,
             CASE WHEN @Sort = '-CODE' THEN C.[OperatorCode] END DESC,
             CASE WHEN @Sort = 'ID' THEN C.[OperatorID] END,
             CASE WHEN @Sort = '-ID' THEN C.[OperatorID] END DESC,
             N.TextEN, C.[OperatorID]
    OFFSET @Skip ROWS FETCH NEXT ISNULL(@Size, 2147483647) ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[GetOperatorsItem]
(
    @UserId     int,
    @OperatorID int,
    @Language   varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Operators', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[OperatorID], C.[OperatorCode], C.[Commons], C.[Details], C.[CategoryID], C.[CountryID], C.[MarketID],
           C.[InvoicingID], C.[PaymentID], C.[GroupID], C.[OperationID], C.[AccountingID], C.[LocationID],
           C.[MainOperatorID], C.[Order], C.[GiataCode], C.[AlterCode], C.[GroupCode], C.[TaxCode], C.[TaxName],
           C.[AcctCode], C.[EInvoice], C.[EInvMail], C.[TruvaID], C.[ReferenceID], C.[RateMin], C.[RateMax],
           C.[StayMin], C.[StayMax], C.[DateFrom], C.[DateTo], C.[Category], C.[Level], C.[Status],
           CAST(IIF(C.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(C.[IsUnderMain] = 1, 1, 0) AS bit) AS [IsUnderMain],
           CAST(IIF(C.[IsVisibleToWeb] = 1, 1, 0) AS bit) AS [IsVisibleToWeb],
           CAST(IIF(C.[IsContracting] = 1, 1, 0) AS bit) AS [IsContracting],
           CAST(IIF(C.[IsPermitable] = 1, 1, 0) AS bit) AS [IsPermitable],
           CAST(IIF(C.[IsBuyingtoMain] = 1, 1, 0) AS bit) AS [IsBuyingtoMain],
           CAST(IIF(C.[IsSellingtoMain] = 1, 1, 0) AS bit) AS [IsSellingtoMain],
           CAST(IIF(C.[IsOperational] = 1, 1, 0) AS bit) AS [IsOperational],
           CAST(IIF(C.[IsIntegrated] = 1, 1, 0) AS bit) AS [IsIntegrated],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], C.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser,
           C.[OperatorName] AS NamesJson, C.[OperatorHint] AS HintsJson, CONVERT(bigint, C.[Version]) AS [RowVersion],
           C.[CreatedBy], C.[CreatedTerminal], C.[CreatedAt], C.[UpdatedBy], C.[UpdatedTerminal], C.[UpdatedAt]
    FROM   [common].[Operators] AS C
    CROSS APPLY [system].[CaptionTexts](C.[OperatorName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[OperatorHint], @Language) AS H
    WHERE  C.[OperatorID] = @OperatorID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Operators formu (Create 10443, Update 10442, Delete 10441).
   - Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
     dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz (@NamesJson / @HintsJson: dil detayları).
   - İngilizce ad zorunludur. Kod (boş değilse), İngilizce ad ve (boş değilse) Türkçe ad aktif kayıtlar
     arasında tekildir (409).
   - DateFrom ve DateTo birlikte verilmişse DateTo, DateFrom'dan önce olamaz (400).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır.
   - Eşzamanlı düzenleme: @RowVersion, kaydın okunduğu andaki sürümdür (Get...Item RowVersion = [Version]).
     Kayıt arada başka bir oturumda değiştiyse güncelleme ve silme yapılmaz (409). NULL ise denetlenmez.
   - İletişim detayları (@Commons JSON'ı) esastır: TaxCode, TaxName, EInvMail kolonları JSON'daki değerlerle yazılır;
     JSON'da olmayan anahtarın kolonu gönderilen değerle kalır, metinler kolon uzunluğuna kesilir.
   - DELETE kaydı silinmiş işaretler (Active = 9).
   - Yazmadan sonra kartın iletişim detayları rehbere eşitlenir: [workspace].[SyncContacts]
     (017_workspace_contacts.sql; bu dosyadan önce çalıştırılmış olmalı).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudOperators]
(
    @OperatorID       int,
    @Language         varchar(3),
    @NameEN           nvarchar(max),
    @NameTR           nvarchar(max),
    @NameUser         nvarchar(max),
    @HintEN           nvarchar(max),
    @HintTR           nvarchar(max),
    @HintUser         nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson        nvarchar(max) = NULL,
    @HintsJson        nvarchar(max) = NULL,
    @OperatorCode     nvarchar(14),
    @Commons          nvarchar(4000),
    @Details          varchar(4000),
    @CategoryID       int,
    @CountryID        int,
    @MarketID         int,
    @InvoicingID      int,
    @PaymentID        int,
    @GroupID          int,
    @OperationID      int,
    @AccountingID     int,
    @LocationID       int,
    @MainOperatorID   int,
    @Order            smallint,
    @GiataCode        varchar(20),
    @AlterCode        varchar(20),
    @GroupCode        nvarchar(20),
    @TaxCode          varchar(20),
    @TaxName          varchar(80),
    @AcctCode         varchar(20),
    @EInvoice         tinyint,
    @EInvMail         varchar(80),
    @TruvaID          int,
    @ReferenceID      int,
    @RateMin          numeric(15, 2),
    @RateMax          numeric(15, 2),
    @StayMin          smallint,
    @StayMax          smallint,
    @DateFrom         date,
    @DateTo           date,
    @Category         tinyint,
    @Level            tinyint,
    @Status           tinyint,
    @IsCommon         tinyint,
    @IsUnderMain      tinyint,
    @IsVisibleToWeb   tinyint,
    @IsContracting    tinyint,
    @IsPermitable     tinyint,
    @IsBuyingtoMain   tinyint,
    @IsSellingtoMain  tinyint,
    @IsOperational    tinyint,
    @IsIntegrated     tinyint,
    @IsDefault        tinyint,
    @IsSpecial        tinyint,
    @IconID           int,
    @RowVersion       bigint = NULL,
    @UserId           int,
    @UserTerminal     nvarchar(60),
    @Request          varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @NameJson   nvarchar(max);
    DECLARE @HintJson   nvarchar(max);
    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @CurrentVer bigint;
    DECLARE @FormID     int = [system].[EntityFormID]('Operators', 0);

    SET @Language = UPPER(@Language);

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
            SET @NameEN = LTRIM(RTRIM(ISNULL(@NameEN, N'')));
            SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));
            SET @OperatorCode = LTRIM(RTRIM(ISNULL(@OperatorCode, N'')));

            IF @NameEN = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT
                   @Commons          = ISNULL(@Commons, N'{}'),
                   @Details          = ISNULL(@Details, '{}'),
                   @CategoryID       = ISNULL(@CategoryID, 0),
                   @CountryID        = ISNULL(@CountryID, 0),
                   @MarketID         = ISNULL(@MarketID, 0),
                   @InvoicingID      = ISNULL(@InvoicingID, 0),
                   @PaymentID        = ISNULL(@PaymentID, 0),
                   @GroupID          = ISNULL(@GroupID, 0),
                   @OperationID      = ISNULL(@OperationID, 0),
                   @AccountingID     = ISNULL(@AccountingID, 0),
                   @LocationID       = ISNULL(@LocationID, 0),
                   @MainOperatorID   = ISNULL(@MainOperatorID, 0),
                   @Order            = ISNULL(@Order, 0),
                   @GiataCode        = ISNULL(@GiataCode, ''),
                   @AlterCode        = ISNULL(@AlterCode, ''),
                   @GroupCode        = ISNULL(@GroupCode, N''),
                   @TaxCode          = ISNULL(@TaxCode, ''),
                   @TaxName          = ISNULL(@TaxName, ''),
                   @AcctCode         = ISNULL(@AcctCode, ''),
                   @EInvoice         = ISNULL(@EInvoice, 0),
                   @EInvMail         = ISNULL(@EInvMail, ''),
                   @TruvaID          = ISNULL(@TruvaID, 0),
                   @ReferenceID      = ISNULL(@ReferenceID, 0),
                   @RateMin          = ISNULL(@RateMin, 0),
                   @RateMax          = ISNULL(@RateMax, 0),
                   @StayMin          = ISNULL(@StayMin, 0),
                   @StayMax          = ISNULL(@StayMax, 0),
                   @DateFrom         = ISNULL(@DateFrom, '19000101'),
                   @DateTo           = ISNULL(@DateTo, '19000101'),
                   @Category         = ISNULL(@Category, 1),
                   @Level            = ISNULL(@Level, 1),
                   @Status           = ISNULL(@Status, 1),
                   @IsCommon         = ISNULL(@IsCommon, 0),
                   @IsUnderMain      = ISNULL(@IsUnderMain, 0),
                   @IsVisibleToWeb   = ISNULL(@IsVisibleToWeb, 0),
                   @IsContracting    = ISNULL(@IsContracting, 1),
                   @IsPermitable     = ISNULL(@IsPermitable, 1),
                   @IsBuyingtoMain   = ISNULL(@IsBuyingtoMain, 0),
                   @IsSellingtoMain  = ISNULL(@IsSellingtoMain, 0),
                   @IsOperational    = ISNULL(@IsOperational, 0),
                   @IsIntegrated     = ISNULL(@IsIntegrated, 0),
                   @IsDefault        = ISNULL(@IsDefault, 0),
                   @IsSpecial        = ISNULL(@IsSpecial, 0),
                   @IconID           = ISNULL(@IconID, 0);

            -- İletişim detayları (Commons JSON'ı) esastır: aynı bilgiyi taşıyan kolonlar JSON'dan yazılır.
            -- E-fatura adresi eski kayıtlarda küçük harfli anahtarda (einvoice) durur: yenisi boşsa o yazılır,
            -- ikisi de boşsa kolon boşalır.
            IF ISJSON(@Commons) = 1
                SELECT
                       @TaxCode =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.taxno'), 20), @TaxCode),
                       @TaxName =
                           ISNULL(LEFT(JSON_VALUE(@Commons, '$.commonaddress.taxoffice'), 80), @TaxName),
                       @EInvMail =
                           ISNULL(LEFT(COALESCE(NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'), ''),
                                                NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.einvoice'), ''),
                                                JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'),
                                                JSON_VALUE(@Commons, '$.commonaddress.email.einvoice')), 80), @EInvMail);
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @CurrentVer = CONVERT(bigint, C.[Version]),
                   @NameJson = C.[OperatorName],
                   @HintJson = C.[OperatorHint]
            FROM   [common].[Operators] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[OperatorID] = @OperatorID
            AND    C.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            -- Eşzamanlı düzenleme: istemcinin okuduğu sürüm artık güncel değilse yazılmaz.
            IF @RowVersion IS NOT NULL AND @RowVersion <> @CurrentVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Kod (boş değilse) ve adlar (İngilizce, boş değilse Türkçe) aktif kayıtlar arasında tekildir.
            -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı kodu ya da adı ekleyemez.
            IF @OperatorCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [common].[Operators] AS C WITH (UPDLOCK, HOLDLOCK)
                        WHERE  C.[Active] = 1
                        AND    C.[OperatorCode] = @OperatorCode
                        AND    (@Request = 'CREATE' OR C.[OperatorID] <> @OperatorID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use.';

            IF EXISTS (SELECT 1
                       FROM   [common].[Operators] AS C WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](C.[OperatorName], 'TR') AS N
                       WHERE  C.[Active] = 1
                       AND    (@Request = 'CREATE' OR C.[OperatorID] <> @OperatorID)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use.';

            -- Dil detayları formundan gelen diğer dillerin metinleri tek seferde işlenir. Ardından
            -- İngilizce ve Türkçe (ve kullanıcının dili) formdaki kendi alanlarından yazılır: onlar önceliklidir.
            IF @NamesJson IS NOT NULL
                SET @NameJson = [system].[MergeCaptionTexts](@NameJson, @NamesJson);
            IF @HintsJson IS NOT NULL
                SET @HintJson = [system].[MergeCaptionTexts](@HintJson, @HintsJson);

            SET @NameJson = [system].[SetCaptionText](@NameJson, 'EN', @NameEN);
            SET @NameJson = [system].[SetCaptionText](@NameJson, 'TR', @NameTR);
            SET @HintJson = [system].[SetCaptionText](@HintJson, 'EN', @HintEN);
            SET @HintJson = [system].[SetCaptionText](@HintJson, 'TR', @HintTR);

            IF @Language NOT IN ('EN', 'TR')
            BEGIN
                SET @NameJson = [system].[SetCaptionText](@NameJson, @Language, @NameUser);
                SET @HintJson = [system].[SetCaptionText](@HintJson, @Language, @HintUser);
            END;
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @OperatorID = NEXT VALUE FOR [common].[OperatorID];

            INSERT INTO [common].[Operators]
                ([OperatorID], [OperatorName], [OperatorHint], [OperatorCode], [Commons], [Details], [CategoryID],
                 [CountryID], [MarketID], [InvoicingID], [PaymentID], [GroupID], [OperationID], [AccountingID],
                 [LocationID], [MainOperatorID], [Order], [GiataCode], [AlterCode], [GroupCode], [TaxCode], [TaxName],
                 [AcctCode], [EInvoice], [EInvMail], [TruvaID], [ReferenceID], [RateMin], [RateMax], [StayMin],
                 [StayMax], [DateFrom], [DateTo], [Category], [Level], [Status], [IsCommon], [IsUnderMain],
                 [IsVisibleToWeb], [IsContracting], [IsPermitable], [IsBuyingtoMain], [IsSellingtoMain],
                 [IsOperational], [IsIntegrated], [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@OperatorID, @NameJson, @HintJson, @OperatorCode, @Commons, @Details, @CategoryID, @CountryID,
                 @MarketID, @InvoicingID, @PaymentID, @GroupID, @OperationID, @AccountingID, @LocationID,
                 @MainOperatorID, @Order, @GiataCode, @AlterCode, @GroupCode, @TaxCode, @TaxName, @AcctCode,
                 @EInvoice, @EInvMail, @TruvaID, @ReferenceID, @RateMin, @RateMax, @StayMin, @StayMax, @DateFrom,
                 @DateTo, @Category, @Level, @Status, @IsCommon, @IsUnderMain, @IsVisibleToWeb, @IsContracting,
                 @IsPermitable, @IsBuyingtoMain, @IsSellingtoMain, @IsOperational, @IsIntegrated, @IsDefault,
                 @IsSpecial, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[Operators]
            SET    [OperatorName] = @NameJson,
                   [OperatorHint] = @HintJson,
                   [OperatorCode]     = @OperatorCode,
                   [Commons]          = @Commons,
                   [Details]          = @Details,
                   [CategoryID]       = @CategoryID,
                   [CountryID]        = @CountryID,
                   [MarketID]         = @MarketID,
                   [InvoicingID]      = @InvoicingID,
                   [PaymentID]        = @PaymentID,
                   [GroupID]          = @GroupID,
                   [OperationID]      = @OperationID,
                   [AccountingID]     = @AccountingID,
                   [LocationID]       = @LocationID,
                   [MainOperatorID]   = @MainOperatorID,
                   [Order]            = @Order,
                   [GiataCode]        = @GiataCode,
                   [AlterCode]        = @AlterCode,
                   [GroupCode]        = @GroupCode,
                   [TaxCode]          = @TaxCode,
                   [TaxName]          = @TaxName,
                   [AcctCode]         = @AcctCode,
                   [EInvoice]         = @EInvoice,
                   [EInvMail]         = @EInvMail,
                   [TruvaID]          = @TruvaID,
                   [ReferenceID]      = @ReferenceID,
                   [RateMin]          = @RateMin,
                   [RateMax]          = @RateMax,
                   [StayMin]          = @StayMin,
                   [StayMax]          = @StayMax,
                   [DateFrom]         = @DateFrom,
                   [DateTo]           = @DateTo,
                   [Category]         = @Category,
                   [Level]            = @Level,
                   [Status]           = @Status,
                   [IsCommon]         = @IsCommon,
                   [IsUnderMain]      = @IsUnderMain,
                   [IsVisibleToWeb]   = @IsVisibleToWeb,
                   [IsContracting]    = @IsContracting,
                   [IsPermitable]     = @IsPermitable,
                   [IsBuyingtoMain]   = @IsBuyingtoMain,
                   [IsSellingtoMain]  = @IsSellingtoMain,
                   [IsOperational]    = @IsOperational,
                   [IsIntegrated]     = @IsIntegrated,
                   [IsDefault]        = @IsDefault,
                   [IsSpecial]        = @IsSpecial,
                   [IconID]           = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [OperatorID] = @OperatorID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [common].[Operators]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [OperatorID] = @OperatorID
            AND    [Active] = 1;
        END;

        -- İletişim detayları rehbere eşitlenir (silmede kartın rehber satırları da silinmiş işaretlenir).
        EXECUTE [workspace].[SyncContacts] 3, @OperatorID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @OperatorID AS ItemID, 1 AS RequestResult;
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
