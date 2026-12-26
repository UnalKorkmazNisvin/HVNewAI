/* ============================================================================
   HappyVerse - Kontenjan ve satış durumu: veritabanı, tablolar ve bağlantılar (form 10247 Yield; 26.12.2026)
   Tekrar çalıştırılabilir. HAPPYCORES'ta çalışır; veritabanı yoksa oluşturur (CREATE DATABASE yetkisi gerekir).

   Yer        : Kontenjan ayrı veritabanındadır (HAPPYALLOTMENTS, aynı SQL instance): kontrat ve rezervasyon yedeği
                büyümez, sık yazılan tablo ayrı yedeklenir. Yordamlar HAPPYCORES'tadır; tablolara [contract] şemasındaki
                synonym'lerle ulaşır. Veritabanının adı yalnızca bu script'te geçer. Aynı instance'ta oldukları için
                iki veritabanına yazan transaction DTC istemez.
   Tablolar   : [contract].[Allotments]            otel x operatör x gün x kontrat x oda: kontenjan ve satış durumu
                [contract].[AllotmentActions]      girilen işlem (stop sale, kontenjan, release, minimum stay ...)
                [contract].[AllotmentActionItems]  işlemin kontrat / oda / operatör satırları ve otelin yanıtı
                [contract].[AllotmentChanges]      işlemlerin değiştirdiği günler: önceki ve sonraki değer (geri alma)
                [contract].[AllotmentHistory]      eski sistemden gelen günlük geçmiş (Sql\109); columnstore
                [contract].[AllotmentStage]        aktarımın ara tablosu (Sql\108)
                [contract].[AllotmentHistoryStage], [AllotmentHistoryProgress]   geçmiş aktarımınınkiler (Sql\109)
   Operatör 0 : satır bütün kontratındır (eski Type 101). Diğerleri operatöre özeldir (eski Type 103). Satış için
                ikisinin de izin vermesi gerekir. 99 = serbest satış.
   Numaralar  : eski sistemden gelen satır eski numarasını korur; yeni işlem 1.000.001'den, satırı 100.000.001'den
                başlar.
   Okuma      : READ_COMMITTED_SNAPSHOT açıktır; fiyat / kontenjan sorguları yazan işlemi beklemez.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

/* Collation bu veritabanıyla aynı olmalıdır: metin karşılaştırmaları iki veritabanı arasında yapılır. */
IF DB_ID(N'HAPPYALLOTMENTS') IS NULL
BEGIN
    DECLARE @Collation sysname = CONVERT(sysname, DATABASEPROPERTYEX(DB_NAME(), 'Collation'));
    DECLARE @Create    nvarchar(400) = CONCAT(N'CREATE DATABASE [HAPPYALLOTMENTS] COLLATE ', @Collation, N';');

    EXECUTE sys.sp_executesql @Create;
    PRINT N'Database HAPPYALLOTMENTS was created.';
END;
GO

/* Recovery modeli diğer HAPPY veritabanlarıyla aynıdır. Dosyalar 512 MB adımlarla büyür: aktarım 80 milyondan çok
   satır yazar. */
IF EXISTS (SELECT 1 FROM sys.databases AS D
           WHERE D.[name] = N'HAPPYALLOTMENTS' AND D.[is_read_committed_snapshot_on] = 0)
BEGIN
    DECLARE @Alter nvarchar(max) = N'ALTER DATABASE [HAPPYALLOTMENTS] SET RECOVERY SIMPLE;
ALTER DATABASE [HAPPYALLOTMENTS] SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;';

    SELECT @Alter = CONCAT(@Alter, N' ALTER DATABASE [HAPPYALLOTMENTS] MODIFY FILE (NAME = ', QUOTENAME(F.[name]),
                           N', FILEGROWTH = 512MB);')
    FROM   sys.master_files AS F
    WHERE  F.[database_id] = DB_ID(N'HAPPYALLOTMENTS');

    EXECUTE sys.sp_executesql @Alter;
END;
GO

IF DATABASEPROPERTYEX(DB_NAME(), 'Collation') <> DATABASEPROPERTYEX(N'HAPPYALLOTMENTS', 'Collation')
    THROW 50500, N'The collation of HAPPYALLOTMENTS is different from this database.', 1;
GO

EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
IF SCHEMA_ID(N''allotment'') IS NULL
    EXECUTE (N''CREATE SCHEMA [allotment]'');';
GO

IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[Allotments]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[Allotments]
    (
        [HotelID]     int      NOT NULL,
        [OperatorID]  int      NOT NULL,   -- 0: bütün kontrat
        [StayDate]    date     NOT NULL,
        [ContractID]  int      NOT NULL,
        [RoomID]      int      NOT NULL,
        [Allotment]   smallint NOT NULL DEFAULT ((0)),
        [SingleUse]   smallint NOT NULL DEFAULT ((0)),
        [Guaranteed]  smallint NOT NULL DEFAULT ((0)),
        [Sold]        smallint NOT NULL DEFAULT ((0)),
        [ReleaseDays] tinyint  NOT NULL DEFAULT ((0)),
        [MinStay]     tinyint  NOT NULL DEFAULT ((0)),
        [IsStopped]   bit      NOT NULL DEFAULT ((0)),
        CONSTRAINT [PK_allotment_Allotments]
            PRIMARY KEY CLUSTERED ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID])
            WITH (DATA_COMPRESSION = PAGE)
    );';
GO

IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[AllotmentActions]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[AllotmentActions]
    (
        [AllotmentActionID] int           NOT NULL,
        [HotelID]           int           NOT NULL,
        [TypeID]            int           NOT NULL,   -- 14207, 14209 - 14216
        [DateFrom]          date          NOT NULL,
        [DateTo]            date          NOT NULL,
        [Quantity]          smallint      NULL,       -- NULL: değişmez
        [SingleUse]         smallint      NULL,
        [Guaranteed]        smallint      NULL,
        [ActionDate]        date          NOT NULL,
        [StatusID]          int           NOT NULL DEFAULT ((21933)),
        [SentAt]            datetime2(0)  NULL,
        [Notes]             nvarchar(400) NOT NULL DEFAULT (N''''),
        [Version]           rowversion    NOT NULL,
        [Active]            tinyint       NOT NULL DEFAULT ((1)),
        [CreatedBy]         int           NULL     DEFAULT ((0)),
        [CreatedTerminal]   varchar(60)   NOT NULL DEFAULT (''HVSERVER''),
        [CreatedAt]         datetime2(0)  NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]         int           NULL     DEFAULT ((0)),
        [UpdatedTerminal]   varchar(60)   NOT NULL DEFAULT (''''),
        [UpdatedAt]         datetime2(0)  NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]         datetime2(7)  GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]           datetime2(7)  GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_allotment_AllotmentActions] PRIMARY KEY CLUSTERED ([AllotmentActionID]),
        CONSTRAINT [CK_allotment_AllotmentActions_Type] CHECK ([TypeID] IN (14207, 14209, 14210, 14211, 14212, 14213,
                                                                           14214, 14215, 14216)),
        CONSTRAINT [CK_allotment_AllotmentActions_Values]
            CHECK ([DateFrom] <= [DateTo] AND ([Quantity] >= 0 OR [Quantity] IS NULL)
                   AND ([SingleUse] >= 0 OR [SingleUse] IS NULL) AND ([Guaranteed] >= 0 OR [Guaranteed] IS NULL)),
        INDEX [IX_allotment_AllotmentActions_Hotel] ([HotelID], [Active], [AllotmentActionID])
            INCLUDE ([TypeID], [DateFrom], [DateTo]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [allotment].[AllotmentActionsHistory]));';
GO

IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[AllotmentActionItems]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[AllotmentActionItems]
    (
        [AllotmentActionItemID] int           NOT NULL,
        [AllotmentActionID]     int           NOT NULL,
        [ContractID]            int           NOT NULL,
        [RoomID]                int           NOT NULL,
        [OperatorID]            int           NOT NULL,   -- 0: bütün kontrat
        [Quantity]              smallint      NULL,
        [SingleUse]             smallint      NULL,
        [Guaranteed]            smallint      NULL,
        [Confirmation]          tinyint       NOT NULL DEFAULT ((1)),   -- 0 bekliyor, 1 onaylı, 3 ret
        [ConfirmedAt]           datetime2(0)  NULL,
        [Reply]                 nvarchar(400) NOT NULL DEFAULT (N''''),
        [Version]               rowversion    NOT NULL,
        [Active]                tinyint       NOT NULL DEFAULT ((1)),
        [CreatedBy]             int           NULL     DEFAULT ((0)),
        [CreatedTerminal]       varchar(60)   NOT NULL DEFAULT (''HVSERVER''),
        [CreatedAt]             datetime2(0)  NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]             int           NULL     DEFAULT ((0)),
        [UpdatedTerminal]       varchar(60)   NOT NULL DEFAULT (''''),
        [UpdatedAt]             datetime2(0)  NULL     DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_allotment_AllotmentActionItems] PRIMARY KEY CLUSTERED ([AllotmentActionItemID])
            WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT [FK_allotment_AllotmentActionItems_Actions] FOREIGN KEY ([AllotmentActionID])
            REFERENCES [allotment].[AllotmentActions] ([AllotmentActionID]),
        CONSTRAINT [CK_allotment_AllotmentActionItems_Values]
            CHECK ([Confirmation] IN (0, 1, 3) AND [OperatorID] >= 0),
        INDEX [UX_allotment_AllotmentActionItems_Item] UNIQUE
            ([AllotmentActionID], [ContractID], [RoomID], [OperatorID])
            INCLUDE ([Confirmation]) WHERE [Active] = 1 WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_allotment_AllotmentActionItems_Contract] ([ContractID], [AllotmentActionID])
            INCLUDE ([Confirmation]) WHERE [Active] = 1 WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_allotment_AllotmentActionItems_Waiting] ([AllotmentActionID])
            WHERE [Active] = 1 AND [Confirmation] = 0
    );';
GO

IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[AllotmentChanges]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[AllotmentChanges]
    (
        [AllotmentActionID] int          NOT NULL,
        [HotelID]           int          NOT NULL,
        [OperatorID]        int          NOT NULL,
        [StayDate]          date         NOT NULL,
        [ContractID]        int          NOT NULL,
        [RoomID]            int          NOT NULL,
        [StepNo]            smallint     NOT NULL,        -- işlemin kaçıncı yazışı
        [IsRevert]          bit          NOT NULL,        -- 1: işlem geri alındı
        [OldAllotment]      smallint     NOT NULL,
        [NewAllotment]      smallint     NOT NULL,
        [OldSingleUse]      smallint     NOT NULL,
        [NewSingleUse]      smallint     NOT NULL,
        [OldGuaranteed]     smallint     NOT NULL,
        [NewGuaranteed]     smallint     NOT NULL,
        [OldReleaseDays]    tinyint      NOT NULL,
        [NewReleaseDays]    tinyint      NOT NULL,
        [OldMinStay]        tinyint      NOT NULL,
        [NewMinStay]        tinyint      NOT NULL,
        [OldIsStopped]      bit          NOT NULL,
        [NewIsStopped]      bit          NOT NULL,
        [ChangedBy]         int          NOT NULL,
        [ChangedAt]         datetime2(0) NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_allotment_AllotmentChanges]
            PRIMARY KEY CLUSTERED ([AllotmentActionID], [HotelID], [OperatorID], [StayDate], [ContractID], [RoomID],
                                   [StepNo]) WITH (DATA_COMPRESSION = PAGE),
        INDEX [IX_allotment_AllotmentChanges_Day] ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID])
            WITH (DATA_COMPRESSION = PAGE)
    );';
GO

IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[AllotmentHistory]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[AllotmentHistory]
    (
        [HotelID]     int          NOT NULL,
        [ContractID]  int          NOT NULL,
        [RoomID]      int          NOT NULL,
        [OperatorID]  int          NOT NULL,
        [StayDate]    date         NOT NULL,
        [ChangedAt]   datetime2(3) NOT NULL,   -- UTC; değerin geçerli olmaya başladığı an
        [Allotment]   smallint     NOT NULL,
        [SingleUse]   smallint     NOT NULL,
        [Guaranteed]  smallint     NOT NULL,
        [Sold]        smallint     NOT NULL,
        [ReleaseDays] tinyint      NOT NULL,
        [MinStay]     tinyint      NOT NULL,
        [IsStopped]   bit          NOT NULL,
        [ActionID]    int          NOT NULL,   -- değiştiren işlem ([AllotmentActionID]); 0: işlem değil
        [ChangedBy]   int          NOT NULL,
        INDEX [CX_allotment_AllotmentHistory] CLUSTERED COLUMNSTORE
    );';
GO

/* Geçmiş aktarımının (Sql\109) ara tablosu ve ilerlemesi. İlerleme tek satırdır: yarıda kalan aktarım oradan sürer. */
IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[AllotmentHistoryStage]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[AllotmentHistoryStage]
    (
        [HotelID]     int          NOT NULL,
        [ContractID]  int          NOT NULL,
        [RoomID]      int          NOT NULL,
        [OperatorID]  int          NOT NULL,
        [StayDate]    date         NOT NULL,
        [ChangedAt]   datetime2(7) NOT NULL,
        [Allotment]   smallint     NOT NULL,
        [SingleUse]   smallint     NOT NULL,
        [Guaranteed]  smallint     NOT NULL,
        [Sold]        smallint     NOT NULL,
        [ReleaseDays] tinyint      NOT NULL,
        [MinStay]     tinyint      NOT NULL,
        [IsStopped]   bit          NOT NULL,
        [ActionID]    int          NOT NULL,
        [ChangedBy]   int          NOT NULL,
        INDEX [CX_allotment_AllotmentHistoryStage] CLUSTERED COLUMNSTORE
    );';

IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[AllotmentHistoryProgress]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[AllotmentHistoryProgress]
    (
        [ProgressID]       tinyint      NOT NULL DEFAULT ((1)),
        [FirstDate]        date         NOT NULL,   -- ilk konaklama günü
        [LoadedTo]         datetime2(7) NOT NULL,   -- bu ana kadarki değişiklikler aktarıldı
        [RunTo]            datetime2(7) NULL,       -- süren çalıştırmanın sınırı; NULL: süren yok
        [StagedTo]         datetime2(7) NULL,       -- ara tabloya buraya kadar okundu
        [PublishedHotelID] int          NULL,       -- bu otele kadar yazıldı; NULL: okuma sürüyor
        [UpdatedAt]        datetime2(0) NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_allotment_AllotmentHistoryProgress] PRIMARY KEY CLUSTERED ([ProgressID]),
        CONSTRAINT [CK_allotment_AllotmentHistoryProgress_One] CHECK ([ProgressID] = 1)
    );';
GO

/* Aktarımın ara tablosu: eski sistemin güncel satırları (Sql\108). */
IF OBJECT_ID(N'[HAPPYALLOTMENTS].[allotment].[AllotmentStage]', N'U') IS NULL
    EXECUTE [HAPPYALLOTMENTS].sys.sp_executesql N'
    CREATE TABLE [allotment].[AllotmentStage]
    (
        [HotelID]     int      NOT NULL,
        [OperatorID]  int      NOT NULL,
        [StayDate]    date     NOT NULL,
        [ContractID]  int      NOT NULL,
        [RoomID]      int      NOT NULL,
        [Allotment]   smallint NOT NULL,
        [SingleUse]   smallint NOT NULL,
        [Guaranteed]  smallint NOT NULL,
        [Sold]        smallint NOT NULL,
        [ReleaseDays] tinyint  NOT NULL,
        [MinStay]     tinyint  NOT NULL,
        [IsStopped]   bit      NOT NULL,
        CONSTRAINT [PK_allotment_AllotmentStage]
            PRIMARY KEY CLUSTERED ([HotelID], [OperatorID], [StayDate], [ContractID], [RoomID])
            WITH (DATA_COMPRESSION = PAGE)
    );';
GO

IF OBJECT_ID(N'[contract].[Allotments]', N'SN') IS NULL
    CREATE SYNONYM [contract].[Allotments] FOR [HAPPYALLOTMENTS].[allotment].[Allotments];
IF OBJECT_ID(N'[contract].[AllotmentActions]', N'SN') IS NULL
    CREATE SYNONYM [contract].[AllotmentActions] FOR [HAPPYALLOTMENTS].[allotment].[AllotmentActions];
IF OBJECT_ID(N'[contract].[AllotmentActionItems]', N'SN') IS NULL
    CREATE SYNONYM [contract].[AllotmentActionItems] FOR [HAPPYALLOTMENTS].[allotment].[AllotmentActionItems];
IF OBJECT_ID(N'[contract].[AllotmentChanges]', N'SN') IS NULL
    CREATE SYNONYM [contract].[AllotmentChanges] FOR [HAPPYALLOTMENTS].[allotment].[AllotmentChanges];
IF OBJECT_ID(N'[contract].[AllotmentHistory]', N'SN') IS NULL
    CREATE SYNONYM [contract].[AllotmentHistory] FOR [HAPPYALLOTMENTS].[allotment].[AllotmentHistory];
IF OBJECT_ID(N'[contract].[AllotmentStage]', N'SN') IS NULL
    CREATE SYNONYM [contract].[AllotmentStage] FOR [HAPPYALLOTMENTS].[allotment].[AllotmentStage];
IF OBJECT_ID(N'[contract].[AllotmentHistoryStage]', N'SN') IS NULL
    CREATE SYNONYM [contract].[AllotmentHistoryStage] FOR [HAPPYALLOTMENTS].[allotment].[AllotmentHistoryStage];
IF OBJECT_ID(N'[contract].[AllotmentHistoryProgress]', N'SN') IS NULL
    CREATE SYNONYM [contract].[AllotmentHistoryProgress]
        FOR [HAPPYALLOTMENTS].[allotment].[AllotmentHistoryProgress];
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[AllotmentActionID]'))
    CREATE SEQUENCE [contract].[AllotmentActionID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[AllotmentActionItemID]'))
    CREATE SEQUENCE [contract].[AllotmentActionItemID] AS int START WITH 100000001 INCREMENT BY 1 CACHE 1000;
GO

-- Stop sale gönderildikten sonra otelin yanıt veremediği, girenin ise vazgeçebildiği süre (dakika).
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'AllotmentUndoMinutes', 15,
       N'Minutes after entry in which an allotment action can be deleted; a stop sale can be confirmed only afterwards'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'AllotmentUndoMinutes');
GO

/* Kontrol: tablolar ve veritabanı ayarı. */
SELECT S.[name] AS [Synonym], IIF(OBJECT_ID(S.[base_object_name]) IS NULL, 'MISSING', 'OK') AS [Status],
       (SELECT D.[is_read_committed_snapshot_on] FROM sys.databases AS D WHERE D.[name] = N'HAPPYALLOTMENTS') AS [Rcsi]
FROM   sys.synonyms AS S
WHERE  S.[schema_id] = SCHEMA_ID(N'contract')
ORDER BY S.[name];
GO
