/* HappyVerse API Server - arayüz metinleri (captions) saklı yordamları
   Hedef: HAPPYCORES (SQL Server 2022), tablo [system].[Captions]. Tekrar çalıştırılabilir.
   API tarafında SQL metni yoktur; servis yalnızca aşağıdaki yordamları çağırır:
     [system].[GetCaptionVersion]  metin setinin sürümü
     [system].[GetCaptionList]     tüm aktif metinler (İngilizce + kullanıcı dili)
     [system].[GetCaptionItem]     tek kaydın tüm alanları (giriş formu)
     [system].[SaveCaption]        CREATE / UPDATE / DELETE; dil metinlerini JSON'a işler
   [system].[SaveCaption] yazmayı [system].[CrudCaptions] üzerinden yapar.
   Önce 000_raise_error.sql çalıştırılmış olmalıdır ([system].[RaiseError]).
   [system].[SaveCaption] çalışırken 006_user_grants.sql içindeki [system].[RequireGrant] yordamını çağırır.
   Active = 1 aktif kayıt, Active = 9 silinmiş kayıt (soft delete). */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Bir CaptionName / CaptionHint JSON değerinden İngilizce, Türkçe ve @Language dilindeki metni okur.
   Biçim: {"names":[{"code":"EN","name":"..."},{"code":"TR","name":"..."}]}
   Her zaman tek satır döner; JSON olmayan ya da boş değerde metinler boştur. */
/* Seçim listeleri: caption'ın girdiği setlerin adları, virgülle ayrılmış (ör. 'Months,MonthsAll').
   Ayrıntı: 009_label_sets_column.sql. Kolon burada da eklenir, çünkü aşağıdaki yordamlar onu kullanır. */
IF COL_LENGTH(N'[system].[Captions]', N'LabelSets') IS NULL
    ALTER TABLE [system].[Captions] ADD [LabelSets] varchar(400) NULL;
GO

CREATE OR ALTER FUNCTION [system].[CaptionTexts]
(
    @Json     nvarchar(max),
    @Language varchar(3)
)
RETURNS TABLE
AS
RETURN
    SELECT ISNULL(MAX(CASE WHEN X.[code] = 'EN'      THEN X.[name] END), N'') AS TextEN,
           ISNULL(MAX(CASE WHEN X.[code] = 'TR'      THEN X.[name] END), N'') AS TextTR,
           ISNULL(MAX(CASE WHEN X.[code] = @Language THEN X.[name] END), N'') AS TextUser
    FROM   OPENJSON(CASE WHEN ISJSON(@Json) = 1 THEN @Json END, N'$.names')
           WITH ([code] varchar(3) N'$.code', [name] nvarchar(max) N'$.name') AS X;
GO

/* JSON içindeki @Code dilinin metnini değiştirir; dil yoksa dizinin sonuna ekler.
   Diğer dillere ve dizideki sıraya dokunmaz (eski sorgular names[0] = EN, names[1] = TR sırasına güvenir). */
CREATE OR ALTER FUNCTION [system].[SetCaptionText]
(
    @Json nvarchar(max),
    @Code varchar(3),
    @Text nvarchar(max)
)
RETURNS nvarchar(max)
AS
BEGIN
    DECLARE @Index int;
    DECLARE @Path  nvarchar(60);

    IF ISJSON(@Json) = 1 AND LEFT(LTRIM(JSON_QUERY(@Json, N'$.names')), 1) = N'['
        SELECT TOP (1) @Index = CAST(X.[key] AS int)
        FROM   OPENJSON(@Json, N'$.names') AS X
        WHERE  X.[type] = 5
        AND    JSON_VALUE(X.[value], N'$.code') = @Code
        ORDER BY CAST(X.[key] AS int);
    ELSE
        SET @Json = N'{"names":[]}';

    IF @Index IS NULL
    BEGIN
        SELECT @Index = COUNT(*) FROM OPENJSON(@Json, N'$.names');
        SET @Json = JSON_MODIFY(@Json, N'append $.names', JSON_QUERY(N'{"code":"","name":""}'));
        SET @Path = CONCAT(N'$.names[', @Index, N'].code');
        SET @Json = JSON_MODIFY(@Json, @Path, UPPER(@Code));
    END;

    SET @Path = CONCAT(N'$.names[', @Index, N'].name');
    RETURN JSON_MODIFY(@Json, @Path, ISNULL(@Text, N''));
END
GO

/* Birden çok dilin metnini tek seferde işler (dil detayları formu).
   @Json  : kayıttaki metin JSON'u  {"names":[{"code":"EN","name":".."}, ...]}
   @Texts : gelen metinler          [{"code":"DE","name":".."}, {"code":"FR","name":""}, ...]
   Kurallar:
     - Yalnızca sistemde kullanımına izin verilen diller işlenir ([system].[Geographics], tür 1118, [Level] = 1);
       diğer kodlar yok sayılır.
     - @Texts içinde geçen dilin metni değiştirilir; boş metin o dili JSON'dan çıkarır (EN ve TR hep kalır).
     - @Texts içinde geçmeyen dillere ve dizideki sıraya dokunulmaz (names[0] = EN, names[1] = TR); yeni diller
       sona eklenir.
     - @Texts geçerli JSON değilse @Json olduğu gibi döner.
   Dil kodları collation'dan bağımsız karşılaştırılır (Türkçe collation'da 'it' / 'IT' eşleşmez). */
CREATE OR ALTER FUNCTION [system].[MergeCaptionTexts]
(
    @Json  nvarchar(max),
    @Texts nvarchar(max)
)
RETURNS nvarchar(max)
AS
BEGIN
    DECLARE @Result nvarchar(max);

    IF ISJSON(@Texts) = 1
    BEGIN
        WITH Existing AS
        (
            SELECT CAST(J.[key] AS int) AS Pos, V.[code], V.[name]
            FROM   OPENJSON(CASE WHEN ISJSON(@Json) = 1 THEN @Json END, N'$.names') AS J
            CROSS APPLY OPENJSON(J.[value]) WITH ([code] varchar(3) N'$.code', [name] nvarchar(max) N'$.name') AS V
        ),
        Incoming AS
        (
            SELECT UPPER(X.[code] COLLATE Latin1_General_CI_AS) AS [code],
                   MAX(LTRIM(RTRIM(ISNULL(X.[name], N'')))) AS [name]
            FROM   OPENJSON(@Texts) WITH ([code] varchar(3) N'$.code', [name] nvarchar(max) N'$.name') AS X
            WHERE  EXISTS (SELECT 1
                           FROM   [system].[Geographics] AS G
                           WHERE  G.[GeographicType] = 1118
                           AND    G.[Level]  = 1
                           AND    G.[Active] = 1
                           AND    G.[GeographicCode] COLLATE Latin1_General_CI_AS = X.[code] COLLATE Latin1_General_CI_AS)
            GROUP BY UPPER(X.[code] COLLATE Latin1_General_CI_AS)
        ),
        Merged AS
        (
            SELECT ISNULL(E.[code] COLLATE Latin1_General_CI_AS, I.[code]) AS [code],
                   CASE WHEN I.[code] IS NOT NULL THEN I.[name] ELSE ISNULL(E.[name], N'') END AS [name],
                   ISNULL(E.Pos, 2147483647) AS Pos
            FROM   Existing AS E
            FULL JOIN Incoming AS I ON I.[code] = E.[code] COLLATE Latin1_General_CI_AS
        )
        SELECT @Result = N'{"names":[' +
               STRING_AGG(CAST(N'{"code":"' + STRING_ESCAPE(M.[code], 'json') + N'","name":"' +
                               STRING_ESCAPE(M.[name], 'json') + N'"}' AS nvarchar(max)), N',')
                   WITHIN GROUP (ORDER BY M.Pos, M.[code]) + N']}'
        FROM   Merged AS M
        WHERE  M.[name] <> N''
        OR     M.[code] IN ('EN', 'TR');
    END;

    RETURN ISNULL(@Result, @Json);
END
GO

/* Sürüm: aktif kayıt sayısı + en büyük rowversion ([Version]). Kayıt eklenince, silinince ya da
   herhangi bir yolla (elle UPDATE dahil) değişince farklılaşır. Silme de bir UPDATE olduğu için
   rowversion tüm kayıtlar üzerinden alınır. */
CREATE OR ALTER PROCEDURE [system].[GetCaptionVersion]
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CONCAT(COUNT_BIG(CASE WHEN C.[Active] = 1 THEN 1 END), '-',
                  CONVERT(bigint, MAX(C.[Version]))) AS CaptionVersion
    FROM   [system].[Captions] AS C
    WHERE  C.[CaptionType] IN (1003, 1005);
END
GO

CREATE OR ALTER PROCEDURE [system].[GetCaptionList]
(
    @Language varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT C.[CaptionID], C.[CaptionType], C.[IconID], C.[Level],
           N.TextEN AS NameEN, N.TextUser AS NameUser,
           H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Captions] AS C
    CROSS APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[CaptionHint], @Language) AS H
    WHERE  C.[CaptionType] IN (1003, 1005)
    AND    C.[Active] = 1;
END
GO

/* Caption / mesaj ekranının sol listesi: ana gruplar. Ana grup, [Order] = 0 olan kayıttır;
   [Group] + [Lines] değerleri grubun anahtarıdır. Liste yetki istemez (caption seti herkese açıktır). */
CREATE OR ALTER PROCEDURE [system].[GetCaptionGroupList]
(
    @CaptionType smallint,
    @Language    varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT C.[CaptionID], C.[Group], C.[Lines], C.[IconID],
           N.TextEN AS NameEN, N.TextUser AS NameUser
    FROM   [system].[Captions] AS C
    CROSS APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    WHERE  C.[CaptionType] = @CaptionType
    AND    C.[Order]       = 0
    AND    C.[Active]      = 1
    ORDER BY C.[Group], C.[Lines], C.[CaptionID];
END
GO

/* Caption / mesaj ekranının sağ listesi: seçilen ana grubun kayıtları, yani [Group] ve [Lines]
   değerleri eşleşenler (ana grubun kendisi dahil), [Order] sırasıyla.
   @Group / @Lines < 0 ise o süzgeç uygulanmaz (türün tüm kayıtları). */
CREATE OR ALTER PROCEDURE [system].[GetCaptionDetailList]
(
    @CaptionType smallint,
    @Group       int = -1,
    @Lines       int = -1,
    @Language    varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT C.[CaptionID], C.[Group], C.[Lines], C.[Order], C.[IconID], C.[Level], C.[Status],
           N.TextEN AS NameEN, N.TextUser AS NameUser,
           H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Captions] AS C
    CROSS APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[CaptionHint], @Language) AS H
    WHERE  C.[CaptionType] = @CaptionType
    AND    C.[Active]      = 1
    AND    (ISNULL(@Group, -1) < 0 OR C.[Group] = @Group)
    AND    (ISNULL(@Lines, -1) < 0 OR C.[Lines] = @Lines)
    ORDER BY C.[Group], C.[Lines], C.[Order], C.[CaptionID]
    OPTION (RECOMPILE);
END
GO

CREATE OR ALTER PROCEDURE [system].[GetCaptionItem]
(
    @CaptionID int,
    @Language  varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT C.[CaptionID], C.[CaptionType], C.[CaptionCode], C.[IconID], C.[Level],
           C.[Group], C.[Lines], C.[Order], C.[TruvaID], C.[ReferenceID], C.[GroupCode], C.[Category], C.[Status],
           ISNULL(C.[LabelSets], '') AS LabelSets,
           CAST(IIF(C.[IsGroup]   = 1, 1, 0) AS bit) AS IsGroup,
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit) AS IsDefault,
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit) AS IsSpecial,
           N.TextEN AS NameEN, N.TextTR AS NameTR, N.TextUser AS NameUser,
           H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser,
           -- Tüm dillerin metinleri (dil detayları formu): {"names":[{"code":"EN","name":".."}, ...]}
           C.[CaptionName] AS NamesJson, C.[CaptionHint] AS HintsJson
    FROM   [system].[Captions] AS C
    CROSS APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](C.[CaptionHint], @Language) AS H
    WHERE  C.[CaptionID] = @CaptionID
    AND    C.[CaptionType] IN (1003, 1005)
    AND    C.[Active] = 1;
END
GO

/* Tablonun tek yazma noktası. İmza eskisiyle aynıdır; @CaptionCode ve @Active kullanılmaz.
   Sonuç: ItemID, RequestResult (1 = başarılı, 2 = kayıt bulunamadı).
   Geçersiz istek [system].[RaiseError] ile (50400) bildirilir; hatalar çağırana iletilir. */
CREATE OR ALTER PROCEDURE [system].[CrudCaptions]
(
    @CaptionID     int,
    @CaptionType   smallint,
    @CaptionCode   nvarchar(40),
    @CaptionName   nvarchar(max),
    @CaptionHint   nvarchar(max),
    @Group         smallint,
    @Lines         smallint,
    @Order         smallint,
    @TruvaID       int,
    @ReferenceID   int,
    @GroupCode     nvarchar(40),
    @Category      tinyint,
    @Level         tinyint,
    @Status        tinyint,
    @IsGroup       tinyint,
    @IsDefault     tinyint,
    @IsSpecial     tinyint,
    @Active        tinyint,
    @IconID        smallint,
    @UserId        int,
    @UserTerminal  nvarchar(60),
    @Request       varchar(12),
    -- NULL: kolona dokunulmaz (bu parametreyi vermeyen çağrılar için); '' : kolon boşaltılır.
    @LabelSets     varchar(400) = NULL
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ItemID int = 0;
    DECLARE @Result tinyint = 1;

    BEGIN TRY
        IF @Request NOT IN ('CREATE', 'UPDATE', 'DELETE')
            EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

        IF @Request <> 'DELETE'
        BEGIN
            IF @CaptionType NOT IN (1003, 1005)
                EXECUTE [system].[RaiseError] 400, 0, N'CaptionType must be 1003 or 1005.';
            IF ISNULL(ISJSON(@CaptionName), 0) <> 1
                EXECUTE [system].[RaiseError] 400, 0, N'CaptionName must be valid JSON.';
            IF NULLIF(@CaptionHint, N'') IS NOT NULL AND ISJSON(@CaptionHint) <> 1
                EXECUTE [system].[RaiseError] 400, 0, N'CaptionHint must be valid JSON.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @CaptionID = NEXT VALUE FOR [system].[CaptionID];

            INSERT INTO [system].[Captions]
                ([CaptionID], [CaptionType], [CaptionCode], [CaptionName], [CaptionHint],
                 [Group], [Lines], [Order], [TruvaID], [ReferenceID], [GroupCode],
                 [Category], [Level], [Status], [IsGroup], [IsDefault], [IsSpecial], [Active],
                 [IconID], [CreatedBy], [CreatedTerminal], [LabelSets])
            VALUES
                (@CaptionID, @CaptionType,
                 CONCAT(IIF(@CaptionType = 1003, 'CAP', 'MSG'), @CaptionID),
                 @CaptionName, @CaptionHint,
                 @Group, @Lines, @Order, @TruvaID, @ReferenceID, @GroupCode,
                 @Category, @Level, @Status, @IsGroup, @IsDefault, @IsSpecial, 1,
                 @IconID, @UserId, @UserTerminal, NULLIF(@LabelSets, ''));

            SET @ItemID = @CaptionID;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[Captions]
            SET    [CaptionName]     = @CaptionName,
                   [CaptionHint]     = @CaptionHint,
                   [Group]           = @Group,
                   [Lines]            = @Lines,
                   [Order]           = @Order,
                   [TruvaID]         = @TruvaID,
                   [ReferenceID]     = @ReferenceID,
                   [GroupCode]       = @GroupCode,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsGroup]         = @IsGroup,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [LabelSets]       = CASE WHEN @LabelSets IS NULL THEN [LabelSets] ELSE NULLIF(@LabelSets, '') END,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [CaptionID]   = @CaptionID
            AND    [CaptionType] = @CaptionType
            AND    [Active]      = 1;

            IF @@ROWCOUNT = 0 SET @Result = 2 ELSE SET @ItemID = @CaptionID;
        END
        ELSE
        BEGIN
            UPDATE [system].[Captions]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [CaptionID]   = @CaptionID
            AND    [CaptionType] = @CaptionType
            AND    [Active]      = 1;

            IF @@ROWCOUNT = 0 SET @Result = 2 ELSE SET @ItemID = @CaptionID;
        END;

        SELECT @ItemID AS ItemID, @Result AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 AND XACT_STATE() = -1 ROLLBACK TRANSACTION;
        -- İş hataları (50400-50499) beklenen durumlardır; hata loguna yazılmaz.
        IF ERROR_NUMBER() NOT BETWEEN 50400 AND 50499
        BEGIN
            -- Loglama başarısız olursa (örneğin log tablosu yoksa) asıl hatanın yerini almasın.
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

/* API'nin yazma yordamı. Metinleri dil dil alır, mevcut JSON'a işler ve [system].[CrudCaptions] çağırır.
   İngilizce ve Türkçe her zaman yazılır; @Language bunların dışındaysa o dilin metni de yazılır.
   Okuma ile yazma aynı transaction içinde satır kilidiyle yapılır: iki kullanıcı aynı kaydın farklı
   dillerini aynı anda kaydederse biri diğerinin metnini ezmez.
   Güncelleme ve silmede CaptionType tablodaki kayıttan alınır (tip sonradan değişmez).
   Sonuç: ItemID, RequestResult (her zaman 1). Hatalar [system].[RaiseError] ile bildirilir:
     50404 kayıt bulunamadı, 50400 metinler kolona sığmıyor ya da istek geçersiz,
     50409 kayıt aynı anda başka bir oturumda değişti (istemci yeniden denemeli),
     50403 kullanıcının Captions formunda (FormID 11300) işlem için yetkisi yok. */
CREATE OR ALTER PROCEDURE [system].[SaveCaption]
(
    @Request      varchar(12),
    @CaptionID    int,
    @CaptionType  smallint,
    @Language     varchar(3),
    @NameEN       nvarchar(max),
    @NameTR       nvarchar(max),
    @NameUser     nvarchar(max),
    @HintEN       nvarchar(max),
    @HintTR       nvarchar(max),
    @HintUser     nvarchar(max),
    @Group        smallint,
    @Lines        smallint,
    @Order        smallint,
    @TruvaID      int,
    @ReferenceID  int,
    @GroupCode    nvarchar(20),
    @Category     tinyint,
    @Level        tinyint,
    @Status       tinyint,
    @IsGroup      tinyint,
    @IsDefault    tinyint,
    @IsSpecial    tinyint,
    @IconID       smallint,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @LabelSets    varchar(400) = NULL,
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson    nvarchar(max) = NULL,
    @HintsJson    nvarchar(max) = NULL
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @NameJson nvarchar(max);
    DECLARE @HintJson nvarchar(max);
    DECLARE @RowType  smallint;
    DECLARE @GrantLevel int;

    SET @Language = UPPER(@Language);

    -- Yetki: Captions formu (FormID 11300). İstemcideki düğme kontrolünden bağımsızdır;
    -- yetkisi olmayan kullanıcının isteği burada 50403 ile reddedilir.
    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, 11300, @GrantLevel;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @RowType  = C.[CaptionType],
                   @NameJson = C.[CaptionName],
                   @HintJson = C.[CaptionHint]
            FROM   [system].[Captions] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[CaptionID] = @CaptionID
            AND    C.[CaptionType] IN (1003, 1005)
            AND    C.[Active] = 1;

            IF @RowType IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Caption not found.';

            SET @CaptionType = @RowType;
        END;

        -- Seçim listesi adları: boşluklar atılır. Sistem mesajları (1005) hiçbir sete girmez.
        SET @LabelSets = REPLACE(ISNULL(@LabelSets, ''), ' ', '');
        IF @CaptionType = 1005
            SET @LabelSets = '';

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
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

        EXECUTE [system].[CrudCaptions]
                @CaptionID    = @CaptionID,
                @CaptionType  = @CaptionType,
                @CaptionCode  = N'',
                @CaptionName  = @NameJson,
                @CaptionHint  = @HintJson,
                @Group        = @Group,
                @Lines        = @Lines,
                @Order        = @Order,
                @TruvaID      = @TruvaID,
                @ReferenceID  = @ReferenceID,
                @GroupCode    = @GroupCode,
                @Category     = @Category,
                @Level        = @Level,
                @Status       = @Status,
                @IsGroup      = @IsGroup,
                @IsDefault    = @IsDefault,
                @IsSpecial    = @IsSpecial,
                @Active       = 1,
                @IconID       = @IconID,
                @UserId       = @UserId,
                @UserTerminal = @UserTerminal,
                @Request      = @Request,
                @LabelSets    = @LabelSets;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: metin kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'Caption texts are too long.';

        -- 13535: temporal tabloda, bu transaction başladıktan sonra aynı satır başka bir oturumda değişmiş.
        IF ERROR_NUMBER() = 13535
            EXECUTE [system].[RaiseError] 409, 0, N'The caption was changed by another user. Please try again.';

        THROW;
    END CATCH
END
GO

/* Servis hesabına verilecek yetki (hesap adını kendi ortamınıza göre değiştirin). Tablo yetkisi gerekmez:
GRANT EXECUTE ON OBJECT::[system].[GetCaptionVersion] TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetCaptionList]    TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[GetCaptionItem]    TO [hv_api];
GRANT EXECUTE ON OBJECT::[system].[SaveCaption]       TO [hv_api];
*/
