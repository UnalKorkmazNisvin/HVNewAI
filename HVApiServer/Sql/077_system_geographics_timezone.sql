/* ============================================================================
   HappyVerse - Yerin saat dilimi: [system].[Geographics].[TimeZoneID] (Ö4, 16.12.2026)
   Kullanıcı kararı (15.12.2026): kayıt anları UTC, iş saatleri yerel saat + yerin saat dilimi.
     1. [TimeZoneID] varchar(64) NULL: Windows saat dilimi adı (sys.time_zone_info, ör. 'Turkey Standard Time').
        Boş = üst kayıttan (UpperID) alınır; genelde ülke kaydına girilir, şehir / bölge boş kalır.
     2. [system].[GeographicTimeZone](@GeographicID): kaydın dilimi, boşsa üst kayıtlardaki ilk dolu dilim.
     3. GetGeographicList / GetGeographicItem / CrudGeographics 007'den buraya taşındı (yordam kolondan sonra
        tanımlanmalıdır; nesne tek script'te tanımlıdır). Item EffectiveTimeZoneID de döndürür.
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
GO

/* 1. Kolon. Temporal tabloda NULL kolon geçmiş tablosuna da eklenir. */
IF COL_LENGTH(N'[system].[Geographics]', N'TimeZoneID') IS NULL
    ALTER TABLE [system].[Geographics] ADD [TimeZoneID] varchar(64) NULL;
GO

/* 2. Kaydın saat dilimi: kendisi, boşsa üst kayıtlarda (UpperID) ilk dolu olan. En çok 10 seviye çıkılır
      (döngülü veriye karşı). Dilim bulunamazsa satır dönmez. */
CREATE OR ALTER FUNCTION [system].[GeographicTimeZone]
(
    @GeographicID int
)
RETURNS TABLE
AS
RETURN
    WITH [Chain] AS
    (
        SELECT G.[GeographicID], G.[UpperID], G.[TimeZoneID], 0 AS [Depth]
        FROM   [system].[Geographics] AS G
        WHERE  G.[GeographicID] = @GeographicID
        UNION ALL
        SELECT U.[GeographicID], U.[UpperID], U.[TimeZoneID], C.[Depth] + 1
        FROM   [Chain] AS C
               INNER JOIN [system].[Geographics] AS U ON U.[GeographicID] = C.[UpperID]
        WHERE  C.[TimeZoneID] IS NULL
        AND    C.[Depth] < 10
        AND    C.[UpperID] <> C.[GeographicID]
        AND    U.[Active] = 1
    )
    SELECT TOP (1) C.[TimeZoneID], C.[GeographicID] AS [SourceID]
    FROM   [Chain] AS C
    WHERE  C.[TimeZoneID] IS NOT NULL
    ORDER BY C.[Depth];
GO

/* 3. Yordamlar (007'den taşındı). */
/* ============================================================================
   [system].[Geographics] - coğrafi tanımlar
   ============================================================================ */

/* Aktif kayıtlar. Süzgeçler: @GeographicType <= 0: tümü, @UpperID < 0: tümü. Metinler İngilizce ve @Language dilinde gelir. */
CREATE OR ALTER PROCEDURE [system].[GetGeographicList]
(
    @GeographicType            smallint = 0,
    @UpperID                   int = -1,
    @Language                  varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[GeographicID], T.[GeographicType], T.[GeographicCode], T.[Details], T.[UpperID], T.[ReferID],
           T.[AlterID], T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[ReferenceCode], T.[GroupCode], T.[AlterCode], T.[Latitude], T.[Longitude], T.[DistanceToCityCenter],
           T.[DistanceToAirport], T.[MinutesToCityCenter], T.[MinutesToAirport], T.[TransferOrder],
           T.[ReturnTransferOrder], T.[LatestRecordedPopulation], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom],
           T.[IntegerTo], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], T.[TimeZoneID], N.TextEN AS NameEN,
           N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextUser AS HintUser
    FROM   [system].[Geographics] AS T
    CROSS APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[GeographicHint], @Language) AS H
    WHERE  T.[Active] = 1
    AND    (ISNULL(@GeographicType, 0) <= 0 OR T.[GeographicType] = @GeographicType)
    AND    (ISNULL(@UpperID, -1) < 0 OR T.[UpperID] = @UpperID)
    ORDER BY T.[GeographicType], T.[UpperID], T.[GeographicID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez.
   EffectiveTimeZoneID: kaydın kendi dilimi, boşsa üst kayıtlardan (UpperID) ilk dolu olanı. */
CREATE OR ALTER PROCEDURE [system].[GetGeographicItem]
(
    @GeographicID              int,
    @Language                  varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT T.[GeographicID], T.[GeographicType], T.[GeographicCode], T.[Details], T.[UpperID], T.[ReferID],
           T.[AlterID], T.[IsoAlpha2Code],
           T.[IsoAlpha3Code],
           T.[IsoNumericCode], T.[TruvaID], T.[ReferenceID],
           T.[ReferenceCode], T.[GroupCode], T.[AlterCode], T.[Latitude], T.[Longitude], T.[DistanceToCityCenter],
           T.[DistanceToAirport], T.[MinutesToCityCenter], T.[MinutesToAirport], T.[TransferOrder],
           T.[ReturnTransferOrder], T.[LatestRecordedPopulation], T.[FloatFrom], T.[FloatTo], T.[IntegerFrom],
           T.[IntegerTo], T.[Category], T.[Level], T.[Status], CAST(IIF(T.[IsCommon] = 1, 1, 0) AS bit) AS [IsCommon],
           CAST(IIF(T.[IsDefault] = 1, 1, 0) AS bit) AS [IsDefault],
           CAST(IIF(T.[IsSpecial] = 1, 1, 0) AS bit) AS [IsSpecial], T.[IconID], T.[TimeZoneID],
           Z.[TimeZoneID] AS [EffectiveTimeZoneID], N.TextEN AS NameEN,
           N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser, T.[GeographicName] AS NamesJson, T.[GeographicHint] AS HintsJson,
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [system].[Geographics] AS T
    CROSS APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS N
    CROSS APPLY [system].[CaptionTexts](T.[GeographicHint], @Language) AS H
    OUTER APPLY [system].[GeographicTimeZone](T.[GeographicID]) AS Z
    WHERE  T.[GeographicID] = @GeographicID
    AND    T.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu ([system].[EntityFormID]('Geographics', tür)).
   Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
   dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz. DELETE kaydı silinmiş işaretler (Active = 9).
   Kod aynı tür içinde, adlar (İngilizce, Türkçe) aynı tür ve aynı üst kayıt (UpperID) içinde tekildir; değilse 409 döner.
   Sonuç: ItemID, RequestResult = 1. Hatalar [system].[RaiseError] ile bildirilir (400, 403, 404, 409). */
CREATE OR ALTER PROCEDURE [system].[CrudGeographics]
(
    @GeographicID              int,
    @Language                  varchar(3),
    @NameEN                    nvarchar(max),
    @NameTR                    nvarchar(max),
    @NameUser                  nvarchar(max),
    @HintEN                    nvarchar(max),
    @HintTR                    nvarchar(max),
    @HintUser                  nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson                 nvarchar(max) = NULL,
    @HintsJson                 nvarchar(max) = NULL,
    @GeographicType            smallint,
    @GeographicCode            nvarchar(10),
    @Details                   nvarchar(4000),
    @UpperID                   int,
    @ReferID                   int,
    @AlterID                   int,
    @IsoAlpha2Code             nvarchar(3),
    @IsoAlpha3Code             nvarchar(3),
    @IsoNumericCode            int,
    @TruvaID                   int,
    @ReferenceID               int,
    @ReferenceCode             nvarchar(5),
    @GroupCode                 nvarchar(20),
    @AlterCode                 nvarchar(20),
    @Latitude                  numeric(18, 9),
    @Longitude                 numeric(18, 9),
    @DistanceToCityCenter      smallint,
    @DistanceToAirport         smallint,
    @MinutesToCityCenter       smallint,
    @MinutesToAirport          smallint,
    @TransferOrder             smallint,
    @ReturnTransferOrder       smallint,
    @LatestRecordedPopulation  bigint,
    @FloatFrom                 numeric(18, 4),
    @FloatTo                   numeric(18, 4),
    @IntegerFrom               int,
    @IntegerTo                 int,
    @Category                  tinyint,
    @Level                     tinyint,
    @Status                    tinyint,
    @IsCommon                  tinyint,
    @IsDefault                 tinyint,
    @IsSpecial                 tinyint,
    @IconID                    int,
    -- Windows saat dilimi adı (sys.time_zone_info, ör. 'Turkey Standard Time'); boş = üst kayıttan alınır.
    @TimeZoneID                varchar(64) = NULL,
    @UserId                    int,
    @UserTerminal              nvarchar(60),
    @Request                   varchar(12)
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
        SET @TimeZoneID = NULLIF(LTRIM(RTRIM(@TimeZoneID)), '');

        -- Dilim adı sunucunun bildiği adla (büyük / küçük harfi düzeltilmiş) yazılır.
        IF @Request <> 'DELETE' AND @TimeZoneID IS NOT NULL
        BEGIN
            SET @TimeZoneID = (SELECT Z.[name] FROM sys.time_zone_info AS Z
                               WHERE Z.[name] = @TimeZoneID COLLATE Latin1_General_CI_AS);
            IF @TimeZoneID IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'Unknown time zone. Use a Windows time zone name, for example Turkey Standard Time.';
        END;
        SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = T.[GeographicType],
                   @NameJson = T.[GeographicName],
                   @HintJson = T.[GeographicHint]
            FROM   [system].[Geographics] AS T WITH (UPDLOCK, ROWLOCK)
            WHERE  T.[GeographicID] = @GeographicID
            AND    T.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@GeographicType, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @GeographicType = @RowType;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Geographics', @GeographicType);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        -- Kod aynı tür içinde, adlar (İngilizce, Türkçe) aynı tür ve aynı üst kayıt (UpperID) içinde tekildir. Boş kod ve boş Türkçe ad denetlenmez.
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı türe aynı kodu ya da adı ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @GeographicCode = LTRIM(RTRIM(ISNULL(@GeographicCode, N'')));

            IF @GeographicCode <> N''
            AND EXISTS (SELECT 1
                        FROM   [system].[Geographics] AS T WITH (UPDLOCK, HOLDLOCK)
                        WHERE  T.[GeographicType] = @GeographicType
                        AND    T.[Active] = 1
                        AND    T.[GeographicCode] = @GeographicCode
                        AND    (@Request = 'CREATE' OR T.[GeographicID] <> @GeographicID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use for this type.';

            IF EXISTS (SELECT 1
                       FROM   [system].[Geographics] AS T WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](T.[GeographicName], 'TR') AS N
                       WHERE  T.[GeographicType] = @GeographicType
                       AND    T.[UpperID] = @UpperID
                       AND    T.[Active] = 1
                       AND    (@Request = 'CREATE' OR T.[GeographicID] <> @GeographicID)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use under the same parent.';
        END;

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

        IF @Request = 'CREATE'
        BEGIN
            SET @GeographicID = NEXT VALUE FOR [system].[GeographicID];

            INSERT INTO [system].[Geographics]
                ([GeographicID], [GeographicName], [GeographicHint], [GeographicType], [GeographicCode], [Details],
                 [UpperID], [ReferID], [AlterID], [IsoAlpha2Code], [IsoAlpha3Code], [IsoNumericCode], [TruvaID],
                 [ReferenceID], [ReferenceCode], [GroupCode], [AlterCode], [Latitude], [Longitude],
                 [DistanceToCityCenter], [DistanceToAirport], [MinutesToCityCenter], [MinutesToAirport],
                 [TransferOrder], [ReturnTransferOrder], [LatestRecordedPopulation], [FloatFrom], [FloatTo],
                 [IntegerFrom], [IntegerTo], [Category], [Level], [Status], [IsCommon], [IsDefault], [IsSpecial],
                 [IconID], [TimeZoneID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@GeographicID, @NameJson, @HintJson, @GeographicType, @GeographicCode, @Details, @UpperID, @ReferID,
                 @AlterID, @IsoAlpha2Code, @IsoAlpha3Code, @IsoNumericCode, @TruvaID, @ReferenceID, @ReferenceCode,
                 @GroupCode, @AlterCode, @Latitude, @Longitude, @DistanceToCityCenter, @DistanceToAirport,
                 @MinutesToCityCenter, @MinutesToAirport, @TransferOrder, @ReturnTransferOrder,
                 @LatestRecordedPopulation, @FloatFrom, @FloatTo, @IntegerFrom, @IntegerTo, @Category, @Level, @Status,
                 @IsCommon, @IsDefault, @IsSpecial, @IconID, @TimeZoneID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [system].[Geographics]
            SET    [GeographicName]           = @NameJson,
                   [GeographicHint]           = @HintJson,
                   [GeographicType]           = @GeographicType,
                   [GeographicCode]           = @GeographicCode,
                   [Details]                  = @Details,
                   [UpperID]                  = @UpperID,
                   [ReferID]                  = @ReferID,
                   [AlterID]                  = @AlterID,
                   [IsoAlpha2Code]            = @IsoAlpha2Code,
                   [IsoAlpha3Code]            = @IsoAlpha3Code,
                   [IsoNumericCode]           = @IsoNumericCode,
                   [TruvaID]                  = @TruvaID,
                   [ReferenceID]              = @ReferenceID,
                   [ReferenceCode]            = @ReferenceCode,
                   [GroupCode]                = @GroupCode,
                   [AlterCode]                = @AlterCode,
                   [Latitude]                 = @Latitude,
                   [Longitude]                = @Longitude,
                   [DistanceToCityCenter]     = @DistanceToCityCenter,
                   [DistanceToAirport]        = @DistanceToAirport,
                   [MinutesToCityCenter]      = @MinutesToCityCenter,
                   [MinutesToAirport]         = @MinutesToAirport,
                   [TransferOrder]            = @TransferOrder,
                   [ReturnTransferOrder]      = @ReturnTransferOrder,
                   [LatestRecordedPopulation] = @LatestRecordedPopulation,
                   [FloatFrom]                = @FloatFrom,
                   [FloatTo]                  = @FloatTo,
                   [IntegerFrom]              = @IntegerFrom,
                   [IntegerTo]                = @IntegerTo,
                   [Category]                 = @Category,
                   [Level]                    = @Level,
                   [Status]                   = @Status,
                   [IsCommon]                 = @IsCommon,
                   [IsDefault]                = @IsDefault,
                   [IsSpecial]                = @IsSpecial,
                   [IconID]                   = @IconID,
                   [TimeZoneID]               = @TimeZoneID,
                   [UpdatedBy]                = @UserId,
                   [UpdatedTerminal]          = @UserTerminal,
                   [UpdatedAt]                = SYSUTCDATETIME()
            WHERE  [GeographicID] = @GeographicID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [system].[Geographics]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [GeographicID] = @GeographicID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @GeographicID AS ItemID, 1 AS RequestResult;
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
