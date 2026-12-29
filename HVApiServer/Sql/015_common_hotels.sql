/* ============================================================================
   HappyVerse - [common].[Hotels]: otel ve otel grubu kartları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-011 script'leri çalışmış olmalıdır.
   Bu dosya üretilmiştir: HVApiServer\Tools\gen_common_sql.py (spec: Tools\specs). Elle değiştirmeyin.

   Yordamlar: GetHotelsList, GetHotelsItem, CrudHotels.
   Anahtar : [HotelID]; yeni numara [common].[HotelID] sequence'inden alınır.
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Hotels', 0) satırından gelir
             ([system].[EntityFormID]). Satır yoksa ya da FormID 0 ise işlemler tam yetkili profil dışında
             herkese kapalıdır; satır System > Entities ekranından girilir.
             Liste ve tek kayıt Read (10444) ister: kart ticari veridir.
   Adlar   : [HotelName] / [HotelHint] çok dilli JSON'dur ({"names":[{"code":"EN","name":".."}]}).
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
CREATE OR ALTER PROCEDURE [common].[GetHotelsList]
(
    @UserId     int,
    @Language   varchar(3),
    @Category   int      = 0,
    @ClassID    int      = 0,
    @SubRegionID int      = 0,
    @Status     smallint = -1,
    @Search     nvarchar(100) = NULL,
    @SortBy     varchar(20)   = NULL,
    @Page       int           = NULL,
    @PageSize   int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Hotels', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, NULL, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(@Size IS NULL OR ISNULL(@Page, 1) < 1, 0, CAST(@Page - 1 AS bigint) * @Size);
    DECLARE @Sort varchar(20) = UPPER(LTRIM(RTRIM(ISNULL(@SortBy, ''))));
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    SELECT C.[HotelID], C.[HotelCode], C.[CategoryID], C.[ClassID], C.[SubRegionID], C.[GroupID], C.[BranchID],
           C.[GiataCode], C.[Order], C.[TotalRooms], C.[Category], C.[Level], C.[Status], C.[IconID],
           N.TextEN AS NameEN, N.TextUser AS NameUser,
           COUNT(*) OVER () AS [TotalCount]
    FROM   [common].[Hotels] AS C
    CROSS APPLY [system].[CaptionTexts](C.[HotelName], @Language) AS N
    WHERE  C.[Active] = 1
    AND    (ISNULL(@Category, 0) <= 0 OR C.[Category] = @Category)
    AND    (ISNULL(@ClassID, 0) <= 0 OR C.[ClassID] = @ClassID)
    AND    (ISNULL(@SubRegionID, 0) <= 0 OR C.[SubRegionID] = @SubRegionID)
    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    AND    (@Like IS NULL OR N.TextEN LIKE @Like ESCAPE N'\' OR N.TextUser LIKE @Like ESCAPE N'\'
            OR C.[HotelCode] LIKE @Like ESCAPE N'\')
    ORDER BY CASE WHEN @Sort = '-NAME' THEN N.TextEN END DESC,
             CASE WHEN @Sort = 'CODE' THEN C.[HotelCode] END,
             CASE WHEN @Sort = '-CODE' THEN C.[HotelCode] END DESC,
             CASE WHEN @Sort = 'ID' THEN C.[HotelID] END,
             CASE WHEN @Sort = '-ID' THEN C.[HotelID] END DESC,
             N.TextEN, C.[HotelID]
    OFFSET @Skip ROWS FETCH NEXT ISNULL(@Size, 2147483647) ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[GetHotelsItem]
(
    @UserId     int,
    @HotelID int,
    @Language   varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Hotels', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[HotelID], C.[HotelCode], C.[Commons], C.[Details], C.[Factsheet], C.[CategoryID], C.[ClassID],
           C.[SubRegionID], C.[InvoicingID], C.[PaymentID], C.[PricingID], C.[DurationID], C.[ChildrenID],
           C.[GroupID], C.[BranchID], C.[LocationID], C.[Order], C.[GiataCode], C.[AlterCode], C.[TaxCode],
           C.[TaxName], C.[AcctCode], C.[EInvoice], C.[EInvMail], C.[TruvaID], C.[ReferenceID], C.[RateMin],
           C.[RateMax], C.[StayMin], C.[StayMax], C.[Points], C.[TotalRooms], C.[TotalFloors], C.[TotalBlocks],
           C.[DistanceToCity], C.[MinutesToCity], C.[DistanceToAirport], C.[MinutesToAirport], C.[DateFrom],
           C.[DateTo], C.[DateRenovated], C.[Category], C.[Level], C.[Status],
           CAST(IIF(C.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], C.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser,
           C.[HotelName] AS NamesJson, C.[HotelHint] AS HintsJson, CONVERT(bigint, C.[Version]) AS [RowVersion],
           C.[CreatedBy], C.[CreatedTerminal], C.[CreatedAt], C.[UpdatedBy], C.[UpdatedTerminal], C.[UpdatedAt]
    FROM   [common].[Hotels] AS C
    CROSS APPLY [system].[CaptionTexts](C.[HotelName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[HotelHint], @Language) AS H
    WHERE  C.[HotelID] = @HotelID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Hotels formu (Create 10443, Update 10442, Delete 10441).
   - Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
     dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz (@NamesJson / @HintsJson: dil detayları).
   - İngilizce ad zorunludur. Kod (boş değilse), İngilizce ad ve (boş değilse) Türkçe ad aktif kayıtlar
     arasında tekildir (aynı [Category] değeri içinde) (409).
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
CREATE OR ALTER PROCEDURE [common].[CrudHotels]
(
    @HotelID            int,
    @Language           varchar(3),
    @NameEN             nvarchar(max),
    @NameTR             nvarchar(max),
    @NameUser           nvarchar(max),
    @HintEN             nvarchar(max),
    @HintTR             nvarchar(max),
    @HintUser           nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson          nvarchar(max) = NULL,
    @HintsJson          nvarchar(max) = NULL,
    @HotelCode          varchar(20),
    @Commons            nvarchar(4000),
    @Details            nvarchar(4000),
    @Factsheet          nvarchar(4000),
    @CategoryID         int,
    @ClassID            int,
    @SubRegionID        int,
    @InvoicingID        int,
    @PaymentID          int,
    @PricingID          int,
    @DurationID         int,
    @ChildrenID         int,
    @GroupID            int,
    @BranchID           int,
    @LocationID         int,
    @Order              smallint,
    @GiataCode          varchar(10),
    @AlterCode          varchar(120),
    @TaxCode            varchar(20),
    @TaxName            varchar(80),
    @AcctCode           varchar(20),
    @EInvoice           varchar(2),
    @EInvMail           varchar(80),
    @TruvaID            int,
    @ReferenceID        int,
    @RateMin            numeric(15, 2),
    @RateMax            numeric(15, 2),
    @StayMin            smallint,
    @StayMax            smallint,
    @Points             numeric(5, 2),
    @TotalRooms         smallint,
    @TotalFloors        smallint,
    @TotalBlocks        smallint,
    @DistanceToCity     smallint,
    @MinutesToCity      smallint,
    @DistanceToAirport  smallint,
    @MinutesToAirport   smallint,
    @DateFrom           date,
    @DateTo             date,
    @DateRenovated      date,
    @Category           tinyint,
    @Level              tinyint,
    @Status             tinyint,
    @IsCommon           tinyint,
    @IsDefault          tinyint,
    @IsSpecial          tinyint,
    @IconID             int,
    @RowVersion         bigint = NULL,
    @UserId             int,
    @UserTerminal       nvarchar(60),
    @Request            varchar(12)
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
    DECLARE @FormID     int = [system].[EntityFormID]('Hotels', 0);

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
            SET @HotelCode = LTRIM(RTRIM(ISNULL(@HotelCode, '')));

            IF @NameEN = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT
                   @Commons            = ISNULL(@Commons, N'{}'),
                   @Details            = ISNULL(@Details, N'{}'),
                   @Factsheet          = ISNULL(@Factsheet, N'{}'),
                   @CategoryID         = ISNULL(@CategoryID, 0),
                   @ClassID            = ISNULL(@ClassID, 0),
                   @SubRegionID        = ISNULL(@SubRegionID, 0),
                   @InvoicingID        = ISNULL(@InvoicingID, 0),
                   @PaymentID          = ISNULL(@PaymentID, 0),
                   @PricingID          = ISNULL(@PricingID, 0),
                   @DurationID         = ISNULL(@DurationID, 0),
                   @ChildrenID         = ISNULL(@ChildrenID, 0),
                   @GroupID            = ISNULL(@GroupID, 0),
                   @BranchID           = ISNULL(@BranchID, 0),
                   @LocationID         = ISNULL(@LocationID, 0),
                   @Order              = ISNULL(@Order, 0),
                   @GiataCode          = ISNULL(@GiataCode, ''),
                   @AlterCode          = ISNULL(@AlterCode, ''),
                   @TaxCode            = ISNULL(@TaxCode, ''),
                   @TaxName            = ISNULL(@TaxName, ''),
                   @AcctCode           = ISNULL(@AcctCode, ''),
                   @EInvoice           = ISNULL(@EInvoice, ''),
                   @EInvMail           = ISNULL(@EInvMail, ''),
                   @TruvaID            = ISNULL(@TruvaID, 0),
                   @ReferenceID        = ISNULL(@ReferenceID, 0),
                   @RateMin            = ISNULL(@RateMin, 0),
                   @RateMax            = ISNULL(@RateMax, 0),
                   @StayMin            = ISNULL(@StayMin, 0),
                   @StayMax            = ISNULL(@StayMax, 0),
                   @Points             = ISNULL(@Points, 0),
                   @TotalRooms         = ISNULL(@TotalRooms, 0),
                   @TotalFloors        = ISNULL(@TotalFloors, 0),
                   @TotalBlocks        = ISNULL(@TotalBlocks, 0),
                   @DistanceToCity     = ISNULL(@DistanceToCity, 0),
                   @MinutesToCity      = ISNULL(@MinutesToCity, 0),
                   @DistanceToAirport  = ISNULL(@DistanceToAirport, 0),
                   @MinutesToAirport   = ISNULL(@MinutesToAirport, 0),
                   @DateFrom           = ISNULL(@DateFrom, '19000101'),
                   @DateTo             = ISNULL(@DateTo, '19000101'),
                   @DateRenovated      = ISNULL(@DateRenovated, '19000101'),
                   @Category           = ISNULL(@Category, 1),
                   @Level              = ISNULL(@Level, 1),
                   @Status             = ISNULL(@Status, 1),
                   @IsCommon           = ISNULL(@IsCommon, 0),
                   @IsDefault          = ISNULL(@IsDefault, 0),
                   @IsSpecial          = ISNULL(@IsSpecial, 0),
                   @IconID             = ISNULL(@IconID, 0);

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
                   @NameJson = C.[HotelName],
                   @HintJson = C.[HotelHint]
            FROM   [common].[Hotels] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[HotelID] = @HotelID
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
            IF @HotelCode <> ''
            AND EXISTS (SELECT 1
                        FROM   [common].[Hotels] AS C WITH (UPDLOCK, HOLDLOCK)
                        WHERE  C.[Active] = 1
                       AND    C.[Category] = @Category
                        AND    C.[HotelCode] = @HotelCode
                        AND    (@Request = 'CREATE' OR C.[HotelID] <> @HotelID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use for this type.';

            IF EXISTS (SELECT 1
                       FROM   [common].[Hotels] AS C WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](C.[HotelName], 'TR') AS N
                       WHERE  C.[Active] = 1
                       AND    C.[Category] = @Category
                       AND    (@Request = 'CREATE' OR C.[HotelID] <> @HotelID)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use for this type.';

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
            SET @HotelID = NEXT VALUE FOR [common].[HotelID];

            INSERT INTO [common].[Hotels]
                ([HotelID], [HotelName], [HotelHint], [HotelCode], [Commons], [Details], [Factsheet], [CategoryID],
                 [ClassID], [SubRegionID], [InvoicingID], [PaymentID], [PricingID], [DurationID], [ChildrenID],
                 [GroupID], [BranchID], [LocationID], [Order], [GiataCode], [AlterCode], [TaxCode], [TaxName],
                 [AcctCode], [EInvoice], [EInvMail], [TruvaID], [ReferenceID], [RateMin], [RateMax], [StayMin],
                 [StayMax], [Points], [TotalRooms], [TotalFloors], [TotalBlocks], [DistanceToCity], [MinutesToCity],
                 [DistanceToAirport], [MinutesToAirport], [DateFrom], [DateTo], [DateRenovated], [Category], [Level],
                 [Status], [IsCommon], [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@HotelID, @NameJson, @HintJson, @HotelCode, @Commons, @Details, @Factsheet, @CategoryID, @ClassID,
                 @SubRegionID, @InvoicingID, @PaymentID, @PricingID, @DurationID, @ChildrenID, @GroupID, @BranchID,
                 @LocationID, @Order, @GiataCode, @AlterCode, @TaxCode, @TaxName, @AcctCode, @EInvoice, @EInvMail,
                 @TruvaID, @ReferenceID, @RateMin, @RateMax, @StayMin, @StayMax, @Points, @TotalRooms, @TotalFloors,
                 @TotalBlocks, @DistanceToCity, @MinutesToCity, @DistanceToAirport, @MinutesToAirport, @DateFrom,
                 @DateTo, @DateRenovated, @Category, @Level, @Status, @IsCommon, @IsDefault, @IsSpecial, @IconID, 1,
                 @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[Hotels]
            SET    [HotelName] = @NameJson,
                   [HotelHint] = @HintJson,
                   [HotelCode]          = @HotelCode,
                   [Commons]            = @Commons,
                   [Details]            = @Details,
                   [Factsheet]          = @Factsheet,
                   [CategoryID]         = @CategoryID,
                   [ClassID]            = @ClassID,
                   [SubRegionID]        = @SubRegionID,
                   [InvoicingID]        = @InvoicingID,
                   [PaymentID]          = @PaymentID,
                   [PricingID]          = @PricingID,
                   [DurationID]         = @DurationID,
                   [ChildrenID]         = @ChildrenID,
                   [GroupID]            = @GroupID,
                   [BranchID]           = @BranchID,
                   [LocationID]         = @LocationID,
                   [Order]              = @Order,
                   [GiataCode]          = @GiataCode,
                   [AlterCode]          = @AlterCode,
                   [TaxCode]            = @TaxCode,
                   [TaxName]            = @TaxName,
                   [AcctCode]           = @AcctCode,
                   [EInvoice]           = @EInvoice,
                   [EInvMail]           = @EInvMail,
                   [TruvaID]            = @TruvaID,
                   [ReferenceID]        = @ReferenceID,
                   [RateMin]            = @RateMin,
                   [RateMax]            = @RateMax,
                   [StayMin]            = @StayMin,
                   [StayMax]            = @StayMax,
                   [Points]             = @Points,
                   [TotalRooms]         = @TotalRooms,
                   [TotalFloors]        = @TotalFloors,
                   [TotalBlocks]        = @TotalBlocks,
                   [DistanceToCity]     = @DistanceToCity,
                   [MinutesToCity]      = @MinutesToCity,
                   [DistanceToAirport]  = @DistanceToAirport,
                   [MinutesToAirport]   = @MinutesToAirport,
                   [DateFrom]           = @DateFrom,
                   [DateTo]             = @DateTo,
                   [DateRenovated]      = @DateRenovated,
                   [Category]           = @Category,
                   [Level]              = @Level,
                   [Status]             = @Status,
                   [IsCommon]           = @IsCommon,
                   [IsDefault]          = @IsDefault,
                   [IsSpecial]          = @IsSpecial,
                   [IconID]             = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [HotelID] = @HotelID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [common].[Hotels]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [HotelID] = @HotelID
            AND    [Active] = 1;
        END;

        -- İletişim detayları rehbere eşitlenir (silmede kartın rehber satırları da silinmiş işaretlenir).
        EXECUTE [workspace].[SyncContacts] 2, @HotelID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @HotelID AS ItemID, 1 AS RequestResult;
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
