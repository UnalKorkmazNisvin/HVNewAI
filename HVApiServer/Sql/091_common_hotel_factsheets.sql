/* ============================================================================
   HappyVerse - Otel FactSheet'leri (FactSheet ekranı, form 10190; 23.12.2026)
   Tekrar çalıştırılabilir. Önce 000-090 script'leri çalışmış olmalıdır; ardından R001 ve R002 yeniden çalışır.

   Amaç    : Her otelin farklı biçimde gönderdiği factsheet'ler ortak bir yapıda tutulur. Olanak adları tanım
             listesinden seçilir, belgedeki adları da saklanır: eşleşmeyen ad kaybolmaz.
   Tablolar: [common].[HotelFactsheets]        otel + geçerlilik dönemi + sezon + konsept + durum
             [common].[HotelFactsheetItems]    olanaklar (bölüm, standart özellik, ücret, saat, yaş ...)
             [common].[HotelFactsheetRooms]    belgedeki odalar
             [common].[HotelFactsheetRoomMaps] belge odası - [common].[Rooms] eşleşmesi (çoklu)
             [common].[HotelFactsheetFiles]    factsheet - otel dosyası bağlantısı ve belgenin dili
   Tanımlar: Commons 1173 (Hotel Properties) ve 1174 (Hotel Activities) boştu; başlangıç listesi eklenir. Tanımın
             [Lines] değeri varsayılan bölümüdür (Section).
   Section : 1 Genel, 2 Oda özellikleri, 3 Yeme içme, 4 Havuz ve plaj, 5 Spa, 6 Çocuk, 7 Aktivite
   FeeType : 0 belirtilmemiş, 1 ücretsiz, 2 ücretli, 3 koşullu
   Reservation: 0 belirtilmemiş, 1 gerekli değil, 2 gerekli
   Status  : 1 taslak, 2 onaylı, 3 arşiv
   Kurallar: Geçerlilik döneminin iki ucu da dahildir. Aynı otelin onaylı iki factsheet'i çakışamaz (409).
             Olanak, oda ve dosyalar yalnızca taslakta değişir; onaylı kayıt önce taslağa alınır.
             Otel kartı, kontrat ve oda kişi kombinasyonları buradan beslenmez.
   Yetki   : [system].[EntityFormID]('HotelFactsheets', 0) = 10190 (alt tablolar da). Yetki satırları vardır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[common].[FactsheetID]'))
    CREATE SEQUENCE [common].[FactsheetID] AS int START WITH 1001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[common].[FactsheetItemID]'))
    CREATE SEQUENCE [common].[FactsheetItemID] AS int START WITH 1001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[common].[FactsheetRoomID]'))
    CREATE SEQUENCE [common].[FactsheetRoomID] AS int START WITH 1001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[common].[FactsheetRoomMapID]'))
    CREATE SEQUENCE [common].[FactsheetRoomMapID] AS int START WITH 1001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[common].[FactsheetFileID]'))
    CREATE SEQUENCE [common].[FactsheetFileID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[common].[HotelFactsheets]', N'U') IS NULL
    CREATE TABLE [common].[HotelFactsheets]
    (
        [FactsheetID]      int            NOT NULL DEFAULT (NEXT VALUE FOR [common].[FactsheetID]),
        [HotelID]          int            NOT NULL,
        [SeasonID]         int            NOT NULL DEFAULT ((0)),
        [BoardID]          int            NOT NULL DEFAULT ((0)),
        [Concept]          nvarchar(100)  NOT NULL DEFAULT (N''),
        [DateFrom]         date           NOT NULL,
        [DateTo]           date           NOT NULL,
        [TotalRooms]       smallint       NOT NULL DEFAULT ((0)),
        [Notes]            nvarchar(1000) NOT NULL DEFAULT (N''),
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [ApprovedBy]       int            NOT NULL DEFAULT ((0)),
        [ApprovedAt]       datetime2(0)   NULL,
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_common_HotelFactsheets] PRIMARY KEY CLUSTERED ([FactsheetID]),
        CONSTRAINT [FK_common_HotelFactsheets_Hotels] FOREIGN KEY ([HotelID]) REFERENCES [common].[Hotels] ([HotelID]),
        CONSTRAINT [CK_common_HotelFactsheets_Dates] CHECK ([DateFrom] <= [DateTo]),
        CONSTRAINT [CK_common_HotelFactsheets_Status] CHECK ([Status] BETWEEN 1 AND 3),
        INDEX [IX_common_HotelFactsheets_Hotel] ([HotelID], [Status], [DateFrom], [DateTo], [Active]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [common].[HotelFactsheetsHistory]));
GO

IF OBJECT_ID(N'[common].[HotelFactsheetItems]', N'U') IS NULL
    CREATE TABLE [common].[HotelFactsheetItems]
    (
        [FactsheetItemID]  int            NOT NULL DEFAULT (NEXT VALUE FOR [common].[FactsheetItemID]),
        [FactsheetID]      int            NOT NULL,
        [Section]          tinyint        NOT NULL,
        [FeatureID]        int            NOT NULL DEFAULT ((0)),
        [ItemName]         nvarchar(200)  NOT NULL DEFAULT (N''),
        [Quantity]         smallint       NULL,
        [FeeType]          tinyint        NOT NULL DEFAULT ((0)),
        [Reservation]      tinyint        NOT NULL DEFAULT ((0)),
        [TimeFrom]         time(0)        NULL,
        [TimeTo]           time(0)        NULL,
        [DateFrom]         date           NULL,
        [DateTo]           date           NULL,
        [Area]             decimal(9, 2)  NULL,
        [DepthFrom]        decimal(5, 2)  NULL,
        [DepthTo]          decimal(5, 2)  NULL,
        [Capacity]         smallint       NULL,
        [AgeFrom]          tinyint        NULL,
        [AgeTo]            tinyint        NULL,
        [Condition]        nvarchar(500)  NOT NULL DEFAULT (N''),
        [PageNo]           smallint       NULL,
        [Quote]            nvarchar(1000) NOT NULL DEFAULT (N''),
        [Order]            smallint       NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_common_HotelFactsheetItems] PRIMARY KEY CLUSTERED ([FactsheetItemID]),
        CONSTRAINT [FK_common_HotelFactsheetItems_Factsheets] FOREIGN KEY ([FactsheetID])
            REFERENCES [common].[HotelFactsheets] ([FactsheetID]),
        CONSTRAINT [CK_common_HotelFactsheetItems_Codes]
            CHECK ([Section] BETWEEN 1 AND 7 AND [FeeType] BETWEEN 0 AND 3 AND [Reservation] BETWEEN 0 AND 2),
        INDEX [IX_common_HotelFactsheetItems_Factsheet] ([FactsheetID], [Active], [Section], [Order]),
        INDEX [IX_common_HotelFactsheetItems_Feature] ([FeatureID], [Active]) INCLUDE ([FactsheetID], [FeeType]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [common].[HotelFactsheetItemsHistory]));
GO

IF OBJECT_ID(N'[common].[HotelFactsheetRooms]', N'U') IS NULL
    CREATE TABLE [common].[HotelFactsheetRooms]
    (
        [FactsheetRoomID]  int            NOT NULL DEFAULT (NEXT VALUE FOR [common].[FactsheetRoomID]),
        [FactsheetID]      int            NOT NULL,
        [RoomName]         nvarchar(200)  NOT NULL,
        [RoomCount]        smallint       NULL,
        [Area]             decimal(9, 2)  NULL,
        [MaxPax]           tinyint        NULL,
        [Beds]             nvarchar(200)  NOT NULL DEFAULT (N''),
        [ViewID]           int            NOT NULL DEFAULT ((0)),
        [Notes]            nvarchar(500)  NOT NULL DEFAULT (N''),
        [PageNo]           smallint       NULL,
        [Order]            smallint       NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_common_HotelFactsheetRooms] PRIMARY KEY CLUSTERED ([FactsheetRoomID]),
        CONSTRAINT [FK_common_HotelFactsheetRooms_Factsheets] FOREIGN KEY ([FactsheetID])
            REFERENCES [common].[HotelFactsheets] ([FactsheetID]),
        INDEX [IX_common_HotelFactsheetRooms_Factsheet] ([FactsheetID], [Active], [Order]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [common].[HotelFactsheetRoomsHistory]));
GO

IF OBJECT_ID(N'[common].[HotelFactsheetRoomMaps]', N'U') IS NULL
    CREATE TABLE [common].[HotelFactsheetRoomMaps]
    (
        [FactsheetRoomMapID] int          NOT NULL DEFAULT (NEXT VALUE FOR [common].[FactsheetRoomMapID]),
        [FactsheetRoomID]  int            NOT NULL,
        [RoomID]           int            NOT NULL,
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_common_HotelFactsheetRoomMaps] PRIMARY KEY CLUSTERED ([FactsheetRoomMapID]),
        CONSTRAINT [FK_common_HotelFactsheetRoomMaps_FactsheetRooms] FOREIGN KEY ([FactsheetRoomID])
            REFERENCES [common].[HotelFactsheetRooms] ([FactsheetRoomID]),
        CONSTRAINT [FK_common_HotelFactsheetRoomMaps_Rooms] FOREIGN KEY ([RoomID])
            REFERENCES [common].[Rooms] ([RoomID]),
        INDEX [IX_common_HotelFactsheetRoomMaps_Room] ([FactsheetRoomID], [Active], [RoomID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [common].[HotelFactsheetRoomMapsHistory]));
GO

IF OBJECT_ID(N'[common].[HotelFactsheetFiles]', N'U') IS NULL
    CREATE TABLE [common].[HotelFactsheetFiles]
    (
        [FactsheetFileID]  int            NOT NULL DEFAULT (NEXT VALUE FOR [common].[FactsheetFileID]),
        [FactsheetID]      int            NOT NULL,
        [FileID]           int            NOT NULL,
        [LanguageCode]     varchar(3)     NOT NULL DEFAULT (''),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_common_HotelFactsheetFiles] PRIMARY KEY CLUSTERED ([FactsheetFileID]),
        CONSTRAINT [FK_common_HotelFactsheetFiles_Factsheets] FOREIGN KEY ([FactsheetID])
            REFERENCES [common].[HotelFactsheets] ([FactsheetID]),
        CONSTRAINT [FK_common_HotelFactsheetFiles_HotelFiles] FOREIGN KEY ([FileID])
            REFERENCES [common].[HotelFiles] ([FileID]),
        INDEX [IX_common_HotelFactsheetFiles_Factsheet] ([FactsheetID], [Active], [FileID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [common].[HotelFactsheetFilesHistory]));
GO

/* Factsheet'ler: otel adı, sonra en yeni dönem başta. Süzgeçler: <= 0 ise tümü.
     @Search   : otel adında (İngilizce / kullanıcı dili), otel kodunda ya da konseptte geçen parça.
     @SortBy   : Hotel (varsayılan), Date, Status, Id; başına '-' azalan sıra.
     @Page     : 1'den başlar. @PageSize: boş ya da <= 0 ise sayfalama yok; en çok 500.
   @View = 1: ekranın seçim listeleri (tek istek; tanım ekranlarına yetki gerekmez). Kolonlar: Kind (Season, Board,
     View, Feature), ID, Name, Section (Feature'ın varsayılan bölümü), DateFrom / DateTo (sezonun dönemi). */
CREATE OR ALTER PROCEDURE [common].[GetHotelFactsheetsList]
(
    @UserId   int,
    @Language varchar(3)    = 'EN',
    @HotelID  int           = 0,
    @SeasonID int           = 0,
    @Status   smallint      = 0,
    @View     tinyint       = 0,
    @Search   nvarchar(100) = NULL,
    @SortBy   varchar(20)   = NULL,
    @Page     int           = NULL,
    @PageSize int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFactsheets', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT CASE C.[CommonType] WHEN 1197 THEN 'Season'
                                   WHEN 1151 THEN 'Board'
                                   WHEN 1177 THEN 'View'
                                   ELSE 'Feature'
               END AS [Kind],
               C.[CommonID] AS [ID],
               COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), C.[CommonCode], N'') AS [Name],
               IIF(C.[CommonType] IN (1173, 1174), C.[Lines], 0) AS [Section],
               IIF(C.[CommonType] = 1197, CONVERT(varchar(10), C.[DateFrom], 23), '') AS [DateFrom],
               IIF(C.[CommonType] = 1197, CONVERT(varchar(10), C.[DateTo], 23), '') AS [DateTo]
        FROM   [system].[Commons] AS C
               CROSS APPLY [system].[CaptionTexts](C.[CommonName], @Language) AS N
        WHERE  C.[CommonType] IN (1151, 1173, 1174, 1177, 1197)
        AND    C.[Active] = 1
        AND    C.[Status] = 1
        ORDER BY [Kind], [Section], IIF(C.[CommonType] = 1197, -C.[Order], C.[Order]), [Name];

        RETURN;
    END;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, NULL, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(@Size IS NULL OR ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);
    DECLARE @Sort varchar(20) = UPPER(LTRIM(RTRIM(ISNULL(@SortBy, ''))));
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    SELECT F.[FactsheetID], F.[HotelID], ISNULL(H.[HotelCode], '') AS [HotelCode],
           ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName], F.[SeasonID],
           ISNULL(S.[CommonCode], N'') AS [SeasonCode], F.[BoardID],
           ISNULL(NULLIF(BN.TextUser, N''), ISNULL(BN.TextEN, N'')) AS [BoardText], F.[Concept], F.[DateFrom],
           F.[DateTo], F.[TotalRooms], F.[Status],
           (SELECT COUNT(*) FROM [common].[HotelFactsheetItems] AS I
            WHERE I.[FactsheetID] = F.[FactsheetID] AND I.[Active] = 1) AS [ItemCount],
           (SELECT COUNT(*) FROM [common].[HotelFactsheetFiles] AS L
            WHERE L.[FactsheetID] = F.[FactsheetID] AND L.[Active] = 1) AS [FileCount],
           COUNT(*) OVER () AS [TotalCount]
    FROM   [common].[HotelFactsheets] AS F
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = F.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Commons] AS S
                  ON  S.[CommonID] = F.[SeasonID]
                  AND F.[SeasonID] > 0
           LEFT JOIN [system].[Commons] AS B
                  ON  B.[CommonID] = F.[BoardID]
                  AND F.[BoardID] > 0
           OUTER APPLY [system].[CaptionTexts](B.[CommonName], @Language) AS BN
    WHERE  F.[Active] = 1
    AND    (ISNULL(@HotelID, 0) <= 0 OR F.[HotelID] = @HotelID)
    AND    (ISNULL(@SeasonID, 0) <= 0 OR F.[SeasonID] = @SeasonID)
    AND    (ISNULL(@Status, 0) <= 0 OR F.[Status] = @Status)
    AND    (@Like IS NULL OR HN.TextEN LIKE @Like ESCAPE N'\' OR HN.TextUser LIKE @Like ESCAPE N'\'
            OR H.[HotelCode] LIKE @Like ESCAPE N'\' OR F.[Concept] LIKE @Like ESCAPE N'\')
    ORDER BY CASE WHEN @Sort = 'DATE' THEN F.[DateFrom] END,
             CASE WHEN @Sort = '-DATE' THEN F.[DateFrom] END DESC,
             CASE WHEN @Sort = 'STATUS' THEN F.[Status] END,
             CASE WHEN @Sort = '-STATUS' THEN F.[Status] END DESC,
             CASE WHEN @Sort = 'ID' THEN F.[FactsheetID] END,
             CASE WHEN @Sort = '-ID' THEN F.[FactsheetID] END DESC,
             CASE WHEN @Sort = '-HOTEL' THEN HN.TextEN END DESC,
             HN.TextEN, F.[HotelID], F.[DateFrom] DESC, F.[FactsheetID]
    OFFSET @Skip ROWS FETCH NEXT ISNULL(@Size, 2147483647) ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Tek factsheet. CardTotalRooms: otel kartındaki oda sayısı; ekran belgedekiyle farkı gösterir, karta yazmaz.
   Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[GetHotelFactsheetsItem]
(
    @FactsheetID int,
    @UserId      int,
    @Language    varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFactsheets', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT F.[FactsheetID], F.[HotelID], ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName],
           F.[SeasonID], F.[BoardID], F.[Concept], F.[DateFrom], F.[DateTo], F.[TotalRooms],
           ISNULL(H.[TotalRooms], 0) AS [CardTotalRooms], F.[Notes], F.[Status], F.[ApprovedBy],
           ISNULL(U.[FullName], '') AS [ApprovedByName],
           ISNULL(CONVERT(varchar(19), F.[ApprovedAt], 126) + 'Z', '') AS [ApprovedAt],
           CONVERT(bigint, F.[Version]) AS [RowVersion]
    FROM   [common].[HotelFactsheets] AS F
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = F.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Users] AS U
                  ON  U.[UsersID] = F.[ApprovedBy]
                  AND F.[ApprovedBy] > 0
    WHERE  F.[FactsheetID] = @FactsheetID
    AND    F.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. NULL gelen alan UPDATE'te değişmez.
   CREATE: otel ve geçerlilik dönemi zorunlu; kayıt taslak (1) açılır.
   UPDATE: alanlar yalnızca taslakta değişir (422); otel değişmez (422).
     @Status 2 = onayla: en az bir olanak ya da oda ister; aynı otelin onaylı başka bir factsheet'iyle dönemi
     çakışıyorsa 409. Onaylayan ve onay zamanı yazılır. @Status 1 = taslağa al (onay bilgisi silinir).
     @Status 3 = arşivle. Otel kartına hiçbir şey yazılmaz.
   DELETE: onaylı kayıt silinmez (422); Active = 9 (olanaklar, odalar ve dosya bağlantıları tabloda kalır).
   @RowVersion verilmişse ve kayıt bu arada değişmişse 409. */
CREATE OR ALTER PROCEDURE [common].[CrudHotelFactsheets]
(
    @FactsheetID  int,
    @HotelID      int            = NULL,
    @SeasonID     int            = NULL,
    @BoardID      int            = NULL,
    @Concept      nvarchar(100)  = NULL,
    @DateFrom     date           = NULL,
    @DateTo       date           = NULL,
    @TotalRooms   smallint       = NULL,
    @Notes        nvarchar(1000) = NULL,
    @Status       tinyint        = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID     int = [system].[EntityFormID]('HotelFactsheets', 0);
    DECLARE @GrantLevel int;
    DECLARE @RowHotel   int = NULL;
    DECLARE @RowStatus  tinyint;
    DECLARE @RowFrom    date;
    DECLARE @RowTo      date;
    DECLARE @RowVer     bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    IF @Request = 'CREATE'
       AND NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The hotel is not valid.';

    IF @Request = 'CREATE' AND (@DateFrom IS NULL OR @DateTo IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'The validity dates are required.';

    IF @Request <> 'DELETE' AND ISNULL(@SeasonID, 0) > 0
       AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS C
                       WHERE C.[CommonID] = @SeasonID AND C.[CommonType] = 1197 AND C.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The season is not valid.';

    IF @Request <> 'DELETE' AND ISNULL(@BoardID, 0) > 0
       AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS C
                       WHERE C.[CommonID] = @BoardID AND C.[CommonType] = 1151 AND C.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The board is not valid.';

    IF @TotalRooms < 0
        EXECUTE [system].[RaiseError] 400, 0, N'The number of rooms cannot be negative.';

    IF @Status IS NOT NULL AND @Status NOT BETWEEN 1 AND 3
        EXECUTE [system].[RaiseError] 400, 0, N'The status is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            IF @DateFrom > @DateTo
                EXECUTE [system].[RaiseError] 400, 0, N'The start date cannot be later than the end date.';

            SET @FactsheetID = NEXT VALUE FOR [common].[FactsheetID];

            INSERT INTO [common].[HotelFactsheets]
                   ([FactsheetID], [HotelID], [SeasonID], [BoardID], [Concept], [DateFrom], [DateTo], [TotalRooms],
                    [Notes], [Status], [CreatedBy], [CreatedTerminal])
            VALUES (@FactsheetID, @HotelID, ISNULL(@SeasonID, 0), ISNULL(@BoardID, 0),
                    LTRIM(RTRIM(ISNULL(@Concept, N''))), @DateFrom, @DateTo, ISNULL(@TotalRooms, 0),
                    ISNULL(@Notes, N''), 1, @UserId, @UserTerminal);
        END
        ELSE
        BEGIN
            SELECT @RowHotel  = F.[HotelID],
                   @RowStatus = F.[Status],
                   @RowFrom   = F.[DateFrom],
                   @RowTo     = F.[DateTo],
                   @RowVer    = CONVERT(bigint, F.[Version])
            FROM   [common].[HotelFactsheets] AS F WITH (UPDLOCK, HOLDLOCK)
            WHERE  F.[FactsheetID] = @FactsheetID
            AND    F.[Active] = 1;

            IF @RowHotel IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            IF @Request = 'DELETE'
            BEGIN
                IF @RowStatus = 2
                    EXECUTE [system].[RaiseError] 422, 0,
                        N'An approved factsheet cannot be deleted. Archive it or return it to draft first.';

                UPDATE [common].[HotelFactsheets]
                SET    [Active]          = 9,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [FactsheetID] = @FactsheetID;
            END
            ELSE
            BEGIN
                IF ISNULL(NULLIF(@HotelID, 0), @RowHotel) <> @RowHotel
                    EXECUTE [system].[RaiseError] 422, 0, N'The hotel of a factsheet cannot be changed.';

                IF @RowStatus <> 1
                   AND (@SeasonID IS NOT NULL OR @BoardID IS NOT NULL OR @Concept IS NOT NULL OR @DateFrom IS NOT NULL
                        OR @DateTo IS NOT NULL OR @TotalRooms IS NOT NULL OR @Notes IS NOT NULL)
                    EXECUTE [system].[RaiseError] 422, 0, N'Only a draft factsheet can be changed.';

                SET @Status   = ISNULL(@Status, @RowStatus);
                SET @DateFrom = ISNULL(@DateFrom, @RowFrom);
                SET @DateTo   = ISNULL(@DateTo, @RowTo);

                IF @DateFrom > @DateTo
                    EXECUTE [system].[RaiseError] 400, 0, N'The start date cannot be later than the end date.';

                IF @Status = 2 AND @RowStatus <> 2
                BEGIN
                    IF @RowStatus <> 1
                        EXECUTE [system].[RaiseError] 422, 0, N'Only a draft factsheet can be approved.';

                    IF NOT EXISTS (SELECT 1 FROM [common].[HotelFactsheetItems] AS I
                                   WHERE I.[FactsheetID] = @FactsheetID AND I.[Active] = 1)
                       AND NOT EXISTS (SELECT 1 FROM [common].[HotelFactsheetRooms] AS R
                                       WHERE R.[FactsheetID] = @FactsheetID AND R.[Active] = 1)
                        EXECUTE [system].[RaiseError] 422, 0, N'An empty factsheet cannot be approved.';

                    -- Otelin satırları kilitlenir: aynı anda iki onay çakışan dönem bırakamaz.
                    IF EXISTS (SELECT 1
                               FROM   [common].[HotelFactsheets] AS X WITH (UPDLOCK, HOLDLOCK)
                               WHERE  X.[HotelID] = @RowHotel
                               AND    X.[Status] = 2
                               AND    X.[Active] = 1
                               AND    X.[FactsheetID] <> @FactsheetID
                               AND    X.[DateFrom] <= @DateTo
                               AND    X.[DateTo] >= @DateFrom)
                        EXECUTE [system].[RaiseError] 409, 0,
                            N'The hotel already has an approved factsheet in this period.';
                END;

                UPDATE [common].[HotelFactsheets]
                SET    [SeasonID]        = ISNULL(@SeasonID, [SeasonID]),
                       [BoardID]         = ISNULL(@BoardID, [BoardID]),
                       [Concept]         = LTRIM(RTRIM(ISNULL(@Concept, [Concept]))),
                       [DateFrom]        = @DateFrom,
                       [DateTo]          = @DateTo,
                       [TotalRooms]      = ISNULL(@TotalRooms, [TotalRooms]),
                       [Notes]           = ISNULL(@Notes, [Notes]),
                       [Status]          = @Status,
                       [ApprovedBy]      = CASE WHEN @Status = 1 THEN 0
                                                WHEN @Status = 2 AND @RowStatus <> 2 THEN @UserId
                                                ELSE [ApprovedBy] END,
                       [ApprovedAt]      = CASE WHEN @Status = 1 THEN NULL
                                                WHEN @Status = 2 AND @RowStatus <> 2 THEN SYSUTCDATETIME()
                                                ELSE [ApprovedAt] END,
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [FactsheetID] = @FactsheetID;
            END;
        END;

        COMMIT TRANSACTION;

        SELECT @FactsheetID AS ItemID, 1 AS RequestResult;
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

/* Olanak, oda ve dosya yordamlarının ortak denetimi; çağıranın transaction'ında çalışır. Factsheet satırı
   kilitlenir (bu arada onaylanamaz); kayıt yoksa 404, taslak değilse 422. */
CREATE OR ALTER PROCEDURE [common].[RequireDraftFactsheet]
(
    @FactsheetID int,
    @HotelID     int = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Status tinyint = NULL;

    SELECT @Status  = F.[Status],
           @HotelID = F.[HotelID]
    FROM   [common].[HotelFactsheets] AS F WITH (UPDLOCK, HOLDLOCK)
    WHERE  F.[FactsheetID] = @FactsheetID
    AND    F.[Active] = 1;

    IF @Status IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'The factsheet was not found.';

    IF @Status <> 1
        EXECUTE [system].[RaiseError] 422, 0, N'Only a draft factsheet can be changed.';
END
GO

/* Factsheet'in olanakları, bölüm ve sıraya göre. FeatureText: standart özelliğin adı (eşleşmediyse boş). */
CREATE OR ALTER PROCEDURE [common].[GetHotelFactsheetItemsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @FactsheetID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFactsheetItems', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT I.[FactsheetItemID], I.[FactsheetID], I.[Section], I.[FeatureID],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [FeatureText], I.[ItemName], I.[Quantity],
           I.[FeeType], I.[Reservation], ISNULL(CONVERT(varchar(5), I.[TimeFrom], 108), '') AS [TimeFrom],
           ISNULL(CONVERT(varchar(5), I.[TimeTo], 108), '') AS [TimeTo],
           ISNULL(CONVERT(varchar(10), I.[DateFrom], 23), '') AS [DateFrom],
           ISNULL(CONVERT(varchar(10), I.[DateTo], 23), '') AS [DateTo], I.[Area], I.[DepthFrom], I.[DepthTo],
           I.[Capacity], I.[AgeFrom], I.[AgeTo], I.[Condition], I.[PageNo], I.[Quote], I.[Order],
           CONVERT(bigint, I.[Version]) AS [RowVersion]
    FROM   [common].[HotelFactsheetItems] AS I
           INNER JOIN [common].[HotelFactsheets] AS F
                   ON  F.[FactsheetID] = I.[FactsheetID]
                   AND F.[Active] = 1
           LEFT JOIN [system].[Commons] AS C
                  ON  C.[CommonID] = I.[FeatureID]
                  AND I.[FeatureID] > 0
           OUTER APPLY [system].[CaptionTexts](C.[CommonName], @Language) AS N
    WHERE  I.[FactsheetID] = @FactsheetID
    AND    I.[Active] = 1
    ORDER BY I.[Section], I.[Order], I.[FactsheetItemID];
END
GO

/* @Request: CREATE | UPDATE | DELETE; factsheet taslak olmalıdır (422).
   UPDATE kaydın BÜTÜN alanlarını yazar: gönderilmeyen (NULL) alan boşaltılır, böylece sayı, saat ve tarih alanları
   silinebilir. Yalnızca @Section, @Order NULL ise korunur; @FactsheetID değişmez.
   Standart özellik (@FeatureID, Commons 1173 / 1174) ya da belgedeki ad (@ItemName) zorunludur.
   Saatler HH:MM; bitiş başlangıçtan küçük olabilir (gece yarısını geçen bar). */
CREATE OR ALTER PROCEDURE [common].[CrudHotelFactsheetItems]
(
    @FactsheetItemID int,
    @FactsheetID  int            = NULL,
    @Section      tinyint        = NULL,
    @FeatureID    int            = NULL,
    @ItemName     nvarchar(200)  = NULL,
    @Quantity     smallint       = NULL,
    @FeeType      tinyint        = NULL,
    @Reservation  tinyint        = NULL,
    @TimeFrom     varchar(5)     = NULL,
    @TimeTo       varchar(5)     = NULL,
    @DateFrom     date           = NULL,
    @DateTo       date           = NULL,
    @Area         decimal(9, 2)  = NULL,
    @DepthFrom    decimal(5, 2)  = NULL,
    @DepthTo      decimal(5, 2)  = NULL,
    @Capacity     smallint       = NULL,
    @AgeFrom      tinyint        = NULL,
    @AgeTo        tinyint        = NULL,
    @Condition    nvarchar(500)  = NULL,
    @PageNo       smallint       = NULL,
    @Quote        nvarchar(1000) = NULL,
    @Order        smallint       = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID       int = [system].[EntityFormID]('HotelFactsheetItems', 0);
    DECLARE @GrantLevel   int;
    DECLARE @RowFactsheet int = NULL;
    DECLARE @RowVer       bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    IF @Request <> 'DELETE'
    BEGIN
        SET @ItemName  = LTRIM(RTRIM(ISNULL(@ItemName, N'')));
        SET @FeatureID = ISNULL(@FeatureID, 0);
        SET @TimeFrom  = NULLIF(LTRIM(RTRIM(@TimeFrom)), '');
        SET @TimeTo    = NULLIF(LTRIM(RTRIM(@TimeTo)), '');

        IF @FeatureID <= 0 AND @ItemName = N''
            EXECUTE [system].[RaiseError] 400, 0, N'Select a standard feature or enter the name in the document.';

        IF @FeatureID > 0
           AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS C
                           WHERE C.[CommonID] = @FeatureID AND C.[CommonType] IN (1173, 1174) AND C.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The standard feature is not valid.';

        IF (@Request = 'CREATE' AND @Section IS NULL) OR @Section NOT BETWEEN 1 AND 7
            EXECUTE [system].[RaiseError] 400, 0, N'The section is not valid.';

        IF ISNULL(@FeeType, 0) > 3 OR ISNULL(@Reservation, 0) > 2
            EXECUTE [system].[RaiseError] 400, 0, N'The fee type or the reservation rule is not valid.';

        IF @TimeFrom NOT LIKE '[0-2][0-9]:[0-5][0-9]' OR @TimeTo NOT LIKE '[0-2][0-9]:[0-5][0-9]'
           OR (@TimeFrom IS NOT NULL AND TRY_CONVERT(time(0), @TimeFrom) IS NULL)
           OR (@TimeTo IS NOT NULL AND TRY_CONVERT(time(0), @TimeTo) IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'The time must be HH:MM.';

        IF @DateFrom > @DateTo
            EXECUTE [system].[RaiseError] 400, 0, N'The start date cannot be later than the end date.';

        IF @AgeFrom > @AgeTo OR @DepthFrom > @DepthTo
            EXECUTE [system].[RaiseError] 400, 0, N'The start of a range cannot be greater than its end.';

        IF @Quantity < 0 OR @Area < 0 OR @DepthFrom < 0 OR @DepthTo < 0 OR @Capacity < 0 OR @PageNo < 0
            EXECUTE [system].[RaiseError] 400, 0, N'The numbers cannot be negative.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowFactsheet = I.[FactsheetID],
                   @RowVer       = CONVERT(bigint, I.[Version])
            FROM   [common].[HotelFactsheetItems] AS I WITH (UPDLOCK, HOLDLOCK)
            WHERE  I.[FactsheetItemID] = @FactsheetItemID
            AND    I.[Active] = 1;

            IF @RowFactsheet IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            SET @FactsheetID = @RowFactsheet;
        END;

        EXECUTE [common].[RequireDraftFactsheet] @FactsheetID;

        IF @Request = 'CREATE'
        BEGIN
            SET @FactsheetItemID = NEXT VALUE FOR [common].[FactsheetItemID];

            IF @Order IS NULL
                SELECT @Order = ISNULL(MAX(I.[Order]), 0) + 1
                FROM   [common].[HotelFactsheetItems] AS I
                WHERE  I.[FactsheetID] = @FactsheetID
                AND    I.[Section] = @Section
                AND    I.[Active] = 1;

            INSERT INTO [common].[HotelFactsheetItems]
                   ([FactsheetItemID], [FactsheetID], [Section], [FeatureID], [ItemName], [Quantity], [FeeType],
                    [Reservation], [TimeFrom], [TimeTo], [DateFrom], [DateTo], [Area], [DepthFrom], [DepthTo],
                    [Capacity], [AgeFrom], [AgeTo], [Condition], [PageNo], [Quote], [Order], [CreatedBy],
                    [CreatedTerminal])
            VALUES (@FactsheetItemID, @FactsheetID, @Section, @FeatureID, @ItemName, @Quantity, ISNULL(@FeeType, 0),
                    ISNULL(@Reservation, 0), @TimeFrom, @TimeTo, @DateFrom, @DateTo, @Area, @DepthFrom, @DepthTo,
                    @Capacity, @AgeFrom, @AgeTo, ISNULL(@Condition, N''), @PageNo, ISNULL(@Quote, N''), @Order,
                    @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [common].[HotelFactsheetItems]
            SET    [Section]         = ISNULL(@Section, [Section]),
                   [FeatureID]       = @FeatureID,
                   [ItemName]        = @ItemName,
                   [Quantity]        = @Quantity,
                   [FeeType]         = ISNULL(@FeeType, 0),
                   [Reservation]     = ISNULL(@Reservation, 0),
                   [TimeFrom]        = @TimeFrom,
                   [TimeTo]          = @TimeTo,
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [Area]            = @Area,
                   [DepthFrom]       = @DepthFrom,
                   [DepthTo]         = @DepthTo,
                   [Capacity]        = @Capacity,
                   [AgeFrom]         = @AgeFrom,
                   [AgeTo]           = @AgeTo,
                   [Condition]       = ISNULL(@Condition, N''),
                   [PageNo]          = @PageNo,
                   [Quote]           = ISNULL(@Quote, N''),
                   [Order]           = ISNULL(@Order, [Order]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [FactsheetItemID] = @FactsheetItemID;
        ELSE
            UPDATE [common].[HotelFactsheetItems]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [FactsheetItemID] = @FactsheetItemID;

        COMMIT TRANSACTION;

        SELECT @FactsheetItemID AS ItemID, 1 AS RequestResult;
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

/* @View = 0: belgedeki odalar. RoomIDs: eşleşen [common].[Rooms] numaraları (virgülle), RoomsText: adları.
   @View = 1: factsheet'in otelinin aktif odaları (eşleştirme listesi): RoomID, RoomCode, RoomName, RoomCount, MaxPax. */
CREATE OR ALTER PROCEDURE [common].[GetHotelFactsheetRoomsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @FactsheetID int        = 0,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFactsheetRooms', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT R.[RoomID], ISNULL(R.[RoomCode], N'') AS [RoomCode],
               ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [RoomName], R.[RoomCount], R.[MaxPax]
        FROM   [common].[HotelFactsheets] AS F
               INNER JOIN [common].[Rooms] AS R
                       ON  R.[HotelID] = F.[HotelID]
                       AND R.[Active] = 1
               OUTER APPLY [system].[CaptionTexts](R.[RoomName], @Language) AS N
        WHERE  F.[FactsheetID] = @FactsheetID
        AND    F.[Active] = 1
        ORDER BY R.[Order], R.[RoomID];

        RETURN;
    END;

    SELECT D.[FactsheetRoomID], D.[FactsheetID], D.[RoomName], D.[RoomCount], D.[Area], D.[MaxPax], D.[Beds],
           D.[ViewID], ISNULL(NULLIF(V.TextUser, N''), ISNULL(V.TextEN, N'')) AS [ViewText], D.[Notes], D.[PageNo],
           D.[Order], ISNULL(M.[RoomIDs], '') AS [RoomIDs], ISNULL(M.[RoomsText], N'') AS [RoomsText],
           CONVERT(bigint, D.[Version]) AS [RowVersion]
    FROM   [common].[HotelFactsheetRooms] AS D
           INNER JOIN [common].[HotelFactsheets] AS F
                   ON  F.[FactsheetID] = D.[FactsheetID]
                   AND F.[Active] = 1
           LEFT JOIN [system].[Commons] AS C
                  ON  C.[CommonID] = D.[ViewID]
                  AND D.[ViewID] > 0
           OUTER APPLY [system].[CaptionTexts](C.[CommonName], @Language) AS V
           OUTER APPLY (SELECT STRING_AGG(CAST(X.[RoomID] AS varchar(max)), ',')
                                   WITHIN GROUP (ORDER BY X.[RoomID]) AS [RoomIDs],
                               STRING_AGG(CAST(COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), R.[RoomCode], N'')
                                               AS nvarchar(max)), N', ')
                                   WITHIN GROUP (ORDER BY X.[RoomID]) AS [RoomsText]
                        FROM   [common].[HotelFactsheetRoomMaps] AS X
                               INNER JOIN [common].[Rooms] AS R
                                       ON  R.[RoomID] = X.[RoomID]
                                       AND R.[Active] = 1
                               OUTER APPLY [system].[CaptionTexts](R.[RoomName], @Language) AS N
                        WHERE  X.[FactsheetRoomID] = D.[FactsheetRoomID]
                        AND    X.[Active] = 1) AS M
    WHERE  D.[FactsheetID] = @FactsheetID
    AND    D.[Active] = 1
    ORDER BY D.[Order], D.[FactsheetRoomID];
END
GO

/* @Request: CREATE | UPDATE | DELETE; factsheet taslak olmalıdır (422). UPDATE bütün alanları yazar (NULL gelen
   boşaltılır); @Order ve @RoomIDs NULL ise korunur.
   @RoomIDs: eşleşen otel odaları, virgülle ayrılmış RoomID; boş metin eşleşmeleri kaldırır. Odalar factsheet'in
   otelinin aktif odaları olmalıdır (400). [common].[Rooms] değişmez. */
CREATE OR ALTER PROCEDURE [common].[CrudHotelFactsheetRooms]
(
    @FactsheetRoomID int,
    @FactsheetID  int            = NULL,
    @RoomName     nvarchar(200)  = NULL,
    @RoomCount    smallint       = NULL,
    @Area         decimal(9, 2)  = NULL,
    @MaxPax       tinyint        = NULL,
    @Beds         nvarchar(200)  = NULL,
    @ViewID       int            = NULL,
    @Notes        nvarchar(500)  = NULL,
    @PageNo       smallint       = NULL,
    @Order        smallint       = NULL,
    @RoomIDs      varchar(4000)  = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID       int = [system].[EntityFormID]('HotelFactsheetRooms', 0);
    DECLARE @GrantLevel   int;
    DECLARE @HotelID      int;
    DECLARE @RowFactsheet int = NULL;
    DECLARE @RowVer       bigint;
    DECLARE @Rooms TABLE ([RoomID] int NOT NULL PRIMARY KEY);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    IF @Request <> 'DELETE'
    BEGIN
        SET @RoomName = LTRIM(RTRIM(ISNULL(@RoomName, N'')));

        IF @RoomName = N''
            EXECUTE [system].[RaiseError] 400, 0, N'The room name is required.';

        IF ISNULL(@ViewID, 0) > 0
           AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS C
                           WHERE C.[CommonID] = @ViewID AND C.[CommonType] = 1177 AND C.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The room view is not valid.';

        IF @RoomCount < 0 OR @Area < 0 OR @PageNo < 0
            EXECUTE [system].[RaiseError] 400, 0, N'The numbers cannot be negative.';

        IF EXISTS (SELECT 1 FROM STRING_SPLIT(ISNULL(@RoomIDs, ''), ',') AS S
                   WHERE LTRIM(RTRIM(S.[value])) <> '' AND TRY_CONVERT(int, S.[value]) IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'The room list is not valid.';

        INSERT INTO @Rooms ([RoomID])
        SELECT DISTINCT TRY_CONVERT(int, S.[value])
        FROM   STRING_SPLIT(ISNULL(@RoomIDs, ''), ',') AS S
        WHERE  LTRIM(RTRIM(S.[value])) <> '';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowFactsheet = D.[FactsheetID],
                   @RowVer       = CONVERT(bigint, D.[Version])
            FROM   [common].[HotelFactsheetRooms] AS D WITH (UPDLOCK, HOLDLOCK)
            WHERE  D.[FactsheetRoomID] = @FactsheetRoomID
            AND    D.[Active] = 1;

            IF @RowFactsheet IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            SET @FactsheetID = @RowFactsheet;
        END;

        EXECUTE [common].[RequireDraftFactsheet] @FactsheetID, @HotelID OUTPUT;

        IF EXISTS (SELECT 1
                   FROM   @Rooms AS S
                          LEFT JOIN [common].[Rooms] AS R
                                 ON  R.[RoomID] = S.[RoomID]
                                 AND R.[HotelID] = @HotelID
                                 AND R.[Active] = 1
                   WHERE  R.[RoomID] IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'The matched rooms must belong to the hotel of the factsheet.';

        IF @Request = 'CREATE'
        BEGIN
            SET @FactsheetRoomID = NEXT VALUE FOR [common].[FactsheetRoomID];

            IF @Order IS NULL
                SELECT @Order = ISNULL(MAX(D.[Order]), 0) + 1
                FROM   [common].[HotelFactsheetRooms] AS D
                WHERE  D.[FactsheetID] = @FactsheetID
                AND    D.[Active] = 1;

            INSERT INTO [common].[HotelFactsheetRooms]
                   ([FactsheetRoomID], [FactsheetID], [RoomName], [RoomCount], [Area], [MaxPax], [Beds], [ViewID],
                    [Notes], [PageNo], [Order], [CreatedBy], [CreatedTerminal])
            VALUES (@FactsheetRoomID, @FactsheetID, @RoomName, @RoomCount, @Area, @MaxPax, ISNULL(@Beds, N''),
                    ISNULL(@ViewID, 0), ISNULL(@Notes, N''), @PageNo, @Order, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [common].[HotelFactsheetRooms]
            SET    [RoomName]        = @RoomName,
                   [RoomCount]       = @RoomCount,
                   [Area]            = @Area,
                   [MaxPax]          = @MaxPax,
                   [Beds]            = ISNULL(@Beds, N''),
                   [ViewID]          = ISNULL(@ViewID, 0),
                   [Notes]           = ISNULL(@Notes, N''),
                   [PageNo]          = @PageNo,
                   [Order]           = ISNULL(@Order, [Order]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [FactsheetRoomID] = @FactsheetRoomID;
        ELSE
            UPDATE [common].[HotelFactsheetRooms]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [FactsheetRoomID] = @FactsheetRoomID;

        IF @Request <> 'DELETE' AND @RoomIDs IS NOT NULL
        BEGIN
            UPDATE X
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            FROM   [common].[HotelFactsheetRoomMaps] AS X
            WHERE  X.[FactsheetRoomID] = @FactsheetRoomID
            AND    X.[Active] = 1
            AND    NOT EXISTS (SELECT 1 FROM @Rooms AS S WHERE S.[RoomID] = X.[RoomID]);

            INSERT INTO [common].[HotelFactsheetRoomMaps] ([FactsheetRoomID], [RoomID], [CreatedBy], [CreatedTerminal])
            SELECT @FactsheetRoomID, S.[RoomID], @UserId, @UserTerminal
            FROM   @Rooms AS S
            WHERE  NOT EXISTS (SELECT 1
                               FROM   [common].[HotelFactsheetRoomMaps] AS X
                               WHERE  X.[FactsheetRoomID] = @FactsheetRoomID
                               AND    X.[RoomID] = S.[RoomID]
                               AND    X.[Active] = 1);
        END;

        COMMIT TRANSACTION;

        SELECT @FactsheetRoomID AS ItemID, 1 AS RequestResult;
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

/* @View = 0: factsheet'e bağlı dosyalar. @View = 1: bağlanabilecek dosyalar: otelin kendi dosyaları ve başka
   factsheet'lere bağlı dosyalar (tek PDF birkaç oteli anlatabilir); bağlı olanlar gelmez. Dosyanın kendisi
   GET hotelfiles/{FileID}/content ile indirilir (Hotels formu Read yetkisi). */
CREATE OR ALTER PROCEDURE [common].[GetHotelFactsheetFilesList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @FactsheetID int        = 0,
    @View        tinyint    = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('HotelFactsheetFiles', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    IF @View = 1
    BEGIN
        SELECT H.[FileID], H.[FilePath], ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [HotelName],
               ISNULL(C.[FileSize], 0) AS [FileSize]
        FROM   [common].[HotelFactsheets] AS F
               INNER JOIN [common].[HotelFiles] AS H
                       ON  H.[Active] = 1
                       AND (H.[HotelID] = F.[HotelID]
                            OR EXISTS (SELECT 1 FROM [common].[HotelFactsheetFiles] AS O
                                       WHERE O.[FileID] = H.[FileID] AND O.[Active] = 1))
               LEFT JOIN [common].[HotelFileContents] AS C
                      ON C.[FileID] = H.[FileID]
               LEFT JOIN [common].[Hotels] AS T
                      ON T.[HotelID] = H.[HotelID]
               OUTER APPLY [system].[CaptionTexts](T.[HotelName], @Language) AS N
        WHERE  F.[FactsheetID] = @FactsheetID
        AND    F.[Active] = 1
        AND    NOT EXISTS (SELECT 1 FROM [common].[HotelFactsheetFiles] AS L
                           WHERE L.[FactsheetID] = F.[FactsheetID] AND L.[FileID] = H.[FileID] AND L.[Active] = 1)
        ORDER BY IIF(H.[HotelID] = F.[HotelID], 0, 1), H.[CreatedAt] DESC, H.[FileID] DESC;

        RETURN;
    END;

    SELECT L.[FactsheetFileID], L.[FactsheetID], L.[FileID], L.[LanguageCode], H.[FilePath],
           ISNULL(C.[FileSize], 0) AS [FileSize], H.[CreatedAt], CONVERT(bigint, L.[Version]) AS [RowVersion]
    FROM   [common].[HotelFactsheetFiles] AS L
           INNER JOIN [common].[HotelFactsheets] AS F
                   ON  F.[FactsheetID] = L.[FactsheetID]
                   AND F.[Active] = 1
           INNER JOIN [common].[HotelFiles] AS H
                   ON  H.[FileID] = L.[FileID]
                   AND H.[Active] = 1
           LEFT JOIN [common].[HotelFileContents] AS C
                  ON C.[FileID] = L.[FileID]
    WHERE  L.[FactsheetID] = @FactsheetID
    AND    L.[Active] = 1
    ORDER BY L.[LanguageCode], H.[FilePath], L.[FactsheetFileID];
END
GO

/* CREATE: var olan bir otel dosyasını factsheet'e bağlar (dosya önce POST hotelfiles/upload ile yüklenir).
   UPDATE: yalnızca dil. DELETE: bağlantıyı kaldırır, dosya otelde kalır. Factsheet taslak olmalıdır (422). */
CREATE OR ALTER PROCEDURE [common].[CrudHotelFactsheetFiles]
(
    @FactsheetFileID int,
    @FactsheetID  int         = NULL,
    @FileID       int         = NULL,
    @LanguageCode varchar(3)  = NULL,
    @RowVersion   bigint      = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID       int = [system].[EntityFormID]('HotelFactsheetFiles', 0);
    DECLARE @GrantLevel   int;
    DECLARE @RowFactsheet int = NULL;
    DECLARE @RowVer       bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    SET @LanguageCode = UPPER(LTRIM(RTRIM(@LanguageCode)));
    IF @LanguageCode <> '' AND (LEN(@LanguageCode) < 2 OR @LanguageCode LIKE '%[^A-Z]%')
        EXECUTE [system].[RaiseError] 400, 0, N'The language code must have 2 or 3 letters.';

    IF @Request = 'CREATE'
       AND NOT EXISTS (SELECT 1 FROM [common].[HotelFiles] AS H WHERE H.[FileID] = @FileID AND H.[Active] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'The file is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowFactsheet = L.[FactsheetID],
                   @RowVer       = CONVERT(bigint, L.[Version])
            FROM   [common].[HotelFactsheetFiles] AS L WITH (UPDLOCK, HOLDLOCK)
            WHERE  L.[FactsheetFileID] = @FactsheetFileID
            AND    L.[Active] = 1;

            IF @RowFactsheet IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            SET @FactsheetID = @RowFactsheet;
        END;

        EXECUTE [common].[RequireDraftFactsheet] @FactsheetID;

        IF @Request = 'CREATE'
        BEGIN
            -- Factsheet satırı kilitli olduğu için aynı dosya iki kez bağlanamaz.
            IF EXISTS (SELECT 1 FROM [common].[HotelFactsheetFiles] AS L
                       WHERE L.[FactsheetID] = @FactsheetID AND L.[FileID] = @FileID AND L.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The file is already linked to this factsheet.';

            SET @FactsheetFileID = NEXT VALUE FOR [common].[FactsheetFileID];

            INSERT INTO [common].[HotelFactsheetFiles]
                   ([FactsheetFileID], [FactsheetID], [FileID], [LanguageCode], [CreatedBy], [CreatedTerminal])
            VALUES (@FactsheetFileID, @FactsheetID, @FileID, ISNULL(@LanguageCode, ''), @UserId, @UserTerminal);
        END
        ELSE
            UPDATE [common].[HotelFactsheetFiles]
            SET    [LanguageCode]    = IIF(@Request = 'UPDATE', ISNULL(@LanguageCode, [LanguageCode]), [LanguageCode]),
                   [Active]          = IIF(@Request = 'DELETE', 9, 1),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [FactsheetFileID] = @FactsheetFileID;

        COMMIT TRANSACTION;

        SELECT @FactsheetFileID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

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

/* Standart olanaklar: 1173 Hotel Properties ve 1174 Hotel Activities. [Lines] = varsayılan bölüm (Section).
   Yalnızca kodu türde olmayan satırlar eklenir; ekrandan değiştirilmiş ya da silinmiş (Active = 9) kayda dokunulmaz.
   Diğer diller tanım ekranından (11232, 11233) girilir; boş dilde İngilizce ad görünür. */
IF EXISTS (SELECT 1
           FROM   [system].[Commons] AS C
                  INNER JOIN sys.sequences AS S
                          ON S.[object_id] = OBJECT_ID(N'[system].[CommonID]')
           WHERE  C.[CommonID] >  CAST(S.[current_value] AS bigint)
           AND    C.[CommonID] <= CAST(S.[current_value] AS bigint) + 200)
    PRINT N'Hotel features were NOT added: the next [system].[CommonID] values are already in use.';
ELSE
    INSERT INTO [system].[Commons]
           ([CommonType], [CommonCode], [CommonName], [Lines], [Order], [CreatedBy], [CreatedTerminal])
    SELECT V.[Type], V.[Code],
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           V.[Section], ROW_NUMBER() OVER (PARTITION BY V.[Type] ORDER BY V.[Section], V.[Pos]), 0, 'SCRIPT 091'
    FROM  (VALUES
                -- 1 Genel
                (1173, 1,  1, N'RECEPT',    N'Reception',                 N'Resepsiyon'),
                (1173, 1,  2, N'CHECKIN',   N'Check-in time',             N'Giriş saati'),
                (1173, 1,  3, N'CHECKOUT',  N'Check-out time',            N'Çıkış saati'),
                (1173, 1,  4, N'WIFI',      N'Wi-Fi',                     N'Wi-Fi'),
                (1173, 1,  5, N'PARKING',   N'Parking',                   N'Otopark'),
                (1173, 1,  6, N'EVCHARGE',  N'Electric car charging',     N'Elektrikli araç şarjı'),
                (1173, 1,  7, N'LIFT',      N'Elevator',                  N'Asansör'),
                (1173, 1,  8, N'MEETING',   N'Meeting room',              N'Toplantı salonu'),
                (1173, 1,  9, N'LAUNDRY',   N'Laundry service',           N'Çamaşırhane hizmeti'),
                (1173, 1, 10, N'DOCTOR',    N'Doctor',                    N'Doktor'),
                (1173, 1, 11, N'SHOPS',     N'Shops',                     N'Mağazalar'),
                (1173, 1, 12, N'RENTACAR',  N'Car rental',                N'Araç kiralama'),
                (1173, 1, 13, N'PETS',      N'Pets',                      N'Evcil hayvan'),
                (1173, 1, 14, N'CARDS',     N'Credit cards',              N'Kredi kartı'),
                (1173, 1, 15, N'BLUEFLAG',  N'Blue Flag',                 N'Mavi Bayrak'),
                -- 2 Oda özellikleri
                (1173, 2,  1, N'AIRCON',    N'Air conditioning',          N'Klima'),
                (1173, 2,  2, N'MINIBAR',   N'Minibar',                   N'Minibar'),
                (1173, 2,  3, N'SAFE',      N'Safe',                      N'Kasa'),
                (1173, 2,  4, N'TV',        N'Television',                N'Televizyon'),
                (1173, 2,  5, N'HAIRDRY',   N'Hair dryer',                N'Saç kurutma makinesi'),
                (1173, 2,  6, N'KETTLE',    N'Tea and coffee set',        N'Çay ve kahve seti'),
                (1173, 2,  7, N'BALCONY',   N'Balcony or terrace',        N'Balkon ya da teras'),
                (1173, 2,  8, N'ROOMSERV',  N'Room service',              N'Oda servisi'),
                (1173, 2,  9, N'CLEANING',  N'Room cleaning',             N'Oda temizliği'),
                (1173, 2, 10, N'LINEN',     N'Bed linen and towels',      N'Çarşaf ve havlu değişimi'),
                (1173, 2, 11, N'BABYCOT',   N'Baby cot',                  N'Bebek yatağı'),
                (1173, 2, 12, N'DISABLED',  N'Accessible room',           N'Engelli odası'),
                -- 3 Yeme içme
                (1173, 3,  1, N'MAINREST',  N'Main restaurant',           N'Ana restoran'),
                (1173, 3,  2, N'ALACARTE',  N'A la carte restaurant',     N'A la carte restoran'),
                (1173, 3,  3, N'SNACKRES',  N'Snack restaurant',          N'Snack restoran'),
                (1173, 3,  4, N'BREAKFST',  N'Breakfast',                 N'Kahvaltı'),
                (1173, 3,  5, N'LATEBRK',   N'Late breakfast',            N'Geç kahvaltı'),
                (1173, 3,  6, N'LUNCH',     N'Lunch',                     N'Öğle yemeği'),
                (1173, 3,  7, N'DINNER',    N'Dinner',                    N'Akşam yemeği'),
                (1173, 3,  8, N'NIGHTMEAL', N'Night meal',                N'Gece büfesi'),
                (1173, 3,  9, N'SNACKS',    N'Snacks',                    N'Atıştırmalıklar'),
                (1173, 3, 10, N'KIDSBUFF',  N'Kids buffet',               N'Çocuk büfesi'),
                (1173, 3, 11, N'DIET',      N'Diet meals',                N'Diyet yemekleri'),
                (1173, 3, 12, N'PATISSER',  N'Patisserie',                N'Pastane'),
                (1173, 3, 13, N'ICECREAM',  N'Ice cream',                 N'Dondurma'),
                (1173, 3, 14, N'LOBBYBAR',  N'Lobby bar',                 N'Lobi bar'),
                (1173, 3, 15, N'POOLBAR',   N'Pool bar',                  N'Havuz bar'),
                (1173, 3, 16, N'BEACHBAR',  N'Beach bar',                 N'Plaj bar'),
                (1173, 3, 17, N'DISCOBAR',  N'Disco bar',                 N'Disko bar'),
                (1173, 3, 18, N'BAR',       N'Other bar',                 N'Diğer bar'),
                (1173, 3, 19, N'IMPDRINK',  N'Imported drinks',           N'İthal içecekler'),
                -- 4 Havuz ve plaj
                (1173, 4,  1, N'OUTPOOL',   N'Outdoor pool',              N'Açık havuz'),
                (1173, 4,  2, N'INPOOL',    N'Indoor pool',               N'Kapalı havuz'),
                (1173, 4,  3, N'HEATPOOL',  N'Heated pool',               N'Isıtmalı havuz'),
                (1173, 4,  4, N'KIDSPOOL',  N'Children pool',             N'Çocuk havuzu'),
                (1173, 4,  5, N'RELAXPOOL', N'Relax pool',                N'Relax havuz'),
                (1173, 4,  6, N'AQUAPARK',  N'Aquapark and slides',       N'Aquapark ve kaydıraklar'),
                (1173, 4,  7, N'BEACH',     N'Beach',                     N'Plaj'),
                (1173, 4,  8, N'PIER',      N'Pier',                      N'İskele'),
                (1173, 4,  9, N'SUNBED',    N'Sunbeds and umbrellas',     N'Şezlong ve şemsiye'),
                (1173, 4, 10, N'PAVILION',  N'Pavilion',                  N'Pavilyon'),
                (1173, 4, 11, N'BEACHTOW',  N'Beach towel',               N'Plaj havlusu'),
                -- 5 Spa
                (1173, 5,  1, N'SPA',       N'Spa center',                N'Spa merkezi'),
                (1173, 5,  2, N'HAMAM',     N'Turkish bath',              N'Türk hamamı'),
                (1173, 5,  3, N'SAUNA',     N'Sauna',                     N'Sauna'),
                (1173, 5,  4, N'STEAM',     N'Steam room',                N'Buhar odası'),
                (1173, 5,  5, N'JACUZZI',   N'Jacuzzi',                   N'Jakuzi'),
                (1173, 5,  6, N'MASSAGE',   N'Massage',                   N'Masaj'),
                (1173, 5,  7, N'FITNESS',   N'Fitness center',            N'Fitness merkezi'),
                (1173, 5,  8, N'HAIRDRES',  N'Hairdresser',               N'Kuaför'),
                -- 6 Çocuk
                (1173, 6,  1, N'MINICLUB',  N'Mini club',                 N'Mini kulüp'),
                (1173, 6,  2, N'JUNIOR',    N'Junior club',               N'Junior kulüp'),
                (1173, 6,  3, N'TEENCLUB',  N'Teen club',                 N'Genç kulübü'),
                (1173, 6,  4, N'PLAYGRND',  N'Playground',                N'Çocuk oyun alanı'),
                (1173, 6,  5, N'MINIDISC',  N'Mini disco',                N'Mini disko'),
                (1173, 6,  6, N'BABYSIT',   N'Babysitting',               N'Bebek bakıcısı'),
                (1173, 6,  7, N'BABYFOOD',  N'Baby food',                 N'Bebek maması'),
                (1173, 6,  8, N'STROLLER',  N'Stroller',                  N'Bebek arabası'),
                (1173, 6,  9, N'GAMEROOM',  N'Game room',                 N'Oyun salonu'),
                (1173, 6, 10, N'LUNAPARK',  N'Amusement park',            N'Lunapark'),
                -- 7 Aktivite
                (1174, 7,  1, N'ANIMATION', N'Daytime animation',         N'Gündüz animasyonu'),
                (1174, 7,  2, N'SHOW',      N'Evening show',              N'Akşam gösterisi'),
                (1174, 7,  3, N'LIVEMUSIC', N'Live music',                N'Canlı müzik'),
                (1174, 7,  4, N'DISCO',     N'Disco',                     N'Disko'),
                (1174, 7,  5, N'CINEMA',    N'Cinema',                    N'Sinema'),
                (1174, 7,  6, N'TENNIS',    N'Tennis court',              N'Tenis kortu'),
                (1174, 7,  7, N'TENNISLSN', N'Tennis lesson',             N'Tenis dersi'),
                (1174, 7,  8, N'TENNISLGT', N'Tennis court lighting',     N'Tenis kortu aydınlatması'),
                (1174, 7,  9, N'TABLETEN',  N'Table tennis',              N'Masa tenisi'),
                (1174, 7, 10, N'BEACHVOL',  N'Beach volleyball',          N'Plaj voleybolu'),
                (1174, 7, 11, N'FOOTBALL',  N'Football',                  N'Futbol'),
                (1174, 7, 12, N'BASKET',    N'Basketball',                N'Basketbol'),
                (1174, 7, 13, N'WATERPOLO', N'Water polo',                N'Su topu'),
                (1174, 7, 14, N'WATERGYM',  N'Water gymnastics',          N'Su jimnastiği'),
                (1174, 7, 15, N'AEROBICS',  N'Aerobics',                  N'Aerobik'),
                (1174, 7, 16, N'YOGA',      N'Yoga',                      N'Yoga'),
                (1174, 7, 17, N'PILATES',   N'Pilates',                   N'Pilates'),
                (1174, 7, 18, N'DARTS',     N'Darts',                     N'Dart'),
                (1174, 7, 19, N'BOCCIA',    N'Boccia',                    N'Boccia'),
                (1174, 7, 20, N'ARCHERY',   N'Archery',                   N'Okçuluk'),
                (1174, 7, 21, N'MINIGOLF',  N'Mini golf',                 N'Mini golf'),
                (1174, 7, 22, N'GOLF',      N'Golf',                      N'Golf'),
                (1174, 7, 23, N'BILLIARDS', N'Billiards',                 N'Bilardo'),
                (1174, 7, 24, N'BOWLING',   N'Bowling',                   N'Bowling'),
                (1174, 7, 25, N'BICYCLE',   N'Bicycle',                   N'Bisiklet'),
                (1174, 7, 26, N'MOTORWTR',  N'Motorized water sports',    N'Motorlu su sporları'),
                (1174, 7, 27, N'NONMOTOR',  N'Non-motorized water sports', N'Motorsuz su sporları'),
                (1174, 7, 28, N'DIVING',    N'Diving',                    N'Dalış')
          ) AS V ([Type], [Section], [Pos], [Code], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Commons] AS C
                       WHERE  C.[CommonType] = V.[Type]
                       AND    C.[CommonCode] = V.[Code]);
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
                (1551, N'Pools and Beach',            N'Havuz ve Plaj'),
                (1552, N'Spa and Wellness',           N'Spa ve Wellness'),
                (1553, N'Paid Service',               N'Ücretli'),
                (1554, N'Conditional',                N'Koşullu'),
                (1555, N'Reservation Required',       N'Rezervasyon Gerekli'),
                (1556, N'No Reservation Needed',      N'Rezervasyon Gerekmez'),
                (1557, N'Name in Document',           N'Belgedeki Ad'),
                (1558, N'Standard Feature',           N'Standart Özellik'),
                (1559, N'Area',                       N'Alan'),
                (1560, N'Min. Depth',                 N'En Az Derinlik'),
                (1561, N'Max. Depth',                 N'En Çok Derinlik'),
                (1562, N'Time From',                  N'Başlama Saati'),
                (1563, N'Time To',                    N'Bitiş Saati'),
                (1564, N'Condition',                  N'Koşul'),
                (1565, N'Quote from Document',        N'Belgeden Alıntı'),
                (1566, N'Matched Rooms',              N'Eşleşen Odalar'),
                (1567, N'Max. Persons',               N'Kişi Kapasitesi'),
                (1568, N'Bed Information',            N'Yatak Bilgisi'),
                (1569, N'Archive',                    N'Arşivle'),
                (1570, N'Return to Draft',            N'Taslağa Al'),
                (1571, N'Concept',                    N'Konsept'),
                (1572, N'Fee',                        N'Ücret Durumu'),
                (1573, N'Link File',                  N'Dosya Bağla'),
                (1574, N'Unlink',                     N'Bağlantıyı Kaldır'),
                (1575, N'Upload File',                N'Dosya Yükle'),
                (1576, N'Download',                   N'İndir'),
                (1577, N'File Name',                  N'Dosya Adı'),
                (1578, N'Rooms in Document',          N'Belgedeki Oda Sayısı'),
                (1579, N'Rooms on Hotel Card',        N'Otel Kartındaki Oda Sayısı'),
                (1580, N'Discard the unsaved changes?', N'Kaydedilmemiş değişiklikler bırakılsın mı?'),
                (1581, N'Select a factsheet or create a new one.', N'Bir FactSheet seçin ya da yeni bir tane ekleyin.'),
                (1582, N'Enter the validity period.', N'Geçerlilik dönemini girin.'),
                (1583, N'Check the marked fields.', N'İşaretli alanları kontrol edin.'),
                (1584, N'Select a standard feature or enter the name in the document.', N'Standart özelliği seçin ya da belgedeki adı girin.'),
                (1585, N'Enter the room name.', N'Oda adını girin.'),
                (1586, N'Save the changes first.', N'Önce değişiklikleri kaydedin.'),
                (1587, N'The file is larger than 30 MB.', N'Dosya 30 MB''tan büyük.')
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
    AND    [Order] BETWEEN 1551 AND 1587
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

/* Menü: FactSheet (10190) artık ekranını açar. İstemciler yeniden girişte görür. */
UPDATE [system].[System]
SET    [Details]         = N'{"screen":{"source":"cores","entity":"hotelfactsheets","type":0}}',
       [UpdatedBy]       = 0,
       [UpdatedTerminal] = 'SCRIPT 091',
       [UpdatedAt]       = SYSUTCDATETIME()
WHERE  [SystemID] = 10190
AND    ISNULL(JSON_VALUE(IIF(ISJSON([Details]) = 1, [Details], N'{}'), '$.screen.entity'), N'') <> N'hotelfactsheets';
GO

/* Kontrol: menü kaydı, yetki satırları, eklenen tanım ve metin sayıları. */
SELECT S.[SystemID], S.[Details],
       (SELECT COUNT(*) FROM [system].[UsersGrants] AS G WHERE G.[Form] = 10190 AND G.[Active] = 1) AS [Grants],
       (SELECT COUNT(*) FROM [system].[Commons] AS C WHERE C.[CommonType] IN (1173, 1174) AND C.[Active] = 1) AS [Features],
       (SELECT COUNT(*) FROM [system].[Captions] AS C
        WHERE C.[Group] = 1003 AND C.[Lines] = 1003 AND C.[Order] BETWEEN 1551 AND 1587) AS [Captions]
FROM   [system].[System] AS S
WHERE  S.[SystemID] = 10190;
GO
