/* ============================================================================
   HappyVerse - [excursion].[PickUpTimes]: Otel Alış Zamanları (turun alt bölge / otel alış saatleri; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-065 script'leri çalışmış olmalıdır.

   Ekran   : 10205 Pick Up Times, eski ekranın düzeninde üç tablo: turlar, seçili turun alt bölgeleri (Types 101;
             Bölge, Alt Bölge, Zaman, Sıra No) ve seçili alt bölgenin otelleri (Types 103). Zaman ve sıra hücrede
             düzenlenir. Düğmeler: Listeden sil, Kopyala (başka turun alt bölgeleri), Bölge Ekle (bölgenin bütün alt
             bölgeleri), Alt Bölge Ekle, Otel Ekle. Yetki [system].[EntityFormID]('PickUpTimes', 0) = 10205.
   Yordamlar: [excursion].[GetPickUpTimesList] (@View 0 satırlar, 1 turlar), GetPickUpTimesItem, CrudPickUpTimes
             (eski yordam tssystem / eski kolonları kullandığı için çalışmıyordu; yeni imzayla yeniden tanımlanır;
             eski AddPickUpRegions / AddPickUpSubRegions / AddPickUpHotels / CopySubRegions istekleri CREATE'in
             @RegionID / @SourceID parametrelerine, WHILE döngüleri set-based INSERT'e çevrildi),
             [excursion].[GetEntityTypeCounts] 'PickUpTimes' dalı.
   Veri    : 4.284 satır, hepsi aktif: Types 101 alt bölge 3.812 (138 tur), Types 103 otel 472 (22 tur). Yineleme yok;
             her otel satırının alt bölge satırı var. Time 1900-01-01 (ya da 1899-12-30) + saat. 103 satırlarından
             2'sinin oteli common.Hotels'te yok, 4'ünün oteli başka alt bölgede; dokunulmadı.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 065'teki liste + PickUpTimes (066) satırı (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: excursion tablolarının aktif kayıt sayısı. ExcursionDetails tek satır (Type 0; 065),
   PickUpTimes tür başına (101 alt bölge, 103 otel) ve toplam (Type 0; 066). Son tanım: Sql\066. */
-- excursion.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Otel Alış Zamanları ekranının listeleri. Yetki: 10205 Read (10444).
   @View = 0: aktif satırlar. Süzgeçler (<= 0 ise tümü): @ExcursionID, @Types (101 alt bölge, 103 otel),
          @SubRegionID. Kolonlar: PickUpsID, Types, ExcursionID, RegionID, RegionName, SubRegionID, SubRegionName,
          HotelID, HotelName, Time ('SS:DD'), Order, Category, Level, Status. Sıra: saat, sıra, bölge, alt bölge, otel.
   @View = 1: turlar (OwnerID, OwnerCode, OwnerName, RecordCount = alt bölge satırı, ExcursionID): aktif Tours
          (10402) kartları ve satırı olan diğer numaralar.
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetPickUpTimesList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @ExcursionID int        = 0,
    @Types       smallint   = 0,
    @SubRegionID int        = 0,
    @Status      smallint   = -1,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('PickUpTimes', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        WITH [Owners] AS
        (
            SELECT E.[ExcursionID]
            FROM   [common].[Excursions] AS E
            WHERE  E.[Active] = 1
            AND    E.[CategoryID] = 10402
            UNION
            SELECT P.[ExcursionID]
            FROM   [excursion].[PickUpTimes] AS P
            WHERE  P.[Active] = 1
            AND    P.[ExcursionID] > 0
        )
        SELECT O.[ExcursionID] AS [OwnerID], ISNULL(E.[ExcursionCode], '') AS [OwnerCode],
               ISNULL(NULLIF(NT.TextUser, N''), ISNULL(NT.TextEN, N'')) AS [OwnerName],
               ISNULL(N.[RecordCount], 0) AS [RecordCount], O.[ExcursionID], ISNULL(E.[IconID], 0) AS [IconID]
        FROM   [Owners] AS O
               LEFT JOIN [common].[Excursions] AS E
                      ON  E.[ExcursionID] = O.[ExcursionID]
                      AND E.[Active] = 1
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS NT
               LEFT JOIN (SELECT P.[ExcursionID], COUNT(*) AS [RecordCount]
                          FROM   [excursion].[PickUpTimes] AS P
                          WHERE  P.[Active] = 1
                          AND    P.[Types] = 101
                          GROUP BY P.[ExcursionID]) AS N
                      ON  N.[ExcursionID] = O.[ExcursionID]
        ORDER BY IIF(E.[ExcursionID] IS NULL, 1, 0), NT.TextEN, O.[ExcursionID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT P.[PickUpsID], P.[Types], P.[ExcursionID], ISNULL(S.[UpperID], 0) AS [RegionID],
           ISNULL(NULLIF(RT.TextUser, N''), ISNULL(RT.TextEN, N'')) AS [RegionName], P.[SubRegionID],
           ISNULL(NULLIF(ST.TextUser, N''), ISNULL(ST.TextEN, N'')) AS [SubRegionName], P.[HotelID],
           ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N'')) AS [HotelName],
           CONVERT(varchar(5), P.[Time], 108) AS [Time], P.[Order], P.[Category], P.[Level], P.[Status]
    FROM   [excursion].[PickUpTimes] AS P
           LEFT JOIN [system].[Geographics] AS S
                  ON  S.[GeographicID] = P.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](S.[GeographicName], @Language) AS ST
           LEFT JOIN [system].[Geographics] AS R
                  ON  R.[GeographicID] = S.[UpperID]
           OUTER APPLY [system].[CaptionTexts](R.[GeographicName], @Language) AS RT
           LEFT JOIN [common].[Hotels] AS H
                  ON  H.[HotelID] = P.[HotelID]
                  AND P.[HotelID] > 0
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HT
    WHERE  P.[Active] = 1
    AND    (ISNULL(@ExcursionID, 0) <= 0 OR P.[ExcursionID] = @ExcursionID)
    AND    (ISNULL(@Types, 0) <= 0 OR P.[Types] = @Types)
    AND    (ISNULL(@SubRegionID, 0) <= 0 OR P.[SubRegionID] = @SubRegionID)
    AND    (ISNULL(@Status, -1) < 0 OR P.[Status] = @Status)
    ORDER BY P.[ExcursionID], RT.TextEN, CONVERT(varchar(5), P.[Time], 108), P.[Order], ST.TextEN, HT.TextEN,
             P.[PickUpsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetPickUpTimesItem]
(
    @UserId    int,
    @PickUpsID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('PickUpTimes', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT P.[PickUpsID], P.[Types], P.[ExcursionID], P.[SubRegionID], P.[HotelID], P.[Order],
           CONVERT(varchar(5), P.[Time], 108) AS [Time], P.[Details], P.[Category], P.[Level], P.[Status],
           P.[CreatedBy], P.[CreatedTerminal], P.[CreatedAt], P.[UpdatedBy], P.[UpdatedTerminal], P.[UpdatedAt]
    FROM   [excursion].[PickUpTimes] AS P
    WHERE  P.[PickUpsID] = @PickUpsID
    AND    P.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Pick Up Times formu (10205; Create 10443, Update 10442, Delete 10441).
   Types 101 = turun alt bölgesi (HotelID 0), 103 = alt bölgedeki otel. Tur aktif bir Tours (10402) kartı olmalıdır
   (400; yalnızca yeni kayıtta).
   CREATE, Types 101 (Types boşsa HotelID > 0 ise 103, değilse 101):
     - @SourceID > 0: kaynak turun alt bölge satırları bu tura kopyalanır (sıra ve saatleriyle; olanlar atlanır;
       eski CopySubRegions). Kaynak ile hedef aynı olamaz (400).
     - @RegionID > 0: bölgenin (Geographics 1114) aktif alt bölgeleri eklenir; sıra alt bölgenin TransferOrder
       değeri, saat 00:00 (eski AddPickUpRegions; olanlar atlanır).
     - Diğer: tek alt bölge (aktif Geographics 1115; 400). Tur + alt bölge tekildir (409). Sıra boşsa TransferOrder.
     Toplu eklemelerde ItemID 0, eklenen satır sayısı Generated'dadır.
   CREATE, Types 103: tur + alt bölge satırı olmalıdır (400), otel aktif bir common.Hotels kaydı (400); tur + alt
     bölge + otel tekildir (409). Sıra ve saat boşsa alt bölge satırından alınır (eski AddPickUpHotels).
   - Saat 'SS:DD' (00:00 - 23:59; 400), tabloda 1900-01-01 + saat. Sıra eksi olamaz (400).
   - UPDATE yalnızca gönderilen alanları değiştirir; tür, tur, alt bölge ve otel değiştirilemez (422).
   - DELETE kaydı silinmiş işaretler (Active = 9); alt bölge satırı silinince o alt bölgenin otel satırları da
     silinir (eski DeletePickUpSubRegion otelleri bırakıyordu).
   Sonuç: ItemID, RequestResult = 1, Generated. */
CREATE OR ALTER PROCEDURE [excursion].[CrudPickUpTimes]
(
    @PickUpsID    int,
    @Types        smallint     = NULL,
    @ExcursionID  int          = NULL,
    @SubRegionID  int          = NULL,
    @HotelID      int          = NULL,
    @Order        smallint     = NULL,
    @Time         varchar(5)   = NULL,
    @Details      varchar(480) = NULL,
    @Category     tinyint      = NULL,
    @Level        tinyint      = NULL,
    @Status       tinyint      = NULL,
    @RegionID     int          = NULL,
    @SourceID     int          = NULL,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowTypes   smallint;
    DECLARE @RowTour    int;
    DECLARE @RowSub     int;
    DECLARE @RowHotel   int;
    DECLARE @Generated  int = 0;
    DECLARE @TimeValue  time(0);
    DECLARE @TimeStored datetime;
    DECLARE @HasOrder   bit = IIF(@Order IS NULL, 0, 1);
    DECLARE @HasTime    bit = IIF(NULLIF(LTRIM(RTRIM(@Time)), '') IS NULL, 0, 1);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur.
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found       = 1,
                   @Types       = ISNULL(@Types, X.[Types]),
                   @ExcursionID = ISNULL(@ExcursionID, X.[ExcursionID]),
                   @SubRegionID = ISNULL(@SubRegionID, X.[SubRegionID]),
                   @HotelID     = ISNULL(@HotelID, X.[HotelID]),
                   @Order       = ISNULL(@Order, X.[Order]),
                   @Time        = ISNULL(NULLIF(LTRIM(RTRIM(@Time)), ''), CONVERT(varchar(5), X.[Time], 108)),
                   @Details     = ISNULL(@Details, X.[Details]),
                   @Category    = ISNULL(@Category, X.[Category]),
                   @Level       = ISNULL(@Level, X.[Level]),
                   @Status      = ISNULL(@Status, X.[Status])
            FROM   [excursion].[PickUpTimes] AS X
            WHERE  X.[PickUpsID] = @PickUpsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SELECT @Found = 0, @HasOrder = 1, @HasTime = 1;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @ExcursionID = ISNULL(@ExcursionID, 0),
                   @SubRegionID = ISNULL(@SubRegionID, 0),
                   @HotelID     = ISNULL(@HotelID, 0),
                   @RegionID    = ISNULL(@RegionID, 0),
                   @SourceID    = ISNULL(@SourceID, 0),
                   @Order       = ISNULL(@Order, 0),
                   @Time        = ISNULL(NULLIF(LTRIM(RTRIM(@Time)), ''), '00:00'),
                   @Details     = ISNULL(@Details, ''),
                   @Category    = ISNULL(@Category, 1),
                   @Level       = ISNULL(@Level, 1),
                   @Status      = ISNULL(@Status, 1);
            SET @Types = ISNULL(NULLIF(@Types, 0), IIF(@HotelID > 0, 103, 101));

            IF @Types NOT IN (101, 103)
                EXECUTE [system].[RaiseError] 400, 0, N'The type must be 101 (sub region) or 103 (hotel).';

            IF @ExcursionID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The tour is required.';

            IF @Order < 0
                EXECUTE [system].[RaiseError] 400, 0, N'The order cannot be negative.';

            SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
            IF @TimeValue IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
            SET @TimeStored = CAST(@TimeValue AS datetime);   -- 1900-01-01 + saat

            IF @Request = 'CREATE' AND @Types = 101 AND @SourceID <= 0 AND @RegionID <= 0 AND @SubRegionID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The sub region, the region or the source tour is required.';

            IF @Types = 103 AND (@SubRegionID <= 0 OR @HotelID <= 0)
                EXECUTE [system].[RaiseError] 400, 0, N'The sub region and the hotel are required.';

            IF @Types = 101
                SET @HotelID = 0;
        END;

        -- Yetki: tek ekran (Pick Up Times, 10205).
        SET @FormID = [system].[EntityFormID]('PickUpTimes', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowTypes = P.[Types],
                   @RowTour  = P.[ExcursionID],
                   @RowSub   = P.[SubRegionID],
                   @RowHotel = P.[HotelID]
            FROM   [excursion].[PickUpTimes] AS P WITH (UPDLOCK, ROWLOCK)
            WHERE  P.[PickUpsID] = @PickUpsID
            AND    P.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@Types <> @RowTypes OR @ExcursionID <> @RowTour OR @SubRegionID <> @RowSub
                                        OR @HotelID <> @RowHotel)
                EXECUTE [system].[RaiseError] 422, 0, N'The type, tour, sub region and hotel of a record cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                           WHERE E.[ExcursionID] = @ExcursionID AND E.[CategoryID] = 10402 AND E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected tour is not valid.';

            SET @PickUpsID = 0;

            IF @Types = 101 AND @SourceID > 0
            BEGIN
                IF @SourceID = @ExcursionID
                    EXECUTE [system].[RaiseError] 400, 0, N'The source tour must be another tour.';

                INSERT INTO [excursion].[PickUpTimes]
                    ([Types], [ExcursionID], [SubRegionID], [HotelID], [Order], [Time], [Details], [Category], [Level],
                     [Status], [Active], [CreatedBy], [CreatedTerminal])
                SELECT 101, @ExcursionID, S.[SubRegionID], 0, S.[Order], S.[Time], '', 1, 1, 1, 1, @UserId, @UserTerminal
                FROM   [excursion].[PickUpTimes] AS S
                WHERE  S.[Active] = 1
                AND    S.[Types] = 101
                AND    S.[ExcursionID] = @SourceID
                AND    NOT EXISTS (SELECT 1
                                   FROM   [excursion].[PickUpTimes] AS X WITH (UPDLOCK, HOLDLOCK)
                                   WHERE  X.[Active] = 1
                                   AND    X.[Types] = 101
                                   AND    X.[ExcursionID] = @ExcursionID
                                   AND    X.[SubRegionID] = S.[SubRegionID]);

                SET @Generated = @@ROWCOUNT;
            END
            ELSE IF @Types = 101 AND @RegionID > 0
            BEGIN
                IF NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                               WHERE G.[GeographicID] = @RegionID AND G.[GeographicType] = 1114 AND G.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected region is not valid.';

                INSERT INTO [excursion].[PickUpTimes]
                    ([Types], [ExcursionID], [SubRegionID], [HotelID], [Order], [Time], [Details], [Category], [Level],
                     [Status], [Active], [CreatedBy], [CreatedTerminal])
                SELECT 101, @ExcursionID, G.[GeographicID], 0, ISNULL(G.[TransferOrder], 0), @TimeStored, '', 1, 1, 1, 1,
                       @UserId, @UserTerminal
                FROM   [system].[Geographics] AS G
                WHERE  G.[GeographicType] = 1115
                AND    G.[UpperID] = @RegionID
                AND    G.[Active] = 1
                AND    NOT EXISTS (SELECT 1
                                   FROM   [excursion].[PickUpTimes] AS X WITH (UPDLOCK, HOLDLOCK)
                                   WHERE  X.[Active] = 1
                                   AND    X.[Types] = 101
                                   AND    X.[ExcursionID] = @ExcursionID
                                   AND    X.[SubRegionID] = G.[GeographicID]);

                SET @Generated = @@ROWCOUNT;
            END
            ELSE IF @Types = 101
            BEGIN
                IF NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                               WHERE G.[GeographicID] = @SubRegionID AND G.[GeographicType] = 1115 AND G.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected sub region is not valid.';

                IF EXISTS (SELECT 1
                           FROM   [excursion].[PickUpTimes] AS X WITH (UPDLOCK, HOLDLOCK)
                           WHERE  X.[Active] = 1
                           AND    X.[Types] = 101
                           AND    X.[ExcursionID] = @ExcursionID
                           AND    X.[SubRegionID] = @SubRegionID)
                    EXECUTE [system].[RaiseError] 409, 0, N'This sub region is already in the tour.';

                IF @HasOrder = 0
                    SET @Order = ISNULL((SELECT G.[TransferOrder] FROM [system].[Geographics] AS G
                                         WHERE G.[GeographicID] = @SubRegionID), 0);

                SET @PickUpsID = NEXT VALUE FOR [excursion].[PickUpsID];

                INSERT INTO [excursion].[PickUpTimes]
                    ([PickUpsID], [Types], [ExcursionID], [SubRegionID], [HotelID], [Order], [Time], [Details],
                     [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (@PickUpsID, 101, @ExcursionID, @SubRegionID, 0, @Order, @TimeStored, @Details, @Category, @Level,
                     @Status, 1, @UserId, @UserTerminal);
            END
            ELSE
            BEGIN
                -- Otel: alt bölge satırı tura eklenmiş olmalıdır; sıra ve saat boşsa ondan alınır.
                SELECT @Found = 1,
                       @Order = IIF(@HasOrder = 1, @Order, X.[Order]),
                       @TimeStored = IIF(@HasTime = 1, @TimeStored, X.[Time])
                FROM   [excursion].[PickUpTimes] AS X
                WHERE  X.[Active] = 1
                AND    X.[Types] = 101
                AND    X.[ExcursionID] = @ExcursionID
                AND    X.[SubRegionID] = @SubRegionID;

                IF @Found = 0
                    EXECUTE [system].[RaiseError] 400, 0, N'Add the sub region to the tour first.';

                IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected hotel is not valid.';

                IF EXISTS (SELECT 1
                           FROM   [excursion].[PickUpTimes] AS X WITH (UPDLOCK, HOLDLOCK)
                           WHERE  X.[Active] = 1
                           AND    X.[Types] = 103
                           AND    X.[ExcursionID] = @ExcursionID
                           AND    X.[SubRegionID] = @SubRegionID
                           AND    X.[HotelID] = @HotelID)
                    EXECUTE [system].[RaiseError] 409, 0, N'This hotel is already in the sub region.';

                SET @PickUpsID = NEXT VALUE FOR [excursion].[PickUpsID];

                INSERT INTO [excursion].[PickUpTimes]
                    ([PickUpsID], [Types], [ExcursionID], [SubRegionID], [HotelID], [Order], [Time], [Details],
                     [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (@PickUpsID, 103, @ExcursionID, @SubRegionID, @HotelID, @Order, @TimeStored, @Details, @Category,
                     @Level, @Status, 1, @UserId, @UserTerminal);
            END;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [excursion].[PickUpTimes]
            SET    [Order]           = @Order,
                   [Time]            = @TimeStored,
                   [Details]         = @Details,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [PickUpsID] = @PickUpsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [excursion].[PickUpTimes]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [Active] = 1
            AND    ([PickUpsID] = @PickUpsID
                    OR (@RowTypes = 101 AND [Types] = 103 AND [ExcursionID] = @RowTour AND [SubRegionID] = @RowSub));

            SET @Generated = @@ROWCOUNT - 1;
        END;

        COMMIT TRANSACTION;

        SELECT @PickUpsID AS ItemID, 1 AS RequestResult, @Generated AS Generated;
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

/* Tur ve alt bölgeyle süzme (ekranın orta ve sağ tablosu). */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[PickUpTimes]') AND [name] = N'IX_PickUpTimes_Excursion')
    CREATE NONCLUSTERED INDEX [IX_PickUpTimes_Excursion]
        ON [excursion].[PickUpTimes] ([ExcursionID], [Types], [SubRegionID], [Active])
        INCLUDE ([HotelID], [Order], [Time]);
GO

/* Kontrol: yetki eşlemesi (beklenen 10205) ve tür başına aktif satır / tur sayısı. */
SELECT [system].[EntityFormID]('PickUpTimes', 0) AS [FormID], P.[Types], COUNT(*) AS [ActiveRows],
       COUNT(DISTINCT P.[ExcursionID]) AS [Tours]
FROM   [excursion].[PickUpTimes] AS P
WHERE  P.[Active] = 1
GROUP BY P.[Types]
ORDER BY P.[Types];
GO
