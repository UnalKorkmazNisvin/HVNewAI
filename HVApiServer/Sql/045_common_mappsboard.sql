/* ============================================================================
   HappyVerse - [common].[MappsBoard]: pansiyon tiplerinin operatörlerdeki kodları (Code Mappings; 05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-019, 043 ve 044 script'leri çalışmış olmalıdır.

   Yordamlar: GetMappsBoardMatrix (pansiyon tipi x operatör), CrudMappsBoard.
   Anahtar : [MappsID]; yeni numara [common].[MappsBoardID] sequence'inden alınır.
             Tablonun birincil anahtarı (OperatorID, HotelID, SeasonID, BoardID). Ekran genel kodları yazar
             (HotelID = 0, SeasonID = 0); otele / sezona özel kod yordamla yazılabilir.
   Yetki   : form numarası [system].[EntityFormID]('MappsBoard', 0) = Code Mappings 10185 (sabit eşleme,
             Sql\047; [system].[EntityForms] kullanılmaz). Liste Read (10444) ister.
   Kod     : [MappingCode] tek koddur (varchar(6)); kırpılarak yazılır. [BoardCode] / [BoardNextCode]
             pansiyon tipinin (Commons 1151) kodundan kopyalanır.
   Kurallar: eski [tscommon].[tspCrudMappsBoard] yordamından taşındı (CREATE / UPDATE / DELETE, silme Active = 9).
             Tablo boş başlar (kullanıcı, 05.12.2026). Eskiden farklı (kullanıcı onayı bekliyor):
             - CREATE aynı dörtlü varsa (silinmiş olsa da) onu günceller (043 / 044 ile aynı kural).
             - Operatör, pansiyon tipi, otel (0 değilse) ve sezon (0 değilse) geçerli olmalıdır (400).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Pansiyon tipi x operatör matrisi. Satır türleri (kolonlar 043 ile aynıdır):
   - RowKind = 0: sütun olacak operatörler (aktif ve IsIntegrated = 1 ya da aktif otel / oda / pansiyon eşleşmesi
     olan);
   - RowKind = 1: pansiyon tipleri (Commons 1151; RowID = BoardID, sıra Order) ve [Mapps] alanında @HotelID /
     @SeasonID için eşleşmeleri (0 = genel). */
CREATE OR ALTER PROCEDURE [common].[GetMappsBoardMatrix]
(
    @UserId   int,
    @Language varchar(3),
    @HotelID  int = 0,
    @SeasonID int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('MappsBoard', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    -- Pansiyon tipleri [system].[Commons] tablosunda bu türdedir.
    DECLARE @BoardType int = 1151;

    SET @HotelID  = ISNULL(@HotelID, 0);
    SET @SeasonID = ISNULL(@SeasonID, 0);

    CREATE TABLE #Ops
    (
        [OperatorID]   int          NOT NULL PRIMARY KEY,
        [OperatorCode] nvarchar(14) NULL,
        [Order]        smallint     NOT NULL
    );

    INSERT INTO #Ops ([OperatorID], [OperatorCode], [Order])
    SELECT O.[OperatorID], O.[OperatorCode], O.[Order]
    FROM   [common].[Operators] AS O
    WHERE  O.[Active] = 1
    AND   (O.[IsIntegrated] = 1
           OR EXISTS (SELECT 1
                      FROM   [common].[MappsBoard] AS M
                      WHERE  M.[OperatorID] = O.[OperatorID]
                      AND    M.[Active] = 1)
           OR EXISTS (SELECT 1
                      FROM   [common].[MappsRoom] AS M
                      WHERE  M.[OperatorID] = O.[OperatorID]
                      AND    M.[Active] = 1)
           OR EXISTS (SELECT 1
                      FROM   [common].[MappsHotel] AS M
                      WHERE  M.[OperatorID] = O.[OperatorID]
                      AND    M.[Active] = 1));

    SELECT CAST(0 AS int) AS [RowKind], CAST(0 AS int) AS [RowID], CAST(N'' AS nvarchar(40)) AS [RowCode],
           CAST(N'' AS nvarchar(400)) AS [RowName], CAST(N'' AS nvarchar(400)) AS [RowNameUser], O.[OperatorID],
           O.[OperatorCode], CAST(NULL AS nvarchar(max)) AS [Mapps], CAST(O.[Order] AS int) AS [SortOrder]
    FROM   #Ops AS O
    UNION ALL
    SELECT CAST(1 AS int), C.[CommonID], CAST(C.[CommonCode] AS nvarchar(40)), CN.TextEN, CN.TextUser, CAST(0 AS int),
           CAST(N'' AS nvarchar(14)),
           (SELECT M.[OperatorID], M.[MappsID], M.[MappingCode]
            FROM   [common].[MappsBoard] AS M
                   INNER JOIN #Ops AS O
                           ON O.[OperatorID] = M.[OperatorID]
            WHERE  M.[BoardID] = C.[CommonID]
            AND    M.[HotelID] = @HotelID
            AND    M.[SeasonID] = @SeasonID
            AND    M.[Active] = 1
            FOR JSON PATH),
           CAST(C.[Order] AS int)
    FROM   [system].[Commons] AS C
           CROSS APPLY [system].[CaptionTexts](C.[CommonName], @Language) AS CN
    WHERE  C.[CommonType] = @BoardType
    AND    C.[Active] = 1
    ORDER BY [RowKind], [SortOrder], [OperatorCode], [RowName], [RowID]
    OPTION (RECOMPILE);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: MappsBoard formu (Create 10443, Update 10442, Delete 10441).
   - CREATE: aynı operatör + otel + sezon + pansiyon satırı varsa o güncellenir, silinmişse canlandırılır.
   - UPDATE: operatör, otel, sezon ve pansiyon tipi değiştirilemez (422); kod ve diğer alanlar yazılır.
   - Kod boş olamaz (400); silmek için DELETE gönderilir.
   - Gönderilmeyen (NULL) alanlarda kayıttaki değer korunur.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudMappsBoard]
(
    @MappsID      int,
    @OperatorID   int          = NULL,
    @HotelID      int          = NULL,
    @SeasonID     int          = NULL,
    @BoardID      int          = NULL,
    @BoardNext    int          = NULL,
    @MappingCode  varchar(6)   = NULL,
    @ReferenceID  int          = NULL,
    @Details      varchar(480) = NULL,
    @DateFrom     date         = NULL,
    @DateTo       date         = NULL,
    @Category     tinyint      = NULL,
    @Level        tinyint      = NULL,
    @Status       tinyint      = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(10)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int = [system].[EntityFormID]('MappsBoard', 0);
    DECLARE @Found      bit = 0;
    DECLARE @RowOp      int;
    DECLARE @RowHotel   int;
    DECLARE @RowSeason  int;
    DECLARE @RowBoard   int;
    DECLARE @BoardCode  varchar(6);
    DECLARE @NextCode   varchar(6);
    -- Pansiyon tipleri ve sezonlar [system].[Commons] tablosunda bu türlerdedir.
    DECLARE @BoardType  int = 1151;
    DECLARE @SeasonType int = 1197;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    BEGIN TRY
        SET @MappingCode = LTRIM(RTRIM(ISNULL(@MappingCode, '')));

        IF @Request <> 'DELETE' AND @MappingCode = ''
            EXECUTE [system].[RaiseError] 400, 0, N'The mapping code is required.';

        IF @Details IS NOT NULL AND @Details <> '' AND ISJSON(@Details) = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The details are not valid JSON.';

        IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
            EXECUTE [system].[RaiseError] 400, 0, N'The end date must be on or after the start date.';

        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            SET @HotelID  = ISNULL(@HotelID, 0);
            SET @SeasonID = ISNULL(@SeasonID, 0);

            -- Aynı dörtlü (silinmiş olsa da) birincil anahtarı tutar: varsa onu kullan.
            SELECT @Found   = 1,
                   @MappsID = M.[MappsID]
            FROM   [common].[MappsBoard] AS M WITH (UPDLOCK, HOLDLOCK)
            WHERE  M.[OperatorID] = @OperatorID
            AND    M.[HotelID] = @HotelID
            AND    M.[SeasonID] = @SeasonID
            AND    M.[BoardID] = @BoardID;
        END
        ELSE
        BEGIN
            SELECT @Found     = 1,
                   @RowOp     = M.[OperatorID],
                   @RowHotel  = M.[HotelID],
                   @RowSeason = M.[SeasonID],
                   @RowBoard  = M.[BoardID]
            FROM   [common].[MappsBoard] AS M WITH (UPDLOCK, ROWLOCK)
            WHERE  M.[MappsID] = @MappsID
            AND    M.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE'
               AND (ISNULL(NULLIF(@OperatorID, 0), @RowOp) <> @RowOp
                    OR ISNULL(@HotelID, @RowHotel) <> @RowHotel
                    OR ISNULL(@SeasonID, @RowSeason) <> @RowSeason
                    OR ISNULL(NULLIF(@BoardID, 0), @RowBoard) <> @RowBoard)
                EXECUTE [system].[RaiseError] 422, 0,
                        N'The operator, hotel, season or board of a mapping cannot be changed.';

            SET @OperatorID = @RowOp;
            SET @HotelID    = @RowHotel;
            SET @SeasonID   = @RowSeason;
            SET @BoardID    = @RowBoard;
        END;

        IF @Request = 'DELETE'
        BEGIN
            UPDATE [common].[MappsBoard]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [MappsID] = @MappsID;
        END
        ELSE
        BEGIN
            IF NOT EXISTS (SELECT 1
                           FROM   [common].[Operators] AS O
                           WHERE  O.[OperatorID] = @OperatorID
                           AND    O.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';

            SELECT @BoardCode = LEFT(C.[CommonCode], 6)
            FROM   [system].[Commons] AS C
            WHERE  C.[CommonID] = @BoardID
            AND    C.[CommonType] = @BoardType
            AND    C.[Active] = 1;

            IF @BoardCode IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The board is not valid.';

            IF ISNULL(@BoardNext, 0) > 0
            BEGIN
                SELECT @NextCode = LEFT(C.[CommonCode], 6)
                FROM   [system].[Commons] AS C
                WHERE  C.[CommonID] = @BoardNext
                AND    C.[CommonType] = @BoardType
                AND    C.[Active] = 1;

                IF @NextCode IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The next board is not valid.';
            END;

            IF @HotelID <> 0
               AND NOT EXISTS (SELECT 1
                               FROM   [common].[Hotels] AS H
                               WHERE  H.[HotelID] = @HotelID
                               AND    H.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The hotel is not valid.';

            IF @SeasonID <> 0
               AND NOT EXISTS (SELECT 1
                               FROM   [system].[Commons] AS C
                               WHERE  C.[CommonID] = @SeasonID
                               AND    C.[CommonType] = @SeasonType
                               AND    C.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The season is not valid.';

            IF @Found = 0
            BEGIN
                SET @MappsID = NEXT VALUE FOR [common].[MappsBoardID];

                -- Tarihler gönderilmezse tablonun varsayılanları yazılır.
                INSERT INTO [common].[MappsBoard]
                       ([MappsID], [OperatorID], [HotelID], [SeasonID], [BoardID], [BoardNext], [MappingCode],
                        [BoardCode], [BoardNextCode], [ReferenceID], [Details], [Category], [Level], [Status],
                        [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
                VALUES (@MappsID, @OperatorID, @HotelID, @SeasonID, @BoardID, ISNULL(@BoardNext, 0), @MappingCode,
                        @BoardCode, ISNULL(@NextCode, ''), ISNULL(@ReferenceID, 0), ISNULL(@Details, ''),
                        ISNULL(@Category, 1), ISNULL(@Level, 1), ISNULL(@Status, 1), 1, @UserId, @UserTerminal,
                        SYSUTCDATETIME(), '');

                IF @DateFrom IS NOT NULL OR @DateTo IS NOT NULL
                    UPDATE [common].[MappsBoard]
                    SET    [DateFrom] = ISNULL(@DateFrom, [DateFrom]),
                           [DateTo]   = ISNULL(@DateTo, [DateTo])
                    WHERE  [MappsID] = @MappsID;
            END
            ELSE
            BEGIN
                UPDATE [common].[MappsBoard]
                SET    [MappingCode]     = @MappingCode,
                       [BoardCode]       = @BoardCode,
                       [BoardNext]       = ISNULL(@BoardNext, [BoardNext]),
                       [BoardNextCode]   = CASE WHEN @BoardNext IS NULL THEN [BoardNextCode]
                                                ELSE ISNULL(@NextCode, '') END,
                       [ReferenceID]     = ISNULL(@ReferenceID, [ReferenceID]),
                       [Details]         = ISNULL(@Details, [Details]),
                       [DateFrom]        = ISNULL(@DateFrom, [DateFrom]),
                       [DateTo]          = ISNULL(@DateTo, [DateTo]),
                       [Category]        = ISNULL(@Category, [Category]),
                       [Level]           = ISNULL(@Level, [Level]),
                       [Status]          = ISNULL(@Status, [Status]),
                       [Active]          = 1,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [MappsID] = @MappsID;
            END;
        END;

        COMMIT TRANSACTION;

        SELECT @MappsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor (kod en çok 6 karakter).
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

        -- 2627: aynı dörtlü aynı anda başka oturumda eklendi.
        IF ERROR_NUMBER() = 2627
            EXECUTE [system].[RaiseError] 409, 0, N'This board is already mapped for this operator.';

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
