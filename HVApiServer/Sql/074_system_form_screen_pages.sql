/* ============================================================================
   HappyVerse - Form kaydıyla birlikte ekran listesi satırı (14.12.2026)
   Bir kez çalışır (numaralı script). Önce 073 çalışmış olmalıdır.
   System > Forms'ta (Type 1013) form kaydı eklenirken / düzenlenirken açacağı ekran (tablo adı + kayıt türü)
   aynı formda girilir; [system].[CrudSystem] [system].[ScreenPages] satırını ekler, günceller ya da (ekran
   boşaltılınca, form silinince) silinmiş işaretler. Ekranı değiştirmek yalnızca tam yetkili profile açıktır
   (ekran listesi yazması gibi; 073); değişmeyen ekran yetki istemez. [system].[GetSystemItem] ScreenEntity /
   ScreenRecordType kolonlarını döndürür. Yordamların önceki tanımı 007'dedir; gövde aynen alınıp yalnızca bu
   bölümler eklendi.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE [system].[GetSystemItem]
(
    @SystemID      int,
    @Language      varchar(3),
    @UserId        int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    SELECT T.[SystemID], T.[Type], T.[Code], T.[Details], T.[Group], T.[Lines], T.[Order], T.[Product], T.[Module],
           T.[Category], T.[Grants], T.[Delete], T.[Method], T.[Upper], T.[Refer], T.[TruvaID], T.[AlterCode],
           T.[Level], T.[Status], CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser, T.[Name] AS NamesJson, T.[Hint] AS HintsJson,
           ISNULL(P.[Entity], '') AS [ScreenEntity], ISNULL(P.[RecordType], 0) AS [ScreenRecordType],
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [system].[System] AS T
    LEFT JOIN [system].[ScreenPages] AS P
           ON  P.[FormID] = T.[SystemID]
           AND P.[Active] = 1
           AND T.[Type] = 1013
    CROSS APPLY [system].[CaptionTexts](T.[Name], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[Hint], @Language) AS H
    WHERE  T.[SystemID] = @SystemID
    AND    T.[Active] = 1
    AND    (@IsSuper = 1 OR NOT (T.[Type] = 1021 AND T.[SystemID] = @SuperProfile));
END
GO
CREATE OR ALTER PROCEDURE [system].[CrudSystem]
(
    @SystemID      int,
    @Language      varchar(3),
    @NameEN        nvarchar(max),
    @NameTR        nvarchar(max),
    @NameUser      nvarchar(max),
    @HintEN        nvarchar(max),
    @HintTR        nvarchar(max),
    @HintUser      nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson     nvarchar(max) = NULL,
    @HintsJson     nvarchar(max) = NULL,
    @Type          int,
    @Code          nvarchar(10),
    @Details       varchar(4000),
    @Group         smallint,
    @Lines         smallint,
    @Order         smallint,
    @Product       int,
    @Module        int,
    @Category      int,
    @Grants        int,
    @Delete        int,
    @Method        int,
    @Upper         int,
    @Refer         int,
    @TruvaID       int,
    @AlterCode     varchar(40),
    @Level         tinyint,
    @Status        tinyint,
    @IsDefault     tinyint,
    @IsSpecial     tinyint,
    @IconID        int,
    -- Form kaydının açtığı ekran ([system].[ScreenPages]; yalnızca Type 1013). NULL = dokunulmaz, '' = kaldırılır.
    @ScreenEntity     varchar(50) = NULL,
    @ScreenRecordType int         = NULL,
    @UserId        int,
    @UserTerminal  nvarchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @NameJson   nvarchar(max);
    DECLARE @HintJson   nvarchar(max);
    DECLARE @Found      bit = 0;
    DECLARE @RowType    int;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @PageEntity varchar(50);
    DECLARE @PageType   int;
    DECLARE @PageFound  bit = 0;

    SET @Language = UPPER(@Language);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE' AND NULLIF(LTRIM(RTRIM(@NameEN)), N'') IS NULL
            EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';

        SET @NameEN = LTRIM(RTRIM(ISNULL(@NameEN, N'')));
        SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = T.[Type],
                   @NameJson = T.[Name],
                   @HintJson = T.[Hint]
            FROM   [system].[System] AS T WITH (UPDLOCK, ROWLOCK)
            WHERE  T.[SystemID] = @SystemID
            AND    T.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@Type, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @Type = @RowType;
        END;

        -- Tam yetkili profil kaydı, tam yetkili olmayan için yoktur.
        IF @Request IN ('UPDATE', 'DELETE') AND @Type = 1021 AND @SystemID = [system].[SuperProfileID]()
        AND [system].[IsSuperUser](@UserId) = 0
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('System', @Type);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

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

        -- Form kaydının ekranı: değişiyorsa yalnızca tam yetkili profil değiştirebilir (ekran listesi yazması gibi).
        IF @Type = 1013 AND @Request IN ('CREATE', 'UPDATE') AND @ScreenEntity IS NOT NULL
        BEGIN
            SELECT @ScreenEntity     = LOWER(LTRIM(RTRIM(@ScreenEntity))),
                   @ScreenRecordType = IIF(LTRIM(RTRIM(@ScreenEntity)) = '', 0, ISNULL(@ScreenRecordType, 0));

            IF @ScreenRecordType < 0
                EXECUTE [system].[RaiseError] 400, 0, N'The record type cannot be negative.';

            IF @Request = 'UPDATE'
                SELECT @PageFound  = 1,
                       @PageEntity = P.[Entity],
                       @PageType   = P.[RecordType]
                FROM   [system].[ScreenPages] AS P WITH (UPDLOCK, HOLDLOCK)
                WHERE  P.[FormID] = @SystemID
                AND    P.[Active] = 1;

            IF (@PageFound = 0 AND @ScreenEntity <> '')
            OR (@PageFound = 1 AND (@ScreenEntity <> @PageEntity OR @ScreenRecordType <> @PageType))
            BEGIN
                IF [system].[IsSuperUser](@UserId) = 0
                    EXECUTE [system].[RaiseError] 403, 0, N'Only the full-authority profile can change the screen of a form.';
            END
            ELSE
                SET @ScreenEntity = NULL;   -- değişiklik yok
        END
        ELSE
            SET @ScreenEntity = NULL;

        IF @Request = 'CREATE'
        BEGIN
            SET @SystemID = NEXT VALUE FOR [system].[SystemID];

            INSERT INTO [system].[System]
                ([SystemID], [Name], [Hint], [Type], [Code], [Details], [Group], [Lines], [Order], [Product], [Module],
                 [Category], [Grants], [Delete], [Method], [Upper], [Refer], [TruvaID], [AlterCode], [Level], [Status],
                 [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@SystemID, @NameJson, @HintJson, @Type, @Code, @Details, @Group, @Lines, @Order, @Product, @Module,
                 @Category, @Grants, @Delete, @Method, @Upper, @Refer, @TruvaID, @AlterCode, @Level, @Status,
                 @IsDefault, @IsSpecial, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[System]
            SET    [Name]            = @NameJson,
                   [Hint]            = @HintJson,
                   [Type]            = @Type,
                   [Code]            = @Code,
                   [Details]         = @Details,
                   [Group]           = @Group,
                   [Lines]           = @Lines,
                   [Order]           = @Order,
                   [Product]         = @Product,
                   [Module]          = @Module,
                   [Category]        = @Category,
                   [Grants]          = @Grants,
                   [Delete]          = @Delete,
                   [Method]          = @Method,
                   [Upper]           = @Upper,
                   [Refer]           = @Refer,
                   [TruvaID]         = @TruvaID,
                   [AlterCode]       = @AlterCode,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [SystemID] = @SystemID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[System]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [SystemID] = @SystemID
            AND    [Active] = 1;
        END;

        -- Ekran listesi satırı (Sql\073): form silinince ya da ekranı kaldırılınca silinmiş işaretlenir; ekran
        -- verilince eklenir ya da güncellenir.
        IF (@Request = 'DELETE' AND @Type = 1013) OR (@ScreenEntity = '' AND @PageFound = 1)
            UPDATE [system].[ScreenPages]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = GETDATE()
            WHERE  [FormID] = @SystemID
            AND    [Active] = 1;
        ELSE IF @ScreenEntity <> '' AND @PageFound = 1
            UPDATE [system].[ScreenPages]
            SET    [Entity]          = @ScreenEntity,
                   [RecordType]      = @ScreenRecordType,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [FormID] = @SystemID
            AND    [Active] = 1;
        ELSE IF @ScreenEntity <> ''
            INSERT INTO [system].[ScreenPages] ([FormID], [Entity], [RecordType], [Active], [CreatedBy], [CreatedTerminal])
            VALUES (@SystemID, @ScreenEntity, @ScreenRecordType, 1, @UserId, @UserTerminal);

        COMMIT TRANSACTION;

        SELECT @SystemID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

        -- 2601: aynı form için aynı anda iki oturum ekran satırı ekledi (UX_ScreenPages_FormID).
        IF ERROR_NUMBER() IN (2601, 2627)
            EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Please try again.';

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
