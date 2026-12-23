/* ============================================================================
   HappyVerse - Otel dosyalarının içeriği ayrı tabloda, API'de akış (İ5, 19.12.2026)
   Kullanıcı kararı 19.12.2026: dosya veritabanında kalır, ama
     - içerik temporal [common].[HotelFiles]'tan ayrı, temporal olmayan [common].[HotelFileContents]
       tablosuna taşınır. Açıklama / sıra değişince ya da dosya silinince (Active = 9) dosyanın tamamı artık
       tarihçe tablosuna kopyalanmaz; tarihçe yalnızca meta veriyi tutar. İçerik hiç değişmediği için (yeni
       dosya eklenir, eskisi silinir) tarihçesine gerek yoktur; silinen dosyanın içeriği tabloda kalır.
     - API dosyayı JSON'da Base64 olarak taşımaz: yükleme POST hotelfiles/upload (gövde dosyanın kendisi),
       indirme GET hotelfiles/{FileID}/content (yanıt dosyanın kendisi). Bkz. HotelFileService.pas.
   [FileSize] ve [Sha256] yüklemede hesaplanır; liste dosyayı okumadan boyutu verir.
   Taşıma: [File] kolonundaki dosyalar kopyalanır, sonra kolon ana ve tarihçe tablosundan kaldırılır
   (SYSTEM_VERSIONING kısa süre kapatılıp aynı tarihçe tablosuyla açılır; tarihçe satırları kalır).
   049'daki GetHotelFilesList, GetHotelFilesItem ve CrudHotelFiles buraya taşındı; GetHotelFileContent yeni.
   Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[common].[HotelFileContents]', N'U') IS NULL
    CREATE TABLE [common].[HotelFileContents]
    (
        [FileID]    int            NOT NULL,
        [FileSize]  bigint         NOT NULL,
        [Sha256]    binary(32)     NOT NULL,
        [Content]   varbinary(max) NOT NULL,
        [CreatedAt] datetime2(3)   NOT NULL
            CONSTRAINT [DF_common_HotelFileContents_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_common_HotelFileContents] PRIMARY KEY CLUSTERED ([FileID]),
        CONSTRAINT [FK_common_HotelFileContents_HotelFiles] FOREIGN KEY ([FileID])
            REFERENCES [common].[HotelFiles] ([FileID]),
        CONSTRAINT [CK_common_HotelFileContents_FileSize] CHECK ([FileSize] > 0)
    );
GO

/* Taşıma: yalnızca [File] kolonu hâlâ varsa. Kolon adı derlemede çözülmesin diye dinamik SQL. */
IF COL_LENGTH(N'common.HotelFiles', N'File') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;

    EXECUTE (N'
        INSERT INTO [common].[HotelFileContents] ([FileID], [FileSize], [Sha256], [Content])
        SELECT F.[FileID], DATALENGTH(F.[File]), HASHBYTES(''SHA2_256'', F.[File]), F.[File]
        FROM   [common].[HotelFiles] AS F
        WHERE  DATALENGTH(F.[File]) > 0
        AND    NOT EXISTS (SELECT 1 FROM [common].[HotelFileContents] AS C WHERE C.[FileID] = F.[FileID]);');

    ALTER TABLE [common].[HotelFiles] SET (SYSTEM_VERSIONING = OFF);
    EXECUTE (N'ALTER TABLE [common].[HotelFiles] DROP COLUMN [File];');
    EXECUTE (N'ALTER TABLE [common].[HotelFilesHistory] DROP COLUMN [File];');
    ALTER TABLE [common].[HotelFiles]
        SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [common].[HotelFilesHistory], DATA_CONSISTENCY_CHECK = ON));

    COMMIT TRANSACTION;

    -- Kaldırılan kolonun LOB sayfaları boşaltılır (yalnızca index'i olan tabloda; heap'te ALTER INDEX olmaz).
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE [object_id] = OBJECT_ID(N'[common].[HotelFiles]') AND [index_id] > 0)
        ALTER INDEX ALL ON [common].[HotelFiles] REORGANIZE WITH (LOB_COMPACTION = ON);
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE [object_id] = OBJECT_ID(N'[common].[HotelFilesHistory]') AND [index_id] > 0)
        ALTER INDEX ALL ON [common].[HotelFilesHistory] REORGANIZE WITH (LOB_COMPACTION = ON);
END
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
           ISNULL(C.[FileSize], 0) AS [FileSize], F.[CreatedBy],
           ISNULL(U.[FullName], '') AS [CreatedByName], F.[CreatedAt]
    FROM   [common].[HotelFiles] AS F
           LEFT JOIN [common].[HotelFileContents] AS C
                  ON C.[FileID] = F.[FileID]
           LEFT JOIN [system].[Users] AS U
                  ON U.[UsersID] = F.[CreatedBy]
    WHERE  F.[HotelID] = @HotelID
    AND    F.[Active] = 1
    ORDER BY F.[FileOrder], F.[CreatedAt] DESC, F.[FileID] DESC;
END
GO

/* Tek dosyanın bilgileri (dosyanın kendisi değil; o GetHotelFileContent ile, akış olarak okunur).
   [Sha256] küçük harf hex metindir; istemci indirdiği dosyayı bununla doğrulayabilir. */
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
           ISNULL(C.[FileSize], 0) AS [FileSize],
           LOWER(CONVERT(varchar(64), C.[Sha256], 2)) AS [Sha256],
           F.[CreatedBy], F.[CreatedAt]
    FROM   [common].[HotelFiles] AS F
           LEFT JOIN [common].[HotelFileContents] AS C
                  ON C.[FileID] = F.[FileID]
    WHERE  F.[FileID] = @FileID
    AND    F.[Active] = 1;
END
GO

/* İndirme ucu (GET hotelfiles/{FileID}/content): dosya adı, boyutu, SHA-256 (hex) ve dosyanın kendisi.
   Kayıt yoksa satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[GetHotelFileContent]
(
    @UserId int,
    @FileID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFiles', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FilePath], C.[FileSize], LOWER(CONVERT(varchar(64), C.[Sha256], 2)) AS [Sha256], C.[Content]
    FROM   [common].[HotelFiles] AS F
           INNER JOIN [common].[HotelFileContents] AS C
                   ON C.[FileID] = F.[FileID]
    WHERE  F.[FileID] = @FileID
    AND    F.[Active] = 1;
END
GO

/* CREATE: otel, dosya adı ve dosya (@FileData) zorunlu; dosya boş olamaz, 30 MB'ı geçemez. @FileData'yı
   yalnızca yükleme ucu verir (POST hotelfiles/upload); genel entity ucu onu her zaman NULL gönderir.
   UPDATE: yalnızca açıklama ([FileDetail]) ve sıra ([FileOrder]); NULL gelen değişmez. Otel ve dosya
   değişmez (422). DELETE: Active = 9 (içerik tabloda kalır). Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudHotelFiles]
(
    @FileID       int,
    @HotelID      int            = NULL,
    @FilePath     varchar(80)    = NULL,
    @FileDetail   varchar(512)   = NULL,
    @FileOrder    smallint       = NULL,
    @FileData     varbinary(max) = NULL,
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
    DECLARE @MaxBytes   bigint = 31457280;   -- 30 MB (factsheet PDF'leri 25 MB'a çıkıyor; 23.12.2026)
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

        IF @FileData IS NULL OR DATALENGTH(@FileData) = 0
            EXECUTE [system].[RaiseError] 400, 0, N'The file is empty. Upload it with POST hotelfiles/upload.';

        IF DATALENGTH(@FileData) > @MaxBytes
            EXECUTE [system].[RaiseError] 400, 0, N'The file is larger than 30 MB.';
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
           AND (ISNULL(NULLIF(@HotelID, 0), @RowHotel) <> @RowHotel OR @FileData IS NOT NULL)
            EXECUTE [system].[RaiseError] 422, 0, N'The hotel or the file itself cannot be changed; add a new file.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            SET @FileID = NEXT VALUE FOR [common].[FileID];

            INSERT INTO [common].[HotelFiles]
                   ([FileID], [HotelID], [FileDetail], [FilePath], [FileOrder], [Active], [CreatedBy],
                    [CreatedTerminal], [CreatedAt], [UpdatedTerminal])
            VALUES (@FileID, @HotelID, ISNULL(@FileDetail, ''), LTRIM(RTRIM(@FilePath)),
                    ISNULL(@FileOrder, 1), 1, @UserId, @UserTerminal, SYSUTCDATETIME(), '');

            INSERT INTO [common].[HotelFileContents] ([FileID], [FileSize], [Sha256], [Content])
            VALUES (@FileID, DATALENGTH(@FileData), HASHBYTES('SHA2_256', @FileData), @FileData);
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
