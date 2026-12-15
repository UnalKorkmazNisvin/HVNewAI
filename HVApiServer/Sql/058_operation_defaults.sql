/* ============================================================================
   HappyVerse - [operation].[Defaults] ve operation formlarının son yetki bağlantıları (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-057 script'leri çalışmış olmalıdır.

   Yordamlar: GetDefaultsList, GetDefaultsItem, CrudDefaults (tablo boş; eski GetDefaults / SaveDefaults
              [tssystem] okuduğu için çalışmaz).
   Ekranlar: modül 10132'ye eklenen formlar: 12293 Operation Defaults, 12294 Sub Region Combinations, 12295 Route
             Sub Region Settings. SubRegions (056) ve RouteSubRegions (057) geçici yetkilerinden (12248, 10224) bu
             formlara taşınır: [system].[EntityFormID] bu dosyada yeniden tanımlanır.
   Sayılar : [operation].[GetEntityTypeCounts] 'Defaults' dalı (Type 0).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve Flights (054),
   Parameters (055), AirportRegions / SubRegions (056), RouteRegions / RouteSubRegions / RouteHotels (057), Defaults
   ve yeni formlar (058) satırları (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons ekran (View) başına (019), Operations ve
   Flights tür (Types) başına, diğer operation tabloları tek satır (Type 0). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. Son tanım: Sql\058. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Aktif operasyon varsayılanları (havalimanı / transfer şirketi bazında, sıralı geliş ve dönüş satırları).
   Süzgeçler: <= 0 ise tümü; @CompanyID < 0 ise tümü (0 = havalimanının genel satırları); @Status < 0 ise tümü.
   Havalimanı adı @Language dilinde. */
CREATE OR ALTER PROCEDURE [operation].[GetDefaultsList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @AirportID int        = 0,
    @CompanyID int        = -1,
    @Status    smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Defaults', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT D.[DefaultID], D.[AirportID], A.[GeographicCode] AS [AirportCode],
           ISNULL(NULLIF(AT.TextUser, N''), AT.TextEN) AS [AirportName], D.[CompanyID], C.[CompanyName],
           D.[ParamID], D.[Order], D.[MinuteArrival], D.[MinuteDeparture],
           CONVERT(varchar(5), D.[TimeArrival], 108) AS [TimeArrival],
           CONVERT(varchar(5), D.[TimeDeparture], 108) AS [TimeDeparture], D.[CodeArrival], D.[CodeDeparture],
           D.[StatusArrival], D.[StatusDeparture], D.[Category], D.[Level], D.[Status]
    FROM   [operation].[Defaults] AS D
           LEFT JOIN [system].[Geographics] AS A
                  ON  A.[GeographicID] = D.[AirportID]
           OUTER APPLY [system].[CaptionTexts](A.[GeographicName], @Language) AS AT
           LEFT JOIN [common].[Company] AS C
                  ON  C.[CompanyID] = D.[CompanyID]
                  AND C.[Active]    = 1
    WHERE  D.[Active] = 1
    AND    (ISNULL(@AirportID, 0) <= 0 OR D.[AirportID] = @AirportID)
    AND    (ISNULL(@CompanyID, -1) < 0 OR D.[CompanyID] = @CompanyID)
    AND    (ISNULL(@Status, -1) < 0 OR D.[Status] = @Status)
    ORDER BY A.[GeographicCode], C.[CompanyName], D.[Order], D.[DefaultID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Saatler 'SS:DD' döner. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetDefaultsItem]
(
    @UserId    int,
    @DefaultID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Defaults', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT D.[DefaultID], D.[AirportID], D.[CompanyID], D.[ParamID], D.[Order],
           CONVERT(varchar(5), D.[TimeArrival], 108) AS [TimeArrival],
           CONVERT(varchar(5), D.[TimeDeparture], 108) AS [TimeDeparture], D.[MinuteArrival], D.[MinuteDeparture],
           D.[CodeArrival], D.[CodeDeparture], D.[StatusArrival], D.[StatusDeparture], D.[Notes], D.[Details],
           D.[Category], D.[Level], D.[Status],
           D.[CreatedBy], D.[CreatedTerminal], D.[CreatedAt], D.[UpdatedBy], D.[UpdatedTerminal], D.[UpdatedAt]
    FROM   [operation].[Defaults] AS D
    WHERE  D.[DefaultID] = @DefaultID
    AND    D.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Operation Defaults formu (12293).
   - Havalimanı zorunludur (aktif Geographics 1116); transfer şirketi 0 (havalimanının genel satırı) ya da aktif
     [common].[Company] Category 5 olmalıdır. Yalnızca değer değiştiğinde denetlenir (400).
   - Süre: TimeArrival / TimeDeparture 'SS:DD' verilirse dakika ondan, boşsa saat dakikadan yazılır (0 - 1439; 400).
     Saat kolonları datetime'dır; tarih kısmı tablonun varsayılanı gibi 2030-01-01'dir.
   - Order ve ParamID eksi olamaz (400). ParamID düz numaradır (eski ekranda bağlantısı tanımlı değil). Eski yordam
     gibi tekillik denetimi yoktur: aynı havalimanı ve şirket için birden çok sıralı satır olabilir.
   - Tablo boştur (aktarılacak eski veri yok). DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudDefaults]
(
    @DefaultID       int,
    @AirportID       int,
    @CompanyID       int,
    @ParamID         int           = NULL,
    @Order           smallint,
    @TimeArrival     varchar(5),
    @TimeDeparture   varchar(5),
    @MinuteArrival   smallint,
    @MinuteDeparture smallint,
    @CodeArrival     nvarchar(5),
    @CodeDeparture   nvarchar(5),
    @StatusArrival   tinyint,
    @StatusDeparture tinyint,
    @Notes           nvarchar(320),
    @Details         varchar(800)  = NULL,
    @Category        tinyint,
    @Level           tinyint,
    @Status          tinyint,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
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
    DECLARE @TimeValue  time(0);
    DECLARE @Base       datetime = '20300101';

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @AirportID       = IIF(ISNULL(@AirportID, 0) < 0, 0, ISNULL(@AirportID, 0)),
                   @CompanyID       = IIF(ISNULL(@CompanyID, 0) < 0, 0, ISNULL(@CompanyID, 0)),
                   @ParamID         = ISNULL(@ParamID, 0),
                   @Order           = ISNULL(@Order, 0),
                   @TimeArrival     = LTRIM(RTRIM(ISNULL(@TimeArrival, ''))),
                   @TimeDeparture   = LTRIM(RTRIM(ISNULL(@TimeDeparture, ''))),
                   @MinuteArrival   = ISNULL(@MinuteArrival, 0),
                   @MinuteDeparture = ISNULL(@MinuteDeparture, 0),
                   @CodeArrival     = ISNULL(NULLIF(LTRIM(RTRIM(@CodeArrival)), N''), N'A'),
                   @CodeDeparture   = ISNULL(NULLIF(LTRIM(RTRIM(@CodeDeparture)), N''), N'D'),
                   @StatusArrival   = ISNULL(@StatusArrival, 0),
                   @StatusDeparture = ISNULL(@StatusDeparture, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = NULLIF(LTRIM(RTRIM(@Details)), ''),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @AirportID = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The airport is required.';

            IF @Order < 0 OR @ParamID < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Order and parameter cannot be negative.';

            IF @TimeArrival <> ''
            BEGIN
                SET @TimeValue = IIF(@TimeArrival LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @TimeArrival), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The arrival time must be in HH:MM format.';
                SET @MinuteArrival = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @MinuteArrival < 0 OR @MinuteArrival > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The arrival time minutes must be between 0 and 1439.';
                SET @TimeArrival = CONVERT(varchar(5), DATEADD(MINUTE, @MinuteArrival, CAST('00:00' AS time(0))), 108);
            END;
            IF @TimeDeparture <> ''
            BEGIN
                SET @TimeValue = IIF(@TimeDeparture LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @TimeDeparture), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The departure time must be in HH:MM format.';
                SET @MinuteDeparture = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @MinuteDeparture < 0 OR @MinuteDeparture > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The departure time minutes must be between 0 and 1439.';
                SET @TimeDeparture = CONVERT(varchar(5), DATEADD(MINUTE, @MinuteDeparture, CAST('00:00' AS time(0))), 108);
            END;
        END;

        SET @FormID = [system].[EntityFormID]('Defaults', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowAirport = D.[AirportID],
                   @RowCompany = D.[CompanyID],
                   @RowDetails = D.[Details]
            FROM   [operation].[Defaults] AS D WITH (UPDLOCK, ROWLOCK)
            WHERE  D.[DefaultID] = @DefaultID
            AND    D.[Active] = 1;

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

            SET @Details = COALESCE(@Details, @RowDetails, '{}');
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @DefaultID = NEXT VALUE FOR [operation].[DefaultID];

            INSERT INTO [operation].[Defaults]
                ([DefaultID], [AirportID], [CompanyID], [ParamID], [Order], [TimeArrival], [TimeDeparture],
                 [MinuteArrival], [MinuteDeparture], [CodeArrival], [CodeDeparture], [StatusArrival],
                 [StatusDeparture], [Notes], [Details], [Category], [Level], [Status], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@DefaultID, @AirportID, @CompanyID, @ParamID, @Order, DATEADD(MINUTE, @MinuteArrival, @Base),
                 DATEADD(MINUTE, @MinuteDeparture, @Base), @MinuteArrival, @MinuteDeparture, @CodeArrival,
                 @CodeDeparture, @StatusArrival, @StatusDeparture, @Notes, @Details, @Category, @Level, @Status, 1,
                 @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Defaults]
            SET    [AirportID] = @AirportID, [CompanyID] = @CompanyID, [ParamID] = @ParamID, [Order] = @Order,
                   [TimeArrival] = DATEADD(MINUTE, @MinuteArrival, @Base),
                   [TimeDeparture] = DATEADD(MINUTE, @MinuteDeparture, @Base),
                   [MinuteArrival] = @MinuteArrival, [MinuteDeparture] = @MinuteDeparture,
                   [CodeArrival] = @CodeArrival, [CodeDeparture] = @CodeDeparture,
                   [StatusArrival] = @StatusArrival, [StatusDeparture] = @StatusDeparture, [Notes] = @Notes,
                   [Details] = @Details, [Category] = @Category, [Level] = @Level, [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [DefaultID] = @DefaultID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Defaults]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [DefaultID] = @DefaultID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @DefaultID AS ItemID, 1 AS RequestResult;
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

/* Kontrol: yetki eşlemeleri (beklenen 12293, 12294, 12295) ve Defaults aktif kayıt sayısı. */
SELECT [system].[EntityFormID]('Defaults', 0) AS [DefaultsFormID],
       [system].[EntityFormID]('SubRegions', 0) AS [SubRegionsFormID],
       [system].[EntityFormID]('RouteSubRegions', 0) AS [RouteSubRegionsFormID],
       (SELECT COUNT(*) FROM [operation].[Defaults] AS D WHERE D.[Active] = 1) AS [Defaults];
GO
