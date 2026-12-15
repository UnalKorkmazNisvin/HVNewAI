/* ============================================================================
   HappyVerse - [common].[HotelFiles]: otel dosyaları, veritabanında (05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 047_system_entityformid_fixed.sql çalışmış olmalıdır.

   Kullanıcı kararı 05.12.2026: dosya [File] (varbinary(max)) kolonunda saklanır; [FilePath] yalnızca dosya
   adıdır (yol değil). Dosya başına üst sınır 10 MB (10.485.760 bayt).
   API ikili veriyi taşımadığı için dosya JSON'da Base64 metnidir: yazarken @FileContent, okurken
   [FileContent] (yalnızca tek kayıt yordamı; liste dosyayı taşımaz, [FileSize] verir).
   Tablo temporal'dır: dosya satırı değiştiğinde ya da silindiğinde (Active = 9) eski satır dosyasıyla
   birlikte tarihçe tablosuna kopyalanır. Bu yüzden dosyanın kendisi UPDATE ile değişmez (yeni dosya
   eklenir, eskisi silinir); UPDATE yalnızca açıklama ve sırayı değiştirir.
   [FileType]: tanımlı değil, varsayılan (1) bırakılır.
   Yetki: [system].[EntityFormID]('HotelFiles', 0) = Hotels 10183. Liste ve dosya Read (10444), CREATE 10443,
   UPDATE 10442, DELETE 10441.

   Yordamlar: GetHotelFilesList (otelin dosyaları, dosyasız), GetHotelFilesItem (dosya dahil), CrudHotelFiles.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Otelin dosyaları bu indeksle okunur. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE [name] = N'IX_common_HotelFiles_Hotel'
               AND [object_id] = OBJECT_ID(N'[common].[HotelFiles]'))
    CREATE INDEX [IX_common_HotelFiles_Hotel]
        ON [common].[HotelFiles] ([HotelID], [Active])
        INCLUDE ([FileOrder]);
GO

/* Otelin dosyaları (dosyanın kendisi olmadan), sıra ve eklenme tarihine göre. */
CREATE OR ALTER PROCEDURE [common].[GetHotelFilesList]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @HotelID  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFiles', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FileID], F.[HotelID], F.[FilePath], F.[FileDetail], F.[FileOrder], F.[FileType],
           CAST(ISNULL(DATALENGTH(F.[File]), 0) AS bigint) AS [FileSize], F.[CreatedBy],
           ISNULL(U.[FullName], '') AS [CreatedByName], F.[CreatedAt]
    FROM   [common].[HotelFiles] AS F
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = F.[CreatedBy]
    WHERE  F.[HotelID] = @HotelID
    AND    F.[Active] = 1
    ORDER BY F.[FileOrder], F.[CreatedAt] DESC, F.[FileID] DESC;
END
GO

/* Tek dosya: bilgiler ve dosyanın kendisi (Base64 metin, [FileContent]). */
CREATE OR ALTER PROCEDURE [common].[GetHotelFilesItem]
(
    @UserId   int,
    @Language varchar(3) = 'EN',
    @FileID   int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFiles', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FileID], F.[HotelID], F.[FilePath], F.[FileDetail], F.[FileOrder], F.[FileType],
           CAST(ISNULL(DATALENGTH(F.[File]), 0) AS bigint) AS [FileSize],
           CAST(N'' AS xml).value('xs:base64Binary(sql:column("F.File"))', 'varchar(max)') AS [FileContent]
    FROM   [common].[HotelFiles] AS F
    WHERE  F.[FileID] = @FileID
    AND    F.[Active] = 1;
END
GO

/* CREATE: otel, dosya adı ve dosya (@FileContent, Base64) zorunlu; dosya boş olamaz, 10 MB'ı geçemez.
   UPDATE: yalnızca açıklama ([FileDetail]) ve sıra ([FileOrder]); NULL gelen değişmez. Otel ve dosya
   değişmez (422). DELETE: Active = 9. Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudHotelFiles]
(
    @FileID       int,
    @HotelID      int          = NULL,
    @FilePath     varchar(80)  = NULL,
    @FileDetail   varchar(512) = NULL,
    @FileOrder    smallint     = NULL,
    @FileContent  varchar(max) = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(10)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int = [system].[EntityFormID]('HotelFiles', 0);
    DECLARE @MaxBytes   bigint = 10485760;   -- 10 MB (kullanıcı kararı 05.12.2026)
    DECLARE @File       varbinary(max);
    DECLARE @RowHotel   int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    IF @Request = 'CREATE'
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The hotel is not valid.';

        IF LTRIM(RTRIM(ISNULL(@FilePath, ''))) = ''
            EXECUTE [system].[RaiseError] 400, 0, N'The file name is required.';

        -- Base64 çözülemezse NULL döner.
        SET @File = CAST(N'' AS xml).value('xs:base64Binary(sql:variable("@FileContent"))', 'varbinary(max)');

        IF @File IS NULL OR DATALENGTH(@File) = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The file is empty or not valid.';

        IF DATALENGTH(@File) > @MaxBytes
            EXECUTE [system].[RaiseError] 400, 0, N'The file is larger than 10 MB.';
    END
    ELSE
    BEGIN
        SELECT @RowHotel = F.[HotelID]
        FROM   [common].[HotelFiles] AS F
        WHERE  F.[FileID] = @FileID
        AND    F.[Active] = 1;

        IF @RowHotel IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Request = 'UPDATE'
           AND (ISNULL(NULLIF(@HotelID, 0), @RowHotel) <> @RowHotel OR @FileContent IS NOT NULL)
            EXECUTE [system].[RaiseError] 422, 0, N'The hotel or the file itself cannot be changed; add a new file.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            SET @FileID = NEXT VALUE FOR [common].[FileID];

            INSERT INTO [common].[HotelFiles]
                   ([FileID], [HotelID], [FileDetail], [FilePath], [File], [FileOrder], [Active], [CreatedBy],
                    [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
            VALUES (@FileID, @HotelID, ISNULL(@FileDetail, ''), LTRIM(RTRIM(@FilePath)), @File,
                    ISNULL(@FileOrder, 1), 1, @UserId, @UserTerminal, SYSUTCDATETIME(), '');
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[HotelFiles]
            SET    [FileDetail]      = ISNULL(@FileDetail, [FileDetail]),
                   [FileOrder]       = ISNULL(@FileOrder, [FileOrder]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [FileID] = @FileID;
        END
        ELSE
        BEGIN
            UPDATE [common].[HotelFiles]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [FileID] = @FileID;
        END;

        COMMIT TRANSACTION;

        SELECT @FileID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- 2628 / 8152: bir değer kolona sığmıyor.
        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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
