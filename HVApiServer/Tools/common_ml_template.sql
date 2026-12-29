/* ============================================================================
   HappyVerse - [common].[%(t)s]: %(title)s
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-011 script'leri çalışmış olmalıdır.
   Bu dosya üretilmiştir: HVApiServer\Tools\gen_common_sql.py (spec: Tools\specs). Elle değiştirmeyin.

   Yordamlar: Get%(e)sList, Get%(e)sItem, Crud%(e)s.
   Anahtar : [%(key)s]; yeni numara [common].[%(seq)s] sequence'inden alınır.
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('%(e)s', %(type_doc)s) satırından gelir
             ([system].[EntityFormID]). Satır yoksa ya da FormID 0 ise işlemler tam yetkili profil dışında
             herkese kapalıdır; satır System > Entities ekranından girilir.
             Liste ve tek kayıt Read (10444) ister: kart ticari veridir.
   Adlar   : [%(name)s] / [%(hint)s] çok dilli JSON'dur ({"names":[{"code":"EN","name":".."}]}).
%(contact_doc)s   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Aktif kayıtlar. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. Adlar İngilizce ve @Language dilinde gelir.
   Sayfalama (isteğe bağlı; gönderilmezse tüm kayıtlar döner):
     @Search   : İngilizce adda, kullanıcı dilindeki adda ya da kodda geçen parça (joker karakterler düz sayılır).
     @SortBy   : Name (varsayılan), Code, Id; başına '-' azalan sıra. Bilinmeyen değer varsayılan sırayı verir.
     @Page     : 1'den başlar. @PageSize: boş ya da <= 0 ise sayfalama yok; en çok 500.
   TotalCount: süzgeçlere uyan toplam kayıt sayısı (her satırda aynı; API bunu "total" olarak ayırır). */
CREATE OR ALTER PROCEDURE [common].[Get%(e)sList]
(
    @UserId     int,
    @Language   varchar(3),
%(filter_params)s    @Status     smallint = -1,
    @Search     nvarchar(100) = NULL,
    @SortBy     varchar(20)   = NULL,
    @Page       int           = NULL,
    @PageSize   int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('%(e)s', %(list_type)s);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, NULL, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(@Size IS NULL OR ISNULL(@Page, 1) < 1, 0, CAST(@Page - 1 AS bigint) * @Size);
    DECLARE @Sort varchar(20) = UPPER(LTRIM(RTRIM(ISNULL(@SortBy, ''))));
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%%', N'\%%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%%';

    SELECT %(list)s,
           COUNT(*) OVER () AS [TotalCount]
    FROM   [common].[%(t)s] AS C
    CROSS APPLY [system].[CaptionTexts](C.[%(name)s], @Language) AS N
    WHERE  C.[Active] = 1
%(filter_where)s    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    AND    (@Like IS NULL OR N.TextEN LIKE @Like ESCAPE N'\' OR N.TextUser LIKE @Like ESCAPE N'\'
            OR C.[%(code)s] LIKE @Like ESCAPE N'\')
    ORDER BY CASE WHEN @Sort = '-NAME' THEN N.TextEN END DESC,
             CASE WHEN @Sort = 'CODE' THEN C.[%(code)s] END,
             CASE WHEN @Sort = '-CODE' THEN C.[%(code)s] END DESC,
             CASE WHEN @Sort = 'ID' THEN C.[%(key)s] END,
             CASE WHEN @Sort = '-ID' THEN C.[%(key)s] END DESC,
             N.TextEN, C.[%(key)s]
    OFFSET @Skip ROWS FETCH NEXT ISNULL(@Size, 2147483647) ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[Get%(e)sItem]
(
    @UserId     int,
    @%(key)s int,
    @Language   varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

%(item_form)s    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT %(item)s
    FROM   [common].[%(t)s] AS C
    CROSS APPLY [system].[CaptionTexts](C.[%(name)s], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[%(hint)s], @Language) AS H
    WHERE  C.[%(key)s] = @%(key)s
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: %(grant_doc)s (Create 10443, Update 10442, Delete 10441).
   - Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
     dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz (@NamesJson / @HintsJson: dil detayları).
   - İngilizce ad zorunludur. Kod (boş değilse), İngilizce ad ve (boş değilse) Türkçe ad aktif kayıtlar
     arasında tekildir%(scope_doc)s (409).
   - DateFrom ve DateTo birlikte verilmişse DateTo, DateFrom'dan önce olamaz (400).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır.
   - Eşzamanlı düzenleme: @RowVersion, kaydın okunduğu andaki sürümdür (Get...Item RowVersion = [Version]).
     Kayıt arada başka bir oturumda değiştiyse güncelleme ve silme yapılmaz (409). NULL ise denetlenmez.
%(contact_rule)s   - DELETE kaydı silinmiş işaretler (Active = 9).
%(contacts_doc)s   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[Crud%(e)s]
(
    @%(p_key)s int,
    @%(p_Language)s varchar(3),
    @%(p_NameEN)s nvarchar(max),
    @%(p_NameTR)s nvarchar(max),
    @%(p_NameUser)s nvarchar(max),
    @%(p_HintEN)s nvarchar(max),
    @%(p_HintTR)s nvarchar(max),
    @%(p_HintUser)s nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @%(p_NamesJson)s nvarchar(max) = NULL,
    @%(p_HintsJson)s nvarchar(max) = NULL,
%(params)s
    @%(p_RowVersion)s bigint = NULL,
    @%(p_UserId)s int,
    @%(p_UserTerminal)s nvarchar(60),
    @%(p_Request)s varchar(12)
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
%(crud_form)s
    SET @Language = UPPER(@Language);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';
%(grant_early)s
    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @NameEN = LTRIM(RTRIM(ISNULL(@NameEN, N'')));
            SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));
            SET @%(code)s = LTRIM(RTRIM(ISNULL(@%(code)s, %(quote)s)));

            IF @NameEN = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';
%(dates)s
            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT
%(defaults)s;
%(mirror_block)s        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,%(rowtype_select)s
                   @CurrentVer = CONVERT(bigint, C.[Version]),
                   @NameJson = C.[%(name)s],
                   @HintJson = C.[%(hint)s]
            FROM   [common].[%(t)s] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[%(key)s] = @%(key)s
            AND    C.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            -- Eşzamanlı düzenleme: istemcinin okuduğu sürüm artık güncel değilse yazılmaz.
            IF @RowVersion IS NOT NULL AND @RowVersion <> @CurrentVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
%(type_check)s        END;
%(grant_late)s
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Kod (boş değilse) ve adlar (İngilizce, boş değilse Türkçe) aktif kayıtlar arasında tekildir.
            -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı kodu ya da adı ekleyemez.
            IF @%(code)s <> %(quote)s
            AND EXISTS (SELECT 1
                        FROM   [common].[%(t)s] AS C WITH (UPDLOCK, HOLDLOCK)
                        WHERE  C.[Active] = 1%(scope_sql)s
                        AND    C.[%(code)s] = @%(code)s
                        AND    (@Request = 'CREATE' OR C.[%(key)s] <> @%(key)s))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use%(scope_txt)s.';

            IF EXISTS (SELECT 1
                       FROM   [common].[%(t)s] AS C WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](C.[%(name)s], 'TR') AS N
                       WHERE  C.[Active] = 1%(scope_sql)s
                       AND    (@Request = 'CREATE' OR C.[%(key)s] <> @%(key)s)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use%(scope_txt)s.';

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
            SET @%(key)s = NEXT VALUE FOR [common].[%(seq)s];

            INSERT INTO [common].[%(t)s]
%(ins_cols)s
            VALUES
%(ins_vals)s
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[%(t)s]
            SET    [%(name)s] = @NameJson,
                   [%(hint)s] = @HintJson,
%(upd)s,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [%(key)s] = @%(key)s
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [common].[%(t)s]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [%(key)s] = @%(key)s
            AND    [Active] = 1;
        END;
%(contacts_hook)s
        COMMIT TRANSACTION;

        SELECT @%(key)s AS ItemID, 1 AS RequestResult;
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
