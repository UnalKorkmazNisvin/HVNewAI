/* ============================================================================
   HappyVerse - [excursion].[Stops]: Satış Parametreleri (tur x gün satış durdurma; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-067 script'leri çalışmış olmalıdır.

   Ekran   : 10208 Sales Parameters, eski ekranın düzeninde: Başlama Tarihi, tur x 21 gün tablosu (yeşil: turun
             çalıştığı gün, kırmızı: satış durdurulmuş, boş: çalışmadığı gün; hücreye tıklamak satışı durdurur / açar),
             solda seçili turun "Haftanın günleri" ve Güncelle (kartın WeekDays alanı).
             Yetki [system].[EntityFormID]('Stops', 0) = 10208.
   Yordamlar: [excursion].[GetStopsList] (@View 0 tur x gün tablosu, 1 turun satırları), GetStopsItem, CrudStops
             (eski yordamlar tscommon / tssystem tablolarını ve eski kolonları kullandığı için çalışmıyordu; yeni imzayla
             yeniden tanımlanır; eski StopRanges isteğinin WHILE döngüleri STRING_AGG ile set-based yazıldı, eski
             CREATEUPDATE isteği CREATE'e taşındı), [excursion].[GetEntityTypeCounts] 'Stops' dalı.
   Veri    : 693 aktif satır (Types 101), 583'ü durdurulmuş (Status 1), 110'u yeniden açılmış (Status 0); tur + gün
             tekrarı yok, hepsinin kartı var. Kartların WeekDays alanı 202 turun hepsinde dolu.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 067'deki liste + Stops (068) satırı (06.12.2026).
   En yüksek numaralı tanım geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u: excursion tablolarının aktif kayıt sayısı. ExcursionDetails tek satır (Type 0; 065),
   PickUpTimes tür başına (101 / 103) ve toplam (066), GuideHotels Category başına ve toplam (067), Stops durum başına
   (0 açık, 1 durdurulmuş; Type = Status + 1) ve toplam (Type 0; 068). Son tanım: Sql\068. */
-- excursion.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Satış Parametreleri ekranının listeleri. Yetki: 10208 Read (10444).
   @View = 0: tur x gün tablosu. @DateFrom (boşsa bugün) ile başlayan @Days gün (1-62, varsayılan 21). Satır başına:
          OwnerID (ExcursionID), OwnerCode, OwnerName, WeekDays (kartın Commons $.WeekDays; Pazartesi ilk), DateFrom
          ('yyyy-mm-dd'), Cells (gün başına bir karakter: 3 satış durdurulmuş, 1 turun çalıştığı gün, 0 çalışmadığı
          gün), IconID. Turlar: aktif ve durumu açık Tours (10402) kartları ve aralıkta durdurulmuş günü olan diğer
          kartlar. @ExcursionID > 0 ise yalnızca o tur.
   @View = 1: @ExcursionID turunun satırları (StopsID, ExcursionID, Date, Status, UpdatedName, UpdatedAt), yeniden
          eskiye; @DateFrom verilmişse o tarihten sonrası.
   Adlar @Language dilinde (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [excursion].[GetStopsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @DateFrom    date       = NULL,
    @Days        smallint   = 21,
    @ExcursionID int        = 0,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Stops', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT S.[StopsID], S.[ExcursionID], CONVERT(varchar(10), S.[Date], 23) AS [Date], S.[Status],
               ISNULL(U.[FullName], N'') AS [UpdatedName],
               CONVERT(varchar(19), ISNULL(S.[UpdatedAt], S.[CreatedAt]), 120) AS [UpdatedAt]
        FROM   [excursion].[Stops] AS S
               LEFT JOIN [system].[Users] AS U
                      ON  U.[UsersID] = IIF(ISNULL(S.[UpdatedBy], 0) > 0, S.[UpdatedBy], S.[CreatedBy])
        WHERE  S.[Active] = 1
        AND    S.[ExcursionID] = @ExcursionID
        AND    (@DateFrom IS NULL OR S.[Date] >= @DateFrom)
        ORDER BY S.[Date] DESC, S.[StopsID]
        OPTION (RECOMPILE);

        RETURN;
    END;

    SET @DateFrom = ISNULL(@DateFrom, CAST(GETDATE() AS date));
    SET @Days     = IIF(ISNULL(@Days, 0) BETWEEN 1 AND 62, @Days, 21);

    DECLARE @DateTo date = DATEADD(DAY, @Days - 1, @DateFrom);

    WITH [Numbers] AS
    (
        SELECT TOP (@Days) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS int) AS [Offset]
        FROM   sys.all_objects
    ),
    [DateRange] AS
    (
        -- 1900-01-01 Pazartesi: gün numarası 1 = Pazartesi ... 7 = Pazar (DATEFIRST ayarından bağımsız).
        SELECT N.[Offset], DATEADD(DAY, N.[Offset], @DateFrom) AS [Date],
               DATEDIFF(DAY, '19000101', DATEADD(DAY, N.[Offset], @DateFrom)) % 7 + 1 AS [WeekDay]
        FROM   [Numbers] AS N
    ),
    [Tours] AS
    (
        SELECT E.[ExcursionID]
        FROM   [common].[Excursions] AS E
        WHERE  E.[Active] = 1
        AND    E.[CategoryID] = 10402
        AND    E.[Status] = 1
        UNION
        SELECT S.[ExcursionID]
        FROM   [excursion].[Stops] AS S
        WHERE  S.[Active] = 1
        AND    S.[Status] = 1
        AND    S.[Date] BETWEEN @DateFrom AND @DateTo
    )
    SELECT T.[ExcursionID] AS [OwnerID], ISNULL(E.[ExcursionCode], '') AS [OwnerCode],
           ISNULL(NULLIF(NT.TextUser, N''), ISNULL(NT.TextEN, N'')) AS [OwnerName],
           ISNULL(JSON_VALUE(CASE WHEN ISJSON(E.[Commons]) = 1 THEN E.[Commons] END, '$.WeekDays'), '') AS [WeekDays],
           CONVERT(varchar(10), @DateFrom, 23) AS [DateFrom],
           STRING_AGG(CASE WHEN S.[StopsID] IS NOT NULL THEN '3'
                           WHEN SUBSTRING(ISNULL(JSON_VALUE(CASE WHEN ISJSON(E.[Commons]) = 1 THEN E.[Commons] END,
                                                            '$.WeekDays'), ''), D.[WeekDay], 1) = '1' THEN '1'
                           ELSE '0' END, '') WITHIN GROUP (ORDER BY D.[Offset]) AS [Cells],
           ISNULL(E.[IconID], 0) AS [IconID]
    FROM   [Tours] AS T
           CROSS JOIN [DateRange] AS D
           LEFT JOIN [common].[Excursions] AS E
                  ON  E.[ExcursionID] = T.[ExcursionID]
                  AND E.[Active] = 1
           OUTER APPLY [system].[CaptionTexts](E.[ExcursionName], @Language) AS NT
           LEFT JOIN [excursion].[Stops] AS S
                  ON  S.[ExcursionID] = T.[ExcursionID]
                  AND S.[Date] = D.[Date]
                  AND S.[Active] = 1
                  AND S.[Status] = 1
    WHERE  (ISNULL(@ExcursionID, 0) <= 0 OR T.[ExcursionID] = @ExcursionID)
    GROUP BY T.[ExcursionID], E.[ExcursionCode], NT.TextUser, NT.TextEN, E.[Commons], E.[IconID]
    ORDER BY ISNULL(NULLIF(NT.TextUser, N''), ISNULL(NT.TextEN, N'')), T.[ExcursionID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları. Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [excursion].[GetStopsItem]
(
    @StopsID int,
    @UserId  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Stops', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT S.[StopsID], S.[Types], S.[ExcursionID], CONVERT(varchar(10), S.[Date], 23) AS [Date], S.[Details],
           S.[Category], S.[Level], S.[Status]
    FROM   [excursion].[Stops] AS S
    WHERE  S.[StopsID] = @StopsID
    AND    S.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Sales Parameters formu (10208; Create 10443, Update 10442, Delete 10441).
   CREATE, tur + gün (eski CREATEUPDATE): turun o günkü satırı yoksa eklenir (Status = @Status, boşsa 1 = durdur),
          varsa durumu @Status yapılır (boşsa tersine çevrilir: durdurulmuş açılır, açık durdurulur). Tur + gün tekildir.
          Tur aktif Tours (10402) kartı olmalıdır (400).
   CREATE, @WeekDays (gün verilmeden): turun çalıştığı günler kartın Commons $.WeekDays alanına yazılır (7 karakter,
          0 / 1, Pazartesi ilk; eski ekranın "Haftanın günleri / Güncelle" düğmesi). ItemID = 0.
   UPDATE: Status / Details (gönderilmeyenler korunur); tur ve gün değişmez (422). DELETE: Active = 9. */
CREATE OR ALTER PROCEDURE [excursion].[CrudStops]
(
    @StopsID      int,
    @ExcursionID  int          = NULL,
    @Date         date         = NULL,
    @Status       tinyint      = NULL,
    @WeekDays     varchar(7)   = NULL,
    @Details      varchar(480) = NULL,
    @Category     tinyint      = NULL,
    @Level        tinyint      = NULL,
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
    DECLARE @RowDate    date;
    DECLARE @RowStatus  tinyint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request = 'CREATE'
        BEGIN
            SET @ExcursionID = ISNULL(@ExcursionID, 0);

            IF @ExcursionID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'The tour is required.';

            IF @WeekDays IS NULL AND @Date IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The date or the week days are required.';

            IF @WeekDays IS NOT NULL AND @WeekDays NOT LIKE '[01][01][01][01][01][01][01]'
                EXECUTE [system].[RaiseError] 400, 0, N'The week days must be 7 characters of 0 and 1, Monday first.';

            IF @Status IS NOT NULL AND @Status NOT IN (0, 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The status must be 0 (open) or 1 (stopped).';
        END;

        IF @Request <> 'CREATE' AND NOT EXISTS (SELECT 1 FROM [excursion].[Stops] AS X
                                                WHERE X.[StopsID] = @StopsID AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        -- Yetki: tek ekran (Sales Parameters, 10208).
        SET @FormID = [system].[EntityFormID]('Stops', 0);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Excursions] AS E
                           WHERE E.[ExcursionID] = @ExcursionID AND E.[CategoryID] = 10402 AND E.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected tour is not valid.';

            IF @WeekDays IS NOT NULL
            BEGIN
                UPDATE [common].[Excursions]
                SET    [Commons]         = JSON_MODIFY(CASE WHEN ISJSON([Commons]) = 1 THEN [Commons] ELSE '{}' END,
                                                       '$.WeekDays', @WeekDays),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ExcursionID] = @ExcursionID
                AND    [Active] = 1;

                SET @StopsID = 0;
            END
            ELSE
            BEGIN
                SELECT @Found     = 1,
                       @StopsID   = X.[StopsID],
                       @RowStatus = X.[Status]
                FROM   [excursion].[Stops] AS X WITH (UPDLOCK, HOLDLOCK)
                WHERE  X.[Active] = 1
                AND    X.[Types] = 101
                AND    X.[ExcursionID] = @ExcursionID
                AND    X.[Date] = @Date;

                IF @Found = 0
                BEGIN
                    SET @StopsID = NEXT VALUE FOR [excursion].[StopsID];

                    INSERT INTO [excursion].[Stops]
                        ([StopsID], [Types], [ExcursionID], [Date], [Details], [Category], [Level], [Status], [Active],
                         [CreatedBy], [CreatedTerminal])
                    VALUES
                        (@StopsID, 101, @ExcursionID, @Date, ISNULL(@Details, '{}'), ISNULL(@Category, 0),
                         ISNULL(@Level, 1), ISNULL(@Status, 1), 1, @UserId, @UserTerminal);
                END
                ELSE
                    UPDATE [excursion].[Stops]
                    SET    [Status]          = ISNULL(@Status, IIF(@RowStatus = 1, 0, 1)),
                           [Details]         = ISNULL(@Details, [Details]),
                           [UpdatedBy]       = @UserId,
                           [UpdatedTerminal] = @UserTerminal,
                           [UpdatedAt]       = SYSUTCDATETIME()
                    WHERE  [StopsID] = @StopsID;
            END;
        END
        ELSE
        BEGIN
            SELECT @Found   = 1,
                   @RowTour = X.[ExcursionID],
                   @RowDate = X.[Date]
            FROM   [excursion].[Stops] AS X WITH (UPDLOCK, HOLDLOCK)
            WHERE  X.[StopsID] = @StopsID
            AND    X.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE'
            BEGIN
                IF ISNULL(@ExcursionID, @RowTour) <> @RowTour OR ISNULL(@Date, @RowDate) <> @RowDate
                    EXECUTE [system].[RaiseError] 422, 0, N'The tour and the date of a record cannot be changed.';

                IF @Status IS NOT NULL AND @Status NOT IN (0, 1)
                    EXECUTE [system].[RaiseError] 400, 0, N'The status must be 0 (open) or 1 (stopped).';

                UPDATE [excursion].[Stops]
                SET    [Status]          = ISNULL(@Status, [Status]),
                       [Details]         = ISNULL(@Details, [Details]),
                       [Category]        = ISNULL(@Category, [Category]),
                       [Level]           = ISNULL(@Level, [Level]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [StopsID] = @StopsID;
            END
            ELSE
                UPDATE [excursion].[Stops]
                SET    [Active]          = 9,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [StopsID] = @StopsID;
        END;

        COMMIT TRANSACTION;

        SELECT @StopsID AS ItemID, 1 AS RequestResult;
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

/* Tur + gün araması (ekranın tablosu ve CREATE'in tekillik denetimi). */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[excursion].[Stops]') AND [name] = N'IX_Stops_Date')
    CREATE NONCLUSTERED INDEX [IX_Stops_Date]
        ON [excursion].[Stops] ([Date], [ExcursionID], [Active])
        INCLUDE ([Status], [Types]);
GO

/* Kontrol: yetki eşlemesi (beklenen 10208) ve durum başına aktif satır / tur sayısı. */
SELECT [system].[EntityFormID]('Stops', 0) AS [FormID], S.[Status], COUNT(*) AS [ActiveRows],
       COUNT(DISTINCT S.[ExcursionID]) AS [Tours]
FROM   [excursion].[Stops] AS S
WHERE  S.[Active] = 1
GROUP BY S.[Status]
ORDER BY S.[Status];
GO
