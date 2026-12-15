/* ============================================================================
   HappyVerse - [workspace].[Notifications]: bildirimler ve hatırlatmalar
   Tekrar çalıştırılabilir. Önce 000-033 script'leri çalışmış olmalıdır; bu script'ten sonra 027 yeniden
   çalıştırılır (CrudTasks iş bildirimlerini buradaki NotifyTaskChange ile yazar).

   Tablo     : [Notifications] tablosuna Kind, SenderID, OccursAt, DispatchedAt kolonları eklenir.
               SourceType kaydın tablosudur: 2 ajanda ([Events], bütün ekranları), 3 iş ([Tasks]).
               Kind bildirimin türüdür:
                 SourceType 2: 1 hatırlatma (StartAt - ReminderMinutes anında)
                 SourceType 3: 1 iş size atandı, 2 açtığınız iş tamamlandı
               Title kaydın başlığıdır; metni ("... size atandı") istemci kendi dilinde kurar.
               OccursAt yalnızca hatırlatmada doludur (etkinliğin başlangıcı): aynı hatırlatma bir kullanıcıya
               iki kez yazılmaz (UX_workspace_Notifications_Occurrence). Başlangıç değişirse yeni hatırlatma
               yazılır.
               DispatchedAt: bildirimin alıcıya anlık olay olarak duyurulduğu an (NULL = henüz duyurulmadı).
   Yordamlar : NotifyTaskChange (CrudTasks içinden), DispatchNotifications (servisin arka plan döngüsü),
               GetNotificationsList, CrudNotifications; GetUnreadSummary yeniden yazılır (View 4 = okunmamış
               bildirim sayısı).
   Yetki     : Notifications formu (10211) için Read (10444). Kullanıcı yalnızca kendi bildirimlerini görür.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF COL_LENGTH(N'[workspace].[Notifications]', N'Kind') IS NULL
    ALTER TABLE [workspace].[Notifications]
        ADD [Kind] tinyint NOT NULL CONSTRAINT [DF_workspace_Notifications_Kind] DEFAULT ((0));
GO

IF COL_LENGTH(N'[workspace].[Notifications]', N'SenderID') IS NULL
    ALTER TABLE [workspace].[Notifications]
        ADD [SenderID] int NOT NULL CONSTRAINT [DF_workspace_Notifications_SenderID] DEFAULT ((0));
GO

IF COL_LENGTH(N'[workspace].[Notifications]', N'OccursAt') IS NULL
    ALTER TABLE [workspace].[Notifications] ADD [OccursAt] datetime2(0) NULL;
GO

IF COL_LENGTH(N'[workspace].[Notifications]', N'DispatchedAt') IS NULL
    ALTER TABLE [workspace].[Notifications] ADD [DispatchedAt] datetime2(0) NULL;
GO

-- Aynı hatırlatma bir kullanıcıya bir kez yazılır.
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Notifications]')
               AND    [name] = N'UX_workspace_Notifications_Occurrence')
    CREATE UNIQUE INDEX [UX_workspace_Notifications_Occurrence]
        ON [workspace].[Notifications] ([SourceType], [SourceID], [UsersID], [OccursAt])
        WHERE [OccursAt] IS NOT NULL;
GO

-- Duyurulmayı bekleyen bildirimler (dağıtım döngüsü her turda okur).
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Notifications]')
               AND    [name] = N'IX_workspace_Notifications_Pending')
    CREATE INDEX [IX_workspace_Notifications_Pending]
        ON [workspace].[Notifications] ([NotificationID])
        INCLUDE ([UsersID])
        WHERE [DispatchedAt] IS NULL;
GO

-- Hatırlatması olan ajanda kayıtları (dağıtım döngüsü her turda tarar).
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE  [object_id] = OBJECT_ID(N'[workspace].[Events]')
               AND    [name] = N'IX_workspace_Events_Reminder')
    CREATE INDEX [IX_workspace_Events_Reminder]
        ON [workspace].[Events] ([StartAt])
        INCLUDE ([ReminderMinutes], [Title], [PrivateUserID], [OrganizerID])
        WHERE [Active] = 1 AND [ReminderMinutes] >= 0;
GO

/* Servis içindir (istemci ucu yoktur): CrudTasks kaydı yazdıktan sonra, aynı transaction içinde çağırır.
   - İş birine atandıysa (atanan değiştiyse) atanana Kind 1.
   - İş bu kayıtla tamamlandıysa (önceden tamamlanmamışsa) isteyene Kind 2.
   Kendi yaptığı değişiklik kullanıcıya bildirim üretmez; kişisel işler ve şablonlar (Checklists) bildirim
   üretmez. Alıcı bu türü kapattıysa ([workspace].[Settings]: NotifyTaskAssigned / NotifyTaskCompleted = 0;
   037) yazılmaz. @OldAssigneeID: kayıttan önceki atanan (yeni kayıtta 0); @WasCompleted: kayıttan önce tamamlanmış
   mıydı. */
CREATE OR ALTER PROCEDURE [workspace].[NotifyTaskChange]
(
    @TaskID        int,
    @UserId        int,
    @OldAssigneeID int,
    @WasCompleted  bit
)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO [workspace].[Notifications] ([UsersID], [SourceType], [SourceID], [Kind], [SenderID], [Title])
    SELECT T.[AssigneeID], 3, T.[TaskID], 1, @UserId, T.[Title]
    FROM   [workspace].[Tasks] AS T
    WHERE  T.[TaskID] = @TaskID
    AND    T.[Active] = 1
    AND    T.[PrivateUserID] = 0
    AND    T.[Category] IN (1, 2)
    AND    T.[AssigneeID] > 0
    AND    T.[AssigneeID] <> @UserId
    AND    T.[AssigneeID] <> ISNULL(@OldAssigneeID, 0)
    AND    NOT EXISTS (SELECT 1
                       FROM   [workspace].[Settings] AS S
                       WHERE  S.[UsersID] = T.[AssigneeID]
                       AND    JSON_VALUE(S.[Settings], '$.NotifyTaskAssigned') = N'0')
    UNION ALL
    SELECT T.[RequesterID], 3, T.[TaskID], 2, @UserId, T.[Title]
    FROM   [workspace].[Tasks] AS T
    WHERE  T.[TaskID] = @TaskID
    AND    T.[Active] = 1
    AND    T.[PrivateUserID] = 0
    AND    T.[Category] IN (1, 2)
    AND    T.[CompletedAt] IS NOT NULL
    AND    ISNULL(@WasCompleted, 0) = 0
    AND    T.[RequesterID] > 0
    AND    T.[RequesterID] <> @UserId
    AND    NOT EXISTS (SELECT 1
                       FROM   [workspace].[Settings] AS S
                       WHERE  S.[UsersID] = T.[RequesterID]
                       AND    JSON_VALUE(S.[Settings], '$.NotifyTaskCompleted') = N'0');
END
GO

/* Servis içindir (istemci ucu yoktur): servisin arka plan döngüsü birkaç saniyede bir çağırır.
   1. Zamanı gelen hatırlatmaları yazar: ReminderMinutes >= 0 olan aktif ajanda kayıtlarında
      StartAt - ReminderMinutes anı geldiyse. Servis kapalıyken kaçan hatırlatmalar 12 saate kadar geriye
      yazılır; daha eskisi yazılmaz. Tekrarlayan kayıtta yalnızca ilk tarih dikkate alınır (ajanda listesi
      gibi). Alıcılar: kişisel kayıtta sahibi; ortak kayıtta sorumlu (OrganizerID) ve katılımcılar
      ([Members] ItemType 3). Hatırlatmaları kapatan kullanıcıya ([workspace].[Settings]: NotifyReminders = 0;
      037) yazılmaz.
   2. Henüz duyurulmamış bütün bildirimleri duyuruldu işaretler.
   Sonuç: bildirimi duyurulacak kullanıcılar (UsersID, tekil). Servis onlara anlık olay gönderir. */
CREATE OR ALTER PROCEDURE [workspace].[DispatchNotifications]
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Now      datetime2(0) = GETDATE();
    DECLARE @Earliest datetime2(0) = DATEADD(HOUR, -12, GETDATE());
    DECLARE @Users TABLE ([UsersID] int NOT NULL);

    BEGIN TRY
        WITH [Due] AS
        (
            SELECT E.[EventID], E.[Title], E.[StartAt], E.[PrivateUserID], E.[OrganizerID]
            FROM   [workspace].[Events] AS E
            WHERE  E.[Active] = 1
            AND    E.[ReminderMinutes] >= 0
            -- Hatırlatma anı (StartAt - ReminderMinutes) [@Earliest, @Now] aralığında. StartAt üzerindeki
            -- ön süzgeç index içindir: hatırlatma en çok 30 gün öncedir (form sınırı daha küçüktür).
            AND    E.[StartAt] <= DATEADD(DAY, 30, @Now)
            AND    E.[StartAt] >= @Earliest
            AND    DATEADD(MINUTE, -E.[ReminderMinutes], E.[StartAt]) <= @Now
            AND    DATEADD(MINUTE, -E.[ReminderMinutes], E.[StartAt]) >= @Earliest
        ),
        [Recipients] AS
        (
            SELECT D.[EventID], IIF(D.[PrivateUserID] > 0, D.[PrivateUserID], D.[OrganizerID]) AS [UsersID]
            FROM   [Due] AS D
            UNION
            SELECT D.[EventID], M.[UsersID]
            FROM   [Due] AS D
                   INNER JOIN [workspace].[Members] AS M
                           ON  M.[ItemType] = 3
                           AND M.[ItemID] = D.[EventID]
                           AND M.[Active] = 1
                           AND M.[UsersID] > 0
            WHERE  D.[PrivateUserID] = 0
        )
        INSERT INTO [workspace].[Notifications]
            ([UsersID], [SourceType], [SourceID], [Kind], [SenderID], [Title], [OccursAt])
        SELECT R.[UsersID], 2, D.[EventID], 1, 0, D.[Title], D.[StartAt]
        FROM   [Recipients] AS R
               INNER JOIN [Due] AS D
                       ON D.[EventID] = R.[EventID]
        WHERE  R.[UsersID] > 0
        AND    NOT EXISTS (SELECT 1
                           FROM   [workspace].[Settings] AS S
                           WHERE  S.[UsersID] = R.[UsersID]
                           AND    JSON_VALUE(S.[Settings], '$.NotifyReminders') = N'0')
        AND    NOT EXISTS (SELECT 1
                           FROM   [workspace].[Notifications] AS N
                           WHERE  N.[SourceType] = 2
                           AND    N.[SourceID] = D.[EventID]
                           AND    N.[UsersID] = R.[UsersID]
                           AND    N.[OccursAt] = D.[StartAt]);

        UPDATE N
        SET    N.[DispatchedAt] = SYSUTCDATETIME()   -- kayıt anı UTC (Sql\076); @Now yerel saattir (etkinlik saatleriyle karşılaştırılır)
        OUTPUT inserted.[UsersID] INTO @Users ([UsersID])
        FROM   [workspace].[Notifications] AS N
        WHERE  N.[DispatchedAt] IS NULL;

        SELECT DISTINCT U.[UsersID]
        FROM   @Users AS U;
    END TRY
    BEGIN CATCH
        BEGIN TRY
            EXECUTE [system].[ErrorLoger];
        END TRY
        BEGIN CATCH
        END CATCH;
        THROW;
    END CATCH
END
GO

/* Kullanıcının bildirimleri, yeniden eskiye. @UnreadOnly = 1 yalnızca okunmamışlar; @BeforeID > 0 o
   bildirimden eskiler (sayfalama); @Take 1-200 (varsayılan 100).
   [View]: kaynak kaydın ekranı (iş ve ajanda ekran numaraları: TaskView / EventView); kaynak silinmişse ya
   da kullanıcı artık göremiyorsa 0 (istemci kaydı açmaz). */
CREATE OR ALTER PROCEDURE [workspace].[GetNotificationsList]
(
    @UserId     int,
    @UnreadOnly bit    = 0,
    @BeforeID   bigint = 0,
    @Take       int    = 100
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Notifications', 0);

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT @UnreadOnly = ISNULL(@UnreadOnly, 0),
           @BeforeID   = ISNULL(@BeforeID, 0),
           @Take       = IIF(ISNULL(@Take, 0) BETWEEN 1 AND 200, @Take, 100);

    SELECT TOP (@Take)
           N.[NotificationID], N.[SourceType], N.[SourceID], N.[Kind], N.[Title], N.[Body],
           CAST(N.[IsRead] AS bit) AS [IsRead], N.[CreatedAt], N.[OccursAt], N.[SenderID],
           ISNULL(CU.[FullName], N'') AS [SenderName],
           CASE WHEN N.[SourceType] = 2 AND E.[EventID] IS NOT NULL
                     THEN [workspace].[EventView](E.[Category], E.[PrivateUserID])
                WHEN N.[SourceType] = 3 AND T.[TaskID] IS NOT NULL
                     THEN [workspace].[TaskView](T.[Category], T.[PrivateUserID])
                ELSE 0
           END AS [View]
    FROM   [workspace].[Notifications] AS N
           LEFT JOIN [workspace].[Events] AS E
                  ON  N.[SourceType] = 2
                  AND E.[EventID] = N.[SourceID]
                  AND E.[Active] = 1
                  AND E.[PrivateUserID] IN (0, @UserId)
           LEFT JOIN [workspace].[Tasks] AS T
                  ON  N.[SourceType] = 3
                  AND T.[TaskID] = N.[SourceID]
                  AND T.[Active] = 1
                  AND T.[PrivateUserID] IN (0, @UserId)
           LEFT JOIN [workspace].[ChatUsers](@UserId) AS CU
                  ON  CU.[UsersID] = N.[SenderID]
                  AND N.[SenderID] > 0
    WHERE  N.[UsersID] = @UserId
    AND    (@UnreadOnly = 0 OR N.[IsRead] = 0)
    AND    (@BeforeID = 0 OR N.[NotificationID] < @BeforeID)
    ORDER BY N.[NotificationID] DESC;
END
GO

/* Bildirimin okundu bilgisi. Bildirim yazılmaz (bildirimleri servis üretir); @Request:
   - UPDATE: @NotificationID okundu olur.
   - CREATE: kullanıcının bütün okunmamış bildirimleri okundu olur (istemcinin "Mark all as read" düğmesi;
     sonuç ItemID = 0).
   - DELETE: @NotificationID silinir.
   Başkasının bildirimi yok sayılır (404). Yetki: Notifications formu, Read (10444). */
CREATE OR ALTER PROCEDURE [workspace].[CrudNotifications]
(
    @NotificationID bigint,
    @UserId         int,
    @UserTerminal   nvarchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Notifications', 0);

    IF @Request NOT IN ('CREATE', 'UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    BEGIN TRY
        IF @Request = 'CREATE'
        BEGIN
            UPDATE [workspace].[Notifications]
            SET    [IsRead] = 1,
                   [ReadAt] = SYSUTCDATETIME()
            WHERE  [UsersID] = @UserId
            AND    [IsRead] = 0;

            SET @NotificationID = 0;
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [workspace].[Notifications]
            SET    [IsRead] = 1,
                   [ReadAt] = ISNULL([ReadAt], SYSUTCDATETIME())
            WHERE  [NotificationID] = @NotificationID
            AND    [UsersID] = @UserId;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            DELETE FROM [workspace].[Notifications]
            WHERE  [NotificationID] = @NotificationID
            AND    [UsersID] = @UserId;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        SELECT @NotificationID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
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

/* Kullanıcının okunmamış sayıları, ekran başına bir satır (View: 1 Chat, 2 Channels, 3 Announcements,
   4 Notifications). 032'deki sürümün yerini alır (032 yeniden çalıştırılırsa bu script de yeniden
   çalıştırılır). Yetki istemez: sayılar yalnızca kullanıcının kendi kayıtlarından hesaplanır. Duyurularda
   yalnızca kullanıcının daha önce açtığı (üyelik satırı olan) duyuru konuşmaları sayılır. */
CREATE OR ALTER PROCEDURE [workspace].[GetUnreadSummary]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT C.[Category] AS [View], COUNT(*) AS [UnreadCount]
    FROM   [workspace].[Members] AS ME
           INNER JOIN [workspace].[Channels] AS C
                   ON  C.[ChannelID] = ME.[ItemID]
                   AND C.[Active] = 1
           INNER JOIN [workspace].[Messages] AS M
                   ON  M.[ChannelID] = C.[ChannelID]
                   AND M.[Active] = 1
                   AND M.[MessageID] > ME.[LastReadID]
                   AND M.[SenderID] <> @UserId
    WHERE  ME.[ItemType] = 2
    AND    ME.[UsersID] = @UserId
    AND    ME.[Active] = 1
    GROUP BY C.[Category]
    UNION ALL
    SELECT 4 AS [View], COUNT(*) AS [UnreadCount]
    FROM   [workspace].[Notifications] AS N
    WHERE  N.[UsersID] = @UserId
    AND    N.[IsRead] = 0
    HAVING COUNT(*) > 0;
END
GO

/* Yetki satırı (ekran -> form). Script yalnızca eksik satırı ekler; var olan satırdaki numaraya dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Notifications', 0, 10211, 0, N'Notifications', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[EntityForms] AS F
                   WHERE  F.[Entity] = V.[Entity]
                   AND    F.[Type] = V.[Type]);
GO
