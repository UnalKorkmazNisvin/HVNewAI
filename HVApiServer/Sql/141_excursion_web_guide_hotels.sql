/* ============================================================================
   HappyVerse - Web üzerinden rehber oteli ekleme: [excursion].[WebGuideHotels] (29.12.2026)
   Yordam [excursion].[CrudGuideHotels]'ı 067'den önceki imzayla çağırıyordu (sırayla verilen parametreler,
   AddPeriodHotels / AddRegionHotels / AddSubRegionHotels istekleri, iki kolonlu sonuç) ve her çağrıda -1 dönüyordu.
   - Yeni imza adlandırılmış parametrelerle çağrılır; satırları yine yalnızca CrudGuideHotels yazar.
   - Silinmiş dönem (Active = 9) artık bulunmaz.
   - @Parameters biçimi ve sonuç kolonları (ItemID, RequestResult; hatada -1, -1) değişmez.
   Önkoşul: 000, 006, 067, R001. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/* @Parameters (JSON):
     RequestType  : AddHotels | AddRegionHotels | AddSubRegionHotels
     GuideID      : rehber (aktif Hotel Guide)
     DateFrom, DateTo
     HotelCodes   : ["AYT885", "GZP123"]   (AddHotels; varsa HotelIDs'e bakılmaz)
     HotelIDs     : [30678, 31191]         (AddHotels)
     RegionID     : AddRegionHotels
     SubRegionID  : AddSubRegionHotels
     UserID       : Guides Hotels formunda (10207) Create yetkisi olmalıdır
     UserTerminal : isteğe bağlı, varsayılan WEB
   Tarih aralığını kapsayan aktif dönem varsa oteller ona eklenir, yoksa önce dönem açılır. Otel satırlarının tarihleri
   dönemden gelir. Dönemde olan oteller atlanır; bulunamayan ya da pasif oteller yok sayılır, hiçbiri bulunamazsa hata.
   Sonuç: ItemID (dönemin numarası), RequestResult (1). Hatada ikisi de -1; nedeni [core].[ErrorLogs]'a yazılır. */
CREATE OR ALTER PROCEDURE [excursion].[WebGuideHotels]
(
    @Parameters nvarchar(max)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RequestType  nvarchar(50);
    DECLARE @GuideID      int;
    DECLARE @DateFrom     date;
    DECLARE @DateTo       date;
    DECLARE @UserID       int;
    DECLARE @UserTerminal nvarchar(60);
    DECLARE @HotelCodes   nvarchar(max);
    DECLARE @HotelIDs     nvarchar(max);
    DECLARE @RegionID     int;
    DECLARE @SubRegionID  int;
    DECLARE @FormID       int;
    DECLARE @PeriodID     int;
    DECLARE @HotelID      int;
    DECLARE @Hotels       TABLE ([HotelID] int NOT NULL PRIMARY KEY);
    DECLARE @CrudResult   TABLE ([ItemID] int, [RequestResult] int, [Generated] int);

    BEGIN TRY
        SELECT @RequestType  = JSON_VALUE(@Parameters, '$.RequestType'),
               @GuideID      = ISNULL(JSON_VALUE(@Parameters, '$.GuideID'), 0),
               @DateFrom     = JSON_VALUE(@Parameters, '$.DateFrom'),
               @DateTo       = JSON_VALUE(@Parameters, '$.DateTo'),
               @UserID       = ISNULL(JSON_VALUE(@Parameters, '$.UserID'), 0),
               @UserTerminal = LEFT(ISNULL(JSON_VALUE(@Parameters, '$.UserTerminal'), N'WEB'), 60),
               @HotelCodes   = JSON_QUERY(@Parameters, '$.HotelCodes'),
               @HotelIDs     = JSON_QUERY(@Parameters, '$.HotelIDs'),
               @RegionID     = ISNULL(JSON_VALUE(@Parameters, '$.RegionID'), 0),
               @SubRegionID  = ISNULL(JSON_VALUE(@Parameters, '$.SubRegionID'), 0);

        /* 1. Denetimler. CrudGuideHotels aynı kuralları uygular; ama INSERT ... EXECUTE içinde geri alma yapamadığı için
              hatanın asıl nedeni günlükte kaybolur (3915). Bu yüzden önce burada bakılır. */
        IF @RequestType IS NULL OR @RequestType NOT IN (N'AddHotels', N'AddRegionHotels', N'AddSubRegionHotels')
            THROW 50003, 'The request type is not valid.', 1;

        IF @DateFrom IS NULL OR @DateTo IS NULL OR @DateFrom > @DateTo
            THROW 50002, 'The begin and end dates are required, and the begin date cannot be later than the end date.', 1;

        SET @FormID = [system].[EntityFormID]('GuideHotels', 0);
        EXECUTE [system].[RequireGrant] @UserID, @FormID, 10443;   -- Create

        IF NOT EXISTS (SELECT 1
                       FROM   [operation].[Persons] AS P
                       WHERE  P.[PersonID] = @GuideID
                       AND    P.[Active] = 1
                       AND    P.[TypeID] = 10346)   -- Hotel Guide
            THROW 50001, 'The selected guide is not valid.', 1;

        IF @RequestType = N'AddRegionHotels'
           AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                           WHERE G.[GeographicID] = @RegionID AND G.[GeographicType] = 1114 AND G.[Active] = 1)
            THROW 50005, 'The selected region is not valid.', 1;

        IF @RequestType = N'AddSubRegionHotels'
           AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                           WHERE G.[GeographicID] = @SubRegionID AND G.[GeographicType] = 1115 AND G.[Active] = 1)
            THROW 50006, 'The selected sub region is not valid.', 1;

        IF @RequestType = N'AddHotels'
        BEGIN
            IF @HotelCodes IS NULL AND @HotelIDs IS NULL
                THROW 50004, 'The hotel codes or the hotel numbers are required.', 1;

            -- HotelCode birden çok kodu ';' ile ayrılmış tutabilir; kod tam eşleşmelidir.
            IF @HotelCodes IS NOT NULL
                INSERT INTO @Hotels ([HotelID])
                SELECT DISTINCT H.[HotelID]
                FROM   OPENJSON(@HotelCodes) AS J
                       INNER JOIN [common].[Hotels] AS H
                               ON CHARINDEX(N';' + J.[value] + N';', N';' + H.[HotelCode] + N';') > 0
                WHERE  J.[value] <> N''
                AND    H.[HotelID] > 0
                AND    H.[Active] = 1;
            ELSE
                INSERT INTO @Hotels ([HotelID])
                SELECT DISTINCT H.[HotelID]
                FROM   OPENJSON(@HotelIDs) AS J
                       INNER JOIN [common].[Hotels] AS H ON H.[HotelID] = TRY_CAST(J.[value] AS int)
                WHERE  H.[HotelID] > 0
                AND    H.[Active] = 1;

            IF NOT EXISTS (SELECT 1 FROM @Hotels)
                THROW 50007, 'None of the hotels was found.', 1;
        END;

        BEGIN TRANSACTION;

        /* 2. Tarih aralığını kapsayan aktif dönem; yoksa açılır. */
        SELECT TOP (1) @PeriodID = G.[GuideHotelID]
        FROM   [excursion].[GuideHotels] AS G
        WHERE  G.[GuideID] = @GuideID
        AND    G.[Category] = 1
        AND    G.[Active] = 1
        AND    G.[DateFrom] <= @DateFrom
        AND    G.[DateTo] >= @DateTo
        ORDER BY G.[GuideHotelID] DESC;

        IF @PeriodID IS NULL
        BEGIN
            INSERT INTO @CrudResult ([ItemID], [RequestResult], [Generated])
            EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 1, @GuideID = @GuideID,
                                                  @DateFrom = @DateFrom, @DateTo = @DateTo, @UserId = @UserID,
                                                  @UserTerminal = @UserTerminal, @Request = 'CREATE';

            SELECT @PeriodID = R.[ItemID] FROM @CrudResult AS R;
        END;

        /* 3. Oteller. */
        IF @RequestType = N'AddHotels'
        BEGIN
            DELETE FROM @Hotels
            WHERE  [HotelID] IN (SELECT G.[HotelID]
                                 FROM   [excursion].[GuideHotels] AS G
                                 WHERE  G.[MainID] = @PeriodID
                                 AND    G.[Category] = 3
                                 AND    G.[Active] = 1);

            -- CrudGuideHotels numarayla tek otel alır.
            SELECT @HotelID = MIN(H.[HotelID]) FROM @Hotels AS H;
            WHILE @HotelID IS NOT NULL
            BEGIN
                INSERT INTO @CrudResult ([ItemID], [RequestResult], [Generated])
                EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 3, @MainID = @PeriodID,
                                                      @HotelID = @HotelID, @UserId = @UserID,
                                                      @UserTerminal = @UserTerminal, @Request = 'CREATE';

                SELECT @HotelID = MIN(H.[HotelID]) FROM @Hotels AS H WHERE H.[HotelID] > @HotelID;
            END;
        END
        ELSE
        BEGIN
            -- CrudGuideHotels'ta alt bölge bölgeden önce gelir; istenmeyen gönderilmez.
            IF @RequestType = N'AddRegionHotels'
                SET @SubRegionID = 0;
            ELSE
                SET @RegionID = 0;

            INSERT INTO @CrudResult ([ItemID], [RequestResult], [Generated])
            EXECUTE [excursion].[CrudGuideHotels] @GuideHotelID = 0, @Category = 3, @MainID = @PeriodID,
                                                  @RegionID = @RegionID, @SubRegionID = @SubRegionID,
                                                  @UserId = @UserID, @UserTerminal = @UserTerminal,
                                                  @Request = 'CREATE';
        END;

        COMMIT TRANSACTION;

        SELECT @PeriodID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        EXECUTE [system].[ErrorLoger];
        SELECT -1 AS ItemID, -1 AS RequestResult;
    END CATCH
END
GO

PRINT N'141: [excursion].[WebGuideHotels] yeni CrudGuideHotels ile çalışıyor.';
GO
