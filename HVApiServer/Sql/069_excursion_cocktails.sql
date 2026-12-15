/* ============================================================================
   HappyVerse - [excursion].[Cocktails]: Kokteyl Saatleri (rehberin otellerdeki karşılama / bilgilendirme saatleri;
   06.12.2026). Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-068 script'leri çalışmış olmalıdır.

   Ekran   : 10210 Cocktail Times ve 10323 Cocktail Hours (Operations > Tours) aynı ekranı açar. Eski ekranın düzeni:
             üstte Otel Rehberi ve Giriş Tarihi; solda seçili otelin dil başına Buluşma Yeri / Info Tarihi / Zaman
             tablosu (hücrede düzenlenir) ve Ekle / Güncelle / Sil; sağda rehberin otelleri.
             Yetki [system].[EntityFormID]('Cocktails', 0) = 10210, ('Cocktails', 1) = 10323; yordamlar ikisinden
             birindeki yetkiyi kabul eder ([excursion].[RequireCocktailsGrant]).
   Yordamlar: [excursion].[GetCocktailsList] (@View 0 oteller, 1 rehberler, 2 dil satırları), GetCocktailsItem,
             CrudCocktails (eski yordamlar tssystem / tscommon tablolarını ve eski kolonları kullandığı için
             çalışmıyordu; yeni imzayla yeniden tanımlanır; eski CREATEUPDATE isteği CREATE'e taşındı),
             [excursion].[GetEntityTypeCounts] 'Cocktails' dalı.
   Kapsam dışı: eski ekranın "Otel Yolcuları" tablosu ve otel listesinin girişe göre süzülmesi HAPPYBOOKS
             rezervasyonlarını okuyordu; o veritabanı bu sunucuda yok ve rezervasyon fazına (Faz 4) bırakıldı.
   Veri    : 21.967 aktif satır (2026-03-23 - 2026-12-03), 21 rehber, hepsi aktif Hotel Guide. Details biçimi
             {"Cocktails":[{"Code","Point","Date","Time"}]}; 3.056 satırda birden çok dil var. 12 otel + gün tekrarı
             (6'sında rehber farklı), 720 satırın oteli o gün rehberin döneminde değil; ikisi de silinmedi.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 068'deki liste + Cocktails (069) satırları (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: excursion tablolarının aktif kayıt sayısı. ExcursionDetails tek satır (Type 0; 065),
   PickUpTimes tür başına (101 / 103) ve toplam (066), GuideHotels Category başına ve toplam (067), Stops durum başına
   (0 açık, 1 durdurulmuş; Type = Status + 1) ve toplam (Type 0; 068), Cocktails tek satır (Type 0; 069).
   Son tanım: Sql\069. */
-- excursion.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Kokteyl Saatleri iki menü öğesinden açılır: 10210 Cocktail Times ve 10323 Cocktail Hours (Operations > Tours).
   Kullanıcının 10210'da istenen seviyede yetkisi yoksa 10323 yetkisine bakılır; ikisinde de yoksa 403. */
CREATE OR ALTER PROCEDURE [excursion].[RequireCocktailsGrant]
(
    @UserId int,
    @Level  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID  int = [system].[EntityFormID]('Cocktails', 0);   -- 10210
    DECLARE @OtherID int = [system].[EntityFormID]('Cocktails', 1);   -- 10323

    IF [system].[IsSuperUser](@UserId) = 0
       AND NOT EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                       WHERE G.[Form] = @FormID AND G.[Grants] BETWEEN 10439 AND @Level)
       AND EXISTS (SELECT 1 FROM [system].[UserGrantRows](@UserId) AS G
                   WHERE G.[Form] = @OtherID AND G.[Grants] BETWEEN 10439 AND @Level)
        SET @FormID = @OtherID;

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;
END
GO

/* Kokteyl Saatleri ekranının listeleri. Yetki: 10210 ya da 10323 Read (10444).
   @Date: otele giriş tarihi (boşsa bugün).
   @View = 0: @GuideID rehberinin o gün kokteyl kaydı olan otelleri. @All = 1 ise o gün geçerli dönemindeki bütün
          oteller de (GuideHotels Category 3, dönemi aktif; rehber başına 1.800'e kadar otel, bu yüzden @Search ile ad
          ya da kodda arama yapılır). Eski ekran otelleri HAPPYBOOKS'taki girişlere göre süzüyordu; o veritabanı yeni
          sisteme henüz bağlanmadı (Faz 4). Kolonlar: HotelID, HotelCode, HotelName, SubRegionName, InPeriod
          (1 dönemde, 0 yalnızca kaydı var), CocktailsID (yoksa 0), Summary (dil kodu + saat, virgülle), CocktailGuideID
          (kaydı giren rehber; başka rehberin kaydıysa farklıdır), UpdatedName, UpdatedAt. Sıra: otel adı.
   @View = 1: rehberler (OwnerID, OwnerName, LanguageName, RecordCount = o gün dönemindeki otel sayısı, CocktailCount
          = o gün kokteyl kaydı sayısı, IconID): aktif Hotel Guide (10346) kişileri ve o gün kaydı olan diğer rehberler.
   @View = 2: @HotelID otelinin o günkü kaydının dil satırları; kokteyl dilleri (Geographics 1118, IsSpecial = 1,
          TransferOrder sırasıyla) ve kayıtta olup listede olmayan kodlar. Kolonlar: LangID, LangCode, LangName, Point
          (buluşma yeri), InfoDate ('yyyy-mm-dd' ya da boş), Time ('HH:MM' ya da boş), CocktailsID (yoksa 0).
          Otelin o gün birden çok kaydı varsa (eski veride 12 çift) @GuideID rehberininki, o da yoksa ilki okunur.
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetCocktailsList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @Date     date       = NULL,
    @GuideID  int        = 0,
    @HotelID  int          = 0,
    @All      bit          = 0,
    @Search   nvarchar(60) = NULL,
    @View     tinyint      = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireCocktailsGrant] @UserId, 10444;

    SET @Date    = ISNULL(@Date, CAST(GETDATE() AS date));
    SET @GuideID = ISNULL(@GuideID, 0);
    SET @HotelID = ISNULL(@HotelID, 0);
    SET @All     = ISNULL(@All, 0);
    SET @Search  = LTRIM(RTRIM(ISNULL(@Search, N'')));

    IF @View = 1
    BEGIN
        WITH [Owners] AS
        (
            SELECT P.[PersonID]
            FROM   [operation].[Persons] AS P
            WHERE  P.[Active] = 1
            AND    P.[TypeID] = 10346   -- Hotel Guide
            UNION
            SELECT C.[GuideID]
            FROM   [excursion].[Cocktails] AS C
            WHERE  C.[Active] = 1
            AND    C.[Date] = @Date
            AND    C.[GuideID] > 0
        )
        SELECT O.[PersonID] AS [OwnerID], ISNULL(P.[Name], N'') AS [OwnerName],
               ISNULL(NULLIF(LT.TextUser, N''), ISNULL(LT.TextEN, N'')) AS [LanguageName],
               ISNULL(H.[RecordCount], 0) AS [RecordCount], ISNULL(K.[CocktailCount], 0) AS [CocktailCount],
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
               LEFT JOIN (SELECT G.[GuideID], COUNT(DISTINCT G.[HotelID]) AS [RecordCount]
                          FROM   [excursion].[GuideHotels] AS G
                                 INNER JOIN [excursion].[GuideHotels] AS M
                                         ON  M.[GuideHotelID] = G.[MainID]
                                         AND M.[Active] = 1
                                         AND M.[Category] = 1
                          WHERE  G.[Active] = 1
                          AND    G.[Category] = 3
                          AND    G.[HotelID] > 0
                          AND    @Date BETWEEN G.[DateFrom] AND G.[DateTo]
                          GROUP BY G.[GuideID]) AS H
                      ON  H.[GuideID] = O.[PersonID]
               LEFT JOIN (SELECT C.[GuideID], COUNT(*) AS [CocktailCount]
                          FROM   [excursion].[Cocktails] AS C
                          WHERE  C.[Active] = 1
                          AND    C.[Date] = @Date
                          GROUP BY C.[GuideID]) AS K
                      ON  K.[GuideID] = O.[PersonID]
        ORDER BY IIF(P.[PersonID] IS NULL, 1, 0), P.[Name], O.[PersonID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 2
    BEGIN
        DECLARE @CocktailsID int           = 0;
        DECLARE @Details     nvarchar(max) = NULL;

        SELECT TOP (1) @CocktailsID = C.[CocktailsID], @Details = C.[Details]
        FROM   [excursion].[Cocktails] AS C
        WHERE  C.[Active] = 1
        AND    C.[HotelID] = @HotelID
        AND    C.[Date] = @Date
        AND    @HotelID > 0
        ORDER BY IIF(C.[GuideID] = @GuideID, 0, 1), C.[CocktailsID];

        WITH [Langs] AS
        (
            SELECT L.[GeographicID] AS [LangID], L.[GeographicCode] AS [LangCode], L.[TransferOrder] AS [LangOrder],
                   ISNULL(NULLIF(LT.TextUser, N''), ISNULL(LT.TextEN, N'')) AS [LangName]
            FROM   [system].[Geographics] AS L
                   OUTER APPLY [system].[CaptionTexts](L.[GeographicName], @Language) AS LT
            WHERE  L.[GeographicType] = 1118
            AND    L.[Active] = 1
            AND    L.[Status] = 1
            AND    L.[IsSpecial] = 1
        ),
        [Entries] AS
        (
            SELECT UPPER(LTRIM(RTRIM(J.[Code]))) AS [Code], ISNULL(J.[Point], N'') AS [Point],
                   ISNULL(J.[InfoDate], '') AS [InfoDate], ISNULL(J.[Time], '') AS [Time], CAST(A.[key] AS int) AS [Ord]
            FROM   OPENJSON(CASE WHEN ISJSON(@Details) = 1 THEN @Details END, N'$.Cocktails') AS A
                   CROSS APPLY OPENJSON(CASE WHEN ISJSON(A.[value]) = 1 THEN A.[value] ELSE N'{}' END)
                               WITH ([Code] nvarchar(10), [Point] nvarchar(480), [InfoDate] varchar(30) '$.Date',
                                     [Time] varchar(10)) AS J
            WHERE  ISNULL(J.[Code], N'') <> N''
        )
        SELECT ISNULL(L.[LangID], 0) AS [LangID], ISNULL(L.[LangCode], E.[Code]) AS [LangCode],
               ISNULL(NULLIF(L.[LangName], N''), E.[Code]) AS [LangName], ISNULL(E.[Point], N'') AS [Point],
               ISNULL(E.[InfoDate], '') AS [InfoDate], ISNULL(E.[Time], '') AS [Time], @CocktailsID AS [CocktailsID]
        FROM   [Langs] AS L
               FULL JOIN [Entries] AS E
                      ON  E.[Code] = L.[LangCode]
        ORDER BY IIF(L.[LangID] IS NULL, 1, 0), L.[LangOrder], E.[Ord], E.[Code];

        RETURN;
    END;

    WITH [Hotels] AS
    (
        SELECT G.[HotelID], CAST(1 AS bit) AS [InPeriod]
        FROM   [excursion].[GuideHotels] AS G
               INNER JOIN [excursion].[GuideHotels] AS M
                       ON  M.[GuideHotelID] = G.[MainID]
                       AND M.[Active] = 1
                       AND M.[Category] = 1
        WHERE  G.[Active] = 1
        AND    G.[Category] = 3
        AND    G.[GuideID] = @GuideID
        AND    G.[HotelID] > 0
        AND    @Date BETWEEN G.[DateFrom] AND G.[DateTo]
        UNION
        SELECT C.[HotelID], CAST(0 AS bit)
        FROM   [excursion].[Cocktails] AS C
        WHERE  C.[Active] = 1
        AND    C.[Date] = @Date
        AND    C.[GuideID] = @GuideID
        AND    C.[HotelID] > 0
    ),
    [HotelSet] AS
    (
        SELECT X.[HotelID], MAX(CAST(X.[InPeriod] AS tinyint)) AS [InPeriod]
        FROM   [Hotels] AS X
        GROUP BY X.[HotelID]
    )
    SELECT D.[HotelID], ISNULL(H.[HotelCode], '') AS [HotelCode],
           ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N'')) AS [HotelName],
           ISNULL(NULLIF(ST.TextUser, N''), ISNULL(ST.TextEN, N'')) AS [SubRegionName], D.[InPeriod],
           ISNULL(C.[CocktailsID], 0) AS [CocktailsID], ISNULL(C.[Summary], N'') AS [Summary],
           ISNULL(C.[GuideID], 0) AS [CocktailGuideID], ISNULL(U.[FullName], N'') AS [UpdatedName],
           ISNULL(CONVERT(varchar(19), C.[UpdatedAt], 120), '') AS [UpdatedAt]
    FROM   [HotelSet] AS D
           LEFT JOIN [common].[Hotels] AS H
                  ON  H.[HotelID] = D.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HT
           LEFT JOIN [system].[Geographics] AS S
                  ON  S.[GeographicID] = H.[SubRegionID]
           OUTER APPLY [system].[CaptionTexts](S.[GeographicName], @Language) AS ST
           OUTER APPLY (SELECT TOP (1) K.[CocktailsID], K.[GuideID],
                               ISNULL(K.[UpdatedAt], K.[CreatedAt]) AS [UpdatedAt],
                               IIF(ISNULL(K.[UpdatedBy], 0) > 0, K.[UpdatedBy], K.[CreatedBy]) AS [UserID],
                               (SELECT STRING_AGG(CONCAT(J.[Code], N' ', J.[Time]), N', ')
                                FROM   OPENJSON(CASE WHEN ISJSON(K.[Details]) = 1 THEN K.[Details] END, N'$.Cocktails')
                                       WITH ([Code] nvarchar(10), [Time] varchar(10)) AS J) AS [Summary]
                        FROM   [excursion].[Cocktails] AS K
                        WHERE  K.[Active] = 1
                        AND    K.[HotelID] = D.[HotelID]
                        AND    K.[Date] = @Date
                        ORDER BY IIF(K.[GuideID] = @GuideID, 0, 1), K.[CocktailsID]) AS C
           LEFT JOIN [system].[Users] AS U
                  ON  U.[UsersID] = C.[UserID]
    WHERE  (@All = 1 OR C.[CocktailsID] IS NOT NULL)
    AND    (@Search = N''
            OR CHARINDEX(@Search, ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N''))) > 0
            OR CHARINDEX(@Search, ISNULL(H.[HotelCode], '')) > 0)
    ORDER BY ISNULL(NULLIF(HT.TextUser, N''), ISNULL(HT.TextEN, N'')), D.[HotelID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetCocktailsItem]
(
    @CocktailsID int,
    @UserId      int
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [excursion].[RequireCocktailsGrant] @UserId, 10444;

    SELECT C.[CocktailsID], C.[GuideID], C.[HotelID], C.[OperatorID], CONVERT(varchar(10), C.[Date], 23) AS [Date],
           C.[Details], C.[Category], C.[Level], C.[Status]
    FROM   [excursion].[Cocktails] AS C
    WHERE  C.[CocktailsID] = @CocktailsID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: 10210 ya da 10323 (Create 10443, Update 10442, Delete 10441).
   @Details: {"Cocktails":[{"Code":"DE","Point":"Reception","Date":"2026-12-04","Time":"10:30"}, ...]} (eski biçim).
          Code dil kodu (2-3 harf, kayıtta bir kez), Point en çok 240 karakter, Date boş ya da 'yyyy-mm-dd', Time boş ya
          da 'HH:MM'. Buluşma yeri, tarihi ve saati boş satırlar atılır; en az bir satır kalmalıdır. Sunucu metni bu
          biçimde yeniden yazar.
   CREATE (eski CREATEUPDATE): rehber (aktif Hotel Guide, 10346), otel (aktif common.Hotels) ve giriş tarihi zorunlu.
          Otelin o günkü kaydı yoksa eklenir, varsa dil satırları ve rehberi güncellenir (otel + gün tekildir).
   UPDATE: Details / rehber / operatör / Category / Level / Status (gönderilmeyenler korunur); otel ve gün
          değişmez (422). DELETE: Active = 9. */
CREATE OR ALTER PROCEDURE [excursion].[CrudCocktails]
(
    @CocktailsID  int,
    @GuideID      int            = NULL,
    @HotelID      int            = NULL,
    @OperatorID   int            = NULL,
    @Date         date           = NULL,
    @Details      nvarchar(4000) = NULL,
    @Category     tinyint        = NULL,
    @Level        tinyint        = NULL,
    @Status       tinyint        = NULL,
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
    DECLARE @RowHotel   int;
    DECLARE @RowDate    date;
    DECLARE @Normalized nvarchar(max) = NULL;
    DECLARE @Entries TABLE
    (
        [Ord]      int           NOT NULL,
        [Code]     nvarchar(10)  NOT NULL,
        [Point]    nvarchar(480) NOT NULL,
        [InfoDate] varchar(30)   NOT NULL,
        [Time]     varchar(10)   NOT NULL
    );

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request = 'CREATE'
        BEGIN
            IF ISNULL(@GuideID, 0) <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The guide is required.';

            IF ISNULL(@HotelID, 0) <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The hotel is required.';

            IF @Date IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The arrival date is required.';

            IF @Details IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'At least one language must have a meeting point or a time.';
        END;

        -- Dil satırları: biçim denetimi ve sunucunun yazacağı metin (yetkiden önce; yalnızca gelen değere bakar).
        IF @Request IN ('CREATE', 'UPDATE') AND @Details IS NOT NULL
        BEGIN
            IF ISJSON(@Details) <> 1 OR JSON_QUERY(@Details, N'$.Cocktails') IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The details must be a JSON object with a Cocktails list.';

            INSERT INTO @Entries ([Ord], [Code], [Point], [InfoDate], [Time])
            SELECT CAST(A.[key] AS int), UPPER(LTRIM(RTRIM(ISNULL(J.[Code], N'')))), LTRIM(RTRIM(ISNULL(J.[Point], N''))),
                   LTRIM(RTRIM(ISNULL(J.[InfoDate], ''))), LTRIM(RTRIM(ISNULL(J.[Time], '')))
            FROM   OPENJSON(@Details, N'$.Cocktails') AS A
                   CROSS APPLY OPENJSON(CASE WHEN ISJSON(A.[value]) = 1 THEN A.[value] ELSE N'{}' END)
                               WITH ([Code] nvarchar(10), [Point] nvarchar(480), [InfoDate] varchar(30) '$.Date',
                                     [Time] varchar(10)) AS J;

            DELETE FROM @Entries WHERE [Point] = N'' AND [InfoDate] = '' AND [Time] = '';

            IF NOT EXISTS (SELECT 1 FROM @Entries)
                EXECUTE [system].[RaiseError] 400, 0, N'At least one language must have a meeting point or a time.';

            IF EXISTS (SELECT 1 FROM @Entries WHERE LEN([Code]) NOT BETWEEN 2 AND 3 OR [Code] LIKE N'%[^A-Z]%')
                EXECUTE [system].[RaiseError] 400, 0, N'Each line must have a language code of 2 or 3 letters.';

            IF EXISTS (SELECT 1 FROM @Entries GROUP BY [Code] HAVING COUNT(*) > 1)
                EXECUTE [system].[RaiseError] 400, 0, N'A language can be entered only once.';

            IF EXISTS (SELECT 1 FROM @Entries WHERE LEN([Point]) > 240)
                EXECUTE [system].[RaiseError] 400, 0, N'The meeting point can be at most 240 characters.';

            IF EXISTS (SELECT 1 FROM @Entries
                       WHERE [InfoDate] <> ''
                       AND   ([InfoDate] NOT LIKE '[12][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]'
                              OR TRY_CONVERT(date, [InfoDate], 23) IS NULL))
                EXECUTE [system].[RaiseError] 400, 0, N'The info date must be yyyy-mm-dd.';

            IF EXISTS (SELECT 1 FROM @Entries
                       WHERE [Time] <> ''
                       AND   ([Time] NOT LIKE '[0-2][0-9]:[0-5][0-9]' OR TRY_CONVERT(time, [Time]) IS NULL))
                EXECUTE [system].[RaiseError] 400, 0, N'The time must be HH:MM.';

            SET @Normalized = (SELECT E.[Code], E.[Point], E.[InfoDate] AS [Date], E.[Time]
                               FROM   @Entries AS E
                               ORDER BY E.[Ord]
                               FOR JSON PATH, ROOT('Cocktails'));
        END;

        IF @Request <> 'CREATE' AND NOT EXISTS (SELECT 1 FROM [excursion].[Cocktails] AS X
                                                WHERE X.[CocktailsID] = @CocktailsID AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        -- Yetki: Cocktail Times (10210) ya da Cocktail Hours (10323).
        EXECUTE [excursion].[RequireCocktailsGrant] @UserId, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE') AND ISNULL(@GuideID, 0) > 0
           AND NOT EXISTS (SELECT 1 FROM [operation].[Persons] AS P
                           WHERE P.[PersonID] = @GuideID AND P.[Active] = 1 AND P.[TypeID] = 10346)
            EXECUTE [system].[RaiseError] 400, 0, N'The selected guide is not an active hotel guide.';

        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected hotel is not valid.';

            SELECT TOP (1) @Found = 1, @CocktailsID = X.[CocktailsID]
            FROM   [excursion].[Cocktails] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[Active] = 1
            AND    X.[HotelID] = @HotelID
            AND    X.[Date] = @Date
            ORDER BY IIF(X.[GuideID] = @GuideID, 0, 1), X.[CocktailsID];

            IF @Found = 0
            BEGIN
                SET @CocktailsID = NEXT VALUE FOR [excursion].[CocktailsID];

                INSERT INTO [excursion].[Cocktails]
                    ([CocktailsID], [GuideID], [HotelID], [OperatorID], [Date], [Details], [Category], [Level], [Status],
                     [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (@CocktailsID, @GuideID, @HotelID, ISNULL(@OperatorID, 0), @Date, @Normalized, ISNULL(@Category, 0),
                     ISNULL(@Level, 0), ISNULL(@Status, 0), 1, @UserId, @UserTerminal);
            END
            ELSE
                UPDATE [excursion].[Cocktails]
                SET    [Details]         = @Normalized,
                       [GuideID]         = @GuideID,
                       [OperatorID]      = ISNULL(@OperatorID, [OperatorID]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [CocktailsID] = @CocktailsID;
        END
        ELSE
        BEGIN
            SELECT @Found    = 1,
                   @RowHotel = X.[HotelID],
                   @RowDate  = X.[Date]
            FROM   [excursion].[Cocktails] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[CocktailsID] = @CocktailsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE'
            BEGIN
                IF ISNULL(@HotelID, @RowHotel) <> @RowHotel OR ISNULL(@Date, @RowDate) <> @RowDate
                    EXECUTE [system].[RaiseError] 422, 0, N'The hotel and the date of a record cannot be changed.';

                UPDATE [excursion].[Cocktails]
                SET    [Details]         = ISNULL(@Normalized, [Details]),
                       [GuideID]         = IIF(ISNULL(@GuideID, 0) > 0, @GuideID, [GuideID]),
                       [OperatorID]      = ISNULL(@OperatorID, [OperatorID]),
                       [Category]        = ISNULL(@Category, [Category]),
                       [Level]           = ISNULL(@Level, [Level]),
                       [Status]          = ISNULL(@Status, [Status]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [CocktailsID] = @CocktailsID;
            END
            ELSE
                UPDATE [excursion].[Cocktails]
                SET    [Active]          = 9,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [CocktailsID] = @CocktailsID;
        END;

        COMMIT TRANSACTION;

        SELECT @CocktailsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor (Details en çok 2880 karakter); 220 / 8115: sayı aralık dışında.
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

/* Otel + gün araması (ekranın listeleri ve CREATE'in tekillik denetimi) ve rehber + gün araması. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[Cocktails]') AND [name] = N'IX_Cocktails_Date')
    CREATE NONCLUSTERED INDEX [IX_Cocktails_Date]
        ON [excursion].[Cocktails] ([Date], [HotelID], [Active])
        INCLUDE ([GuideID]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[Cocktails]') AND [name] = N'IX_Cocktails_Guide')
    CREATE NONCLUSTERED INDEX [IX_Cocktails_Guide]
        ON [excursion].[Cocktails] ([GuideID], [Date], [Active])
        INCLUDE ([HotelID]);
GO

/* Kontrol: yetki eşlemesi (beklenen 10210 ve 10323), aktif kayıt sayısı ve otel + gün tekrarı (eski veride 12). */
SELECT [system].[EntityFormID]('Cocktails', 0) AS [FormID], [system].[EntityFormID]('Cocktails', 1) AS [HoursFormID],
       COUNT(*) AS [ActiveRows], COUNT(DISTINCT C.[GuideID]) AS [Guides],
       (SELECT COUNT(*) FROM (SELECT D.[HotelID] FROM [excursion].[Cocktails] AS D WHERE D.[Active] = 1
                              GROUP BY D.[HotelID], D.[Date] HAVING COUNT(*) > 1) AS X) AS [DuplicateHotelDays]
FROM   [excursion].[Cocktails] AS C
WHERE  C.[Active] = 1;
GO
