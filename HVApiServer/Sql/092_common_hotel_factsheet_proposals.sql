/* ============================================================================
   HappyVerse - FactSheet önerileri: PDF'ten yapay zekâ ile taslak (FactSheet ekranı, form 10190; 23.12.2026)
   Tekrar çalıştırılabilir. Önce 000-091 script'leri ve R001 çalışmış olmalıdır.

   Amaç    : Kullanıcı taslak factsheet'e bağlı bir PDF'i okutur (POST factsheets/{FactsheetID}/extract). Sunucu
             belgeden çıkan satırları öneri olarak saklar; kullanıcı istediği satırları seçip ekler. Seçilmeyen
             hiçbir değer factsheet'e yazılmaz; factsheet yine taslaktır ve ayrıca onaylanır.
   Tablo   : [common].[HotelFactsheetProposals]. Content = modelin JSON yanıtı (document, items, rooms); eklenene
             kadar değişmez. Çalışma verisidir, bu yüzden temporal değildir; eklenen satırların geçmişi kendi
             tablolarındadır.
   Status  : 1 okunuyor, 2 hazır, 3 başarısız, 4 eklendi, 5 vazgeçildi
             30 dakikadır "okunuyor" kalan kayıt (servis yeniden başlamış) başarısız sayılır.
   Satırlar: H1 konsept, H2 oda sayısı, H3 geçerlilik dönemi, R<n> oda, I<n> olanak (n: JSON'daki sıra).
             Belgede bulunmayan alan boş metindir; biçimi bozuk değer NULL, tanımsız FeatureID / ViewID 0 olur.
   Yetki   : [system].[EntityFormID]('HotelFactsheets', 0) = 10190
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[common].[FactsheetProposalID]'))
    CREATE SEQUENCE [common].[FactsheetProposalID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[common].[HotelFactsheetProposals]', N'U') IS NULL
    CREATE TABLE [common].[HotelFactsheetProposals]
    (
        [ProposalID]       int            NOT NULL DEFAULT (NEXT VALUE FOR [common].[FactsheetProposalID]),
        [FactsheetID]      int            NOT NULL,
        [FileID]           int            NOT NULL,
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [Content]          nvarchar(max)  NOT NULL DEFAULT (N''),
        [Error]            nvarchar(300)  NOT NULL DEFAULT (N''),
        [Model]            varchar(60)    NOT NULL DEFAULT (''),
        [InputTokens]      int            NOT NULL DEFAULT ((0)),
        [OutputTokens]     int            NOT NULL DEFAULT ((0)),
        [DurationMs]       int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_common_HotelFactsheetProposals] PRIMARY KEY CLUSTERED ([ProposalID]),
        CONSTRAINT [FK_common_HotelFactsheetProposals_Factsheets] FOREIGN KEY ([FactsheetID])
            REFERENCES [common].[HotelFactsheets] ([FactsheetID]),
        CONSTRAINT [FK_common_HotelFactsheetProposals_HotelFiles] FOREIGN KEY ([FileID])
            REFERENCES [common].[HotelFiles] ([FileID]),
        CONSTRAINT [CK_common_HotelFactsheetProposals_Status] CHECK ([Status] BETWEEN 1 AND 5),
        INDEX [IX_common_HotelFactsheetProposals_Factsheet] ([FactsheetID], [Active], [Status])
    );
GO

/* Belgenin başlık değerleri; her zaman tek satır. Dönem yalnızca iki tarihi de geçerliyse döner.
   SeasonFrom / SeasonTo: belgenin ait olduğu sezonu factsheet'in dönemiyle karşılaştırmak içindir, kayda yazılmaz.
   Tarih basılıysa o dönem; yoksa sezonun orta ayları (yaz: Haziran - Ağustos, kış: Aralık - Şubat, tür yoksa bütün
   yıl): otellerin sezon başı ve sonu farklıdır, orta aylar her sezon tanımında vardır. Yıl da yoksa NULL. */
CREATE OR ALTER FUNCTION [common].[FactsheetProposalHeader]
(
    @Content nvarchar(max)
)
RETURNS TABLE
AS
RETURN
    SELECT ISNULL(LEFT(LTRIM(RTRIM(D.[HotelName])), 200), N'') AS [HotelName],
           ISNULL(LEFT(LTRIM(RTRIM(D.[Concept])), 100), N'') AS [Concept],
           IIF(V.[TotalRooms] > 0, V.[TotalRooms], 0) AS [TotalRooms],
           IIF(V.[DateFrom] <= V.[DateTo], V.[DateFrom], NULL) AS [DateFrom],
           IIF(V.[DateFrom] <= V.[DateTo], V.[DateTo], NULL) AS [DateTo],
           ISNULL(LEFT(LTRIM(RTRIM(D.[Season])), 100), N'') AS [Season],
           IIF(V.[DateFrom] <= V.[DateTo], V.[DateFrom], S.[SeasonFrom]) AS [SeasonFrom],
           IIF(V.[DateFrom] <= V.[DateTo], V.[DateTo], S.[SeasonTo]) AS [SeasonTo]
    FROM  (VALUES (IIF(ISJSON(@Content) = 1, @Content, N'{}'))) AS C ([Json])
          CROSS APPLY (SELECT JSON_VALUE(C.[Json], '$.document.HotelName') AS [HotelName],
                              JSON_VALUE(C.[Json], '$.document.Concept') AS [Concept],
                              JSON_VALUE(C.[Json], '$.document.TotalRooms') AS [TotalRooms],
                              JSON_VALUE(C.[Json], '$.document.Season') AS [Season],
                              LOWER(LTRIM(RTRIM(JSON_VALUE(C.[Json], '$.document.SeasonKind')))) AS [SeasonKind],
                              JSON_VALUE(C.[Json], '$.document.SeasonYear') AS [SeasonYear],
                              JSON_VALUE(C.[Json], '$.document.DateFrom') AS [DateFrom],
                              JSON_VALUE(C.[Json], '$.document.DateTo') AS [DateTo]) AS D
          CROSS APPLY (SELECT TRY_CONVERT(smallint, NULLIF(D.[TotalRooms], N'')) AS [TotalRooms],
                              TRY_CONVERT(date, NULLIF(D.[DateFrom], N''), 23) AS [DateFrom],
                              TRY_CONVERT(date, NULLIF(D.[DateTo], N''), 23) AS [DateTo],
                              TRY_CONVERT(smallint, NULLIF(D.[SeasonYear], N'')) AS [SeasonYear]) AS V
          CROSS APPLY (SELECT IIF(V.[SeasonYear] BETWEEN 2000 AND 2100, V.[SeasonYear], NULL) AS [Year]) AS Y
          CROSS APPLY (SELECT CASE D.[SeasonKind] WHEN N'summer' THEN DATEFROMPARTS(Y.[Year], 6, 1)
                                                  WHEN N'winter' THEN DATEFROMPARTS(Y.[Year], 12, 1)
                                                  ELSE DATEFROMPARTS(Y.[Year], 1, 1) END AS [SeasonFrom],
                              CASE D.[SeasonKind] WHEN N'summer' THEN DATEFROMPARTS(Y.[Year], 8, 31)
                                                  WHEN N'winter' THEN DATEFROMPARTS(Y.[Year] + 1, 2, 28)
                                                  ELSE DATEFROMPARTS(Y.[Year], 12, 31) END AS [SeasonTo]) AS S;
GO

/* Olanak satırları, [HotelFactsheetItems] kolonlarının tipinde. Ters gelen aralık (yaş, derinlik) çevrilir. */
CREATE OR ALTER FUNCTION [common].[FactsheetProposalItems]
(
    @Content nvarchar(max)
)
RETURNS TABLE
AS
RETURN
    SELECT CONVERT(int, J.[key]) AS [RowNo], CONCAT('I', CONVERT(int, J.[key])) AS [RowKey],
           CONVERT(tinyint, IIF(V.[Section] BETWEEN 1 AND 7, V.[Section], 1)) AS [Section],
           ISNULL(C.[CommonID], 0) AS [FeatureID], C.[CommonName] AS [FeatureName],
           ISNULL(LEFT(LTRIM(RTRIM(D.[ItemName])), 200), N'') AS [ItemName],
           IIF(V.[Quantity] > 0, V.[Quantity], NULL) AS [Quantity],
           CONVERT(tinyint, IIF(V.[FeeType] BETWEEN 0 AND 3, V.[FeeType], 0)) AS [FeeType],
           CONVERT(tinyint, IIF(V.[Reservation] BETWEEN 0 AND 2, V.[Reservation], 0)) AS [Reservation],
           V.[TimeFrom], V.[TimeTo],
           IIF(V.[DateFrom] > V.[DateTo], NULL, V.[DateFrom]) AS [DateFrom],
           IIF(V.[DateFrom] > V.[DateTo], NULL, V.[DateTo]) AS [DateTo],
           IIF(V.[Area] > 0, V.[Area], NULL) AS [Area],
           IIF(V.[DepthFrom] > V.[DepthTo], V.[DepthTo], V.[DepthFrom]) AS [DepthFrom],
           IIF(V.[DepthFrom] > V.[DepthTo], V.[DepthFrom], V.[DepthTo]) AS [DepthTo],
           IIF(V.[Capacity] > 0, V.[Capacity], NULL) AS [Capacity],
           IIF(V.[AgeFrom] > V.[AgeTo], V.[AgeTo], V.[AgeFrom]) AS [AgeFrom],
           IIF(V.[AgeFrom] > V.[AgeTo], V.[AgeFrom], V.[AgeTo]) AS [AgeTo],
           ISNULL(LEFT(LTRIM(RTRIM(D.[Condition])), 500), N'') AS [Condition],
           IIF(V.[PageNo] > 0, V.[PageNo], NULL) AS [PageNo],
           ISNULL(LEFT(LTRIM(RTRIM(D.[Quote])), 1000), N'') AS [Quote]
    FROM   OPENJSON(IIF(ISJSON(@Content) = 1, @Content, N'{}'), '$.items') AS J
           CROSS APPLY OPENJSON(J.[value])
                       WITH ([Section]     nvarchar(max), [FeatureID] nvarchar(max), [ItemName]  nvarchar(max),
                             [Quantity]    nvarchar(max), [FeeType]   nvarchar(max), [Reservation] nvarchar(max),
                             [TimeFrom]    nvarchar(max), [TimeTo]    nvarchar(max), [DateFrom]  nvarchar(max),
                             [DateTo]      nvarchar(max), [Area]      nvarchar(max), [DepthFrom] nvarchar(max),
                             [DepthTo]     nvarchar(max), [Capacity]  nvarchar(max), [AgeFrom]   nvarchar(max),
                             [AgeTo]       nvarchar(max), [Condition] nvarchar(max), [PageNo]    nvarchar(max),
                             [Quote]       nvarchar(max)) AS D
           CROSS APPLY (SELECT TRY_CONVERT(int, NULLIF(D.[Section], N'')) AS [Section],
                               TRY_CONVERT(int, NULLIF(D.[FeatureID], N'')) AS [FeatureID],
                               TRY_CONVERT(smallint, NULLIF(D.[Quantity], N'')) AS [Quantity],
                               TRY_CONVERT(int, NULLIF(D.[FeeType], N'')) AS [FeeType],
                               TRY_CONVERT(int, NULLIF(D.[Reservation], N'')) AS [Reservation],
                               TRY_CONVERT(time(0), REPLACE(NULLIF(D.[TimeFrom], N''), N'24:00', N'00:00')) AS [TimeFrom],
                               TRY_CONVERT(time(0), REPLACE(NULLIF(D.[TimeTo], N''), N'24:00', N'00:00')) AS [TimeTo],
                               TRY_CONVERT(date, NULLIF(D.[DateFrom], N''), 23) AS [DateFrom],
                               TRY_CONVERT(date, NULLIF(D.[DateTo], N''), 23) AS [DateTo],
                               TRY_CONVERT(decimal(9, 2), NULLIF(D.[Area], N'')) AS [Area],
                               ABS(TRY_CONVERT(decimal(5, 2), NULLIF(D.[DepthFrom], N''))) AS [DepthFrom],
                               ABS(TRY_CONVERT(decimal(5, 2), NULLIF(D.[DepthTo], N''))) AS [DepthTo],
                               TRY_CONVERT(smallint, NULLIF(D.[Capacity], N'')) AS [Capacity],
                               TRY_CONVERT(tinyint, NULLIF(D.[AgeFrom], N'')) AS [AgeFrom],
                               TRY_CONVERT(tinyint, NULLIF(D.[AgeTo], N'')) AS [AgeTo],
                               TRY_CONVERT(smallint, NULLIF(D.[PageNo], N'')) AS [PageNo]) AS V
           LEFT JOIN [system].[Commons] AS C
                  ON  C.[CommonID] = V.[FeatureID]
                  AND C.[CommonType] IN (1173, 1174)
                  AND C.[Active] = 1
                  AND C.[Status] = 1
    WHERE  C.[CommonID] IS NOT NULL
    OR     LTRIM(RTRIM(ISNULL(D.[ItemName], N''))) <> N'';
GO

/* Oda satırları, [HotelFactsheetRooms] kolonlarının tipinde. */
CREATE OR ALTER FUNCTION [common].[FactsheetProposalRooms]
(
    @Content nvarchar(max)
)
RETURNS TABLE
AS
RETURN
    SELECT CONVERT(int, J.[key]) AS [RowNo], CONCAT('R', CONVERT(int, J.[key])) AS [RowKey],
           LEFT(LTRIM(RTRIM(D.[RoomName])), 200) AS [RoomName],
           IIF(V.[RoomCount] > 0, V.[RoomCount], NULL) AS [RoomCount],
           IIF(V.[Area] > 0, V.[Area], NULL) AS [Area],
           IIF(V.[MaxPax] > 0, V.[MaxPax], NULL) AS [MaxPax],
           ISNULL(LEFT(LTRIM(RTRIM(D.[Beds])), 200), N'') AS [Beds],
           ISNULL(C.[CommonID], 0) AS [ViewID], C.[CommonName] AS [ViewName],
           ISNULL(LEFT(LTRIM(RTRIM(D.[Notes])), 500), N'') AS [Notes],
           IIF(V.[PageNo] > 0, V.[PageNo], NULL) AS [PageNo],
           ISNULL(LEFT(LTRIM(RTRIM(D.[Quote])), 1000), N'') AS [Quote]
    FROM   OPENJSON(IIF(ISJSON(@Content) = 1, @Content, N'{}'), '$.rooms') AS J
           CROSS APPLY OPENJSON(J.[value])
                       WITH ([RoomName] nvarchar(max), [RoomCount] nvarchar(max), [Area]   nvarchar(max),
                             [MaxPax]   nvarchar(max), [Beds]      nvarchar(max), [ViewID] nvarchar(max),
                             [Notes]    nvarchar(max), [PageNo]    nvarchar(max), [Quote]  nvarchar(max)) AS D
           CROSS APPLY (SELECT TRY_CONVERT(smallint, NULLIF(D.[RoomCount], N'')) AS [RoomCount],
                               TRY_CONVERT(decimal(9, 2), NULLIF(D.[Area], N'')) AS [Area],
                               TRY_CONVERT(tinyint, NULLIF(D.[MaxPax], N'')) AS [MaxPax],
                               TRY_CONVERT(int, NULLIF(D.[ViewID], N'')) AS [ViewID],
                               TRY_CONVERT(smallint, NULLIF(D.[PageNo], N'')) AS [PageNo]) AS V
           LEFT JOIN [system].[Commons] AS C
                  ON  C.[CommonID] = V.[ViewID]
                  AND C.[CommonType] = 1177
                  AND C.[Active] = 1
                  AND C.[Status] = 1
    WHERE  LTRIM(RTRIM(ISNULL(D.[RoomName], N''))) <> N'';
GO

/* İki olanak adı aynı şeyi mi anlatıyor? Birinin bütün kelimeleri diğerinde geçiyorsa ("Mini-bar" ile "Mini Bar
   Services") ya da adlar yalnızca boşluk ve noktalamayla ayrılıyorsa ("Minibar" ile "Mini Bar") 1. Kelime sırası,
   büyük / küçük harf, aksan ve bağlaçlar sayılmaz. Kesin eşleşme değildir; ekran yalnızca işaret koyar. */
CREATE OR ALTER FUNCTION [common].[FactsheetNamesSimilar]
(
    @NameA nvarchar(200),
    @NameB nvarchar(200)
)
RETURNS TABLE
AS
RETURN
    WITH Names AS
    (
        SELECT V.[Side], TRANSLATE(V.[Name], N'-/,.()+*;:&"''’', REPLICATE(N' ', 14))
                             COLLATE Latin1_General_100_CI_AI AS [Name]
        FROM  (VALUES (1, @NameA), (2, @NameB)) AS V ([Side], [Name])
    ),
    Words AS
    (
        SELECT DISTINCT N.[Side], S.[value] AS [Word]
        FROM   Names AS N
               CROSS APPLY STRING_SPLIT(N.[Name], N' ') AS S
        WHERE  S.[value] NOT IN (N'', N'and', N'or', N'with', N'the', N'in', N'to', N'of', N'for', N've', N'ile', N'veya')
    ),
    Counts AS
    (
        SELECT (SELECT COUNT(*) FROM Words AS A WHERE A.[Side] = 1) AS [CountA],
               (SELECT COUNT(*) FROM Words AS B WHERE B.[Side] = 2) AS [CountB],
               (SELECT COUNT(*) FROM Words AS A
                                     INNER JOIN Words AS B
                                             ON  B.[Word] = A.[Word]
                                             AND B.[Side] = 2
                WHERE A.[Side] = 1) AS [CountBoth],
               (SELECT COUNT(DISTINCT REPLACE(N.[Name], N' ', N'')) FROM Names AS N) AS [Spellings]
    )
    SELECT CONVERT(tinyint, IIF(C.[CountA] > 0 AND C.[CountB] > 0
                                AND (C.[Spellings] = 1 OR C.[CountBoth] = IIF(C.[CountA] < C.[CountB], C.[CountA], C.[CountB])),
                                1, 0)) AS [Similar]
    FROM   Counts AS C;
GO

/* Okumayı başlatır: "okunuyor" kaydı açar ve belgenin kendisini döndürür. Yalnızca sunucu çağırır
   (uFactsheetExtractor); genel entity uçlarında yoktur. Factsheet taslak (422), dosya ona bağlı ve PDF olmalıdır (400).
   Süren bir okuma ya da bekleyen öneriler varsa 409. */
CREATE OR ALTER PROCEDURE [common].[StartHotelFactsheetProposal]
(
    @FactsheetID  int,
    @FileID       int,
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID     int = [system].[EntityFormID]('HotelFactsheets', 0);
    DECLARE @HotelID    int;
    DECLARE @ProposalID int;
    DECLARE @Open       tinyint = NULL;

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10443;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Factsheet satırı kilitlenir: aynı factsheet için aynı anda iki okuma başlayamaz.
        EXECUTE [common].[RequireDraftFactsheet] @FactsheetID, @HotelID OUTPUT;

        IF NOT EXISTS (SELECT 1
                       FROM   [common].[HotelFactsheetFiles] AS L
                              INNER JOIN [common].[HotelFiles] AS H
                                      ON  H.[FileID] = L.[FileID]
                                      AND H.[Active] = 1
                       WHERE  L.[FactsheetID] = @FactsheetID
                       AND    L.[FileID] = @FileID
                       AND    L.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The file is not linked to this factsheet.';

        -- 0x25504446 = "%PDF"
        IF NOT EXISTS (SELECT 1 FROM [common].[HotelFileContents] AS C
                       WHERE C.[FileID] = @FileID AND SUBSTRING(C.[Content], 1, 4) = 0x25504446)
            EXECUTE [system].[RaiseError] 400, 0, N'Only PDF documents can be read.';

        SELECT @Open = MAX(P.[Status])
        FROM   [common].[HotelFactsheetProposals] AS P
        WHERE  P.[FactsheetID] = @FactsheetID
        AND    P.[Active] = 1
        AND    (P.[Status] = 2 OR (P.[Status] = 1 AND P.[CreatedAt] >= DATEADD(MINUTE, -30, SYSUTCDATETIME())));

        IF @Open = 1
            EXECUTE [system].[RaiseError] 409, 0, N'A document of this factsheet is already being read.';
        IF @Open = 2
            EXECUTE [system].[RaiseError] 409, 0, N'Add or discard the waiting suggestions first.';

        SET @ProposalID = NEXT VALUE FOR [common].[FactsheetProposalID];

        INSERT INTO [common].[HotelFactsheetProposals]
               ([ProposalID], [FactsheetID], [FileID], [Status], [CreatedBy], [CreatedTerminal])
        VALUES (@ProposalID, @FactsheetID, @FileID, 1, @UserId, @UserTerminal);

        COMMIT TRANSACTION;

        SELECT @ProposalID AS [ProposalID], ISNULL(N.TextEN, N'') AS [HotelName], C.[Content]
        FROM   [common].[HotelFileContents] AS C
               LEFT JOIN [common].[Hotels] AS H
                      ON H.[HotelID] = @HotelID
               OUTER APPLY [system].[CaptionTexts](H.[HotelName], 'EN') AS N
        WHERE  C.[FileID] = @FileID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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

/* Okumanın sonucunu yazar. Yalnızca sunucunun arka plan işi çağırır; istemciye açık değildir.
   @Status 2 = hazır (@Content geçerli JSON olmalı), 3 = başarısız (@Error kullanıcıya gösterilir).
   Kayıt artık "okunuyor" değilse (kullanıcı vazgeçti) hiçbir şey yazılmaz. RequestResult: yazılan satır sayısı. */
CREATE OR ALTER PROCEDURE [common].[SaveHotelFactsheetProposal]
(
    @ProposalID   int,
    @Status       tinyint,
    @Content      nvarchar(max) = NULL,
    @Error        nvarchar(300) = NULL,
    @Model        varchar(60)   = NULL,
    @InputTokens  int           = NULL,
    @OutputTokens int           = NULL,
    @DurationMs   int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Status NOT IN (2, 3) OR (@Status = 2 AND ISNULL(ISJSON(@Content), 0) = 0)
        EXECUTE [system].[RaiseError] 400, 0, N'The extraction result is not valid.';

    UPDATE [common].[HotelFactsheetProposals]
    SET    [Status]       = @Status,
           [Content]      = IIF(@Status = 2, @Content, N''),
           [Error]        = ISNULL(@Error, N''),
           [Model]        = ISNULL(@Model, ''),
           [InputTokens]  = ISNULL(@InputTokens, 0),
           [OutputTokens] = ISNULL(@OutputTokens, 0),
           [DurationMs]   = ISNULL(@DurationMs, 0),
           [UpdatedAt]    = SYSUTCDATETIME()
    WHERE  [ProposalID] = @ProposalID
    AND    [Status] = 1
    AND    [Active] = 1;

    SELECT @ProposalID AS ItemID, @@ROWCOUNT AS RequestResult;
END
GO

/* Factsheet'in okumaları, en yeni başta (en çok 20). Ekran ilk satırın durumunu gösterir.
   DocumentHotel: belgede yazan otel adı; seçilen otelden farklıysa kullanıcı görsün diye döner.
   DocumentSeason: belgede yazan sezon, yoksa dönemi. SeasonDiffers = 1: belgenin sezonu factsheet'in dönemiyle hiç
   çakışmıyor; ekran uyarır, eklemeyi engellemez. */
CREATE OR ALTER PROCEDURE [common].[GetHotelFactsheetProposalsList]
(
    @UserId      int,
    @FactsheetID int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFactsheets', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT TOP (20)
           P.[ProposalID], P.[FactsheetID], P.[FileID], ISNULL(H.[FilePath], '') AS [FilePath],
           CONVERT(tinyint, IIF(S.[Stale] = 1, 3, P.[Status])) AS [Status],
           IIF(S.[Stale] = 1, N'The document could not be read. Please try again.', P.[Error]) AS [Error],
           D.[HotelName] AS [DocumentHotel],
           CASE WHEN D.[Season] <> N'' THEN D.[Season]
                WHEN D.[DateFrom] IS NULL THEN N''
                ELSE CONCAT(CONVERT(varchar(10), D.[DateFrom], 23), N' - ', CONVERT(varchar(10), D.[DateTo], 23))
           END AS [DocumentSeason],
           CONVERT(tinyint, IIF(D.[SeasonFrom] > F.[DateTo] OR D.[SeasonTo] < F.[DateFrom], 1, 0)) AS [SeasonDiffers],
           P.[Model], P.[CreatedAt], CONVERT(bigint, P.[Version]) AS [RowVersion]
    FROM   [common].[HotelFactsheetProposals] AS P
           INNER JOIN [common].[HotelFactsheets] AS F
                   ON  F.[FactsheetID] = P.[FactsheetID]
                   AND F.[Active] = 1
           LEFT JOIN [common].[HotelFiles] AS H
                  ON H.[FileID] = P.[FileID]
           CROSS APPLY (SELECT IIF(P.[Status] = 1 AND P.[CreatedAt] < DATEADD(MINUTE, -30, SYSUTCDATETIME()), 1, 0)
                                   AS [Stale]) AS S
           CROSS APPLY [common].[FactsheetProposalHeader](P.[Content]) AS D
    WHERE  P.[FactsheetID] = @FactsheetID
    AND    P.[Active] = 1
    ORDER BY P.[ProposalID] DESC;
END
GO

/* Factsheet'in bekleyen (Status = 2) önerisinin satırları; yoksa boş. Kind: Header | Room | Item.
   Header: ItemName alanın adı (Concept, TotalRooms, Period), Value belgedeki, CurrentValue factsheet'teki değer.
   Room  : RoomCount -> Quantity, MaxPax -> Capacity, Notes -> Condition kolonunda döner.
   Exists: factsheet'te aynı adla satır vardır (ya da başlık değeri aynıdır).
   SimilarName: aynı ad yoktur ama aynı bölümde ve sayfada benzer adlı olanak vardır (belge yeniden okununca model adı
             farklı yazabilir); o satırın adı, yoksa boş. Başka bir önerinin tam eşleştiği satır benzer sayılmaz.
   Selected: ekranın başlangıç seçimi. Var olan ya da benzeri olan satırlar ve dolu başlık alanları seçili gelmez. */
CREATE OR ALTER PROCEDURE [common].[GetHotelFactsheetProposalRowsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @FactsheetID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID  int = [system].[EntityFormID]('HotelFactsheets', 0);
    DECLARE @Content nvarchar(max) = NULL;
    DECLARE @Items   TABLE ([RowKey] varchar(20) NOT NULL PRIMARY KEY, [Section] tinyint NOT NULL,
                            [ItemName] nvarchar(200) NOT NULL, [PageNo] smallint NULL);
    DECLARE @Similar TABLE ([RowKey] varchar(20) NOT NULL PRIMARY KEY, [ItemName] nvarchar(200) NOT NULL);

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT TOP (1) @Content = P.[Content]
    FROM   [common].[HotelFactsheetProposals] AS P
    WHERE  P.[FactsheetID] = @FactsheetID
    AND    P.[Status] = 2
    AND    P.[Active] = 1
    ORDER BY P.[ProposalID] DESC;

    INSERT INTO @Items ([RowKey], [Section], [ItemName], [PageNo])
    SELECT I.[RowKey], I.[Section], I.[ItemName], I.[PageNo]
    FROM   [common].[FactsheetProposalItems](@Content) AS I
    WHERE  I.[ItemName] <> N'';

    INSERT INTO @Similar ([RowKey], [ItemName])
    SELECT I.[RowKey], MIN(X.[ItemName])
    FROM   @Items AS I
           INNER JOIN [common].[HotelFactsheetItems] AS X
                   ON  X.[FactsheetID] = @FactsheetID
                   AND X.[Active] = 1
                   AND X.[Section] = I.[Section]
                   AND (X.[PageNo] = I.[PageNo] OR X.[PageNo] IS NULL OR I.[PageNo] IS NULL)
           CROSS APPLY [common].[FactsheetNamesSimilar](I.[ItemName], X.[ItemName]) AS S
    WHERE  S.[Similar] = 1
    AND    NOT EXISTS (SELECT 1 FROM @Items AS O WHERE O.[Section] = X.[Section] AND O.[ItemName] = X.[ItemName])
    GROUP BY I.[RowKey];

    WITH Header AS
    (
        SELECT V.[RowNo], V.[Name], V.[Value], V.[CurrentValue], V.[IsEmpty]
        FROM   [common].[FactsheetProposalHeader](@Content) AS D
               INNER JOIN [common].[HotelFactsheets] AS F
                       ON  F.[FactsheetID] = @FactsheetID
                       AND F.[Active] = 1
               CROSS APPLY (VALUES
                   (1, N'Concept', D.[Concept], F.[Concept], IIF(F.[Concept] = N'', 1, 0)),
                   (2, N'TotalRooms', IIF(D.[TotalRooms] > 0, CONVERT(nvarchar(100), D.[TotalRooms]), N''),
                       IIF(F.[TotalRooms] > 0, CONVERT(nvarchar(100), F.[TotalRooms]), N''),
                       IIF(F.[TotalRooms] = 0, 1, 0)),
                   (3, N'Period',
                       IIF(D.[DateFrom] IS NULL, N'', CONCAT(CONVERT(varchar(10), D.[DateFrom], 23), N' - ',
                                                             CONVERT(varchar(10), D.[DateTo], 23))),
                       CONCAT(CONVERT(varchar(10), F.[DateFrom], 23), N' - ', CONVERT(varchar(10), F.[DateTo], 23)), 0)
               ) AS V ([RowNo], [Name], [Value], [CurrentValue], [IsEmpty])
        WHERE  V.[Value] <> N''
    ),
    AllRows AS
    (
        SELECT 1 AS [Part], H.[RowNo], CONCAT('H', H.[RowNo]) AS [RowKey], 'Header' AS [Kind], CONVERT(tinyint, 0) AS [Section],
               N'' AS [FeatureText], H.[Name] AS [ItemName], CONVERT(nvarchar(100), H.[Value]) AS [Value],
               CONVERT(nvarchar(100), H.[CurrentValue]) AS [CurrentValue], CONVERT(smallint, NULL) AS [Quantity],
               CONVERT(tinyint, 0) AS [FeeType], CONVERT(tinyint, 0) AS [Reservation],
               CONVERT(time(0), NULL) AS [TimeFrom], CONVERT(time(0), NULL) AS [TimeTo],
               CONVERT(date, NULL) AS [DateFrom], CONVERT(date, NULL) AS [DateTo],
               CONVERT(decimal(9, 2), NULL) AS [Area], CONVERT(decimal(5, 2), NULL) AS [DepthFrom],
               CONVERT(decimal(5, 2), NULL) AS [DepthTo], CONVERT(smallint, NULL) AS [Capacity],
               CONVERT(tinyint, NULL) AS [AgeFrom], CONVERT(tinyint, NULL) AS [AgeTo], N'' AS [Beds],
               N'' AS [Condition], CONVERT(smallint, NULL) AS [PageNo], N'' AS [Quote],
               IIF(H.[Value] = H.[CurrentValue], 1, 0) AS [Exists], H.[IsEmpty] AS [Selected],
               CONVERT(nvarchar(200), N'') AS [SimilarName]
        FROM   Header AS H
        UNION ALL
        SELECT 2, R.[RowNo], R.[RowKey], 'Room', 0, ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')),
               R.[RoomName], N'', N'', R.[RoomCount], 0, 0, NULL, NULL, NULL, NULL, R.[Area], NULL, NULL, R.[MaxPax],
               NULL, NULL, R.[Beds], R.[Notes], R.[PageNo], R.[Quote], E.[Exists], 1 - E.[Exists], N''
        FROM   [common].[FactsheetProposalRooms](@Content) AS R
               OUTER APPLY [system].[CaptionTexts](R.[ViewName], @Language) AS N
               CROSS APPLY (SELECT IIF(EXISTS (SELECT 1 FROM [common].[HotelFactsheetRooms] AS X
                                               WHERE X.[FactsheetID] = @FactsheetID AND X.[Active] = 1
                                               AND   X.[RoomName] = R.[RoomName]), 1, 0) AS [Exists]) AS E
        UNION ALL
        SELECT 3, I.[RowNo], I.[RowKey], 'Item', I.[Section], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')),
               I.[ItemName], N'', N'', I.[Quantity], I.[FeeType], I.[Reservation], I.[TimeFrom], I.[TimeTo],
               I.[DateFrom], I.[DateTo], I.[Area], I.[DepthFrom], I.[DepthTo], I.[Capacity], I.[AgeFrom], I.[AgeTo],
               N'', I.[Condition], I.[PageNo], I.[Quote], E.[Exists],
               IIF(E.[Exists] = 1 OR M.[RowKey] IS NOT NULL, 0, 1), IIF(E.[Exists] = 1, N'', ISNULL(M.[ItemName], N''))
        FROM   [common].[FactsheetProposalItems](@Content) AS I
               OUTER APPLY [system].[CaptionTexts](I.[FeatureName], @Language) AS N
               CROSS APPLY (SELECT IIF(EXISTS (SELECT 1 FROM [common].[HotelFactsheetItems] AS X
                                               WHERE X.[FactsheetID] = @FactsheetID AND X.[Active] = 1
                                               AND   X.[Section] = I.[Section]
                                               AND   X.[ItemName] = I.[ItemName]
                                               AND   (I.[ItemName] <> N'' OR X.[FeatureID] = I.[FeatureID])), 1, 0)
                                       AS [Exists]) AS E
               LEFT JOIN @Similar AS M
                      ON M.[RowKey] = I.[RowKey]
    )
    SELECT A.[RowKey], A.[Kind], A.[Section], A.[FeatureText], A.[ItemName], A.[Value], A.[CurrentValue], A.[Quantity],
           A.[FeeType], A.[Reservation], ISNULL(CONVERT(varchar(5), A.[TimeFrom], 108), '') AS [TimeFrom],
           ISNULL(CONVERT(varchar(5), A.[TimeTo], 108), '') AS [TimeTo],
           ISNULL(CONVERT(varchar(10), A.[DateFrom], 23), '') AS [DateFrom],
           ISNULL(CONVERT(varchar(10), A.[DateTo], 23), '') AS [DateTo], A.[Area], A.[DepthFrom], A.[DepthTo],
           A.[Capacity], A.[AgeFrom], A.[AgeTo], A.[Beds], A.[Condition], A.[PageNo], A.[Quote], A.[Exists], A.[Selected],
           A.[SimilarName]
    FROM   AllRows AS A
    ORDER BY A.[Part], A.[Section], A.[RowNo];
END
GO

/* UPDATE: seçilen satırları factsheet'e ekler ve öneriyi kapatır (Status 4). @Rows: virgülle ayrılmış RowKey
     listesi (ör. 'H2,R0,I4'). Odalar otelin odalarıyla eşleştirilmez; eşleştirme Odalar sekmesindedir.
     Factsheet taslak olmalıdır (422); öneri hazır değilse 409.
   DELETE: öneriden vazgeçer (Status 5); süren okumanın sonucu da atılır. Başlatma yetkisi (Create) yeterlidir.
   CREATE yoktur: okuma POST factsheets/{FactsheetID}/extract ile başlar. */
CREATE OR ALTER PROCEDURE [common].[CrudHotelFactsheetProposals]
(
    @ProposalID   int,
    @Rows         varchar(8000) = NULL,
    @RowVersion   bigint        = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID      int = [system].[EntityFormID]('HotelFactsheets', 0);
    DECLARE @Content     nvarchar(max);
    DECLARE @FactsheetID int = NULL;
    DECLARE @RowStatus   tinyint;
    DECLARE @RowVer      bigint;
    DECLARE @Selected TABLE ([RowKey] varchar(20) NOT NULL PRIMARY KEY);

    IF @Request NOT IN ('UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10443;
    IF @Request = 'UPDATE'
        EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    IF @Request = 'UPDATE'
    BEGIN
        INSERT INTO @Selected ([RowKey])
        SELECT DISTINCT LEFT(UPPER(LTRIM(RTRIM(S.[value]))), 20)
        FROM   STRING_SPLIT(ISNULL(@Rows, ''), ',') AS S
        WHERE  LTRIM(RTRIM(S.[value])) <> '';

        IF NOT EXISTS (SELECT 1 FROM @Selected)
            EXECUTE [system].[RaiseError] 400, 0, N'Select at least one row.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @FactsheetID = P.[FactsheetID],
               @RowStatus   = P.[Status],
               @Content     = P.[Content],
               @RowVer      = CONVERT(bigint, P.[Version])
        FROM   [common].[HotelFactsheetProposals] AS P WITH (UPDLOCK, HOLDLOCK)
        WHERE  P.[ProposalID] = @ProposalID
        AND    P.[Active] = 1;

        IF @FactsheetID IS NULL
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @RowStatus > 3 OR (@Request = 'UPDATE' AND (@RowStatus <> 2 OR @RowVersion <> @RowVer))
            EXECUTE [system].[RaiseError] 409, 0, N'The suggestions were changed by another user. Reload them.';

        IF @Request = 'UPDATE'
        BEGIN
            EXECUTE [common].[RequireDraftFactsheet] @FactsheetID;

            IF EXISTS (SELECT S.[RowKey] FROM @Selected AS S
                       EXCEPT
                       SELECT K.[RowKey]
                       FROM  (SELECT V.[RowKey] FROM (VALUES ('H1'), ('H2'), ('H3')) AS V ([RowKey])
                              UNION ALL
                              SELECT R.[RowKey] FROM [common].[FactsheetProposalRooms](@Content) AS R
                              UNION ALL
                              SELECT I.[RowKey] FROM [common].[FactsheetProposalItems](@Content) AS I) AS K)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected rows are not valid.';

            -- Belgede bulunmayan başlık değeri seçilmiş olsa bile var olanı silmez.
            IF EXISTS (SELECT 1 FROM @Selected AS S WHERE S.[RowKey] LIKE 'H%')
                UPDATE F
                SET    [Concept]         = IIF(H1.[RowKey] IS NOT NULL AND D.[Concept] <> N'', D.[Concept], F.[Concept]),
                       [TotalRooms]      = IIF(H2.[RowKey] IS NOT NULL AND D.[TotalRooms] > 0, D.[TotalRooms],
                                               F.[TotalRooms]),
                       [DateFrom]        = IIF(H3.[RowKey] IS NOT NULL AND D.[DateFrom] IS NOT NULL, D.[DateFrom],
                                               F.[DateFrom]),
                       [DateTo]          = IIF(H3.[RowKey] IS NOT NULL AND D.[DateFrom] IS NOT NULL, D.[DateTo],
                                               F.[DateTo]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                FROM   [common].[HotelFactsheets] AS F
                       CROSS APPLY [common].[FactsheetProposalHeader](@Content) AS D
                       LEFT JOIN @Selected AS H1 ON H1.[RowKey] = 'H1'
                       LEFT JOIN @Selected AS H2 ON H2.[RowKey] = 'H2'
                       LEFT JOIN @Selected AS H3 ON H3.[RowKey] = 'H3'
                WHERE  F.[FactsheetID] = @FactsheetID;

            INSERT INTO [common].[HotelFactsheetRooms]
                   ([FactsheetID], [RoomName], [RoomCount], [Area], [MaxPax], [Beds], [ViewID], [Notes], [PageNo],
                    [Order], [CreatedBy], [CreatedTerminal])
            SELECT @FactsheetID, R.[RoomName], R.[RoomCount], R.[Area], R.[MaxPax], R.[Beds], R.[ViewID], R.[Notes],
                   R.[PageNo], O.[LastOrder] + ROW_NUMBER() OVER (ORDER BY R.[RowNo]), @UserId, @UserTerminal
            FROM   [common].[FactsheetProposalRooms](@Content) AS R
                   INNER JOIN @Selected AS S
                           ON S.[RowKey] = R.[RowKey]
                   CROSS APPLY (SELECT ISNULL(MAX(X.[Order]), 0) AS [LastOrder]
                                FROM   [common].[HotelFactsheetRooms] AS X
                                WHERE  X.[FactsheetID] = @FactsheetID
                                AND    X.[Active] = 1) AS O;

            INSERT INTO [common].[HotelFactsheetItems]
                   ([FactsheetID], [Section], [FeatureID], [ItemName], [Quantity], [FeeType], [Reservation], [TimeFrom],
                    [TimeTo], [DateFrom], [DateTo], [Area], [DepthFrom], [DepthTo], [Capacity], [AgeFrom], [AgeTo],
                    [Condition], [PageNo], [Quote], [Order], [CreatedBy], [CreatedTerminal])
            SELECT @FactsheetID, I.[Section], I.[FeatureID], I.[ItemName], I.[Quantity], I.[FeeType], I.[Reservation],
                   I.[TimeFrom], I.[TimeTo], I.[DateFrom], I.[DateTo], I.[Area], I.[DepthFrom], I.[DepthTo],
                   I.[Capacity], I.[AgeFrom], I.[AgeTo], I.[Condition], I.[PageNo], I.[Quote],
                   O.[LastOrder] + ROW_NUMBER() OVER (PARTITION BY I.[Section] ORDER BY I.[RowNo]), @UserId, @UserTerminal
            FROM   [common].[FactsheetProposalItems](@Content) AS I
                   INNER JOIN @Selected AS S
                           ON S.[RowKey] = I.[RowKey]
                   CROSS APPLY (SELECT ISNULL(MAX(X.[Order]), 0) AS [LastOrder]
                                FROM   [common].[HotelFactsheetItems] AS X
                                WHERE  X.[FactsheetID] = @FactsheetID
                                AND    X.[Section] = I.[Section]
                                AND    X.[Active] = 1) AS O;
        END;

        UPDATE [common].[HotelFactsheetProposals]
        SET    [Status]          = IIF(@Request = 'UPDATE', 4, 5),
               [UpdatedBy]       = @UserId,
               [UpdatedTerminal] = @UserTerminal,
               [UpdatedAt]       = SYSUTCDATETIME()
        WHERE  [ProposalID] = @ProposalID;

        COMMIT TRANSACTION;

        SELECT @ProposalID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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

/* Ekran metinleri (label, 1003). Web metinleri İngilizcesiyle eşler; numara koda yazılmaz. Masaüstünün aynı
   metinleri tr.json'dadır. Yalnızca İngilizcesi label'larda olmayan metin eklenir. */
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
                (1588, N'Read with AI',
                       N'Yapay Zekâ ile Oku'),
                (1589, N'The document will be sent to the AI service to be read. Continue?',
                       N'Belge okunmak üzere yapay zekâ servisine gönderilecek. Devam edilsin mi?'),
                (1590, N'Continue',
                       N'Devam Et'),
                (1591, N'The document is being read. This can take a few minutes; you can continue working.',
                       N'Belge okunuyor. Birkaç dakika sürebilir; bu sırada çalışmaya devam edebilirsiniz.'),
                (1592, N'The suggestions are ready. Check them against the document and add the ones you want.',
                       N'Öneriler hazır. Belgeyle karşılaştırıp istediklerinizi ekleyin.'),
                (1593, N'Add Selected',
                       N'Seçilenleri Ekle'),
                (1594, N'Clear Selection',
                       N'Seçimi Kaldır'),
                (1595, N'Discard Suggestions',
                       N'Önerilerden Vazgeç'),
                (1596, N'Discard the suggestions?',
                       N'Önerilerden vazgeçilsin mi?'),
                (1597, N'Already Added',
                       N'Zaten Ekli'),
                (1598, N'Hotel in Document',
                       N'Belgedeki Otel'),
                (1599, N'Validity Period',
                       N'Geçerlilik Dönemi'),
                (1600, N'The document could not be read. Please try again.',
                       N'Belge okunamadı. Lütfen yeniden deneyin.'),
                (1601, N'The AI service is busy. Please try again shortly.',
                       N'Yapay zekâ servisi yoğun. Lütfen biraz sonra yeniden deneyin.'),
                (1602, N'The AI service did not read this document.',
                       N'Yapay zekâ servisi bu belgeyi okumadı.'),
                (1603, N'The document is too long to be read at once.',
                       N'Belge tek seferde okunamayacak kadar uzun.'),
                (1604, N'AI is not configured on the server',
                       N'Sunucuda yapay zekâ ayarlı değil.'),
                (1605, N'Other documents are being read. Please try again shortly.',
                       N'Başka belgeler okunuyor. Lütfen biraz sonra yeniden deneyin.'),
                (1606, N'The AI service account must be checked (API key or credit). Contact your administrator.',
                       N'Yapay zekâ servisinin hesabı kontrol edilmeli (API anahtarı ya da kredi). Yöneticinize başvurun.'),
                (1607, N'The document is for another season. Check the validity period of the FactSheet before adding the rows.',
                       N'Belge başka bir sezona ait. Satırları eklemeden önce FactSheet''in geçerlilik dönemini kontrol edin.'),
                (1608, N'Season in Document',
                       N'Belgedeki Sezon'),
                (1609, N'Similar Row Exists',
                       N'Benzeri Var')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                              CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'EN') AS T
                       WHERE  C.[CaptionType] = 1003
                       AND    C.[Active] = 1
                       AND    T.TextEN = V.[NameEN]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1588 AND 1609
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Kontrol: tablo, yordam ve metin sayıları (1, 5, en çok 22). */
SELECT (SELECT COUNT(*) FROM sys.tables AS T
        WHERE T.[object_id] = OBJECT_ID(N'[common].[HotelFactsheetProposals]')) AS [Tables],
       (SELECT COUNT(*) FROM sys.procedures AS P
        WHERE P.[name] LIKE N'%HotelFactsheetProposal%' AND SCHEMA_NAME(P.[schema_id]) = N'common') AS [Procedures],
       (SELECT COUNT(*) FROM [system].[Captions] AS C
        WHERE C.[Group] = 1003 AND C.[Lines] = 1003 AND C.[Order] BETWEEN 1588 AND 1609) AS [Captions];
GO
