/* ============================================================================
   HappyVerse - [common].[MappsHotel]: otellerin entegre operatörlerdeki kodları (Hotel Mappings; 05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-019 script'leri çalışmış olmalıdır.

   Yordamlar: GetMappsHotelMatrix (otel x operatör), GetMappsHotelList (düz liste), CrudMappsHotel.
   Anahtar : [MappsID]; yeni numara [common].[MappsHotelID] sequence'inden alınır.
             Tablonun birincil anahtarı (OperatorID, HotelID): bir otelin bir operatörde tek kodu olur.
   Yetki   : form numarası [system].[EntityFormID]('MappsHotel', 0) = Hotel Mappings 10186 (sabit eşleme,
             Sql\047; [system].[EntityForms] kullanılmaz). Liste Read (10444) ister.
   Kod     : [MappingCode] operatörün kod listesidir, her kod ';' ile biter ("AYTALY0142;", birden çok kod
             "A;B;"; ";" boş liste). Aktarılan veri bu biçimdedir (05.12.2026: 55.398 satırın 54.950'si).
             Yazarken kodlar kırpılır, boşlar atılır ve aynı biçimde (sonda ';') saklanır.
   Kurallar: eski [tscommon].[tspCrudMappsHotel] / [tspGetHotelMappsMatrix] yordamlarından taşındı:
             - Matris: aktif, Status = 1, Category = 1 oteller x operatörler. Eski süzgeç (IsIntegrated = 1 ve
               grup başı) aktarılan veride hiçbir operatör vermediği için (IsIntegrated hemen hepsinde 0, GroupCode
               grup kodu) sütunlar: aktif eşleşmesi olan ya da IsIntegrated = 1 olan aktif operatörler.
             - BranchID / ClassID gönderilmezse otelin değerleri yazılır.
             - GIATA operatörünün (OperatorCode = 'GTA') kodu otelin [GiataCode] alanına da yazılır;
               silme otelin GiataCode değerini temizlemez.
             - Silme kaydı silinmiş işaretler (Active = 9). Aynı operatör + otel için yeniden CREATE gelirse
               silinmiş satır canlandırılır (birincil anahtar çakışmasın diye; eski yordamdaki 2026-08 kararı).
             - Yeni kayıtta TypeID 0 gelirse 2031 yazılır (eski matrisin kullandığı tür).
             Eskiden farklı (kullanıcı onayı bekliyor):
             - Otel ve operatör aktif olmalıdır (400).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Otel x operatör matrisi. İki tür satır döner (istemci çevirir):
   - RowKind = 0: sütun olacak operatör (OperatorID, OperatorCode), operatör sırasıyla;
   - RowKind = 1: otel (RowID = HotelID, RowCode, RowName; ad sırasıyla) ve [Mapps] alanında eşleşmeleri
     ([{"OperatorID":..,"MappsID":..,"MappingCode":".."}]; eşleşmesi olmayan otelde NULL).
   Süzgeçler <= 0 ise tümü. @RegionID: otelin alt bölgesi ya da onun üst bölgesi. */
CREATE OR ALTER PROCEDURE [common].[GetMappsHotelMatrix]
(
    @UserId   int,
    @Language varchar(3),
    @HotelID  int = 0,
    @ClassID  int = 0,
    @BranchID int = 0,
    @RegionID int = 0,
    @GroupID  int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('MappsHotel', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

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
                      FROM   [common].[MappsHotel] AS M
                      WHERE  M.[OperatorID] = O.[OperatorID]
                      AND    M.[Active] = 1));

    SELECT CAST(0 AS int) AS [RowKind], CAST(0 AS int) AS [RowID], CAST('' AS varchar(40)) AS [RowCode],
           CAST(N'' AS nvarchar(400)) AS [RowName], CAST(N'' AS nvarchar(400)) AS [RowNameUser], O.[OperatorID],
           O.[OperatorCode], CAST(NULL AS nvarchar(max)) AS [Mapps], O.[Order] AS [SortOrder]
    FROM   #Ops AS O
    UNION ALL
    SELECT CAST(1 AS int), H.[HotelID], H.[HotelCode], HN.TextEN, HN.TextUser, CAST(0 AS int),
           CAST(N'' AS nvarchar(14)),
           (SELECT M.[OperatorID], M.[MappsID], M.[MappingCode]
            FROM   [common].[MappsHotel] AS M
                   INNER JOIN #Ops AS O
                           ON O.[OperatorID] = M.[OperatorID]
            WHERE  M.[HotelID] = H.[HotelID]
            AND    M.[Active] = 1
            FOR JSON PATH),
           CAST(0 AS smallint)
    FROM   [common].[Hotels] AS H
           CROSS APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Geographics] AS SG
                  ON SG.[GeographicID] = H.[SubRegionID]
    WHERE  H.[Active] = 1
    AND    H.[Status] = 1
    AND    H.[Category] = 1
    AND    (ISNULL(@HotelID, 0) <= 0 OR H.[HotelID] = @HotelID)
    AND    (ISNULL(@ClassID, 0) <= 0 OR H.[ClassID] = @ClassID)
    AND    (ISNULL(@BranchID, 0) <= 0 OR H.[BranchID] = @BranchID)
    AND    (ISNULL(@RegionID, 0) <= 0 OR SG.[UpperID] = @RegionID OR H.[SubRegionID] = @RegionID)
    AND    (ISNULL(@GroupID, 0) <= 0 OR H.[GroupID] = @GroupID)
    ORDER BY [RowKind], [SortOrder], [OperatorCode], [RowName], [RowID]
    OPTION (RECOMPILE);
END
GO

/* Aktif eşleşmeler, düz liste (operatör ya da otel ekranı için). Süzgeçler <= 0 ise tümü. */
CREATE OR ALTER PROCEDURE [common].[GetMappsHotelList]
(
    @UserId     int,
    @Language   varchar(3),
    @OperatorID int = 0,
    @HotelID    int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('MappsHotel', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT M.[MappsID], M.[OperatorID], O.[OperatorCode], ON_.TextEN AS [OperatorName], M.[HotelID],
           H.[HotelCode], HN.TextEN AS [HotelName], HN.TextUser AS [HotelNameUser], M.[TypeID],
           M.[MappingCode], M.[BranchID], M.[ClassID], M.[ReferenceID], M.[Level], M.[Status],
           M.[UpdatedBy], M.[UpdatedAt]
    FROM   [common].[MappsHotel] AS M
           LEFT JOIN [common].[Operators] AS O
                  ON O.[OperatorID] = M.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS ON_
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = M.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
    WHERE  M.[Active] = 1
    AND    (ISNULL(@OperatorID, 0) <= 0 OR M.[OperatorID] = @OperatorID)
    AND    (ISNULL(@HotelID, 0) <= 0 OR M.[HotelID] = @HotelID)
    ORDER BY O.[OperatorCode], HN.TextEN, M.[HotelID]
    OPTION (RECOMPILE);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: MappsHotel formu (Create 10443, Update 10442, Delete 10441).
   - CREATE: aynı operatör + otel için aktif kayıt varsa o güncellenir, silinmişse canlandırılır.
   - UPDATE: operatör ve otel değiştirilemez (422); yalnızca kod ve diğer alanlar yazılır.
   - Kod boş olamaz (400); silmek için DELETE gönderilir.
   - Gönderilmeyen (NULL) alanlarda kayıttaki değer korunur.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudMappsHotel]
(
    @MappsID      int,
    @OperatorID   int,
    @HotelID      int,
    @TypeID       int          = NULL,
    @MappingCode  varchar(160) = NULL,
    @BranchID     int          = NULL,
    @ClassID      int          = NULL,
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
    DECLARE @FormID     int = [system].[EntityFormID]('MappsHotel', 0);
    DECLARE @Found      bit = 0;
    DECLARE @RowActive  tinyint;
    DECLARE @RowOp      int;
    DECLARE @RowHotel   int;
    DECLARE @HotelCode  varchar(40);
    DECLARE @HBranch    int;
    DECLARE @HClass     int;
    DECLARE @OpCode     nvarchar(14);
    -- Eski matrisin yazdığı eşleşme türü (tscommon.tspGetHotelMappsMatrix).
    DECLARE @DefaultType int = 2031;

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
            -- Aynı operatör + otel satırı (silinmiş olsa da) birincil anahtarı tutar: varsa onu kullan.
            SELECT @Found     = 1,
                   @MappsID   = M.[MappsID],
                   @RowActive = M.[Active]
            FROM   [common].[MappsHotel] AS M WITH (UPDLOCK, HOLDLOCK)
            WHERE  M.[OperatorID] = @OperatorID
            AND    M.[HotelID] = @HotelID;
        END
        ELSE
        BEGIN
            SELECT @Found     = 1,
                   @RowActive = M.[Active],
                   @RowOp     = M.[OperatorID],
                   @RowHotel  = M.[HotelID]
            FROM   [common].[MappsHotel] AS M WITH (UPDLOCK, ROWLOCK)
            WHERE  M.[MappsID] = @MappsID
            AND    M.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE'
               AND (ISNULL(NULLIF(@OperatorID, 0), @RowOp) <> @RowOp
                    OR ISNULL(NULLIF(@HotelID, 0), @RowHotel) <> @RowHotel)
                EXECUTE [system].[RaiseError] 422, 0, N'The operator or hotel of a mapping cannot be changed.';

            SET @OperatorID = @RowOp;
            SET @HotelID    = @RowHotel;
        END;

        IF @Request = 'DELETE'
        BEGIN
            UPDATE [common].[MappsHotel]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [MappsID] = @MappsID;
        END
        ELSE
        BEGIN
            SELECT @HotelCode = H.[HotelCode],
                   @HBranch   = H.[BranchID],
                   @HClass    = H.[ClassID]
            FROM   [common].[Hotels] AS H
            WHERE  H.[HotelID] = @HotelID
            AND    H.[Active] = 1;

            IF @HotelCode IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The hotel is not valid.';

            SELECT @OpCode = O.[OperatorCode]
            FROM   [common].[Operators] AS O
            WHERE  O.[OperatorID] = @OperatorID
            AND    O.[Active] = 1;

            IF @OpCode IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';

            IF @Found = 0
            BEGIN
                SET @MappsID = NEXT VALUE FOR [common].[MappsHotelID];

                INSERT INTO [common].[MappsHotel]
                       ([MappsID], [OperatorID], [HotelID], [TypeID], [MappingCode], [HotelCode], [BranchID],
                        [ClassID], [ReferenceID], [Details], [Category], [Level], [Status], [Active], [CreatedBy],
                        [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
                VALUES (@MappsID, @OperatorID, @HotelID, ISNULL(NULLIF(@TypeID, 0), @DefaultType), @MappingCode,
                        @HotelCode, ISNULL(NULLIF(@BranchID, 0), ISNULL(@HBranch, 0)),
                        ISNULL(NULLIF(@ClassID, 0), ISNULL(@HClass, 0)), ISNULL(@ReferenceID, 0),
                        ISNULL(@Details, ''), ISNULL(@Category, 1), ISNULL(@Level, 1), ISNULL(@Status, 1), 1,
                        @UserId, @UserTerminal, SYSUTCDATETIME(), '');
            END
            ELSE
            BEGIN
                UPDATE [common].[MappsHotel]
                SET    [TypeID]          = CASE WHEN ISNULL(@TypeID, 0) > 0 THEN @TypeID
                                                WHEN [TypeID] = 0 THEN @DefaultType
                                                ELSE [TypeID] END,
                       [MappingCode]     = @MappingCode,
                       [HotelCode]       = @HotelCode,
                       [BranchID]        = ISNULL(NULLIF(@BranchID, 0), ISNULL(@HBranch, 0)),
                       [ClassID]         = ISNULL(NULLIF(@ClassID, 0), ISNULL(@HClass, 0)),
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

            -- GIATA kodu (listenin ilk kodu) otelin kendi kaydına da yazılır; değişmediyse yazılmaz (boş
            -- tarihçe satırı oluşmasın).
            IF @OpCode = 'GTA'
                UPDATE [common].[Hotels]
                SET    [GiataCode]       = LEFT(@MappingCode, CHARINDEX(';', @MappingCode) - 1),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [HotelID] = @HotelID
                AND    ISNULL([GiataCode], '') <> LEFT(@MappingCode, CHARINDEX(';', @MappingCode) - 1);
        END;

        COMMIT TRANSACTION;

        SELECT @MappsID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

        -- 2627: aynı operatör + otel aynı anda başka oturumda eklendi.
        IF ERROR_NUMBER() = 2627
            EXECUTE [system].[RaiseError] 409, 0, N'This hotel is already mapped for this operator.';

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

/* Sequence: veri aktarımından sonra [common].[MappsHotelID] tablodaki en büyük numaranın gerisinde kalabilir.
   En büyük numaranın bir fazlasından başlatılır; sequence zaten ilerideyse dokunulmaz. */
DECLARE @NextMappsID bigint = (SELECT ISNULL(MAX(M.[MappsID]), 0) + 1 FROM [common].[MappsHotel] AS M);
DECLARE @SeqMappsID  bigint = (SELECT CAST(S.[current_value] AS bigint)
                               FROM   sys.sequences AS S
                               WHERE  S.[object_id] = OBJECT_ID(N'[common].[MappsHotelID]'));
IF @NextMappsID > @SeqMappsID
BEGIN
    DECLARE @SqlMappsID nvarchar(200) = N'ALTER SEQUENCE [common].[MappsHotelID] RESTART WITH '
                                        + CAST(@NextMappsID AS nvarchar(20)) + N';';
    EXECUTE sys.sp_executesql @SqlMappsID;
END;
GO
