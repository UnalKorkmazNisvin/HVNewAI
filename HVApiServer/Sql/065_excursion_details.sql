/* ============================================================================
   HappyVerse - [excursion].[ExcursionDetails]: Tur Detayları (turun hizmetleri; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-064 script'leri çalışmış olmalıdır.

   Ekran   : 10204 Tour Details, eski ekranın düzeninde dört tablo: turlar (common.Excursions 10402), seçili turun
             hizmetleri (ExcursionDetails; Sıra, Sayı, Gün, Varış Saati hücrede düzenlenir), hizmet kategorileri
             (10403 Restaurant, 10404 Gezilecek Yerler, 10409 Genel - Diğer) ve seçili kategorideki hizmetler
             ("Seçileni Ekle" tura ekler). Yetki [system].[EntityFormID]('ExcursionDetails', 0) = 10204.
   Yordamlar: [excursion].[GetExcursionDetailsList] (@View 0 hizmetler, 1 turlar, 2 kategorideki hizmetler,
             3 kategoriler), GetExcursionDetailsItem, CrudExcursionDetails (eski yordam tssystem / eski kolonları
             kullandığı için çalışmıyordu; yeni imzayla yeniden tanımlanır), [excursion].[GetEntityTypeCounts].
             [system].[GetEntityTypeCounts] excursion tablolarını [excursion].[GetEntityTypeCounts]'a devreder.
   Veri    : 458 satır (410 aktif, 217 tur). Types hep 101; Count ve Days hep 1; Time 1900-01-01 + saat (16:25 ya da
             12:00, aktarımın varsayılanı). Aktif satırlardan 111'inin turu, 78'inin hizmeti common.Excursions'ta yok
             (aktarılmayan ürün kartları); bu satırlar listede kodsuz görünür, silinmez.
   Caption : 'Enter the time as HH:MM.' ([Order] 1364, beklenen CaptionID 23728; dosyanın sonunda).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 062'deki liste + ExcursionDetails (065) satırı (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: excursion tablolarının aktif kayıt sayısı. ExcursionDetails tek satır (Type 0). Yetki
   istenmez (kart yetkisiz kullanıcıda zaten açılmaz). Bilinmeyen tablo için boş sonuç döner. Son tanım: Sql\065. */
-- excursion.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u için: tablonun türlere göre aktif kayıt sayıları (051'deki tanım + excursion dalı; Sql\065). */
-- system.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Hizmet kategorileri: ürün tipi (common.Excursions.CategoryID, ProductTypes seti) olarak tura eklenebilen
   hizmetler. 10402 Tours turun kendisidir. */
CREATE OR ALTER FUNCTION [excursion].[ServiceCategories]()
RETURNS TABLE
AS
RETURN
(
    SELECT V.[CategoryID], V.[Order]
    FROM   (VALUES (10403, 1),     -- Restaurant
                   (10404, 2),     -- Visiting Place
                   (10409, 3)      -- General - Other
           ) AS V ([CategoryID], [Order])
);
GO

/* Tur Detayları ekranının listeleri. Yetki: 10204 Read (10444).
   @View = 0: aktif hizmet satırları; @ExcursionID > 0 ise o turun (sıra, hizmet adı sırasıyla).
          Kolonlar: DetailsID, Types, ExcursionID, ServiceID, ServiceCode, ServiceName, ServiceCategoryID,
          CategoryName, Order, Count, Days, Time ('SS:DD'), Category, Level, Status.
   @View = 1: turlar (OwnerID, OwnerCode, OwnerName, RecordCount, ExcursionID): aktif Tours (10402) kartları ve
          hizmet satırı olan diğer numaralar (kartı aktarılmamış turlar adsız gelir).
   @View = 2: @CategoryID kategorisindeki aktif hizmet kartları (ServiceID, ServiceCode, ServiceName,
          ServiceCategoryID, IconID); @CategoryID <= 0 ise üç kategorinin tümü.
   @View = 3: hizmet kategorileri (CategoryID, CategoryCode, CategoryName, RecordCount = kategorideki kart sayısı).
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetExcursionDetailsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @ExcursionID int        = 0,
    @ServiceID   int        = 0,
    @CategoryID  int        = 0,
    @Status      smallint   = -1,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('ExcursionDetails', 0);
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
            SELECT D.[ExcursionID]
            FROM   [excursion].[ExcursionDetails] AS D
            WHERE  D.[Active] = 1
            AND    D.[ExcursionID] > 0
        )
        SELECT O.[ExcursionID] AS [OwnerID], ISNULL(E.[ExcursionCode], '') AS [OwnerCode],
               ISNULL(NULLIF(NT.TextUser, N''), ISNULL(NT.TextEN, N'')) AS [OwnerName],
               ISNULL(N.[RecordCount], 0) AS [RecordCount], O.[ExcursionID], ISNULL(E.[IconID], 0) AS [IconID]
        FROM   [Owners] AS O
               LEFT JOIN [common].[Excursions] AS E
                      ON  E.[ExcursionID] = O.[ExcursionID]
                      AND E.[Active] = 1
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS NT
               LEFT JOIN (SELECT D.[ExcursionID], COUNT(*) AS [RecordCount]
                          FROM   [excursion].[ExcursionDetails] AS D
                          WHERE  D.[Active] = 1
                          GROUP BY D.[ExcursionID]) AS N
                      ON  N.[ExcursionID] = O.[ExcursionID]
        ORDER BY IIF(E.[ExcursionID] IS NULL, 1, 0), NT.TextEN, O.[ExcursionID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 2
    BEGIN
        SELECT E.[ExcursionID] AS [ServiceID], E.[ExcursionCode] AS [ServiceCode],
               ISNULL(NULLIF(NT.TextUser, N''), NT.TextEN) AS [ServiceName], E.[CategoryID] AS [ServiceCategoryID],
               E.[IconID]
        FROM   [common].[Excursions] AS E
               INNER JOIN [excursion].[ServiceCategories]() AS SC
                       ON SC.[CategoryID] = E.[CategoryID]
               OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS NT
        WHERE  E.[Active] = 1
        AND    E.[Status] = 1
        AND    (ISNULL(@CategoryID, 0) <= 0 OR E.[CategoryID] = @CategoryID)
        ORDER BY NT.TextEN, E.[ExcursionID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    IF @View = 3
    BEGIN
        SELECT SC.[CategoryID], CAST(SC.[CategoryID] AS varchar(12)) AS [CategoryCode],
               ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CategoryName], ISNULL(N.[RecordCount], 0) AS [RecordCount],
               ISNULL(C.[IconID], 0) AS [IconID]
        FROM   [excursion].[ServiceCategories]() AS SC
               LEFT JOIN [system].[Captions] AS C
                      ON  C.[CaptionID] = SC.[CategoryID]
               OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS CT
               LEFT JOIN (SELECT E.[CategoryID], COUNT(*) AS [RecordCount]
                          FROM   [common].[Excursions] AS E
                          WHERE  E.[Active] = 1
                          AND    E.[Status] = 1
                          GROUP BY E.[CategoryID]) AS N
                      ON  N.[CategoryID] = SC.[CategoryID]
        ORDER BY SC.[Order];

        RETURN;
    END;

    SELECT D.[DetailsID], D.[Types], D.[ExcursionID], D.[ServiceID], ISNULL(S.[ExcursionCode], '') AS [ServiceCode],
           ISNULL(NULLIF(ST.TextUser, N''), ISNULL(ST.TextEN, N'')) AS [ServiceName],
           ISNULL(S.[CategoryID], 0) AS [ServiceCategoryID],
           ISNULL(NULLIF(CT.TextUser, N''), ISNULL(CT.TextEN, N'')) AS [CategoryName],
           D.[Order], D.[Count], D.[Days], CONVERT(varchar(5), D.[Time], 108) AS [Time], D.[Category], D.[Level],
           D.[Status]
    FROM   [excursion].[ExcursionDetails] AS D
           LEFT JOIN [common].[Excursions] AS S
                  ON  S.[ExcursionID] = D.[ServiceID]
                  AND S.[Active] = 1
           OUTER APPLY [system].[CaptionTexts](S.[ExcursionName], @Language) AS ST
           LEFT JOIN [system].[Captions] AS C
                  ON  C.[CaptionID] = S.[CategoryID]
           OUTER APPLY [system].[CaptionTexts](C.[CaptionName], @Language) AS CT
    WHERE  D.[Active] = 1
    AND    (ISNULL(@ExcursionID, 0) <= 0 OR D.[ExcursionID] = @ExcursionID)
    AND    (ISNULL(@ServiceID, 0) <= 0 OR D.[ServiceID] = @ServiceID)
    AND    (ISNULL(@Status, -1) < 0 OR D.[Status] = @Status)
    ORDER BY D.[ExcursionID], D.[Order], ST.TextEN, D.[DetailsID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetExcursionDetailsItem]
(
    @UserId    int,
    @DetailsID int,
    @Language  varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('ExcursionDetails', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT D.[DetailsID], D.[Types], D.[ExcursionID], D.[ServiceID], D.[Order], D.[Count], D.[Days],
           CONVERT(varchar(5), D.[Time], 108) AS [Time], D.[Details], D.[Category], D.[Level], D.[Status],
           D.[CreatedBy], D.[CreatedTerminal], D.[CreatedAt], D.[UpdatedBy], D.[UpdatedTerminal], D.[UpdatedAt]
    FROM   [excursion].[ExcursionDetails] AS D
    WHERE  D.[DetailsID] = @DetailsID
    AND    D.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Tour Details formu (10204; Create 10443, Update 10442, Delete 10441).
   - Kayıt tur (ExcursionID) + hizmettir (ServiceID): aktif kayıtlar arasında tekildir (409) ve güncellemede
     değiştirilemez (422).
   - Yeni kayıtta tur aktif bir Tours (10402) kartı, hizmet aktif bir Restaurant / Visiting Place / General - Other
     (10403 / 10404 / 10409) kartı olmalıdır (400).
   - Sıra, sayı ve gün eksi olamaz (400). Varış saati 'SS:DD' (00:00 - 23:59; 400); tabloda 1900-01-01 + saat
     olarak tutulur.
   - Yeni kayıtta: sıra boş / 0 ise turdaki en büyük sıra + 1; sayı ve gün boşsa 1; saat boşsa 00:00; Types 101.
   - UPDATE yalnızca gönderilen alanları değiştirir (NULL gelen alan kayıttaki değerini korur).
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [excursion].[CrudExcursionDetails]
(
    @DetailsID    int,
    @Types        smallint     = NULL,
    @ExcursionID  int          = NULL,
    @ServiceID    int          = NULL,
    @Order        smallint     = NULL,
    @Count        smallint     = NULL,
    @Days         smallint     = NULL,
    @Time         varchar(5)   = NULL,
    @Details      varchar(480) = NULL,
    @Category     tinyint      = NULL,
    @Level        tinyint      = NULL,
    @Status       tinyint      = NULL,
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
    DECLARE @RowTour    int;
    DECLARE @RowService int;
    DECLARE @TimeValue  time(0);
    DECLARE @TimeStored datetime;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        -- Güncellemede gönderilmeyen (NULL) alanlar kaydın değerleriyle doldurulur: tablo ekranı yalnızca
        -- düzenlediği alanı gönderir.
        IF @Request = 'UPDATE'
        BEGIN
            SELECT @Found       = 1,
                   @Types       = ISNULL(@Types, X.[Types]),
                   @ExcursionID = ISNULL(@ExcursionID, X.[ExcursionID]),
                   @ServiceID   = ISNULL(@ServiceID, X.[ServiceID]),
                   @Order       = ISNULL(@Order, X.[Order]),
                   @Count       = ISNULL(@Count, X.[Count]),
                   @Days        = ISNULL(@Days, X.[Days]),
                   @Time        = ISNULL(@Time, CONVERT(varchar(5), X.[Time], 108)),
                   @Details     = ISNULL(@Details, X.[Details]),
                   @Category    = ISNULL(@Category, X.[Category]),
                   @Level       = ISNULL(@Level, X.[Level]),
                   @Status      = ISNULL(@Status, X.[Status])
            FROM   [excursion].[ExcursionDetails] AS X
            WHERE  X.[DetailsID] = @DetailsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @Found = 0;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            SELECT @Types       = ISNULL(NULLIF(@Types, 0), 101),
                   @ExcursionID = ISNULL(@ExcursionID, 0),
                   @ServiceID   = ISNULL(@ServiceID, 0),
                   @Order       = ISNULL(@Order, 0),
                   @Count       = ISNULL(@Count, 1),
                   @Days        = ISNULL(@Days, 1),
                   @Time        = LTRIM(RTRIM(ISNULL(@Time, ''))),
                   @Details     = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Category    = ISNULL(@Category, 1),
                   @Level       = ISNULL(@Level, 1),
                   @Status      = ISNULL(@Status, 1);

            IF @ExcursionID <= 0 OR @ServiceID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The tour and the service are required.';

            IF @Order < 0 OR @Count < 0 OR @Days < 0
                EXECUTE [system].[RaiseError] 400, 0, N'Order, count and days cannot be negative.';

            IF @Time = ''
                SET @Time = '00:00';
            SET @TimeValue = IIF(@Time LIKE '[0-2][0-9]:[0-5][0-9]', TRY_CONVERT(time(0), @Time), NULL);
            IF @TimeValue IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The time must be in HH:MM format.';
            SET @TimeStored = CAST(@TimeValue AS datetime);   -- 1900-01-01 + saat
        END;

        -- Yetki: tek ekran (Tour Details, 10204).
        SET @FormID = [system].[EntityFormID]('ExcursionDetails', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowTour    = D.[ExcursionID],
                   @RowService = D.[ServiceID]
            FROM   [excursion].[ExcursionDetails] AS D WITH (UPDLOCK, ROWLOCK)
            WHERE  D.[DetailsID] = @DetailsID
            AND    D.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND (@ExcursionID <> @RowTour OR @ServiceID <> @RowService)
                EXECUTE [system].[RaiseError] 422, 0, N'The tour and the service of a record cannot be changed.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                           WHERE E.[ExcursionID] = @ExcursionID AND E.[CategoryID] = 10402 AND E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected tour is not valid.';

            IF NOT EXISTS (SELECT 1
                           FROM   [common].[Excursions] AS E
                                  INNER JOIN [excursion].[ServiceCategories]() AS SC
                                          ON SC.[CategoryID] = E.[CategoryID]
                           WHERE  E.[ExcursionID] = @ServiceID
                           AND    E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected service is not valid.';

            -- Tur + hizmet tekildir. HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı satırı ekleyemez.
            IF EXISTS (SELECT 1
                       FROM   [excursion].[ExcursionDetails] AS D WITH (UPDLOCK, HOLDLOCK)
                       WHERE  D.[Active]      = 1
                       AND    D.[ExcursionID] = @ExcursionID
                       AND    D.[ServiceID]   = @ServiceID)
                EXECUTE [system].[RaiseError] 409, 0, N'This service is already in the tour.';

            IF @Order = 0
                SET @Order = ISNULL((SELECT MAX(D.[Order])
                                     FROM   [excursion].[ExcursionDetails] AS D
                                     WHERE  D.[Active] = 1
                                     AND    D.[ExcursionID] = @ExcursionID), 0) + 1;

            SET @DetailsID = NEXT VALUE FOR [excursion].[DetailsID];

            INSERT INTO [excursion].[ExcursionDetails]
                ([DetailsID], [Types], [ExcursionID], [ServiceID], [Order], [Count], [Days], [Time], [Details],
                 [Category], [Level], [Status], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@DetailsID, @Types, @ExcursionID, @ServiceID, @Order, @Count, @Days, @TimeStored, @Details,
                 @Category, @Level, @Status, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [excursion].[ExcursionDetails]
            SET    [Types]           = @Types,
                   [Order]           = @Order,
                   [Count]           = @Count,
                   [Days]            = @Days,
                   [Time]            = @TimeStored,
                   [Details]         = @Details,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [DetailsID] = @DetailsID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [excursion].[ExcursionDetails]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [DetailsID] = @DetailsID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @DetailsID AS ItemID, 1 AS RequestResult;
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

/* Tur listesinde ve hizmet listesinde tur / hizmet numarasıyla süzme. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[ExcursionDetails]') AND [name] = N'IX_ExcursionDetails_Excursion')
    CREATE NONCLUSTERED INDEX [IX_ExcursionDetails_Excursion]
        ON [excursion].[ExcursionDetails] ([ExcursionID], [Active])
        INCLUDE ([ServiceID], [Order]);
GO

/* Kontrol: yetki eşlemesi (beklenen 10204), aktif satır, tur sayısı ve kartı bulunmayan tur / hizmet sayısı. */
SELECT [system].[EntityFormID]('ExcursionDetails', 0) AS [FormID],
       COUNT(*) AS [ActiveRows],
       COUNT(DISTINCT D.[ExcursionID]) AS [Tours],
       SUM(IIF(T.[ExcursionID] IS NULL, 1, 0)) AS [RowsWithoutTourCard],
       SUM(IIF(S.[ExcursionID] IS NULL, 1, 0)) AS [RowsWithoutServiceCard]
FROM   [excursion].[ExcursionDetails] AS D
       LEFT JOIN [common].[Excursions] AS T
              ON  T.[ExcursionID] = D.[ExcursionID]
              AND T.[Active] = 1
       LEFT JOIN [common].[Excursions] AS S
              ON  S.[ExcursionID] = D.[ServiceID]
              AND S.[Active] = 1
WHERE  D.[Active] = 1;
GO

/* Caption: Tur Detayları ekranının saat uyarısı. [Group] 1003, [Lines] 1003, [Order] 1364; bu script'ten önce
   başka caption eklenmediyse CaptionID 23728 olur (fTourDetails C_CAP_INVALID_CLOCK). Tekrar çalıştırılabilir. */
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
                (1364, N'Enter the time as HH:MM.', N'Saati SS:DD biçiminde girin.')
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
    AND    [Order] = 1364
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

-- Denetim: beklenen CaptionID 23728. Farklıysa fTourDetails içindeki C_CAP_INVALID_CLOCK güncellenmelidir.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1003
AND    C.[Lines] = 1003
AND    C.[Order] = 1364;
GO
