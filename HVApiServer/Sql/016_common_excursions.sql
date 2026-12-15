/* ============================================================================
   HappyVerse - [common].[Excursions]: tur ve diğer ürün kartları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-011 script'leri çalışmış olmalıdır.
   Bu dosya üretilmiştir: HVApiServer\Tools\gen_common_sql.py (spec: Tools\specs). Elle değiştirmeyin.

   Yordamlar: GetExcursionsList, GetExcursionsItem, CrudExcursions.
   Anahtar : [ExcursionID]; yeni numara [common].[ExcursionID] sequence'inden alınır.
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Excursions', tür) satırından gelir
             ([system].[EntityFormID]). Satır yoksa ya da FormID 0 ise işlemler tam yetkili profil dışında
             herkese kapalıdır; satır System > Entities ekranından girilir.
             Liste ve tek kayıt Read (10444) ister: kart ticari veridir.
   Adlar   : [ExcursionName] / [ExcursionHint] çok dilli JSON'dur ({"names":[{"code":"EN","name":".."}]}).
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
CREATE OR ALTER PROCEDURE [common].[GetExcursionsList]
(
    @UserId     int,
    @Language   varchar(3),
    @CategoryID int      = 0,
    @RegionID   int      = 0,
    @Status     smallint = -1,
    @Search     nvarchar(100) = NULL,
    @SortBy     varchar(20)   = NULL,
    @Page       int           = NULL,
    @PageSize   int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Excursions', ISNULL(@CategoryID, 0));
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, NULL, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(@Size IS NULL OR ISNULL(@Page, 1) < 1, 0, CAST(@Page - 1 AS bigint) * @Size);
    DECLARE @Sort varchar(20) = UPPER(LTRIM(RTRIM(ISNULL(@SortBy, ''))));
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    SELECT C.[ExcursionID], C.[ExcursionCode], C.[CategoryID], C.[ClassID], C.[RegionFromID], C.[RegionToID],
           C.[RegionID], C.[InvoicingID], C.[GroupID], C.[Order], C.[TotalDays], C.[TotalHours], C.[Category],
           C.[Level], C.[Status], C.[IconID], N.TextEN AS NameEN, N.TextUser AS NameUser,
           COUNT(*) OVER () AS [TotalCount]
    FROM   [common].[Excursions] AS C
    CROSS APPLY [system].[CaptionTexts](C.[ExcursionName], @Language) AS N
    WHERE  C.[Active] = 1
    AND    (ISNULL(@CategoryID, 0) <= 0 OR C.[CategoryID] = @CategoryID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR C.[RegionID] = @RegionID)
    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    AND    (@Like IS NULL OR N.TextEN LIKE @Like ESCAPE N'\' OR N.TextUser LIKE @Like ESCAPE N'\'
            OR C.[ExcursionCode] LIKE @Like ESCAPE N'\')
    ORDER BY CASE WHEN @Sort = '-NAME' THEN N.TextEN END DESC,
             CASE WHEN @Sort = 'CODE' THEN C.[ExcursionCode] END,
             CASE WHEN @Sort = '-CODE' THEN C.[ExcursionCode] END DESC,
             CASE WHEN @Sort = 'ID' THEN C.[ExcursionID] END,
             CASE WHEN @Sort = '-ID' THEN C.[ExcursionID] END DESC,
             N.TextEN, C.[ExcursionID]
    OFFSET @Skip ROWS FETCH NEXT ISNULL(@Size, 2147483647) ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[GetExcursionsItem]
(
    @UserId     int,
    @ExcursionID int,
    @Language   varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    -- Yetki kaydın türünün ([CategoryID]) formuna göre denetlenir.
    DECLARE @RowType int = ISNULL((SELECT C.[CategoryID]
                                   FROM   [common].[Excursions] AS C
                                   WHERE  C.[ExcursionID] = @ExcursionID
                                   AND    C.[Active] = 1), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Excursions', @RowType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[ExcursionID], C.[ExcursionCode], C.[Commons], C.[Details], C.[CategoryID], C.[ClassID],
           C.[RegionFromID], C.[RegionToID], C.[RegionID], C.[InvoicingID], C.[PaymentID], C.[GroupID], C.[BranchID],
           C.[ReferenceID], C.[TruvaID], C.[Order], C.[GiataCode], C.[AlterCode], C.[GroupCode], C.[RateMin],
           C.[RateMax], C.[StayMin], C.[StayMax], C.[TotalRooms], C.[TotalDays], C.[TotalHours], C.[TotalKilometer],
           C.[DateFrom], C.[DateTo], C.[DateResigned], C.[Category], C.[Level], C.[Status],
           CAST(IIF(C.[IsOperational] = 1, 1, 0) AS bit) AS [IsOperational],
           CAST(IIF(C.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], C.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser,
           C.[ExcursionName] AS NamesJson, C.[ExcursionHint] AS HintsJson,
           CONVERT(bigint, C.[Version]) AS [RowVersion], C.[CreatedBy], C.[CreatedTerminal], C.[CreatedAt],
           C.[UpdatedBy], C.[UpdatedTerminal], C.[UpdatedAt]
    FROM   [common].[Excursions] AS C
    CROSS APPLY [system].[CaptionTexts](C.[ExcursionName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[ExcursionHint], @Language) AS H
    WHERE  C.[ExcursionID] = @ExcursionID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün ([CategoryID]) formu (Create 10443, Update 10442, Delete 10441).
   - Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
     dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz (@NamesJson / @HintsJson: dil detayları).
   - İngilizce ad zorunludur. Kod (boş değilse), İngilizce ad ve (boş değilse) Türkçe ad aktif kayıtlar
     arasında tekildir (aynı [CategoryID] değeri içinde) (409).
   - DateFrom ve DateTo birlikte verilmişse DateTo, DateFrom'dan önce olamaz (400).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır.
   - Eşzamanlı düzenleme: @RowVersion, kaydın okunduğu andaki sürümdür (Get...Item RowVersion = [Version]).
     Kayıt arada başka bir oturumda değiştiyse güncelleme ve silme yapılmaz (409). NULL ise denetlenmez.
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudExcursions]
(
    @ExcursionID     int,
    @Language        varchar(3),
    @NameEN          nvarchar(max),
    @NameTR          nvarchar(max),
    @NameUser        nvarchar(max),
    @HintEN          nvarchar(max),
    @HintTR          nvarchar(max),
    @HintUser        nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson       nvarchar(max) = NULL,
    @HintsJson       nvarchar(max) = NULL,
    @ExcursionCode   nvarchar(10),
    @Commons         nvarchar(4000),
    @Details         varchar(4000),
    @CategoryID      int,
    @ClassID         int,
    @RegionFromID    int,
    @RegionToID      int,
    @RegionID        int,
    @InvoicingID     int,
    @PaymentID       int,
    @GroupID         int,
    @BranchID        int,
    @ReferenceID     int,
    @TruvaID         int,
    @Order           smallint,
    @GiataCode       varchar(10),
    @AlterCode       varchar(20),
    @GroupCode       nvarchar(20),
    @RateMin         numeric(15, 2),
    @RateMax         numeric(15, 2),
    @StayMin         smallint,
    @StayMax         smallint,
    @TotalRooms      smallint,
    @TotalDays       smallint,
    @TotalHours      smallint,
    @TotalKilometer  smallint,
    @DateFrom        date,
    @DateTo          date,
    @DateResigned    date,
    @Category        tinyint,
    @Level           tinyint,
    @Status          tinyint,
    @IsOperational   tinyint,
    @IsCommon        tinyint,
    @IsDefault       tinyint,
    @IsSpecial       tinyint,
    @IconID          int,
    @RowVersion      bigint = NULL,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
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
    DECLARE @FormID     int;
    DECLARE @RowType    int;
    -- Gönderilen tür: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).
    DECLARE @TypeIn     int = @CategoryID;

    SET @Language = UPPER(@Language);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @NameEN = LTRIM(RTRIM(ISNULL(@NameEN, N'')));
            SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));
            SET @ExcursionCode = LTRIM(RTRIM(ISNULL(@ExcursionCode, N'')));

            IF @NameEN = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT
                   @Commons         = ISNULL(@Commons, N'{}'),
                   @Details         = ISNULL(@Details, '{}'),
                   @CategoryID      = ISNULL(@CategoryID, 10402),
                   @ClassID         = ISNULL(@ClassID, 0),
                   @RegionFromID    = ISNULL(@RegionFromID, 0),
                   @RegionToID      = ISNULL(@RegionToID, 0),
                   @RegionID        = ISNULL(@RegionID, 0),
                   @InvoicingID     = ISNULL(@InvoicingID, 0),
                   @PaymentID       = ISNULL(@PaymentID, 0),
                   @GroupID         = ISNULL(@GroupID, 0),
                   @BranchID        = ISNULL(@BranchID, 0),
                   @ReferenceID     = ISNULL(@ReferenceID, 0),
                   @TruvaID         = ISNULL(@TruvaID, 0),
                   @Order           = ISNULL(@Order, 0),
                   @GiataCode       = ISNULL(@GiataCode, ''),
                   @AlterCode       = ISNULL(@AlterCode, ''),
                   @GroupCode       = ISNULL(@GroupCode, N''),
                   @RateMin         = ISNULL(@RateMin, 0),
                   @RateMax         = ISNULL(@RateMax, 0),
                   @StayMin         = ISNULL(@StayMin, 0),
                   @StayMax         = ISNULL(@StayMax, 0),
                   @TotalRooms      = ISNULL(@TotalRooms, 0),
                   @TotalDays       = ISNULL(@TotalDays, 0),
                   @TotalHours      = ISNULL(@TotalHours, 0),
                   @TotalKilometer  = ISNULL(@TotalKilometer, 0),
                   @DateFrom        = ISNULL(@DateFrom, CAST(GETDATE() AS date)),
                   @DateTo          = ISNULL(@DateTo, CAST(GETDATE() AS date)),
                   @DateResigned    = ISNULL(@DateResigned, CAST(GETDATE() AS date)),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1),
                   @IsOperational   = ISNULL(@IsOperational, 0),
                   @IsCommon        = ISNULL(@IsCommon, 0),
                   @IsDefault       = ISNULL(@IsDefault, 0),
                   @IsSpecial       = ISNULL(@IsSpecial, 0),
                   @IconID          = ISNULL(@IconID, 0);
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = C.[CategoryID],
                   @CurrentVer = CONVERT(bigint, C.[Version]),
                   @NameJson = C.[ExcursionName],
                   @HintJson = C.[ExcursionHint]
            FROM   [common].[Excursions] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[ExcursionID] = @ExcursionID
            AND    C.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            -- Eşzamanlı düzenleme: istemcinin okuduğu sürüm artık güncel değilse yazılmaz.
            IF @RowVersion IS NOT NULL AND @RowVersion <> @CurrentVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            IF @Request = 'UPDATE' AND ISNULL(@TypeIn, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @CategoryID = @RowType;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Excursions', ISNULL(@CategoryID, 0));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Kod (boş değilse) ve adlar (İngilizce, boş değilse Türkçe) aktif kayıtlar arasında tekildir.
            -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı kodu ya da adı ekleyemez.
            IF @ExcursionCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [common].[Excursions] AS C WITH (UPDLOCK, HOLDLOCK)
                        WHERE  C.[Active] = 1
                       AND    C.[CategoryID] = @CategoryID
                        AND    C.[ExcursionCode] = @ExcursionCode
                        AND    (@Request = 'CREATE' OR C.[ExcursionID] <> @ExcursionID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use for this type.';

            IF EXISTS (SELECT 1
                       FROM   [common].[Excursions] AS C WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](C.[ExcursionName], 'TR') AS N
                       WHERE  C.[Active] = 1
                       AND    C.[CategoryID] = @CategoryID
                       AND    (@Request = 'CREATE' OR C.[ExcursionID] <> @ExcursionID)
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
            SET @ExcursionID = NEXT VALUE FOR [common].[ExcursionID];

            INSERT INTO [common].[Excursions]
                ([ExcursionID], [ExcursionName], [ExcursionHint], [ExcursionCode], [Commons], [Details], [CategoryID],
                 [ClassID], [RegionFromID], [RegionToID], [RegionID], [InvoicingID], [PaymentID], [GroupID],
                 [BranchID], [ReferenceID], [TruvaID], [Order], [GiataCode], [AlterCode], [GroupCode], [RateMin],
                 [RateMax], [StayMin], [StayMax], [TotalRooms], [TotalDays], [TotalHours], [TotalKilometer],
                 [DateFrom], [DateTo], [DateResigned], [Category], [Level], [Status], [IsOperational], [IsCommon],
                 [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@ExcursionID, @NameJson, @HintJson, @ExcursionCode, @Commons, @Details, @CategoryID, @ClassID,
                 @RegionFromID, @RegionToID, @RegionID, @InvoicingID, @PaymentID, @GroupID, @BranchID, @ReferenceID,
                 @TruvaID, @Order, @GiataCode, @AlterCode, @GroupCode, @RateMin, @RateMax, @StayMin, @StayMax,
                 @TotalRooms, @TotalDays, @TotalHours, @TotalKilometer, @DateFrom, @DateTo, @DateResigned, @Category,
                 @Level, @Status, @IsOperational, @IsCommon, @IsDefault, @IsSpecial, @IconID, 1, @UserId,
                 @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[Excursions]
            SET    [ExcursionName] = @NameJson,
                   [ExcursionHint] = @HintJson,
                   [ExcursionCode]   = @ExcursionCode,
                   [Commons]         = @Commons,
                   [Details]         = @Details,
                   [CategoryID]      = @CategoryID,
                   [ClassID]         = @ClassID,
                   [RegionFromID]    = @RegionFromID,
                   [RegionToID]      = @RegionToID,
                   [RegionID]        = @RegionID,
                   [InvoicingID]     = @InvoicingID,
                   [PaymentID]       = @PaymentID,
                   [GroupID]         = @GroupID,
                   [BranchID]        = @BranchID,
                   [ReferenceID]     = @ReferenceID,
                   [TruvaID]         = @TruvaID,
                   [Order]           = @Order,
                   [GiataCode]       = @GiataCode,
                   [AlterCode]       = @AlterCode,
                   [GroupCode]       = @GroupCode,
                   [RateMin]         = @RateMin,
                   [RateMax]         = @RateMax,
                   [StayMin]         = @StayMin,
                   [StayMax]         = @StayMax,
                   [TotalRooms]      = @TotalRooms,
                   [TotalDays]       = @TotalDays,
                   [TotalHours]      = @TotalHours,
                   [TotalKilometer]  = @TotalKilometer,
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [DateResigned]    = @DateResigned,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsOperational]   = @IsOperational,
                   [IsCommon]        = @IsCommon,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ExcursionID] = @ExcursionID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [common].[Excursions]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ExcursionID] = @ExcursionID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @ExcursionID AS ItemID, 1 AS RequestResult;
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
