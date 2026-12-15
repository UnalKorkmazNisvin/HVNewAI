/* ============================================================================
   HappyVerse - [operation].[Parameters]: operasyon ayarları (havalimanı / transfer şirketi bazında; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-054 script'leri çalışmış olmalıdır.

   Yordamlar: GetParametersList, GetParametersItem, CrudParameters.
   Ekran   : 10226 Operational Settings (tek ekran, tür yok). Yetki [system].[EntityFormID]('Parameters', 0).
   Veri    : aktarılan 8 kayıt (5 aktif), hepsi havalimanı bazında (CompanyID 0). Süre alanları çift tutulur:
             *Time (datetime, 1899-12-30 SS:DD) ve *Minute (dakika); sunucu dakikadan saati yazar.
             [Details] eski ekranın ek ayarlarını taşır (CodeArr, PrivateArr, VipArr, WaitTimeArr ...); olduğu gibi
             korunur.
   [operation].[Defaults] boştur ve bu dosyada yoktur.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve
   Flights (054), Parameters (055) satırları (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons ekran (View) başına (019), Operations ve
   Flights tür (Types) başına, diğer operation tabloları tek satır (Type 0). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. Son tanım: Sql\055. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Aktif operasyon ayarları. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. Havalimanı adı @Language dilinde. */
CREATE OR ALTER PROCEDURE [operation].[GetParametersList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @AirportID int        = 0,
    @Status    smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Parameters', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT P.[ParametersID], P.[AirportID], A.[GeographicCode] AS [AirportCode],
           ISNULL(NULLIF(AT.TextUser, N''), AT.TextEN) AS [AirportName], P.[CompanyID],
           C.[CompanyName], P.[MeetMinuteArrival], P.[MeetMinuteDeparture], P.[DayChangeMinuteArrival],
           P.[DayChangeMinuteDeparture], P.[FlightMinuteArrival], P.[FlightMinuteDeparture], P.[HotelMinuteArrival],
           P.[HotelMinuteDeparture], P.[HotelCountArrival], P.[HotelCountDeparture], P.[FlightCountArrival],
           P.[FlightCountDeparture], P.[Category], P.[Level], P.[Status]
    FROM   [operation].[Parameters] AS P
           LEFT JOIN [system].[Geographics] AS A
                  ON  A.[GeographicID] = P.[AirportID]
           OUTER APPLY [system].[CaptionTexts](A.[GeographicName], @Language) AS AT
           LEFT JOIN [common].[Company] AS C
                  ON  C.[CompanyID] = P.[CompanyID]
                  AND C.[Active]    = 1
    WHERE  P.[Active] = 1
    AND    (ISNULL(@AirportID, 0) <= 0 OR P.[AirportID] = @AirportID)
    AND    (ISNULL(@Status, -1) < 0 OR P.[Status] = @Status)
    ORDER BY A.[GeographicCode], C.[CompanyName], P.[ParametersID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetParametersItem]
(
    @UserId       int,
    @ParametersID int,
    @Language     varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Parameters', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT P.[ParametersID], P.[Type], P.[CompanyID], P.[AirportID], P.[MeetTimeArrival], P.[MeetTimeDeparture],
           P.[DayChangeTimeArrival], P.[DayChangeTimeDeparture], P.[FlightTimeArrival], P.[FlightTimeDeparture],
           P.[MeetMinuteArrival], P.[MeetMinuteDeparture], P.[DayChangeMinuteArrival], P.[DayChangeMinuteDeparture],
           P.[FlightMinuteArrival], P.[FlightMinuteDeparture], P.[HotelMinuteArrival], P.[HotelMinuteDeparture],
           P.[HotelCountArrival], P.[HotelCountDeparture], P.[FlightCountArrival], P.[FlightCountDeparture],
           P.[Notes], P.[Details], P.[Category], P.[Level], P.[Status],
           P.[CreatedBy], P.[CreatedTerminal], P.[CreatedAt], P.[UpdatedBy], P.[UpdatedTerminal], P.[UpdatedAt]
    FROM   [operation].[Parameters] AS P
    WHERE  P.[ParametersID] = @ParametersID
    AND    P.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Operational Settings formu (10226).
   - Havalimanı zorunludur (aktif Geographics 1116); transfer şirketi 0 (havalimanının genel ayarı) ya da aktif
     [common].[Company] Category 5 olmalıdır. Yalnızca değer değiştiğinde denetlenir (400).
   - Aynı havalimanı + transfer şirketi için tek aktif kayıt olur (409).
   - Süreler dakika olarak alınır (0 - 1439; 400); *Time kolonları (datetime, 1899-12-30 SS:DD) dakikadan yazılır.
     Sayılar eksi olamaz (400).
   - [Details] eski ekranın ek ayarlarıdır (JSON); gönderilmezse kayıttaki değer korunur, yeni kayıtta '{}'.
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudParameters]
(
    @ParametersID             int,
    @Type                     smallint = NULL,
    @CompanyID                int,
    @AirportID                int,
    @MeetTimeArrival          datetime = NULL,
    @MeetTimeDeparture        datetime = NULL,
    @DayChangeTimeArrival     datetime = NULL,
    @DayChangeTimeDeparture   datetime = NULL,
    @FlightTimeArrival        datetime = NULL,
    @FlightTimeDeparture      datetime = NULL,
    @MeetMinuteArrival        smallint,
    @MeetMinuteDeparture      smallint,
    @DayChangeMinuteArrival   smallint,
    @DayChangeMinuteDeparture smallint,
    @FlightMinuteArrival      smallint,
    @FlightMinuteDeparture    smallint,
    @HotelMinuteArrival       smallint,
    @HotelMinuteDeparture     smallint,
    @HotelCountArrival        smallint,
    @HotelCountDeparture      smallint,
    @FlightCountArrival       smallint,
    @FlightCountDeparture     smallint,
    @Notes                    nvarchar(320),
    @Details                  varchar(800) = NULL,
    @Category                 tinyint,
    @Level                    tinyint,
    @Status                   tinyint,
    @UserId                   int,
    @UserTerminal             nvarchar(60),
    @Request                  varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @Found      bit = 0;
    DECLARE @RowAirport int;
    DECLARE @RowCompany int;
    DECLARE @RowDetails varchar(800);
    DECLARE @Base       datetime = '18991230';

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @CompanyID                = IIF(ISNULL(@CompanyID, 0) < 0, 0, ISNULL(@CompanyID, 0)),
                   @AirportID                = IIF(ISNULL(@AirportID, 0) < 0, 0, ISNULL(@AirportID, 0)),
                   @MeetMinuteArrival        = ISNULL(@MeetMinuteArrival, 0),
                   @MeetMinuteDeparture      = ISNULL(@MeetMinuteDeparture, 0),
                   @DayChangeMinuteArrival   = ISNULL(@DayChangeMinuteArrival, 0),
                   @DayChangeMinuteDeparture = ISNULL(@DayChangeMinuteDeparture, 0),
                   @FlightMinuteArrival      = ISNULL(@FlightMinuteArrival, 0),
                   @FlightMinuteDeparture    = ISNULL(@FlightMinuteDeparture, 0),
                   @HotelMinuteArrival       = ISNULL(@HotelMinuteArrival, 0),
                   @HotelMinuteDeparture     = ISNULL(@HotelMinuteDeparture, 0),
                   @HotelCountArrival        = ISNULL(@HotelCountArrival, 0),
                   @HotelCountDeparture      = ISNULL(@HotelCountDeparture, 0),
                   @FlightCountArrival       = ISNULL(@FlightCountArrival, 0),
                   @FlightCountDeparture     = ISNULL(@FlightCountDeparture, 0),
                   @Notes                    = ISNULL(@Notes, N''),
                   @Details                  = NULLIF(LTRIM(RTRIM(@Details)), ''),
                   @Category                 = ISNULL(@Category, 1),
                   @Level                    = ISNULL(@Level, 1),
                   @Status                   = ISNULL(@Status, 1);

            IF @AirportID = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The airport is required.';

            IF EXISTS (SELECT 1
                       FROM   (VALUES (@MeetMinuteArrival), (@MeetMinuteDeparture), (@DayChangeMinuteArrival),
                                      (@DayChangeMinuteDeparture), (@FlightMinuteArrival), (@FlightMinuteDeparture),
                                      (@HotelMinuteArrival), (@HotelMinuteDeparture)) AS M ([Value])
                       WHERE  M.[Value] < 0 OR M.[Value] > 1439)
                EXECUTE [system].[RaiseError] 400, 0, N'Durations must be between 0 and 1439 minutes.';

            IF @HotelCountArrival < 0 OR @HotelCountDeparture < 0 OR @FlightCountArrival < 0
               OR @FlightCountDeparture < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Counts cannot be negative.';

            -- Saat kolonları dakikadan yazılır (eski düzen: 1899-12-30 SS:DD).
            SELECT @MeetTimeArrival        = DATEADD(MINUTE, @MeetMinuteArrival, @Base),
                   @MeetTimeDeparture      = DATEADD(MINUTE, @MeetMinuteDeparture, @Base),
                   @DayChangeTimeArrival   = DATEADD(MINUTE, @DayChangeMinuteArrival, @Base),
                   @DayChangeTimeDeparture = DATEADD(MINUTE, @DayChangeMinuteDeparture, @Base),
                   @FlightTimeArrival      = DATEADD(MINUTE, @FlightMinuteArrival, @Base),
                   @FlightTimeDeparture    = DATEADD(MINUTE, @FlightMinuteDeparture, @Base);
        END;

        SET @FormID = [system].[EntityFormID]('Parameters', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowAirport = P.[AirportID],
                   @RowCompany = P.[CompanyID],
                   @RowDetails = P.[Details]
            FROM   [operation].[Parameters] AS P WITH (UPDLOCK, ROWLOCK)
            WHERE  P.[ParametersID] = @ParametersID
            AND    P.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            IF @AirportID <> ISNULL(@RowAirport, -1)
                AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                WHERE G.[GeographicID] = @AirportID AND G.[GeographicType] = 1116 AND G.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected airport is not valid.';

            IF @CompanyID > 0 AND @CompanyID <> ISNULL(@RowCompany, -1)
                AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS C
                                WHERE C.[CompanyID] = @CompanyID AND C.[Category] = 5 AND C.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected transfer company is not valid.';

            IF EXISTS (SELECT 1
                       FROM   [operation].[Parameters] AS P WITH (UPDLOCK, HOLDLOCK)
                       WHERE  P.[Active]    = 1
                       AND    P.[AirportID] = @AirportID
                       AND    P.[CompanyID] = @CompanyID
                       AND    (@Request = 'CREATE' OR P.[ParametersID] <> @ParametersID))
                EXECUTE [system].[RaiseError] 409, 0, N'Settings for this airport and company already exist.';

            SET @Details = COALESCE(@Details, @RowDetails, '{}');
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @ParametersID = NEXT VALUE FOR [operation].[ParametersID];

            INSERT INTO [operation].[Parameters]
                ([ParametersID], [Type], [CompanyID], [AirportID], [MeetTimeArrival], [MeetTimeDeparture],
                 [DayChangeTimeArrival], [DayChangeTimeDeparture], [FlightTimeArrival], [FlightTimeDeparture],
                 [MeetMinuteArrival], [MeetMinuteDeparture], [DayChangeMinuteArrival], [DayChangeMinuteDeparture],
                 [FlightMinuteArrival], [FlightMinuteDeparture], [HotelMinuteArrival], [HotelMinuteDeparture],
                 [HotelCountArrival], [HotelCountDeparture], [FlightCountArrival], [FlightCountDeparture], [Notes],
                 [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@ParametersID, ISNULL(@Type, 0), @CompanyID, @AirportID, @MeetTimeArrival, @MeetTimeDeparture,
                 @DayChangeTimeArrival, @DayChangeTimeDeparture, @FlightTimeArrival, @FlightTimeDeparture,
                 @MeetMinuteArrival, @MeetMinuteDeparture, @DayChangeMinuteArrival, @DayChangeMinuteDeparture,
                 @FlightMinuteArrival, @FlightMinuteDeparture, @HotelMinuteArrival, @HotelMinuteDeparture,
                 @HotelCountArrival, @HotelCountDeparture, @FlightCountArrival, @FlightCountDeparture, @Notes,
                 @Details, @Category, @Level, @Status, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Parameters]
            SET    [CompanyID] = @CompanyID, [AirportID] = @AirportID,
                   [MeetTimeArrival] = @MeetTimeArrival, [MeetTimeDeparture] = @MeetTimeDeparture,
                   [DayChangeTimeArrival] = @DayChangeTimeArrival, [DayChangeTimeDeparture] = @DayChangeTimeDeparture,
                   [FlightTimeArrival] = @FlightTimeArrival, [FlightTimeDeparture] = @FlightTimeDeparture,
                   [MeetMinuteArrival] = @MeetMinuteArrival, [MeetMinuteDeparture] = @MeetMinuteDeparture,
                   [DayChangeMinuteArrival] = @DayChangeMinuteArrival,
                   [DayChangeMinuteDeparture] = @DayChangeMinuteDeparture,
                   [FlightMinuteArrival] = @FlightMinuteArrival, [FlightMinuteDeparture] = @FlightMinuteDeparture,
                   [HotelMinuteArrival] = @HotelMinuteArrival, [HotelMinuteDeparture] = @HotelMinuteDeparture,
                   [HotelCountArrival] = @HotelCountArrival, [HotelCountDeparture] = @HotelCountDeparture,
                   [FlightCountArrival] = @FlightCountArrival, [FlightCountDeparture] = @FlightCountDeparture,
                   [Notes] = @Notes, [Details] = @Details, [Category] = @Category, [Level] = @Level,
                   [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ParametersID] = @ParametersID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Parameters]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [ParametersID] = @ParametersID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @ParametersID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor; 220 / 8115: sayı kolonun aralığını aşıyor.
        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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

/* Kontrol: yetki eşlemesi (beklenen 10226) ve aktif kayıt sayısı. */
SELECT [system].[EntityFormID]('Parameters', 0) AS [FormID],
       (SELECT COUNT(*) FROM [operation].[Parameters] AS P WHERE P.[Active] = 1) AS [Records];
GO
