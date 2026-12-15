/* ============================================================================
   HappyVerse - Bölge Kombinasyonları ekranı: şehir > bölge > alt bölge kombinasyonları (06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-061 script'leri çalışmış olmalıdır.

   Ekran   : 12248 Bölge Kombinasyonları eski ekranın düzeninde üç tablodur (kullanıcı kararı 06.12.2026): şehirler,
             seçili şehrin bölge kombinasyonları (Regions), seçili kombinasyonun alt bölge kombinasyonları
             (SubRegions; çıkış ve varış bölgesi aynı). SubRegions yetkisi 12294'ten 12248'e taşınır
             ([system].[EntityFormID] bu dosyada yeniden tanımlanır).
   Yordamlar: GetRegionsList (@View = 1 şehir listesi, @RegionToID, sıra), CrudRegions, GetSubRegionsList
             (@RegionToID, sıra), CrudSubRegions. Crud'larda UPDATE yalnızca gönderilen alanları değiştirir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052), Regions (053) ve Flights (054),
   Parameters (055), AirportRegions / SubRegions (056), RouteRegions / RouteSubRegions / RouteHotels (057), Defaults
   ve yeni formlar (058), Havaalanı Bölge Ayarları türleri (059), Rota Ayarları türleri (060), Bölge Kombinasyonları
   (062) satırları (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons ekran (View) başına (019), Operations ve
   Flights tür (Types) başına, diğer operation tabloları tek satır (Type 0). Yetki istenmez (kart yetkisiz
   kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation
   tablolarını buraya devreder. Son tanım: Sql\062. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Aktif bölge kombinasyonları (bölgeden bölgeye transfer süresi, mesafe, sıra ve çarpan).
   Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. @CityID: şehir (Geographics 1113); @RegionID: çıkış bölgesi
   (Geographics 1114); @RegionToID: varış bölgesi. Şehir ve bölge adları @Language dilinde (yoksa İngilizce) gelir.
   @View = 1: kayıtlar yerine Bölge Kombinasyonları ekranının şehir listesi döner (Sql\062): operasyonel şehirler
   (Geographics 1113, Level 1) ve kombinasyonu olanlar. Kolonlar: OwnerID, OwnerName, OwnerCode (şehrin
   havalimanı kodu), UpperID / UpperName (ülke), CityID, RecordCount. */
CREATE OR ALTER PROCEDURE [operation].[GetRegionsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @CityID     int        = 0,
    @RegionID   int        = 0,
    @Status     smallint   = -1,
    @RegionToID int        = 0,
    @View       tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Regions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT G.[GeographicID] AS [OwnerID], ISNULL(NULLIF(GT.TextUser, N''), GT.TextEN) AS [OwnerName],
               A.[GeographicCode] AS [OwnerCode], G.[UpperID],
               ISNULL(NULLIF(UT.TextUser, N''), UT.TextEN) AS [UpperName], G.[GeographicID] AS [CityID],
               ISNULL(N.[RecordCount], 0) AS [RecordCount]
        FROM   [system].[Geographics] AS G
               LEFT JOIN (SELECT R.[CityID], COUNT(*) AS [RecordCount]
                          FROM   [operation].[Regions] AS R
                          WHERE  R.[Active] = 1
                          GROUP BY R.[CityID]) AS N
                      ON  N.[CityID] = G.[GeographicID]
               OUTER APPLY (SELECT TOP (1) P.[GeographicCode]
                            FROM   [system].[Geographics] AS P
                            WHERE  P.[GeographicType] = 1116
                            AND    P.[UpperID]        = G.[GeographicID]
                            AND    P.[Active]         = 1
                            ORDER BY P.[Level] DESC, P.[GeographicID]) AS A
               LEFT JOIN [system].[Geographics] AS U
                      ON  U.[GeographicID] = G.[UpperID]
               OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GT
               OUTER APPLY [system].[CaptionTexts](U.[GeographicName], @Language) AS UT
        WHERE  G.[Active] = 1
        AND    G.[GeographicType] = 1113
        AND    (G.[Level] = 1 OR N.[CityID] IS NOT NULL)
        ORDER BY [OwnerName], G.[GeographicID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT R.[RegionsID], R.[CityID], R.[RegionID], R.[RegionToID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CityName],
           ISNULL(NULLIF(FT.TextUser, N''), FT.TextEN) AS [RegionName],
           ISNULL(NULLIF(TT.TextUser, N''), TT.TextEN) AS [RegionToName],
           R.[Order], R.[ReturnOrder], R.[Kilometer], R.[ReturnKilometer], R.[Time], R.[ReturnTime], R.[Minutes],
           R.[ReturnMinutes], R.[Multiply], R.[Amount], R.[Codes], R.[Option], R.[Category], R.[Level], R.[Status]
    FROM   [operation].[Regions] AS R
           LEFT JOIN [system].[Geographics] AS C
                  ON  C.[GeographicID] = R.[CityID]
           OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
           LEFT JOIN [system].[Geographics] AS F
                  ON  F.[GeographicID] = R.[RegionID]
           OUTER APPLY [system].[CaptionTexts](F.[GeographicName], @Language) AS FT
           LEFT JOIN [system].[Geographics] AS T
                  ON  T.[GeographicID] = R.[RegionToID]
           OUTER APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS TT
    WHERE  R.[Active] = 1
    AND    (ISNULL(@CityID, 0) <= 0 OR R.[CityID] = @CityID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR R.[RegionID] = @RegionID)
    AND    (ISNULL(@RegionToID, 0) <= 0 OR R.[RegionToID] = @RegionToID)
    AND    (ISNULL(@Status, -1) < 0 OR R.[Status] = @Status)
    ORDER BY CT.TextEN, FT.TextEN, R.[Order], TT.TextEN, R.[RegionsID]
    OPTION (RECOMPILE);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Region Combinations formu (12248; Create 10443, Update 10442,
   Delete 10441).
   - Kombinasyon şehir + çıkış bölgesi + varış bölgesidir: aktif kayıtlar arasında tekildir (409) ve güncellemede
     değiştirilemez (422; başka bir kombinasyon için yeni kayıt açılır).
   - Şehir aktif bir Geographics 1113, bölgeler aktif Geographics 1114 kaydı olmalıdır (400; yalnızca yeni kayıtta
     denetlenir).
   - Süre: Time 'SS:DD' biçimindedir (00:00 - 23:59; 400) ve Minutes ondan hesaplanır. Time boşsa Minutes'tan
     yazılır (0 - 1439). Dönüş için aynı kural ReturnTime / ReturnMinutes'a uygulanır (eski yordam dönüş dakikasını
     gidiş süresinden yazıyordu).
   - Kilometer, sıra, Multiply ve Amount eksi olamaz (400).
   - Yeni kombinasyon eklendiğinde (eski CrudRegions'daki gibi) şehirdeki diğer bölgelerle eksik kalan
     kombinasyonlar (iki yönde ve bölgenin kendisiyle) sıfır süre / mesafe ile ve yeni kaydın Option değeriyle
     eklenir; yeni bölge böylece şehrin tablosunda bütün satır ve sütunlarıyla yer alır. Eklenen satır sayısı
     sonuçta döner (Generated).
   - [Type] yeni kayıtta 101'dir (aktarılan verinin tamamı), sonra değişmez.
   - Yeni kayıtta gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır; UPDATE yalnızca gönderilen
     alanları değiştirir (NULL gelen alan kayıttaki değerini korur; Sql\062).
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1, Generated. */
CREATE OR ALTER PROCEDURE [operation].[CrudRegions]
(
    @RegionsID       int,
    @Type            smallint      = NULL,
    @CityID          int           = NULL,
    @RegionID        int           = NULL,
    @RegionToID      int           = NULL,
    @Order           smallint      = NULL,
    @ReturnOrder     smallint      = NULL,
    @Kilometer       smallint      = NULL,
    @ReturnKilometer smallint      = NULL,
    @Time            varchar(5)    = NULL,
    @ReturnTime      varchar(5)    = NULL,
    @Minutes         smallint      = NULL,
    @ReturnMinutes   smallint      = NULL,
    @Multiply        numeric(6, 2) = NULL,
    @Amount          numeric(6, 2) = NULL,
    @Codes           varchar(14)   = NULL,
    @Option          int           = NULL,
    @Notes           nvarchar(180) = NULL,
    @Details         varchar(400)  = NULL,
    @Category        tinyint       = NULL,
    @Level           tinyint       = NULL,
    @Status          tinyint       = NULL,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowCity    int;
    DECLARE @RowFrom    int;
    DECLARE @RowTo      int;
    DECLARE @Generated  int = 0;
    DECLARE @TimeValue  time(0);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur: tablo ekranı yalnızca
        -- düzenlediği alanı gönderir; Notes, Details, Codes vb. korunur (Sql\062).
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found = 1,
                   @Type = ISNULL(@Type, X.[Type]),
                   @CityID = ISNULL(@CityID, X.[CityID]),
                   @RegionID = ISNULL(@RegionID, X.[RegionID]),
                   @RegionToID = ISNULL(@RegionToID, X.[RegionToID]),
                   @Order = ISNULL(@Order, X.[Order]),
                   @ReturnOrder = ISNULL(@ReturnOrder, X.[ReturnOrder]),
                   @Kilometer = ISNULL(@Kilometer, X.[Kilometer]),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, X.[ReturnKilometer]),
                   @Time = ISNULL(@Time, X.[Time]),
                   @ReturnTime = ISNULL(@ReturnTime, X.[ReturnTime]),
                   @Minutes = ISNULL(@Minutes, X.[Minutes]),
                   @ReturnMinutes = ISNULL(@ReturnMinutes, X.[ReturnMinutes]),
                   @Multiply = ISNULL(@Multiply, X.[Multiply]),
                   @Amount = ISNULL(@Amount, X.[Amount]),
                   @Codes = ISNULL(@Codes, X.[Codes]),
                   @Option = ISNULL(@Option, X.[Option]),
                   @Notes = ISNULL(@Notes, X.[Notes]),
                   @Details = ISNULL(@Details, X.[Details]),
                   @Category = ISNULL(@Category, X.[Category]),
                   @Level = ISNULL(@Level, X.[Level]),
                   @Status = ISNULL(@Status, X.[Status])
            FROM   [operation].[Regions] AS X
            WHERE  X.[RegionsID] = @RegionsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır.
            SELECT @CityID          = ISNULL(@CityID, 0),
                   @RegionID        = ISNULL(@RegionID, 0),
                   @RegionToID      = ISNULL(@RegionToID, 0),
                   @Order           = ISNULL(@Order, 0),
                   @ReturnOrder     = ISNULL(@ReturnOrder, 0),
                   @Kilometer       = ISNULL(@Kilometer, 0),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, 0),
                   @Time            = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @ReturnTime      = LTRIM(RTRIM(ISNULL(@ReturnTime, ''))),
                   @Minutes         = ISNULL(@Minutes, 0),
                   @ReturnMinutes   = ISNULL(@ReturnMinutes, 0),
                   @Multiply        = ISNULL(@Multiply, 0),
                   @Amount          = ISNULL(@Amount, 0),
                   @Codes           = LTRIM(RTRIM(ISNULL(@Codes, ''))),
                   @Option          = ISNULL(@Option, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @CityID <= 0 OR @RegionID <= 0 OR @RegionToID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The city and both regions are required.';

            IF @Kilometer < 0 OR @ReturnKilometer < 0 OR @Order < 0 OR @ReturnOrder < 0 OR @Multiply < 0
               OR @Amount < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Distances, orders and amounts cannot be negative.';

            -- Gidiş süresi: Time verilmişse dakika ondan, verilmemişse Time dakikadan yazılır.
            IF @Time <> ''
            BEGIN
                SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
                SET @Minutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @Minutes < 0 OR @Minutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The minutes must be between 0 and 1439.';
                SET @Time = CONVERT(varchar(5), DATEADD(MINUTE, @Minutes, CAST('00:00' AS time(0))), 108);
            END;

            -- Dönüş süresi: aynı kural.
            IF @ReturnTime <> ''
            BEGIN
                SET @TimeValue = IIF(@ReturnTime LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @ReturnTime), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time must be in HH:MM format.';
                SET @ReturnMinutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @ReturnMinutes < 0 OR @ReturnMinutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The return minutes must be between 0 and 1439.';
                SET @ReturnTime = CONVERT(varchar(5), DATEADD(MINUTE, @ReturnMinutes, CAST('00:00' AS time(0))), 108);
            END;
        END;

        -- Yetki: tek ekran (Region Combinations, 12248).
        SET @FormID = [system].[EntityFormID]('Regions', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found   = 1,
                   @RowCity = R.[CityID],
                   @RowFrom = R.[RegionID],
                   @RowTo   = R.[RegionToID]
            FROM   [operation].[Regions] AS R WITH (UPDLOCK, ROWLOCK)
            WHERE  R.[RegionsID] = @RegionsID
            AND    R.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@CityID <> @RowCity OR @RegionID <> @RowFrom OR @RegionToID <> @RowTo)
                EXECUTE [system].[RaiseError] 422, 0, N'The city and regions of a combination cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                           WHERE G.[GeographicID] = @CityID AND G.[GeographicType] = 1113 AND G.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected city is not valid.';

            IF (SELECT COUNT(DISTINCT G.[GeographicID])
                FROM   [system].[Geographics] AS G
                WHERE  G.[GeographicID] IN (@RegionID, @RegionToID)
                AND    G.[GeographicType] = 1114
                AND    G.[Active] = 1) < IIF(@RegionID = @RegionToID, 1, 2)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected region is not valid.';

            -- Kombinasyon tekildir. HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı satırı ekleyemez.
            IF EXISTS (SELECT 1
                       FROM   [operation].[Regions] AS R WITH (UPDLOCK, HOLDLOCK)
                       WHERE  R.[Active]     = 1
                       AND    R.[CityID]     = @CityID
                       AND    R.[RegionID]   = @RegionID
                       AND    R.[RegionToID] = @RegionToID)
                EXECUTE [system].[RaiseError] 409, 0, N'This combination already exists.';

            SET @RegionsID = NEXT VALUE FOR [operation].[RegionsID];

            INSERT INTO [operation].[Regions]
                ([RegionsID], [Type], [CityID], [RegionID], [RegionToID], [Order], [ReturnOrder], [Kilometer],
                 [ReturnKilometer], [Time], [ReturnTime], [Minutes], [ReturnMinutes], [Multiply], [Amount], [Codes],
                 [Option], [Notes], [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@RegionsID, 101, @CityID, @RegionID, @RegionToID, @Order, @ReturnOrder, @Kilometer,
                 @ReturnKilometer, @Time, @ReturnTime, @Minutes, @ReturnMinutes, @Multiply, @Amount, @Codes,
                 @Option, @Notes, @Details, @Category, @Level, @Status, 1, @UserId, @UserTerminal);

            -- Şehrin bölgeleri (mevcut kombinasyonlardaki çıkış ve varış bölgeleri + yeni ikisi) arasında eksik kalan
            -- kombinasyonlar sıfır süre / mesafeyle eklenir (set-based; sequence kolon varsayılanından gelir).
            WITH [CityRegions] AS
            (
                SELECT R.[RegionID] AS [GeoID] FROM [operation].[Regions] AS R
                WHERE  R.[CityID] = @CityID AND R.[Active] = 1
                UNION
                SELECT R.[RegionToID] FROM [operation].[Regions] AS R
                WHERE  R.[CityID] = @CityID AND R.[Active] = 1
            )
            INSERT INTO [operation].[Regions]
                ([Type], [CityID], [RegionID], [RegionToID], [Order], [ReturnOrder], [Kilometer], [ReturnKilometer],
                 [Time], [ReturnTime], [Minutes], [ReturnMinutes], [Multiply], [Amount], [Codes], [Option], [Notes],
                 [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
            SELECT 101, @CityID, A.[GeoID], B.[GeoID], 0, 0, 0, 0, '00:00', '00:00', 0, 0, 0, 0, '', @Option, N'',
                   '{}', 1, 1, 1, 1, @UserId, @UserTerminal
            FROM   [CityRegions] AS A
                   CROSS JOIN [CityRegions] AS B
            WHERE  (A.[GeoID] IN (@RegionID, @RegionToID) OR B.[GeoID] IN (@RegionID, @RegionToID))
            AND    NOT EXISTS (SELECT 1
                               FROM   [operation].[Regions] AS R WITH (UPDLOCK, HOLDLOCK)
                               WHERE  R.[Active]     = 1
                               AND    R.[CityID]     = @CityID
                               AND    R.[RegionID]   = A.[GeoID]
                               AND    R.[RegionToID] = B.[GeoID]);

            SET @Generated = @@ROWCOUNT;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Regions]
            SET    [Order]           = @Order,
                   [ReturnOrder]     = @ReturnOrder,
                   [Kilometer]       = @Kilometer,
                   [ReturnKilometer] = @ReturnKilometer,
                   [Time]            = @Time,
                   [ReturnTime]      = @ReturnTime,
                   [Minutes]         = @Minutes,
                   [ReturnMinutes]   = @ReturnMinutes,
                   [Multiply]        = @Multiply,
                   [Amount]          = @Amount,
                   [Codes]           = @Codes,
                   [Option]          = @Option,
                   [Notes]           = @Notes,
                   [Details]         = @Details,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [RegionsID] = @RegionsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Regions]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [RegionsID] = @RegionsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @RegionsID AS ItemID, 1 AS RequestResult, @Generated AS Generated;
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

/* Aktif alt bölge kombinasyonları (alt bölgeden alt bölgeye süre, mesafe, sıra ve çarpan).
   Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. @CityID: şehir (Geographics 1113); @RegionID: çıkış alt
   bölgesinin bölgesi (1114); @SubRegionFrom: çıkış alt bölgesi (1115). Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [operation].[GetSubRegionsList]
(
    @UserId        int,
    @Language      varchar(3) = 'EN',
    @CityID        int        = 0,
    @RegionID      int        = 0,
    @SubRegionFrom int        = 0,
    @Status        smallint   = -1,
    @RegionToID    int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('SubRegions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT S.[SubRegionsID], S.[CityID], S.[RegionID], S.[SubRegionFrom], S.[SubRegionTo], S.[RegionToID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CityName],
           ISNULL(NULLIF(RT.TextUser, N''), RT.TextEN) AS [RegionName],
           ISNULL(NULLIF(FT.TextUser, N''), FT.TextEN) AS [SubRegionFromName],
           ISNULL(NULLIF(TT.TextUser, N''), TT.TextEN) AS [SubRegionToName],
           ISNULL(NULLIF(QT.TextUser, N''), QT.TextEN) AS [RegionToName],
           S.[Order], S.[ReturnOrder], S.[Kilometer], S.[ReturnKilometer], S.[Time], S.[ReturnTime], S.[Minutes],
           S.[ReturnMinutes], S.[Multiply], S.[Amount], S.[Codes], S.[Option], S.[Category], S.[Level], S.[Status]
    FROM   [operation].[SubRegions] AS S
           LEFT JOIN [system].[Geographics] AS C
                  ON  C.[GeographicID] = S.[CityID]
           OUTER APPLY [system].[CaptionTexts](C.[GeographicName], @Language) AS CT
           LEFT JOIN [system].[Geographics] AS R
                  ON  R.[GeographicID] = S.[RegionID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
           LEFT JOIN [system].[Geographics] AS F
                  ON  F.[GeographicID] = S.[SubRegionFrom]
           OUTER APPLY [system].[CaptionTexts](F.[GeographicName], @Language) AS FT
           LEFT JOIN [system].[Geographics] AS T
                  ON  T.[GeographicID] = S.[SubRegionTo]
           OUTER APPLY [system].[CaptionTexts](T.[GeographicName], @Language) AS TT
           LEFT JOIN [system].[Geographics] AS Q
                  ON  Q.[GeographicID] = S.[RegionToID]
           OUTER APPLY [system].[CaptionTexts](Q.[GeographicName], @Language) AS QT
    WHERE  S.[Active] = 1
    AND    (ISNULL(@CityID, 0) <= 0 OR S.[CityID] = @CityID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR S.[RegionID] = @RegionID)
    AND    (ISNULL(@SubRegionFrom, 0) <= 0 OR S.[SubRegionFrom] = @SubRegionFrom)
    AND    (ISNULL(@RegionToID, 0) <= 0 OR S.[RegionToID] = @RegionToID)
    AND    (ISNULL(@Status, -1) < 0 OR S.[Status] = @Status)
    ORDER BY CT.TextEN, RT.TextEN, QT.TextEN, FT.TextEN, S.[Order], TT.TextEN, S.[SubRegionsID]
    OPTION (RECOMPILE);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: [system].[EntityFormID]('SubRegions', 0): Bölge Kombinasyonları (12248;
   alt tablo, Sql\062). UPDATE yalnızca gönderilen alanları değiştirir (NULL gelen alan kayıttaki değerini korur).
   - Kombinasyon çıkış alt bölgesi + varış alt bölgesidir (Geographics 1115): aktif kayıtlar arasında tekildir (409)
     ve güncellemede değiştirilemez (422).
   - RegionID / RegionToID alt bölgelerin üst kaydından (1114), CityID çıkış bölgesinin üst kaydından (1113) yazılır;
     gönderilen değer farklıysa 400 (aktarılan 1.511 kaydın hepsi bu düzende).
   - Süre: Time 'SS:DD' -> Minutes, Time boşsa Minutes -> Time; dönüş için aynısı (eski yordam dönüş dakikasını
     gidiş süresinden yazıyordu).
   - Kilometer, sıra, Multiply ve Amount eksi olamaz (400).
   - Yeni kombinasyonda (eski CrudSubRegions'daki gibi) şehrin kayıtlı alt bölgeleri ile yeni iki alt bölge arasında
     eksik kalan kombinasyonlar (iki yönde) sıfır süre / mesafe ile ve yeni kaydın Option değeriyle eklenir; sayısı
     sonuçta döner (Generated). Eski yordam bu satırları 999 / '23:59' ile yazıyordu; Regions (053) ile aynı olsun
     diye sıfır yazılır.
   - [Type] yeni kayıtta 101'dir. DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1, Generated. */
CREATE OR ALTER PROCEDURE [operation].[CrudSubRegions]
(
    @SubRegionsID    int,
    @Type            smallint      = NULL,
    @CityID          int           = NULL,
    @RegionID        int           = NULL,
    @SubRegionFrom   int           = NULL,
    @SubRegionTo     int           = NULL,
    @RegionToID      int           = NULL,
    @Order           smallint      = NULL,
    @ReturnOrder     smallint      = NULL,
    @Kilometer       smallint      = NULL,
    @ReturnKilometer smallint      = NULL,
    @Time            varchar(5)    = NULL,
    @ReturnTime      varchar(5)    = NULL,
    @Minutes         smallint      = NULL,
    @ReturnMinutes   smallint      = NULL,
    @Multiply        numeric(6, 2) = NULL,
    @Amount          numeric(6, 2) = NULL,
    @Codes           varchar(14)   = NULL,
    @Option          smallint      = NULL,
    @Notes           nvarchar(180) = NULL,
    @Details         varchar(400)  = NULL,
    @Category        tinyint       = NULL,
    @Level           tinyint       = NULL,
    @Status          tinyint       = NULL,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowFrom    int;
    DECLARE @RowTo      int;
    DECLARE @GeoRegion  int;
    DECLARE @GeoRegTo   int;
    DECLARE @GeoCity    int;
    DECLARE @Generated  int = 0;
    DECLARE @TimeValue  time(0);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur: tablo ekranı yalnızca
        -- düzenlediği alanı gönderir; Notes, Details, Codes vb. korunur (Sql\062).
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found = 1,
                   @Type = ISNULL(@Type, X.[Type]),
                   @CityID = ISNULL(@CityID, X.[CityID]),
                   @RegionID = ISNULL(@RegionID, X.[RegionID]),
                   @SubRegionFrom = ISNULL(@SubRegionFrom, X.[SubRegionFrom]),
                   @SubRegionTo = ISNULL(@SubRegionTo, X.[SubRegionTo]),
                   @RegionToID = ISNULL(@RegionToID, X.[RegionToID]),
                   @Order = ISNULL(@Order, X.[Order]),
                   @ReturnOrder = ISNULL(@ReturnOrder, X.[ReturnOrder]),
                   @Kilometer = ISNULL(@Kilometer, X.[Kilometer]),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, X.[ReturnKilometer]),
                   @Time = ISNULL(@Time, X.[Time]),
                   @ReturnTime = ISNULL(@ReturnTime, X.[ReturnTime]),
                   @Minutes = ISNULL(@Minutes, X.[Minutes]),
                   @ReturnMinutes = ISNULL(@ReturnMinutes, X.[ReturnMinutes]),
                   @Multiply = ISNULL(@Multiply, X.[Multiply]),
                   @Amount = ISNULL(@Amount, X.[Amount]),
                   @Codes = ISNULL(@Codes, X.[Codes]),
                   @Option = ISNULL(@Option, X.[Option]),
                   @Notes = ISNULL(@Notes, X.[Notes]),
                   @Details = ISNULL(@Details, X.[Details]),
                   @Category = ISNULL(@Category, X.[Category]),
                   @Level = ISNULL(@Level, X.[Level]),
                   @Status = ISNULL(@Status, X.[Status])
            FROM   [operation].[SubRegions] AS X
            WHERE  X.[SubRegionsID] = @SubRegionsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @CityID          = ISNULL(@CityID, 0),
                   @RegionID        = ISNULL(@RegionID, 0),
                   @RegionToID      = ISNULL(@RegionToID, 0),
                   @SubRegionFrom   = ISNULL(@SubRegionFrom, 0),
                   @SubRegionTo     = ISNULL(@SubRegionTo, 0),
                   @Order           = ISNULL(@Order, 0),
                   @ReturnOrder     = ISNULL(@ReturnOrder, 0),
                   @Kilometer       = ISNULL(@Kilometer, 0),
                   @ReturnKilometer = ISNULL(@ReturnKilometer, 0),
                   @Time            = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @ReturnTime      = LTRIM(RTRIM(ISNULL(@ReturnTime, ''))),
                   @Minutes         = ISNULL(@Minutes, 0),
                   @ReturnMinutes   = ISNULL(@ReturnMinutes, 0),
                   @Multiply        = ISNULL(@Multiply, 0),
                   @Amount          = ISNULL(@Amount, 0),
                   @Codes           = LTRIM(RTRIM(ISNULL(@Codes, ''))),
                   @Option          = ISNULL(@Option, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Details         = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category        = ISNULL(@Category, 1),
                   @Level           = ISNULL(@Level, 1),
                   @Status          = ISNULL(@Status, 1);

            IF @SubRegionFrom <= 0 OR @SubRegionTo <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'Both sub-regions are required.';

            IF @Kilometer < 0 OR @ReturnKilometer < 0 OR @Order < 0 OR @ReturnOrder < 0 OR @Multiply < 0
               OR @Amount < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Distances, orders and amounts cannot be negative.';

            IF @Time <> ''
            BEGIN
                SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
                SET @Minutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @Minutes < 0 OR @Minutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The time minutes must be between 0 and 1439.';
                SET @Time = CONVERT(varchar(5), DATEADD(MINUTE, @Minutes, CAST('00:00' AS time(0))), 108);
            END;
            IF @ReturnTime <> ''
            BEGIN
                SET @TimeValue = IIF(@ReturnTime LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @ReturnTime), NULL);
                IF @TimeValue IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time must be in HH:MM format.';
                SET @ReturnMinutes = DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @TimeValue);
            END
            ELSE
            BEGIN
                IF @ReturnMinutes < 0 OR @ReturnMinutes > 1439
                    EXECUTE [system].[RaiseError] 400, 0, N'The return time minutes must be between 0 and 1439.';
                SET @ReturnTime = CONVERT(varchar(5), DATEADD(MINUTE, @ReturnMinutes, CAST('00:00' AS time(0))), 108);
            END;
        END;

        SET @FormID = [system].[EntityFormID]('SubRegions', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found   = 1,
                   @RowFrom = S.[SubRegionFrom],
                   @RowTo   = S.[SubRegionTo]
            FROM   [operation].[SubRegions] AS S WITH (UPDLOCK, ROWLOCK)
            WHERE  S.[SubRegionsID] = @SubRegionsID
            AND    S.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@SubRegionFrom <> @RowFrom OR @SubRegionTo <> @RowTo)
                EXECUTE [system].[RaiseError] 422, 0, N'The sub-regions of a combination cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            -- Alt bölgeler aktif 1115 kaydı olmalı; bölge ve şehir üst kayıtlardan gelir.
            SELECT @GeoRegion = F.[UpperID], @GeoCity = R.[UpperID]
            FROM   [system].[Geographics] AS F
                   INNER JOIN [system].[Geographics] AS R
                           ON  R.[GeographicID]   = F.[UpperID]
                           AND R.[GeographicType] = 1114
            WHERE  F.[GeographicID] = @SubRegionFrom AND F.[GeographicType] = 1115 AND F.[Active] = 1;

            SELECT @GeoRegTo = T.[UpperID]
            FROM   [system].[Geographics] AS T
            WHERE  T.[GeographicID] = @SubRegionTo AND T.[GeographicType] = 1115 AND T.[Active] = 1;

            IF @GeoRegion IS NULL OR @GeoRegTo IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The selected sub-region is not valid.';

            IF (@CityID > 0 AND @CityID <> @GeoCity) OR (@RegionID > 0 AND @RegionID <> @GeoRegion)
               OR (@RegionToID > 0 AND @RegionToID <> @GeoRegTo)
                EXECUTE [system].[RaiseError] 400, 0, N'The city and regions must match the selected sub-regions.';

            SELECT @CityID = @GeoCity, @RegionID = @GeoRegion, @RegionToID = @GeoRegTo;

            IF EXISTS (SELECT 1
                       FROM   [operation].[SubRegions] AS S WITH (UPDLOCK, HOLDLOCK)
                       WHERE  S.[Active]        = 1
                       AND    S.[SubRegionFrom] = @SubRegionFrom
                       AND    S.[SubRegionTo]   = @SubRegionTo)
                EXECUTE [system].[RaiseError] 409, 0, N'This combination already exists.';

            SET @SubRegionsID = NEXT VALUE FOR [operation].[SubRegionsID];

            INSERT INTO [operation].[SubRegions]
                ([SubRegionsID], [Type], [CityID], [RegionID], [SubRegionFrom], [SubRegionTo], [RegionToID],
                 [Order], [ReturnOrder], [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes],
                 [ReturnMinutes], [Multiply], [Amount], [Codes], [Option], [Notes], [Details], [Category], [Level],
                 [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@SubRegionsID, 101, @CityID, @RegionID, @SubRegionFrom, @SubRegionTo, @RegionToID,
                 @Order, @ReturnOrder, @Kilometer, @ReturnKilometer, @Time, @ReturnTime, @Minutes,
                 @ReturnMinutes, @Multiply, @Amount, @Codes, @Option, @Notes, @Details, @Category, @Level,
                 @Status, 1, @UserId, @UserTerminal);

            -- Şehrin kayıtlı alt bölgeleri (bölgeleriyle) arasında yeni iki alt bölgeyi içeren eksik kombinasyonlar.
            WITH [CitySubs] AS
            (
                SELECT S.[SubRegionFrom] AS [SubID], S.[RegionID] AS [RegID]
                FROM   [operation].[SubRegions] AS S
                WHERE  S.[CityID] = @CityID AND S.[Active] = 1
                UNION
                SELECT S.[SubRegionTo], S.[RegionToID]
                FROM   [operation].[SubRegions] AS S
                WHERE  S.[CityID] = @CityID AND S.[Active] = 1
            )
            INSERT INTO [operation].[SubRegions]
                ([Type], [CityID], [RegionID], [SubRegionFrom], [SubRegionTo], [RegionToID], [Order], [ReturnOrder],
                 [Kilometer], [ReturnKilometer], [Time], [ReturnTime], [Minutes], [ReturnMinutes], [Multiply],
                 [Amount], [Codes], [Option], [Notes], [Details], [Category], [Level], [Status], [Active],
                 [CreatedBy], [CreatedTerminal])
            SELECT 101, @CityID, A.[RegID], A.[SubID], B.[SubID], B.[RegID], 0, 0, 0, 0, '00:00', '00:00', 0, 0, 0,
                   0, '', @Option, N'', '{}', 1, 1, 1, 1, @UserId, @UserTerminal
            FROM   [CitySubs] AS A
                   CROSS JOIN [CitySubs] AS B
            WHERE  (A.[SubID] IN (@SubRegionFrom, @SubRegionTo) OR B.[SubID] IN (@SubRegionFrom, @SubRegionTo))
            AND    NOT EXISTS (SELECT 1
                               FROM   [operation].[SubRegions] AS S WITH (UPDLOCK, HOLDLOCK)
                               WHERE  S.[Active]        = 1
                               AND    S.[SubRegionFrom] = A.[SubID]
                               AND    S.[SubRegionTo]   = B.[SubID]);

            SET @Generated = @@ROWCOUNT;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[SubRegions]
            SET    [Order] = @Order, [ReturnOrder] = @ReturnOrder, [Kilometer] = @Kilometer,
                   [ReturnKilometer] = @ReturnKilometer, [Time] = @Time, [ReturnTime] = @ReturnTime,
                   [Minutes] = @Minutes, [ReturnMinutes] = @ReturnMinutes, [Multiply] = @Multiply,
                   [Amount] = @Amount, [Codes] = @Codes, [Option] = @Option, [Notes] = @Notes,
                   [Details] = @Details, [Category] = @Category, [Level] = @Level, [Status] = @Status,
                   [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [SubRegionsID] = @SubRegionsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[SubRegions]
            SET    [Active] = 9, [UpdatedBy] = @UserId, [UpdatedTerminal] = @UserTerminal, [UpdatedAt] = SYSUTCDATETIME()
            WHERE  [SubRegionsID] = @SubRegionsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @SubRegionsID AS ItemID, 1 AS RequestResult, @Generated AS Generated;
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

/* Kontrol: yetki eşlemeleri (beklenen 12248, 12248) ve aktif kayıt sayıları. */
SELECT [system].[EntityFormID]('Regions', 0) AS [RegionsFormID],
       (SELECT COUNT(*) FROM [operation].[Regions] AS X WHERE X.[Active] = 1) AS [Regions],
       [system].[EntityFormID]('SubRegions', 0) AS [SubRegionsFormID],
       (SELECT COUNT(*) FROM [operation].[SubRegions] AS X WHERE X.[Active] = 1) AS [SubRegions];
GO
