/* ============================================================================
   HappyVerse - [operation].[Regions]: bölge kombinasyonları (bölgeden bölgeye transfer süresi; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-052 script'leri çalışmış olmalıdır.

   Yordamlar: GetRegionsList, GetRegionsItem, CrudRegions (eski [operation].[GetRegions] tssystem tablolarını okuduğu
              için çalışmaz; CrudRegions bu dosyada yeni imzayla yeniden tanımlanır. Eski SetRegions silinmez).
   Ekran   : 12248 Region Combinations (Region Settings grubunun altında; tek ekran, tür yok). Yetki
             [system].[EntityFormID]('Regions', 0) = 12248; fonksiyon bu dosyada 052'nin listesi + Regions
             satırıyla yeniden tanımlanır. Liste ve tek kayıt Read (10444).
   Veri    : aktarılan 211 kayıt (06.12.2026): 4 şehir (Geographics 1113, Level 1: İzmir, Aydın, Antalya, Muğla),
             bölgeler Geographics 1114. Şehir başına bölge x bölge tablosu (İzmir'de 36'dan 35). Type hep 101.
             Time 'SS:DD' ve Minutes birbirinin aynısıdır.
   Sayılar : [operation].[GetEntityTypeCounts] 'Regions' dalı (Type 0).
   SubRegions ve AirportRegions bu dosyada yok (SubRegions verisi henüz aktarılmadı).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations (051), Vehicles (052) ve Regions (053) satırları
   (06.12.2026). En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: türe ([Type]) göre aktif kayıt sayısı. Persons için ekran (View) başına (019), Operations
   için sözlük türü (Types; 051), Vehicles ve Regions için tek satır (Type 0; 052, 053). Yetki istenmez (kart
   yetkisiz kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts]
   operation tablolarını buraya devreder. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Aktif bölge kombinasyonları (bölgeden bölgeye transfer süresi, mesafe, sıra ve çarpan).
   Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. @CityID: şehir (Geographics 1113); @RegionID: çıkış bölgesi
   (Geographics 1114). Şehir ve bölge adları @Language dilinde (yoksa İngilizce) gelir. */
CREATE OR ALTER PROCEDURE [operation].[GetRegionsList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @CityID   int        = 0,
    @RegionID int        = 0,
    @Status   smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Regions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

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
    AND    (ISNULL(@Status, -1) < 0 OR R.[Status] = @Status)
    ORDER BY CT.TextEN, FT.TextEN, TT.TextEN, R.[RegionsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [operation].[GetRegionsItem]
(
    @UserId    int,
    @RegionsID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Regions', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT R.[RegionsID], R.[Type], R.[CityID], R.[RegionID], R.[RegionToID], R.[Order], R.[ReturnOrder],
           R.[Kilometer], R.[ReturnKilometer], R.[Time], R.[ReturnTime], R.[Minutes], R.[ReturnMinutes],
           R.[Multiply], R.[Amount], R.[Codes], R.[Option], R.[Notes], R.[Details], R.[Category], R.[Level],
           R.[Status],
           R.[CreatedBy], R.[CreatedTerminal], R.[CreatedAt], R.[UpdatedBy], R.[UpdatedTerminal], R.[UpdatedAt]
    FROM   [operation].[Regions] AS R
    WHERE  R.[RegionsID] = @RegionsID
    AND    R.[Active] = 1;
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
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır.
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1, Generated. */
CREATE OR ALTER PROCEDURE [operation].[CrudRegions]
(
    @RegionsID       int,
    @Type            smallint      = NULL,
    @CityID          int,
    @RegionID        int,
    @RegionToID      int,
    @Order           smallint,
    @ReturnOrder     smallint,
    @Kilometer       smallint,
    @ReturnKilometer smallint,
    @Time            varchar(5),
    @ReturnTime      varchar(5),
    @Minutes         smallint,
    @ReturnMinutes   smallint,
    @Multiply        numeric(6, 2),
    @Amount          numeric(6, 2),
    @Codes           varchar(14),
    @Option          int,
    @Notes           nvarchar(180),
    @Details         varchar(400),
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

/* Kontrol: yetki eşlemesi (beklenen 12248) ve şehir başına kombinasyon sayısı. */
SELECT [system].[EntityFormID]('Regions', 0) AS [FormID], R.[CityID], COUNT(*) AS [Combinations]
FROM   [operation].[Regions] AS R
WHERE  R.[Active] = 1
GROUP BY R.[CityID]
ORDER BY R.[CityID];
GO
