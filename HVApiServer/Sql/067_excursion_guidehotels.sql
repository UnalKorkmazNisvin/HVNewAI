/* ============================================================================
   HappyVerse - [excursion].[GuideHotels]: Rehber Otelleri (rehberin dönemleri ve dönemin otelleri; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-066 script'leri çalışmış olmalıdır.

   Ekran   : 10207 Guides Hotels, eski ekranın düzeninde: solda rehberler; ortada dönem alanları (Başlama / Bitiş
             Tarihi, Notlar; Ekle, Güncelle, Sil, Kopyala), rehberin dönemleri ve rehber kartındaki tur operatörleri;
             sağda seçili dönemin otelleri (Listeden sil, Bölge Ekle, Alt Bölge Ekle, Otel Ekle).
             Yetki [system].[EntityFormID]('GuideHotels', 0) = 10207.
   Yordamlar: [excursion].[GetGuideHotelsList] (@View 0 satırlar, 1 rehberler, 2 rehberin operatörleri),
             GetGuideHotelsItem, CrudGuideHotels (eski yordam tscommon / tssystem tablolarını ve eski kolonları
             kullandığı için çalışmıyordu; yeni imzayla yeniden tanımlanır; eski AddPeriodHotels / AddRegionHotels /
             AddSubRegionHotels / AddPeriodOperators / CopyHotels / DeletePeriod... istekleri CREATE / DELETE'in
             parametrelerine, WHILE döngüleri set-based INSERT'e çevrildi), [excursion].[GetEntityTypeCounts]
             'GuideHotels' dalı. Rehberler [operation].[Persons] Hotel Guide (TypeID 10346) kişileridir.
   Veri    : aktif 137 dönem (Category 1; 32 rehber), 690 operatör (2), 49.977 otel (3). Dönemlerin 6 çifti aynı
             rehberde çakışıyor; çakışma engellenmedi (eski davranış). Otel satırlarının 5.819'unun dönemi aktif değil
             (silinmiş dönemin kalan satırları), 144'ünün oteli common.Hotels'te yok, 26'sının rehber / tarihi
             dönemle tutmuyor; dokunulmadı. Eski ekran operatör tablosunu rehber kartından (Persons.Details
             $.Operators) gösteriyordu; yeni ekran da öyle gösterir, Category 2 satırları korunur.
   Caption : 'The begin date cannot be later than the end date.' ([Order] 1365, beklenen CaptionID 23729; sonda).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 066'daki liste + GuideHotels (067) satırı (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: excursion tablolarının aktif kayıt sayısı. ExcursionDetails tek satır (Type 0; 065),
   PickUpTimes tür başına (101 / 103) ve toplam (066), GuideHotels Category başına (1 dönem, 2 operatör, 3 otel) ve
   toplam (Type 0; 067). Son tanım: Sql\067. */
-- excursion.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Rehber Otelleri ekranının listeleri. Yetki: 10207 Read (10444).
   @View = 0: aktif satırlar. Süzgeçler (<= 0 ise tümü): @GuideID, @MainID (dönem), @Category (1 dönem, 2 operatör,
          3 otel), @Status (< 0 ise tümü). Kolonlar: GuideHotelID, GuideID, MainID, Category, HotelID, HotelCode,
          HotelName, SubRegionName (otelin alt bölgesi), OperatorID, OperatorCode, OperatorName, DateFrom, DateTo
          ('yyyy-mm-dd'), Notes, Status, UpdatedName, UpdatedTerminal, UpdatedAt ('yyyy-mm-dd hh:mi:ss').
          Sıra: dönemde başlama tarihi (yeniden eskiye), otelde otel adı, operatörde kod.
   @View = 1: rehberler (OwnerID, OwnerName, LanguageName (Geographics 1118), RecordCount = dönem sayısı, TypeID,
          IconID): aktif Hotel Guide (10346) kişileri (eski ekran) ve dönemi olan diğer numaralar.
   @View = 2: @GuideID rehberinin kişi kartındaki operatörler (Details $.Operators kodları): OperatorID,
          OperatorCode, OperatorName. Eski ekranın "Tur Operatörü" tablosu; salt okunur.
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetGuideHotelsList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @GuideID  int        = 0,
    @MainID   int        = 0,
    @Category smallint   = 0,
    @Status   smallint   = -1,
    @View     tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('GuideHotels', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        WITH [Owners] AS
        (
            SELECT P.[PersonID]
            FROM   [operation].[Persons] AS P
            WHERE  P.[Active] = 1
            AND    P.[TypeID] = 10346   -- Hotel Guide
            UNION
            SELECT G.[GuideID]
            FROM   [excursion].[GuideHotels] AS G
            WHERE  G.[Active] = 1
            AND    G.[Category] = 1
            AND    G.[GuideID] > 0
        )
        SELECT O.[PersonID] AS [OwnerID], ISNULL(P.[Name], N'') AS [OwnerName],
               ISNULL(NULLIF(LT.TextUser, N''), ISNULL(LT.TextEN, N'')) AS [LanguageName],
               ISNULL(N.[RecordCount], 0) AS [RecordCount], ISNULL(P.[TypeID], 0) AS [TypeID],
               ISNULL(P.[IconID], 0) AS [IconID]
        FROM   [Owners] AS O
               LEFT JOIN [operation].[Persons] AS P
                      ON  P.[PersonID] = O.[PersonID]
                      AND P.[Active] = 1
               LEFT JOIN [system].[Geographics] AS L
                      ON  L.[GeographicID] = P.[LanguageID]
                      AND L.[GeographicType] = 1118
                      AND P.[LanguageID] > 0
               OUTER APPLY [system].[CaptionTexts](L.[GeographicName], @Language) AS LT
               LEFT JOIN (SELECT G.[GuideID], COUNT(*) AS [RecordCount]
                          FROM   [excursion].[GuideHotels] AS G
                          WHERE  G.[Active] = 1
                          AND    G.[Category] = 1
                          GROUP BY G.[GuideID]) AS N
                      ON  N.[GuideID] = O.[PersonID]
        ORDER BY IIF(P.[PersonID] IS NULL, 1, 0), P.[Name], O.[PersonID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 2
    BEGIN
        SELECT O.[OperatorID], O.[OperatorCode],
               ISNULL(NULLIF(OT.TextUser, N''), ISNULL(OT.TextEN, N'')) AS [OperatorName], O.[IconID]
        FROM   [operation].[Persons] AS P
               CROSS APPLY OPENJSON(CASE WHEN ISJSON(P.[Details]) = 1 THEN P.[Details] END, N'$.Operators') AS J
               INNER JOIN [common].[Operators] AS O
                       ON  O.[OperatorCode] = CAST(J.[value] AS varchar(20))
                       AND O.[Active] = 1
               OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS OT
        WHERE  P.[PersonID] = @GuideID
        AND    P.[Active] = 1
        AND    ISNULL(@GuideID, 0) > 0
        ORDER BY O.[OperatorCode], O.[OperatorID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SELECT G.[GuideHotelID], G.[GuideID], G.[MainID], G.[Category], G.[HotelID],
           ISNULL(H.[HotelCode], '') AS [HotelCode],
           ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N'')) AS [HotelName],
           ISNULL(NULLIF(ST.TextUser, N''), ISNULL(ST.TextEN, N'')) AS [SubRegionName], G.[OperatorID],
           ISNULL(O.[OperatorCode], '') AS [OperatorCode],
           ISNULL(NULLIF(OT.TextUser, N''), ISNULL(OT.TextEN, N'')) AS [OperatorName],
           CONVERT(varchar(10), G.[DateFrom], 23) AS [DateFrom], CONVERT(varchar(10), G.[DateTo], 23) AS [DateTo],
           G.[Notes], G.[Status], ISNULL(U.[FullName], N'') AS [UpdatedName],
           IIF(G.[UpdatedTerminal] = '', G.[CreatedTerminal], G.[UpdatedTerminal]) AS [UpdatedTerminal],
           CONVERT(varchar(19), ISNULL(G.[UpdatedAt], G.[CreatedAt]), 120) AS [UpdatedAt]
    FROM   [excursion].[GuideHotels] AS G
           LEFT JOIN [common].[Hotels] AS H
                  ON  H.[HotelID] = G.[HotelID]
                  AND G.[HotelID] > 0
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HT
           LEFT JOIN [system].[Geographics] AS S
                  ON  S.[GeographicID] = H.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](S.[GeographicName], @Language) AS ST
           LEFT JOIN [common].[Operators] AS O
                  ON  O.[OperatorID] = G.[OperatorID]
                  AND G.[OperatorID] > 0
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS OT
           LEFT JOIN [system].[Users] AS U
                  ON  U.[UsersID] = IIF(ISNULL(G.[UpdatedBy], 0) > 0, G.[UpdatedBy], G.[CreatedBy])
    WHERE  G.[Active] = 1
    AND    (ISNULL(@GuideID, 0) <= 0 OR G.[GuideID] = @GuideID)
    AND    (ISNULL(@MainID, 0) <= 0 OR G.[MainID] = @MainID)
    AND    (ISNULL(@Category, 0) <= 0 OR G.[Category] = @Category)
    AND    (ISNULL(@Status, -1) < 0 OR G.[Status] = @Status)
    ORDER BY G.[Category], IIF(G.[Category] = 1, G.[DateFrom], NULL) DESC, HT.TextEN, O.[OperatorCode],
             G.[GuideHotelID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetGuideHotelsItem]
(
    @GuideHotelID int,
    @UserId       int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('GuideHotels', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT G.[GuideHotelID], G.[GuideID], G.[HotelID], G.[OperatorID], CONVERT(varchar(10), G.[DateFrom], 23) AS [DateFrom],
           CONVERT(varchar(10), G.[DateTo], 23) AS [DateTo], G.[MainID], G.[ReferenceID], G.[Notes], G.[Details],
           G.[Category], G.[Level], G.[Status]
    FROM   [excursion].[GuideHotels] AS G
    WHERE  G.[GuideHotelID] = @GuideHotelID
    AND    G.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Guides Hotels formu (10207; Create 10443, Update 10442, Delete 10441).
   Category 1 dönem: rehber (aktif Hotel Guide, TypeID 10346) + tarih aralığı (DateFrom <= DateTo); MainID = ReferenceID =
          kendi numarası. CREATE @SourceID > 0: kaynak dönemin operatör ve otel satırlarıyla birlikte yeni tarihlerle
          kopyalanır (eski CopyHotels). UPDATE: tarih / not / durum; tarih değişince alt satırlara da yazılır (eski
          davranış). Rehber değiştirilemez (422). DELETE: dönem ve alt satırları silinir.
   Category 2 operatör / 3 otel: @MainID aktif dönem olmalıdır (400); rehber ve tarihler dönemden alınır.
          3 CREATE: tek @HotelID (varsa 409), @SubRegionID (alt bölgenin bütün aktif otelleri) ya da @RegionID (bölgenin
          bütün alt bölgelerinin otelleri); toplu eklemede olan oteller atlanır (eski AddRegionHotels /
          AddSubRegionHotels, WHILE yerine set-based). 2 CREATE: tek @OperatorID (varsa 409).
          UPDATE yalnızca not / durum; otel, operatör ve dönem değiştirilemez (422).
   Sonuç: ItemID, RequestResult, Generated (toplu eklemede eklenen satır, silmede silinen alt satır sayısı). */
CREATE OR ALTER PROCEDURE [excursion].[CrudGuideHotels]
(
    @GuideHotelID int,
    @GuideID      int           = NULL,
    @HotelID      int           = NULL,
    @OperatorID   int           = NULL,
    @DateFrom     date          = NULL,
    @DateTo       date          = NULL,
    @MainID       int           = NULL,
    @Notes        nvarchar(480) = NULL,
    @Category     tinyint       = NULL,
    @Level        tinyint       = NULL,
    @Status       tinyint       = NULL,
    @RegionID     int           = NULL,
    @SubRegionID  int           = NULL,
    @SourceID     int           = NULL,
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
    DECLARE @RowCat     tinyint;
    DECLARE @RowGuide   int;
    DECLARE @RowHotel   int;
    DECLARE @RowOp      int;
    DECLARE @RowMain    int;
    DECLARE @Generated  int = 0;
    DECLARE @NewID      int;
    DECLARE @Inserted   TABLE ([HotelID] int NOT NULL PRIMARY KEY);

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
            SELECT @Found      = 1,
                   @Category   = ISNULL(@Category, X.[Category]),
                   @GuideID    = ISNULL(@GuideID, X.[GuideID]),
                   @HotelID    = ISNULL(@HotelID, X.[HotelID]),
                   @OperatorID = ISNULL(@OperatorID, X.[OperatorID]),
                   @MainID     = ISNULL(@MainID, X.[MainID]),
                   @DateFrom   = ISNULL(@DateFrom, X.[DateFrom]),
                   @DateTo     = ISNULL(@DateTo, X.[DateTo]),
                   @Notes      = ISNULL(@Notes, X.[Notes]),
                   @Level      = ISNULL(@Level, X.[Level]),
                   @Status     = ISNULL(@Status, X.[Status])
            FROM   [excursion].[GuideHotels] AS X
            WHERE  X.[GuideHotelID] = @GuideHotelID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @GuideID     = ISNULL(@GuideID, 0),
                   @HotelID     = ISNULL(@HotelID, 0),
                   @OperatorID  = ISNULL(@OperatorID, 0),
                   @MainID      = ISNULL(@MainID, 0),
                   @RegionID    = ISNULL(@RegionID, 0),
                   @SubRegionID = ISNULL(@SubRegionID, 0),
                   @SourceID    = ISNULL(@SourceID, 0),
                   @Notes       = ISNULL(@Notes, N''),
                   @Level       = ISNULL(@Level, 1),
                   @Status      = ISNULL(@Status, 1);
            SET @Category = ISNULL(NULLIF(@Category, 0),
                                   CASE WHEN @HotelID > 0 OR @RegionID > 0 OR @SubRegionID > 0 THEN 3
                                        WHEN @OperatorID > 0 THEN 2
                                        ELSE 1 END);

            IF @Category NOT IN (1, 2, 3)
                EXECUTE [system].[RaiseError] 400, 0, N'The category must be 1 (period), 2 (operator) or 3 (hotel).';

            IF @Category = 1
            BEGIN
                IF @GuideID <= 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The guide is required.';

                IF @DateFrom IS NULL OR @DateTo IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The begin and end dates are required.';

                IF @DateFrom > @DateTo
                    EXECUTE [system].[RaiseError] 400, 0, N'The begin date cannot be later than the end date.';
            END
            ELSE
            BEGIN
                IF @MainID <= 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The period is required.';

                IF @Request = 'CREATE' AND @Category = 3 AND @HotelID <= 0 AND @SubRegionID <= 0 AND @RegionID <= 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The hotel, the sub region or the region is required.';

                IF @Request = 'CREATE' AND @Category = 2 AND @OperatorID <= 0
                    EXECUTE [system].[RaiseError] 400, 0, N'The tour operator is required.';
            END;
        END;

        -- Yetki: tek ekran (Guides Hotels, 10207).
        SET @FormID = [system].[EntityFormID]('GuideHotels', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowCat   = X.[Category],
                   @RowGuide = X.[GuideID],
                   @RowHotel = X.[HotelID],
                   @RowOp    = X.[OperatorID],
                   @RowMain  = X.[MainID]
            FROM   [excursion].[GuideHotels] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[GuideHotelID] = @GuideHotelID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@Category <> @RowCat OR @GuideID <> @RowGuide OR @HotelID <> @RowHotel
                                        OR @OperatorID <> @RowOp OR (@RowCat > 1 AND @MainID <> @RowMain))
                EXECUTE [system].[RaiseError] 422, 0, N'The category, guide, period, hotel and tour operator of a record cannot be changed.';
        END;

        -- Alt satır: dönem aktif olmalı; rehber ve tarihler dönemden alınır.
        IF @Request <> 'DELETE' AND @Category > 1
        BEGIN
            SELECT @Found = 0;
            SELECT @Found    = 1,
                   @GuideID  = M.[GuideID],
                   @DateFrom = M.[DateFrom],
                   @DateTo   = M.[DateTo]
            FROM   [excursion].[GuideHotels] AS M
            WHERE  M.[GuideHotelID] = @MainID
            AND    M.[Category] = 1
            AND    M.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The selected period is not valid.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF @Category = 1
            BEGIN
                IF NOT EXISTS (SELECT 1
                               FROM   [operation].[Persons] AS P
                               WHERE  P.[PersonID] = @GuideID
                               AND    P.[Active] = 1
                               AND    P.[TypeID] = 10346)   -- Hotel Guide
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected guide is not valid.';

                IF @SourceID > 0 AND NOT EXISTS (SELECT 1 FROM [excursion].[GuideHotels] AS S
                                                 WHERE S.[GuideHotelID] = @SourceID AND S.[Category] = 1
                                                 AND   S.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The source period is not valid.';

                SET @GuideHotelID = NEXT VALUE FOR [excursion].[GuideHotelID];

                INSERT INTO [excursion].[GuideHotels]
                    ([GuideHotelID], [GuideID], [HotelID], [OperatorID], [DateFrom], [DateTo], [MainID], [ReferenceID],
                     [Notes], [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (@GuideHotelID, @GuideID, 0, 0, @DateFrom, @DateTo, @GuideHotelID, @GuideHotelID, @Notes, '{}', 1,
                     @Level, @Status, 1, @UserId, @UserTerminal);

                IF @SourceID > 0
                BEGIN
                    INSERT INTO [excursion].[GuideHotels]
                        ([GuideID], [HotelID], [OperatorID], [DateFrom], [DateTo], [MainID], [ReferenceID], [Notes],
                         [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
                    SELECT @GuideID, S.[HotelID], S.[OperatorID], @DateFrom, @DateTo, @GuideHotelID, @GuideHotelID,
                           S.[Notes], S.[Details], S.[Category], S.[Level], S.[Status], 1, @UserId, @UserTerminal
                    FROM   [excursion].[GuideHotels] AS S
                    WHERE  S.[MainID] = @SourceID
                    AND    S.[Category] IN (2, 3)
                    AND    S.[Active] = 1;

                    SET @Generated = @@ROWCOUNT;
                END;
            END
            ELSE IF @Category = 2
            BEGIN
                IF NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O WHERE O.[OperatorID] = @OperatorID AND O.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected tour operator is not valid.';

                IF EXISTS (SELECT 1
                           FROM   [excursion].[GuideHotels] AS X WITH (UPDLOCK, HOLDLOCK)
                           WHERE  X.[MainID] = @MainID
                           AND    X.[Category] = 2
                           AND    X.[OperatorID] = @OperatorID
                           AND    X.[Active] = 1)
                    EXECUTE [system].[RaiseError] 409, 0, N'This tour operator is already in the period.';

                SET @GuideHotelID = NEXT VALUE FOR [excursion].[GuideHotelID];

                INSERT INTO [excursion].[GuideHotels]
                    ([GuideHotelID], [GuideID], [HotelID], [OperatorID], [DateFrom], [DateTo], [MainID], [ReferenceID],
                     [Notes], [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (@GuideHotelID, @GuideID, 0, @OperatorID, @DateFrom, @DateTo, @MainID, @MainID, @Notes, '{}', 2,
                     @Level, @Status, 1, @UserId, @UserTerminal);
            END
            ELSE IF @HotelID > 0
            BEGIN
                IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected hotel is not valid.';

                IF EXISTS (SELECT 1
                           FROM   [excursion].[GuideHotels] AS X WITH (UPDLOCK, HOLDLOCK)
                           WHERE  X.[MainID] = @MainID
                           AND    X.[Category] = 3
                           AND    X.[HotelID] = @HotelID
                           AND    X.[Active] = 1)
                    EXECUTE [system].[RaiseError] 409, 0, N'This hotel is already in the period.';

                SET @GuideHotelID = NEXT VALUE FOR [excursion].[GuideHotelID];

                INSERT INTO [excursion].[GuideHotels]
                    ([GuideHotelID], [GuideID], [HotelID], [OperatorID], [DateFrom], [DateTo], [MainID], [ReferenceID],
                     [Notes], [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (@GuideHotelID, @GuideID, @HotelID, 0, @DateFrom, @DateTo, @MainID, @MainID, @Notes, '{}', 3,
                     @Level, @Status, 1, @UserId, @UserTerminal);
            END
            ELSE
            BEGIN
                -- Bölge ya da alt bölgenin aktif otelleri; dönemde olanlar atlanır.
                IF @SubRegionID > 0 AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                                    WHERE G.[GeographicID] = @SubRegionID AND G.[GeographicType] = 1115
                                                    AND   G.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected sub region is not valid.';

                IF @SubRegionID <= 0 AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS G
                                                     WHERE G.[GeographicID] = @RegionID AND G.[GeographicType] = 1114
                                                     AND   G.[Active] = 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected region is not valid.';

                INSERT INTO @Inserted ([HotelID])
                SELECT DISTINCT H.[HotelID]
                FROM   [common].[Hotels] AS H
                WHERE  H.[Active] = 1
                AND    H.[Status] = 1
                AND    H.[HotelID] > 0
                AND    ((@SubRegionID > 0 AND H.[SubRegionID] = @SubRegionID)
                        OR (@SubRegionID <= 0
                            AND H.[SubRegionID] IN (SELECT G.[GeographicID]
                                                    FROM   [system].[Geographics] AS G
                                                    WHERE  G.[GeographicType] = 1115
                                                    AND    G.[UpperID] = @RegionID
                                                    AND    G.[Active] = 1)))
                AND    NOT EXISTS (SELECT 1
                                   FROM   [excursion].[GuideHotels] AS X WITH (UPDLOCK, HOLDLOCK)
                                   WHERE  X.[MainID] = @MainID
                                   AND    X.[Category] = 3
                                   AND    X.[HotelID] = H.[HotelID]
                                   AND    X.[Active] = 1);

                INSERT INTO [excursion].[GuideHotels]
                    ([GuideID], [HotelID], [OperatorID], [DateFrom], [DateTo], [MainID], [ReferenceID], [Notes],
                     [Details], [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
                SELECT @GuideID, I.[HotelID], 0, @DateFrom, @DateTo, @MainID, @MainID, @Notes, '{}', 3, @Level,
                       @Status, 1, @UserId, @UserTerminal
                FROM   @Inserted AS I;

                SELECT @Generated = @@ROWCOUNT, @GuideHotelID = 0;
            END;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [excursion].[GuideHotels]
            SET    [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [Notes]           = @Notes,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [GuideHotelID] = @GuideHotelID
            AND    [Active] = 1;

            -- Dönemin tarihleri alt satırlara da yazılır (yalnızca değişenler).
            IF @RowCat = 1
            BEGIN
                UPDATE [excursion].[GuideHotels]
                SET    [DateFrom]        = @DateFrom,
                       [DateTo]          = @DateTo,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [MainID] = @GuideHotelID
                AND    [Category] IN (2, 3)
                AND    [Active] = 1
                AND    ([DateFrom] <> @DateFrom OR [DateTo] <> @DateTo OR [DateFrom] IS NULL OR [DateTo] IS NULL);

                SET @Generated = @@ROWCOUNT;
            END;
        END
        ELSE
        BEGIN
            UPDATE [excursion].[GuideHotels]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [Active] = 1
            AND    ([GuideHotelID] = @GuideHotelID
                    OR (@RowCat = 1 AND [MainID] = @GuideHotelID AND [Category] IN (2, 3)));

            SET @Generated = @@ROWCOUNT - 1;
        END;

        COMMIT TRANSACTION;

        SELECT @GuideHotelID AS ItemID, 1 AS RequestResult, @Generated AS Generated;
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

/* Rehber ve dönemle süzme (ekranın orta ve sağ tabloları). */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[GuideHotels]') AND [name] = N'IX_GuideHotels_Main')
    CREATE NONCLUSTERED INDEX [IX_GuideHotels_Main]
        ON [excursion].[GuideHotels] ([MainID], [Category], [Active])
        INCLUDE ([HotelID], [OperatorID], [GuideID]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[GuideHotels]') AND [name] = N'IX_GuideHotels_Guide')
    CREATE NONCLUSTERED INDEX [IX_GuideHotels_Guide]
        ON [excursion].[GuideHotels] ([GuideID], [Category], [Active])
        INCLUDE ([DateFrom], [DateTo]);
GO

/* Caption: Rehber Otelleri ekranının tarih uyarısı. [Group] 1003, [Lines] 1003, [Order] 1365; 065'ten sonra başka
   caption eklenmediyse CaptionID 23729 olur (fGuideHotels C_CAP_INVALID_RANGE). Tekrar çalıştırılabilir. */
IF EXISTS (SELECT 1
           FROM   [system].[Captions] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CaptionID]')
           WHERE  C.[CaptionID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CaptionID] <= CAST(S.[current_value] AS bigint) + 100)
    PRINT N'Captions were NOT added: the next [system].[CaptionID] values are already in use.';
ELSE
BEGIN
    INSERT INTO [system].[Captions]
        ([CaptionID], [CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level], [IconID])
    SELECT NEXT VALUE FOR [system].[CaptionID] OVER (ORDER BY V.[Order]),
           1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1365, N'The begin date cannot be later than the end date.',
                       N'Başlama tarihi bitiş tarihinden sonra olamaz.')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                       WHERE  C.[Group] = 1003
                       AND    C.[Lines] = 1003
                       AND    C.[Order] = V.[Order]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] = 1365
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

-- Denetim: beklenen CaptionID 23729. Farklıysa fGuideHotels içindeki C_CAP_INVALID_RANGE güncellenmelidir.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1003
AND    C.[Lines] = 1003
AND    C.[Order] = 1365;
GO

/* Kontrol: yetki eşlemesi (beklenen 10207) ve Category başına aktif satır / rehber sayısı. */
SELECT [system].[EntityFormID]('GuideHotels', 0) AS [FormID], G.[Category], COUNT(*) AS [ActiveRows],
       COUNT(DISTINCT G.[GuideID]) AS [Guides]
FROM   [excursion].[GuideHotels] AS G
WHERE  G.[Active] = 1
GROUP BY G.[Category]
ORDER BY G.[Category];
GO
