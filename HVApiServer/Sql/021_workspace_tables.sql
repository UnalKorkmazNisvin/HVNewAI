/* ============================================================================
   HappyVerse - Workspace modülü: [workspace] şemasının tabloları
   Rehber, mesajlaşma, ajanda, iş takibi ve notlar. Tekrar çalıştırılabilir (yalnızca eksik nesneleri kurar).
   Önce 017_workspace_contacts.sql çalışmış olmalıdır (şemayı ve [workspace].[Contacts] tablosunu o kurar).

   Ekran -> tablo:
     Directory : Contacts, Emergency Numbers  -> [Contacts] ;  Distribution Lists -> [Lists] + [Members]
     Messaging : Chat, Channels, Announcements -> [Channels] + [Members] + [Messages] ;
                 Notifications -> [Notifications] ;  Notification Settings -> [Settings]
     Calendar  : My / Team Calendar, Reminders, Duty Roster -> [Events] + [Members]
     Tasks     : My / Team Tasks, Requests, Checklists -> [Tasks] + [Members]
     Notes     : My Notes, Handover Notes, Message Templates -> [Notes] ;  Shared Files -> [Files]

   Ortak kurallar:
   - Kişisel / ekip ayrımı [PrivateUserID] ile yapılır: 0 = yetkisi olan herkes görür, > 0 = yalnızca o kullanıcı.
     "My ..." ve "Team ..." ekranları aynı tablonun iki süzgecidir.
   - Karta bağlama [OwnerType] / [OwnerID] ile yapılır ([workspace].[Contacts] ile aynı değerler):
     0 bağımsız, 1 Company, 2 Hotels, 3 Operators, 4 Users, 5 Persons.
   - Ekranın türü [Category] kolonundadır; yetki o türün formundan istenir
     ([system].[EntityFormID]('<Tablo>', <Category>)) ve tür sonradan değiştirilemez.
   - Kategori tanımları [system].[Commons] kayıtlarıdır: [TaskTypeID] = CommonType 1143 (Task Categories),
     [EventTypeID] = CommonType 1144 (Event Types); rehberde [CategoryID] = 1141 (Contact Categories).
   - Silme: Active = 9. Hacimli tablolar ([Messages], [Notifications]) temporal değildir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

IF SCHEMA_ID(N'workspace') IS NULL
    EXECUTE (N'CREATE SCHEMA [workspace] AUTHORIZATION [dbo]');
GO

/* Dağıtım listeleri (Directory > Distribution Lists). Üyeler [workspace].[Members] (ItemType 1)
   satırlarıdır. */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[ListID]'))
    CREATE SEQUENCE [workspace].[ListID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Lists]', N'U') IS NULL
    CREATE TABLE [workspace].[Lists]
    (
        [ListID]           int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[ListID]),
        [ListName]         nvarchar(160)  NOT NULL DEFAULT (''),
        [Notes]            nvarchar(1024) NOT NULL DEFAULT (''),
        [PrivateUserID]    int            NOT NULL DEFAULT ((0)),
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [IconID]           int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Lists] PRIMARY KEY CLUSTERED ([ListID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[ListsHistory]));
GO

/* Sohbet kanalları (Messaging). Category: 1 birebir (Chat), 2 grup (Channels), 3 duyuru (Announcements).
   Üyeler [workspace].[Members] (ItemType 2) satırlarıdır; duyuru kanalına yalnızca Role = 2 üyeler yazar. */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[ChannelID]'))
    CREATE SEQUENCE [workspace].[ChannelID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Channels]', N'U') IS NULL
    CREATE TABLE [workspace].[Channels]
    (
        [ChannelID]        int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[ChannelID]),
        [Category]         tinyint        NOT NULL DEFAULT ((2)),
        [ChannelName]      nvarchar(160)  NOT NULL DEFAULT (''),
        [Topic]            nvarchar(400)  NOT NULL DEFAULT (''),
        [OwnerType]        smallint       NOT NULL DEFAULT ((0)),
        [OwnerID]          int            NOT NULL DEFAULT ((0)),
        [IsClosed]         tinyint        NOT NULL DEFAULT ((0)),
        [LastMessageID]    bigint         NOT NULL DEFAULT ((0)),
        [LastMessageAt]    datetime2(0)   NULL,
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [IconID]           int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Channels] PRIMARY KEY CLUSTERED ([ChannelID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[ChannelsHistory]));
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Channels]') AND [name] = N'IX_workspace_Channels_Owner')
    CREATE INDEX [IX_workspace_Channels_Owner] ON [workspace].[Channels] ([OwnerType], [OwnerID]);
GO

/* Sohbet mesajları. Temporal değildir (hacim): düzenleme [EditedAt] ile, silme Active = 9 ile izlenir. */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[MessageID]'))
    CREATE SEQUENCE [workspace].[MessageID] AS bigint START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Messages]', N'U') IS NULL
    CREATE TABLE [workspace].[Messages]
    (
        [MessageID]        bigint         NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[MessageID]),
        [ChannelID]        int            NOT NULL DEFAULT ((0)),
        [SenderID]         int            NOT NULL DEFAULT ((0)),
        [Body]             nvarchar(max)  NOT NULL DEFAULT (''),
        [ReplyToID]        bigint         NOT NULL DEFAULT ((0)),
        [Attachments]      nvarchar(max)  NOT NULL DEFAULT ('[]'),
        [EditedAt]         datetime2(0)   NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        CONSTRAINT [PK_workspace_Messages] PRIMARY KEY CLUSTERED ([MessageID])
    );
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Messages]') AND [name] = N'IX_workspace_Messages_Channel')
    CREATE INDEX [IX_workspace_Messages_Channel] ON [workspace].[Messages] ([ChannelID], [MessageID])
        INCLUDE ([Active]);
GO

/* Kullanıcı bildirimleri (Messaging > Notifications). SourceType: 1 mesaj, 2 etkinlik, 3 iş, 4 duyuru,
   5 hatırlatma. Temporal değildir (hacim). */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[NotificationID]'))
    CREATE SEQUENCE [workspace].[NotificationID] AS bigint START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Notifications]', N'U') IS NULL
    CREATE TABLE [workspace].[Notifications]
    (
        [NotificationID]  bigint         NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[NotificationID]),
        [UsersID]         int            NOT NULL DEFAULT ((0)),
        [SourceType]      smallint       NOT NULL DEFAULT ((0)),
        [SourceID]        bigint         NOT NULL DEFAULT ((0)),
        [Title]           nvarchar(200)  NOT NULL DEFAULT (''),
        [Body]            nvarchar(1000) NOT NULL DEFAULT (''),
        [IsRead]          tinyint        NOT NULL DEFAULT ((0)),
        [ReadAt]          datetime2(0)   NULL,
        [CreatedAt]       datetime2(0)   NOT NULL DEFAULT (getdate()),
        CONSTRAINT [PK_workspace_Notifications] PRIMARY KEY CLUSTERED ([NotificationID])
    );
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Notifications]')
               AND    [name] = N'IX_workspace_Notifications_User')
    CREATE INDEX [IX_workspace_Notifications_User]
        ON [workspace].[Notifications] ([UsersID], [IsRead], [NotificationID] DESC);
GO

/* Ajanda kayıtları (Calendar). Category: 1 etkinlik (My / Team Calendar), 2 hatırlatma (Reminders),
   3 nöbet / vardiya (Duty Roster). Aralık yarı açıktır: [StartAt, EndAt). Katılımcılar ve nöbetçiler
   [workspace].[Members] (ItemType 3) satırlarıdır. RecurrenceRule: iCalendar RRULE metni
   (boş = tekrar yok).
   ReminderMinutes: başlangıçtan kaç dakika önce hatırlatılacağı (-1 = hatırlatma yok). */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[EventID]'))
    CREATE SEQUENCE [workspace].[EventID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Events]', N'U') IS NULL
    CREATE TABLE [workspace].[Events]
    (
        [EventID]          int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[EventID]),
        [Category]         tinyint        NOT NULL DEFAULT ((1)),
        [EventTypeID]      int            NOT NULL DEFAULT ((0)),
        [Title]            nvarchar(200)  NOT NULL DEFAULT (''),
        [Notes]            nvarchar(2000) NOT NULL DEFAULT (''),
        [Location]         nvarchar(200)  NOT NULL DEFAULT (''),
        [StartAt]          datetime2(0)   NOT NULL DEFAULT (getdate()),
        [EndAt]            datetime2(0)   NOT NULL DEFAULT (getdate()),
        [IsAllDay]         tinyint        NOT NULL DEFAULT ((0)),
        [RecurrenceRule]   varchar(200)   NOT NULL DEFAULT (''),
        [ReminderMinutes]  int            NOT NULL DEFAULT ((-1)),
        [OrganizerID]      int            NOT NULL DEFAULT ((0)),
        [DepartmentID]     int            NOT NULL DEFAULT ((0)),
        [GeographicID]     int            NOT NULL DEFAULT ((0)),
        [OwnerType]        smallint       NOT NULL DEFAULT ((0)),
        [OwnerID]          int            NOT NULL DEFAULT ((0)),
        [PrivateUserID]    int            NOT NULL DEFAULT ((0)),
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [IconID]           int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Events] PRIMARY KEY CLUSTERED ([EventID]),
        CONSTRAINT [CK_workspace_Events_Range] CHECK ([EndAt] >= [StartAt]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[EventsHistory]));
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Events]') AND [name] = N'IX_workspace_Events_Range')
    CREATE INDEX [IX_workspace_Events_Range] ON [workspace].[Events] ([StartAt], [EndAt])
        INCLUDE ([Category], [PrivateUserID], [Active]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Events]') AND [name] = N'IX_workspace_Events_Owner')
    CREATE INDEX [IX_workspace_Events_Owner] ON [workspace].[Events] ([OwnerType], [OwnerID]);
GO

/* İşler (Tasks). Category: 1 iş (My / Team Tasks), 2 talep (Requests), 3 tekrarlayan iş şablonu (Checklists).
   ParentID: alt iş / kontrol listesi maddesi.
   ProgressID (durum) ve PriorityID (öncelik) seçim listesi öğeleridir (caption numarası): TaskStatus
   (Open, In Progress, Waiting, Completed, Cancelled) ve TaskPriority (Low, Normal, High, Urgent);
   kayıtları 026_workspace_task_label_sets.sql ekler. 0 = seçilmedi (yordam varsayılanı yazar).
   Completion: tamamlanma yüzdesi.
   İzleyenler [workspace].[Members] (ItemType 4) satırlarıdır. RecurrenceRule: iCalendar RRULE metni
   (yalnızca Category 3). */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[TaskID]'))
    CREATE SEQUENCE [workspace].[TaskID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Tasks]', N'U') IS NULL
    CREATE TABLE [workspace].[Tasks]
    (
        [TaskID]           int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[TaskID]),
        [Category]         tinyint        NOT NULL DEFAULT ((1)),
        [ParentID]         int            NOT NULL DEFAULT ((0)),
        [TaskTypeID]       int            NOT NULL DEFAULT ((0)),
        [Title]            nvarchar(200)  NOT NULL DEFAULT (''),
        [Notes]            nvarchar(4000) NOT NULL DEFAULT (''),
        [PriorityID]       int            NOT NULL DEFAULT ((0)),
        [ProgressID]       int            NOT NULL DEFAULT ((0)),
        [Completion]       tinyint        NOT NULL DEFAULT ((0)),
        [StartAt]          datetime2(0)   NULL,
        [DueAt]            datetime2(0)   NULL,
        [CompletedAt]      datetime2(0)   NULL,
        [RequesterID]      int            NOT NULL DEFAULT ((0)),
        [AssigneeID]       int            NOT NULL DEFAULT ((0)),
        [DepartmentID]     int            NOT NULL DEFAULT ((0)),
        [RecurrenceRule]   varchar(200)   NOT NULL DEFAULT (''),
        [Order]            smallint       NOT NULL DEFAULT ((0)),
        [OwnerType]        smallint       NOT NULL DEFAULT ((0)),
        [OwnerID]          int            NOT NULL DEFAULT ((0)),
        [PrivateUserID]    int            NOT NULL DEFAULT ((0)),
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [IconID]           int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Tasks] PRIMARY KEY CLUSTERED ([TaskID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[TasksHistory]));
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Tasks]') AND [name] = N'IX_workspace_Tasks_Assignee')
    CREATE INDEX [IX_workspace_Tasks_Assignee] ON [workspace].[Tasks] ([AssigneeID], [ProgressID], [DueAt])
        INCLUDE ([Category], [Active]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Tasks]') AND [name] = N'IX_workspace_Tasks_Parent')
    CREATE INDEX [IX_workspace_Tasks_Parent] ON [workspace].[Tasks] ([ParentID]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Tasks]') AND [name] = N'IX_workspace_Tasks_Owner')
    CREATE INDEX [IX_workspace_Tasks_Owner] ON [workspace].[Tasks] ([OwnerType], [OwnerID]);
GO

/* Notlar (Notes). Category: 1 not (My Notes), 2 vardiya devir notu (Handover Notes; NoteDate = vardiya
   günü), 3 mesaj şablonu (Message Templates). */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[NoteID]'))
    CREATE SEQUENCE [workspace].[NoteID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Notes]', N'U') IS NULL
    CREATE TABLE [workspace].[Notes]
    (
        [NoteID]           int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[NoteID]),
        [Category]         tinyint        NOT NULL DEFAULT ((1)),
        [Title]            nvarchar(200)  NOT NULL DEFAULT (''),
        [Body]             nvarchar(max)  NOT NULL DEFAULT (''),
        [NoteDate]         date           NULL,
        [DepartmentID]     int            NOT NULL DEFAULT ((0)),
        [IsPinned]         tinyint        NOT NULL DEFAULT ((0)),
        [OwnerType]        smallint       NOT NULL DEFAULT ((0)),
        [OwnerID]          int            NOT NULL DEFAULT ((0)),
        [PrivateUserID]    int            NOT NULL DEFAULT ((0)),
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [IconID]           int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Notes] PRIMARY KEY CLUSTERED ([NoteID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[NotesHistory]));
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Notes]') AND [name] = N'IX_workspace_Notes_Owner')
    CREATE INDEX [IX_workspace_Notes_Owner] ON [workspace].[Notes] ([OwnerType], [OwnerID]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Notes]') AND [name] = N'IX_workspace_Notes_Date')
    CREATE INDEX [IX_workspace_Notes_Date] ON [workspace].[Notes] ([Category], [NoteDate]);
GO

/* Paylaşılan dosyaların kaydı (Notes > Shared Files). Dosyanın kendisi veritabanında durmaz; StoragePath
   sunucudaki yeridir. Hash: içeriğin SHA-256 değeri (onaltılık). */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[FileID]'))
    CREATE SEQUENCE [workspace].[FileID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Files]', N'U') IS NULL
    CREATE TABLE [workspace].[Files]
    (
        [FileID]           int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[FileID]),
        [Title]            nvarchar(200)  NOT NULL DEFAULT (''),
        [FileName]         nvarchar(260)  NOT NULL DEFAULT (''),
        [ContentType]      varchar(100)   NOT NULL DEFAULT (''),
        [SizeBytes]        bigint         NOT NULL DEFAULT ((0)),
        [StoragePath]      nvarchar(400)  NOT NULL DEFAULT (''),
        [Hash]             varchar(64)    NOT NULL DEFAULT (''),
        [Notes]            nvarchar(1024) NOT NULL DEFAULT (''),
        [OwnerType]        smallint       NOT NULL DEFAULT ((0)),
        [OwnerID]          int            NOT NULL DEFAULT ((0)),
        [PrivateUserID]    int            NOT NULL DEFAULT ((0)),
        [Status]           tinyint        NOT NULL DEFAULT ((1)),
        [IconID]           int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Files] PRIMARY KEY CLUSTERED ([FileID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[FilesHistory]));
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Files]') AND [name] = N'IX_workspace_Files_Owner')
    CREATE INDEX [IX_workspace_Files_Owner] ON [workspace].[Files] ([OwnerType], [OwnerID]);
GO

/* Üyelik satırları. ItemType: 1 dağıtım listesi (Lists), 2 kanal (Channels), 3 etkinlik (Events),
   4 iş (Tasks). Üye bir kullanıcıdır (UsersID) ya da - dağıtım listesinde - bir rehber kaydı (ContactID).
   Role: 1 üye, 2 yönetici / sahip. Response (etkinlik): 0 yanıt yok, 1 kabul, 2 ret, 3 belki.
   LastReadID (kanal): kullanıcının okuduğu son mesaj. */
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[MemberID]'))
    CREATE SEQUENCE [workspace].[MemberID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Members]', N'U') IS NULL
    CREATE TABLE [workspace].[Members]
    (
        [MemberID]         int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[MemberID]),
        [ItemType]         tinyint        NOT NULL DEFAULT ((0)),
        [ItemID]           int            NOT NULL DEFAULT ((0)),
        [UsersID]          int            NOT NULL DEFAULT ((0)),
        [ContactID]        int            NOT NULL DEFAULT ((0)),
        [Role]             tinyint        NOT NULL DEFAULT ((1)),
        [Response]         tinyint        NOT NULL DEFAULT ((0)),
        [LastReadID]       bigint         NOT NULL DEFAULT ((0)),
        [IsMuted]          tinyint        NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Members] PRIMARY KEY CLUSTERED ([MemberID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[MembersHistory]));
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Members]') AND [name] = N'IX_workspace_Members_Item')
    CREATE INDEX [IX_workspace_Members_Item] ON [workspace].[Members] ([ItemType], [ItemID], [UsersID], [ContactID])
        INCLUDE ([Active]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Members]') AND [name] = N'IX_workspace_Members_User')
    CREATE INDEX [IX_workspace_Members_User] ON [workspace].[Members] ([UsersID], [ItemType])
        INCLUDE ([ItemID], [Active]);
GO

/* Kullanıcının modül ayarları (bildirim tercihleri vb.): kullanıcı başına tek satır, JSON. */
IF OBJECT_ID(N'[workspace].[Settings]', N'U') IS NULL
    CREATE TABLE [workspace].[Settings]
    (
        [UsersID]          int            NOT NULL,
        [Settings]         nvarchar(max)  NOT NULL DEFAULT ('{}'),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NOT NULL DEFAULT (getdate()),
        CONSTRAINT [PK_workspace_Settings] PRIMARY KEY CLUSTERED ([UsersID])
    );
GO

/* API kullanıcısı şemadaki yordamları çalıştırabilir ([auth] şemasındaki gibi). Kullanıcı yoksa atlanır. */
IF DATABASE_PRINCIPAL_ID(N'hv_api') IS NOT NULL
    GRANT EXECUTE ON SCHEMA::[workspace] TO [hv_api];
GO
