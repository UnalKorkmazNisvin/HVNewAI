/* ============================================================================
   HappyVerse - [common].[MappsRoom]: odaların operatörlerdeki kodları (Hotel Room Mappings; 05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-019, 039 ve 043 script'leri çalışmış olmalıdır.

   Yordamlar: GetMappsRoomMatrix (seçilen otelin odaları x operatör, sezon bazında), CrudMappsRoom.
   Anahtar : [MappsID]; yeni numara [common].[MappsRoomID] sequence'inden alınır.
             Tablonun birincil anahtarı (OperatorID, HotelID, SeasonID, RoomID): bir odanın bir operatörde, bir
             sezonda tek kayıt satırı olur. SeasonID: Commons 1197 (S2023 ...); 0 = sezondan bağımsız (genel).
   Yetki   : form numarası [system].[EntityFormID]('MappsRoom', 0) = Hotel Room Mappings 10187 (sabit
             eşleme, Sql\047; [system].[EntityForms] kullanılmaz; 046 form kaydını açar). Liste
             Read (10444) ister. 10196 "Room Mappings" Roundtrips grubundadır, bu ekran için değildir.
   Kod     : [MappingCode] 043'teki gibi ';' ile biten kod listesidir ("DBLSV;DZM;"). Aktarılan veri
             (05.12.2026: 35.143 satır) bu biçimdedir; yazarken kodlar kırpılır, boşlar atılır.
   Kurallar: eski [tscommon].[tspCrudMappsRoom] yordamından taşındı:
             - CREATE aynı operatör + otel + sezon + oda için satır varsa (silinmiş olsa da) onu günceller ve
               canlandırır (birincil anahtar çakışmasın diye; eski yordamdaki 2026-08 kararı).
             - Silme kaydı silinmiş işaretler (Active = 9) ve denetim kolonlarını yazar.
             - [HotelCode] / [RoomName] otel ve odadan kopyalanır (gösterim alanları); [RoomCode] odanın kodudur
               (aktarılan odalarda DBL / FAM ..., yeni odalarda RoomID; 039 kuralı). Kolon bu script'te
               varchar(20)'ye genişletilir.
             - [Staging] / [Prod] ve OTB alanları (Capacity, ConfigOcc, PaxOcc ...) bu yordamla yazılmaz.
             Taşınmayan: kontratın oda kodlarının (HAPPYCONTRACTS RoomShares) güncellenmesi; kontrat veritabanı
             yeni sistemde henüz yok.
             Eskiden farklı (kullanıcı onayı bekliyor):
             - Otel, oda, operatör ve sezon geçerli olmalıdır (400); oda o otelin olmalıdır (422).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [RoomCode] odanın kodunun kopyasıdır; oda kodu 20 karaktere kadar çıkabildiği için varchar(10) -> varchar(20)
   (kullanıcı onayı 05.12.2026). Tablo sistem sürümlüdür: değişiklik tarihçe tablosuna da kendiliğinden geçer.
   Yalnızca uzunluk değiştiği için varsayılan (DEFAULT) kısıtı engel olmaz. Tekrar çalıştırılabilir. */
IF EXISTS (SELECT 1
           FROM   sys.columns AS C
           WHERE  C.[object_id] = OBJECT_ID(N'[common].[MappsRoom]')
           AND    C.[name] = N'RoomCode'
           AND    C.[max_length] < 20)
    ALTER TABLE [common].[MappsRoom] ALTER COLUMN [RoomCode] varchar(20) NULL;
GO

/* Oda eşleştirme matrisi. Satır türleri (istemci çevirir; kolonlar 043 ile aynıdır):
   - RowKind = 0: sütun olacak operatörler (aktif ve IsIntegrated = 1 ya da aktif otel / oda eşleşmesi olan);
   - RowKind = 1: @HotelID otelinin aktif odaları (RowID = RoomID, RowCode = RoomCode, sıra Order) ve [Mapps]
     alanında @SeasonID sezonundaki eşleşmeleri ([{"OperatorID":..,"MappsID":..,"MappingCode":".."}]);
   - RowKind = 2: sezonlar (Commons 1197, en yenisi önce; RowID = SeasonID);
   - RowKind = 3: odası olan aktif oteller (otel seçimi için); yalnızca @HotelID <= 0 iken döner. */
CREATE OR ALTER PROCEDURE [common].[GetMappsRoomMatrix]
(
    @UserId   int,
    @Language varchar(3),
    @HotelID  int = 0,
    @SeasonID int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('MappsRoom', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    -- Sezonlar [system].[Commons] tablosunda bu türdedir.
    DECLARE @SeasonType int = 1197;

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
    SELECT CAST(1 AS int), R.[RoomID], CAST(R.[RoomCode] AS nvarchar(40)), RN.TextEN, RN.TextUser, CAST(0 AS int),
           CAST(N'' AS nvarchar(14)),
           (SELECT M.[OperatorID], M.[MappsID], M.[MappingCode]
            FROM   [common].[MappsRoom] AS M
                   INNER JOIN #Ops AS O
                           ON O.[OperatorID] = M.[OperatorID]
            WHERE  M.[HotelID] = R.[HotelID]
            AND    M.[RoomID] = R.[RoomID]
            AND    M.[SeasonID] = @SeasonID
            AND    M.[Active] = 1
            FOR JSON PATH),
           CAST(R.[Order] AS int)
    FROM   [common].[Rooms] AS R
           CROSS APPLY [system].[CaptionTexts](R.[RoomName], @Language) AS RN
    WHERE  @HotelID > 0
    AND    R.[HotelID] = @HotelID
    AND    R.[Active] = 1
    UNION ALL
    SELECT CAST(2 AS int), C.[CommonID], CAST(C.[CommonCode] AS nvarchar(40)), CN.TextEN, CN.TextUser, CAST(0 AS int),
           CAST(N'' AS nvarchar(14)), CAST(NULL AS nvarchar(max)), -C.[CommonID]
    FROM   [system].[Commons] AS C
           CROSS APPLY [system].[CaptionTexts](C.[CommonName], @Language) AS CN
    WHERE  C.[CommonType] = @SeasonType
    AND    C.[Active] = 1
    UNION ALL
    SELECT CAST(3 AS int), H.[HotelID], CAST(H.[HotelCode] AS nvarchar(40)), HN.TextEN, HN.TextUser, CAST(0 AS int),
           CAST(N'' AS nvarchar(14)), CAST(NULL AS nvarchar(max)), CAST(0 AS int)
    FROM   [common].[Hotels] AS H
           CROSS APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
    WHERE  @HotelID <= 0
    AND    H.[Active] = 1
    AND    H.[Category] = 1
    AND    EXISTS (SELECT 1
                   FROM   [common].[Rooms] AS R
                   WHERE  R.[HotelID] = H.[HotelID]
                   AND    R.[Active] = 1)
    ORDER BY [RowKind], [SortOrder], [OperatorCode], [RowName], [RowID]
    OPTION (RECOMPILE);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: MappsRoom formu (Create 10443, Update 10442, Delete 10441).
   - CREATE: aynı operatör + otel + sezon + oda satırı varsa o güncellenir, silinmişse canlandırılır.
   - UPDATE: operatör, otel, sezon ve oda değiştirilemez (422); kod ve diğer alanlar yazılır.
   - Kod boş olamaz (400); silmek için DELETE gönderilir. HotelID gönderilmezse odanın oteli alınır.
   - Gönderilmeyen (NULL) alanlarda kayıttaki değer korunur.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudMappsRoom]
(
    @MappsID      int,
    @OperatorID   int          = NULL,
    @HotelID      int          = NULL,
    @SeasonID     int          = NULL,
    @RoomID       int          = NULL,
    @MappingCode  varchar(60)  = NULL,
    @MappingNext  varchar(60)  = NULL,
    @ReferenceID  int          = NULL,
    @Details      varchar(480) = NULL,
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
    DECLARE @FormID     int = [system].[EntityFormID]('MappsRoom', 0);
    DECLARE @Found      bit = 0;
    DECLARE @RowOp      int;
    DECLARE @RowHotel   int;
    DECLARE @RowSeason  int;
    DECLARE @RowRoom    int;
    DECLARE @RoomHotel  int;
    DECLARE @RoomCode   nvarchar(20);
    DECLARE @RoomName   nvarchar(400);
    DECLARE @HotelCode  varchar(40);
    -- Sezonlar [system].[Commons] tablosunda bu türdedir.
    DECLARE @SeasonType int = 1197;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    BEGIN TRY
        -- Kod listesi: kodlar kırpılır, boşlar atılır, her kod ';' ile biter (aktarılan verinin biçimi).
        SET @MappingCode = (SELECT STRING_AGG(LTRIM(RTRIM(S.[value])), ';') WITHIN GROUP (ORDER BY S.[ordinal])
                            FROM   STRING_SPLIT(ISNULL(@MappingCode, ''), ';', 1) AS S
                            WHERE  LTRIM(RTRIM(S.[value])) <> '');
        SET @MappingCode = ISNULL(@MappingCode + ';', '');

        IF @Request <> 'DELETE' AND @MappingCode = ''
            EXECUTE [system].[RaiseError] 400, 0, N'The mapping code is required.';

        IF @Details IS NOT NULL AND @Details <> '' AND ISJSON(@Details) = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The details are not valid JSON.';

        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            SELECT @RoomHotel = R.[HotelID]
            FROM   [common].[Rooms] AS R
            WHERE  R.[RoomID] = @RoomID
            AND    R.[Active] = 1;

            IF @RoomHotel IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The room is not valid.';

            IF ISNULL(@HotelID, 0) > 0 AND @HotelID <> @RoomHotel
                EXECUTE [system].[RaiseError] 422, 0, N'The room does not belong to this hotel.';

            SET @HotelID  = @RoomHotel;
            SET @SeasonID = ISNULL(@SeasonID, 0);

            -- Aynı dörtlü (silinmiş olsa da) birincil anahtarı tutar: varsa onu kullan.
            SELECT @Found   = 1,
                   @MappsID = M.[MappsID]
            FROM   [common].[MappsRoom] AS M WITH (UPDLOCK, HOLDLOCK)
            WHERE  M.[OperatorID] = @OperatorID
            AND    M.[HotelID] = @HotelID
            AND    M.[SeasonID] = @SeasonID
            AND    M.[RoomID] = @RoomID;
        END
        ELSE
        BEGIN
            SELECT @Found     = 1,
                   @RowOp     = M.[OperatorID],
                   @RowHotel  = M.[HotelID],
                   @RowSeason = M.[SeasonID],
                   @RowRoom   = M.[RoomID]
            FROM   [common].[MappsRoom] AS M WITH (UPDLOCK, ROWLOCK)
            WHERE  M.[MappsID] = @MappsID
            AND    M.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE'
               AND (ISNULL(NULLIF(@OperatorID, 0), @RowOp) <> @RowOp
                    OR ISNULL(NULLIF(@HotelID, 0), @RowHotel) <> @RowHotel
                    OR ISNULL(@SeasonID, @RowSeason) <> @RowSeason
                    OR ISNULL(NULLIF(@RoomID, 0), @RowRoom) <> @RowRoom)
                EXECUTE [system].[RaiseError] 422, 0,
                        N'The operator, hotel, season or room of a mapping cannot be changed.';

            SET @OperatorID = @RowOp;
            SET @HotelID    = @RowHotel;
            SET @SeasonID   = @RowSeason;
            SET @RoomID     = @RowRoom;
        END;

        IF @Request = 'DELETE'
        BEGIN
            UPDATE [common].[MappsRoom]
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

            IF @SeasonID <> 0
               AND NOT EXISTS (SELECT 1
                               FROM   [system].[Commons] AS C
                               WHERE  C.[CommonID] = @SeasonID
                               AND    C.[CommonType] = @SeasonType
                               AND    C.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The season is not valid.';

            -- Gösterim kopyaları: otel kodu, oda kodu ve odanın İngilizce adı.
            SELECT @HotelCode = H.[HotelCode]
            FROM   [common].[Hotels] AS H
            WHERE  H.[HotelID] = @HotelID;

            SELECT @RoomCode = R.[RoomCode],
                   @RoomName = RN.TextEN
            FROM   [common].[Rooms] AS R
                   CROSS APPLY [system].[CaptionTexts](R.[RoomName], 'EN') AS RN
            WHERE  R.[RoomID] = @RoomID;

            IF @Found = 0
            BEGIN
                SET @MappsID = NEXT VALUE FOR [common].[MappsRoomID];

                INSERT INTO [common].[MappsRoom]
                       ([MappsID], [OperatorID], [HotelID], [SeasonID], [RoomID], [MappingCode], [MappingNext],
                        [RoomCode], [HotelCode], [RoomName], [ReferenceID], [Details], [Category], [Level], [Status],
                        [Active], [CreatedBy], [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
                VALUES (@MappsID, @OperatorID, @HotelID, @SeasonID, @RoomID, @MappingCode, ISNULL(@MappingNext, ''),
                        LEFT(ISNULL(@RoomCode, N''), 20), ISNULL(@HotelCode, ''), ISNULL(@RoomName, N''),
                        ISNULL(@ReferenceID, 0), ISNULL(@Details, ''), ISNULL(@Category, 1), ISNULL(@Level, 1),
                        ISNULL(@Status, 1), 1, @UserId, @UserTerminal, SYSUTCDATETIME(), '');
            END
            ELSE
            BEGIN
                UPDATE [common].[MappsRoom]
                SET    [MappingCode]     = @MappingCode,
                       [MappingNext]     = ISNULL(@MappingNext, [MappingNext]),
                       [RoomCode]        = LEFT(ISNULL(@RoomCode, N''), 20),
                       [HotelCode]       = ISNULL(@HotelCode, ''),
                       [RoomName]        = ISNULL(@RoomName, N''),
                       [ReferenceID]     = ISNULL(@ReferenceID, [ReferenceID]),
                       [Details]         = ISNULL(@Details, [Details]),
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

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

        -- 2627: aynı dörtlü aynı anda başka oturumda eklendi.
        IF ERROR_NUMBER() = 2627
            EXECUTE [system].[RaiseError] 409, 0, N'This room is already mapped for this operator and season.';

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

/* Sequence: aktarımdan sonra [common].[MappsRoomID] tablodaki en büyük numaranın gerisinde kalabilir.
   En büyük numaranın bir fazlasından başlatılır; sequence zaten ilerideyse dokunulmaz. */
DECLARE @NextMappsID bigint = (SELECT ISNULL(MAX(M.[MappsID]), 0) + 1 FROM [common].[MappsRoom] AS M);
DECLARE @SeqMappsID  bigint = (SELECT CAST(S.[current_value] AS bigint)
                               FROM   sys.sequences AS S
                               WHERE  S.[object_id] = OBJECT_ID(N'[common].[MappsRoomID]'));
IF @NextMappsID > @SeqMappsID
BEGIN
    DECLARE @SqlMappsID nvarchar(200) = N'ALTER SEQUENCE [common].[MappsRoomID] RESTART WITH '
                                        + CAST(@NextMappsID AS nvarchar(20)) + N';';
    EXECUTE sys.sp_executesql @SqlMappsID;
END;
GO
