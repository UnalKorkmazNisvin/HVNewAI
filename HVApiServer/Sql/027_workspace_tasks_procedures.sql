/* ============================================================================
   HappyVerse - [workspace].[Tasks]: iş takibi yordamları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-026 script'leri çalışmış olmalıdır.

   Yordamlar : GetTasksList, GetTasksItem, CrudTasks; fonksiyonlar: LabelOrder, LabelID, TaskView.
   Ekran     : kaydın ekranı (yetki türü) [Category] ve [PrivateUserID] alanlarından türer
               ([workspace].[TaskView]):
                 1 My Tasks    (Category 1, kişisel)   form 10216
                 2 Team Tasks  (Category 1, ortak)     form 10488
                 3 Requests    (Category 2)            form 10485
                 4 Checklists  (Category 3)            form 10486
               Kayıt sonradan başka bir ekrana taşınabilir (karar 03.12.2026): kişisel iş ortak işe, iş talebe
               çevrilebilir; kurallar CrudTasks açıklamasındadır.
   Yetki     : form numarası [system].[EntityForms] tablosundaki ('Tasks', ekran) satırından gelir
               ([system].[EntityFormID]); satırlar bu dosyanın sonunda eklenir (genel satır: 10231 Tasks).
               Liste açıldığı ekrana göre (@View); tek kayıt ve yazma kaydın ekranına göre yetki ister.
   Görünüm   : kişisel kayıtları ([PrivateUserID] > 0) yalnızca sahibi görür ve değiştirir; başkasına kayıt
               yok sayılır (404).
   Durum     : [ProgressID] TaskStatus, [PriorityID] TaskPriority seçim listesi öğesidir (caption numarası).
               Yordamlar öğeyi set içindeki sırasından tanır ([workspace].[LabelOrder]):
               durum 1 Open, 2 In Progress, 3 Waiting, 4 Completed, 5 Cancelled; öncelik 1 Low .. 4 Urgent.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Seçim listesi öğesinin set içindeki sırası: [system].[Captions] kaydının ([Group] 1000, [Lines] = @Lines)
   [Order] değeri. Öğe o listede değilse (ya da pasif / silinmişse) 0 döner.
   @Lines: 1061 TaskStatus, 1062 TaskPriority. */
CREATE OR ALTER FUNCTION [workspace].[LabelOrder]
(
    @CaptionID int,
    @Lines     smallint
)
RETURNS smallint
AS
BEGIN
    RETURN ISNULL((SELECT TOP (1) C.[Order]
                   FROM   [system].[Captions] AS C
                   WHERE  C.[CaptionID] = @CaptionID
                   AND    C.[Group] = 1000
                   AND    C.[Lines] = @Lines
                   AND    C.[Order] > 0
                   AND    C.[Status] = 1
                   AND    C.[Active] = 1), 0);
END
GO

/* Seçim listesinde verilen sıradaki öğenin caption numarası; yoksa 0. Varsayılan durum (1 Open) ve
   varsayılan öncelik (2 Normal) bununla bulunur. */
CREATE OR ALTER FUNCTION [workspace].[LabelID]
(
    @Lines smallint,
    @Order smallint
)
RETURNS int
AS
BEGIN
    RETURN ISNULL((SELECT TOP (1) C.[CaptionID]
                   FROM   [system].[Captions] AS C
                   WHERE  C.[Group] = 1000
                   AND    C.[Lines] = @Lines
                   AND    C.[Order] = @Order
                   AND    C.[Active] = 1
                   ORDER BY C.[CaptionID]), 0);
END
GO

/* Kaydın ekranı (yetki türü): 1 My Tasks, 2 Team Tasks, 3 Requests, 4 Checklists. */
CREATE OR ALTER FUNCTION [workspace].[TaskView]
(
    @Category      tinyint,
    @PrivateUserID int
)
RETURNS int
AS
BEGIN
    RETURN CASE WHEN @Category = 2 THEN 3
                WHEN @Category = 3 THEN 4
                WHEN ISNULL(@PrivateUserID, 0) > 0 THEN 1
                ELSE 2
           END;
END
GO

/* İş listesi: aktif ve kullanıcının görebildiği kayıtlar. Süzgeçler: <= 0 ise tümü.
   @View: listenin açıldığı ekran; yetki o ekranın formundan istenir.
     1 My Tasks   : kullanıcının kişisel işleri ve kendisine atanmış ortak işler
     2 Team Tasks : ortak işler
     3 Requests   : talepler        4 Checklists : tekrarlayan iş şablonları ve maddeleri
     0            : görülebilen tüm kayıtlar (yetki genel satırdan: 'Tasks', 0)
   @OpenOnly = 1: tamamlanmış ve iptal edilmiş işler gelmez.
   @OwnerType / @OwnerID birlikte verilirse bir karta bağlı işler gelir (kart ekranındaki "işler").
   Metinler (TypeText, ProgressText, PriorityText) @Language dilinde, yoksa İngilizce gelir. ProgressOrder /
   PriorityOrder: öğenin set içindeki sırası (pano sütunu ve sıralama için). IsOverdue: bitiş tarihi geçmiş,
   tamamlanmamış ve iptal edilmemiş iş. Tam yetkili profildeki kullanıcının adı, tam yetkili olmayana
   gösterilmez. */
CREATE OR ALTER PROCEDURE [workspace].[GetTasksList]
(
    @UserId     int,
    @Language   varchar(3),
    @View       int      = 0,
    @TaskTypeID int      = 0,
    @ProgressID int      = 0,
    @AssigneeID int      = 0,
    @OwnerType  smallint = 0,
    @OwnerID    int      = 0,
    @ParentID   int      = 0,
    @OpenOnly   tinyint  = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @View = IIF(ISNULL(@View, 0) BETWEEN 1 AND 4, @View, 0);

    DECLARE @FormID       int = [system].[EntityFormID]('Tasks', @View);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @SuperProfile int      = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit      = [system].[IsSuperUser](@UserId);
    DECLARE @Now          datetime = GETDATE();

    SELECT T.[TaskID], T.[Category], T.[ParentID], T.[TaskTypeID], T.[Title], T.[PriorityID], T.[ProgressID],
           T.[Completion], T.[StartAt], T.[DueAt], T.[CompletedAt], T.[RequesterID], T.[AssigneeID],
           T.[DepartmentID], T.[OwnerType], T.[OwnerID], T.[Order], T.[Status], T.[IconID],
           CAST(IIF(T.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           [workspace].[TaskView](T.[Category], T.[PrivateUserID]) AS [View],
           ISNULL(PG.[Order], 0) AS [ProgressOrder],
           ISNULL(PR.[Order], 0) AS [PriorityOrder],
           CAST(IIF(T.[DueAt] IS NOT NULL AND T.[DueAt] < @Now AND ISNULL(PG.[Order], 0) NOT IN (4, 5), 1, 0)
                AS bit) AS [IsOverdue],
           COALESCE(NULLIF(KN.TextUser, N''), NULLIF(KN.TextEN, N''), N'') AS [TypeText],
           COALESCE(NULLIF(GN.TextUser, N''), NULLIF(GN.TextEN, N''), N'') AS [ProgressText],
           COALESCE(NULLIF(RN.TextUser, N''), NULLIF(RN.TextEN, N''), N'') AS [PriorityText],
           ISNULL(UA.[FullName], N'') AS [AssigneeName],
           ISNULL(UR.[FullName], N'') AS [RequesterName]
    FROM   [workspace].[Tasks] AS T
           LEFT JOIN [system].[Commons] AS K
                  ON  K.[CommonID] = T.[TaskTypeID]
                  AND T.[TaskTypeID] > 0
           LEFT JOIN [system].[Captions] AS PG
                  ON  PG.[CaptionID] = T.[ProgressID]
                  AND PG.[Group] = 1000
                  AND PG.[Lines] = 1061
           LEFT JOIN [system].[Captions] AS PR
                  ON  PR.[CaptionID] = T.[PriorityID]
                  AND PR.[Group] = 1000
                  AND PR.[Lines] = 1062
           LEFT JOIN [system].[Users] AS UA
                  ON  UA.[UsersID] = T.[AssigneeID]
                  AND T.[AssigneeID] > 0
                  AND (@IsSuper = 1 OR UA.[ProfileID] <> @SuperProfile)
           LEFT JOIN [system].[Users] AS UR
                  ON  UR.[UsersID] = T.[RequesterID]
                  AND T.[RequesterID] > 0
                  AND (@IsSuper = 1 OR UR.[ProfileID] <> @SuperProfile)
           OUTER APPLY [system].[CaptionTexts](K.[CommonName], @Language) AS KN
           OUTER APPLY [system].[CaptionTexts](PG.[CaptionName], @Language) AS GN
           OUTER APPLY [system].[CaptionTexts](PR.[CaptionName], @Language) AS RN
    WHERE  T.[Active] = 1
    AND    T.[PrivateUserID] IN (0, @UserId)
    AND    (@View = 0
            OR (@View = 1 AND T.[Category] = 1 AND (T.[PrivateUserID] = @UserId OR T.[AssigneeID] = @UserId))
            OR (@View = 2 AND T.[Category] = 1 AND T.[PrivateUserID] = 0)
            OR (@View = 3 AND T.[Category] = 2)
            OR (@View = 4 AND T.[Category] = 3))
    AND    (ISNULL(@TaskTypeID, 0) <= 0 OR T.[TaskTypeID] = @TaskTypeID)
    AND    (ISNULL(@ProgressID, 0) <= 0 OR T.[ProgressID] = @ProgressID)
    AND    (ISNULL(@AssigneeID, 0) <= 0 OR T.[AssigneeID] = @AssigneeID)
    AND    (ISNULL(@OwnerType, 0) <= 0 OR T.[OwnerType] = @OwnerType)
    AND    (ISNULL(@OwnerID, 0) <= 0 OR T.[OwnerID] = @OwnerID)
    AND    (ISNULL(@ParentID, 0) <= 0 OR T.[ParentID] = @ParentID)
    AND    (ISNULL(@OpenOnly, 0) = 0 OR ISNULL(PG.[Order], 0) NOT IN (4, 5))
    ORDER BY ISNULL(PG.[Order], 0), ISNULL(PR.[Order], 0) DESC, T.[DueAt], T.[Order], T.[TaskID]
    OPTION (RECOMPILE);
END
GO

/* Tek işin tüm alanları (giriş formu). Kayıt yoksa, silinmişse ya da başkasının kişisel kaydıysa satır dönmez.
   Yetki kaydın ekranının formuna göre denetlenir. */
CREATE OR ALTER PROCEDURE [workspace].[GetTasksItem]
(
    @UserId int,
    @TaskID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowView int = ISNULL((SELECT [workspace].[TaskView](T.[Category], T.[PrivateUserID])
                                   FROM   [workspace].[Tasks] AS T
                                   WHERE  T.[TaskID] = @TaskID
                                   AND    T.[Active] = 1
                                   AND    T.[PrivateUserID] IN (0, @UserId)), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Tasks', @RowView);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT T.[TaskID], T.[Category], T.[ParentID], T.[TaskTypeID], T.[Title], T.[Notes], T.[PriorityID],
           T.[ProgressID], T.[Completion], T.[StartAt], T.[DueAt], T.[CompletedAt], T.[RequesterID],
           T.[AssigneeID], T.[DepartmentID], T.[RecurrenceRule], T.[Order], T.[OwnerType], T.[OwnerID],
           T.[Status], T.[IconID],
           CAST(IIF(T.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           [workspace].[TaskView](T.[Category], T.[PrivateUserID]) AS [View],
           T.[CreatedBy], T.[CreatedTerminal], T.[CreatedAt], T.[UpdatedBy], T.[UpdatedTerminal], T.[UpdatedAt]
    FROM   [workspace].[Tasks] AS T
    WHERE  T.[TaskID] = @TaskID
    AND    T.[Active] = 1
    AND    T.[PrivateUserID] IN (0, @UserId);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın ekranının formu (Create 10443, Update 10442, Delete 10441);
   ekran güncelleme ve silmede kayıttan gelir.
   - @View yeni kaydın ekranını belirler (1 My Tasks, 2 Team Tasks, 3 Requests, 4 Checklists; verilmezse 2) ve
     [Category] ile [PrivateUserID] ondan yazılır.
   - Güncellemede kaydın ekranından farklı bir @View gönderilirse kayıt o ekrana taşınır; yetki hem eski hem
     yeni ekranın formundan istenir. Ortak bir işi yalnızca açan kullanıcı kişisele çevirebilir (422); türü
     ([Category]) değişen işin üst işi ya da alt işi olamaz (422). @View gönderilmezse ekran değişmez.
   - @IsPrivate (formdaki "Private" kutusu) verilmişse iş ekranları arasında (1 My Tasks / 2 Team Tasks)
     seçimi o yapar: 1 kişisel, 0 ortak. Talep ve şablonlarda (3, 4) dikkate alınmaz.
   - Title zorunludur (400). StartAt ve DueAt birlikte verilmişse DueAt, StartAt'tan önce olamaz (400).
   - ProgressID / PriorityID verilmezse (NULL ya da 0) Open ve Normal yazılır; verilen değer kendi seçim
     listesinin öğesi olmalıdır (422).
   - Tamamlanma: durum Completed olunca [CompletedAt] yazılır (doluysa korunur) ve [Completion] 100 olur;
     durum Completed'dan çıkınca [CompletedAt] boşalır. Tamamlanmamış işte [Completion] 0-99 arasında tutulur.
   - İsteyen ([RequesterID]) kaydı açan kullanıcıdır ve değişmez. Kişisel işte (My Tasks) atanan da odur.
   - ParentID verilmişse görülebilen, aktif ve aynı türde ([Category]) bir iş olmalı, kaydın kendisi olamaz (422).
   - Başkasının kişisel kaydı yok sayılır (404). Alt işi olan iş silinemez (409).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır. DELETE kaydı silinmiş işaretler (Active = 9).
   - Yeni numara [workspace].[TaskID] sequence'inden alınır.
   - Bildirim: iş birine atanınca atanana, tamamlanınca isteyene bildirim yazılır
     ([workspace].[NotifyTaskChange], 034; servis kısa süre içinde alıcılara duyurur).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [workspace].[CrudTasks]
(
    @TaskID         int,
    @View           int,
    @IsPrivate      tinyint,
    @ParentID       int,
    @TaskTypeID     int,
    @Title          nvarchar(200),
    @Notes          nvarchar(4000),
    @PriorityID     int,
    @ProgressID     int,
    @Completion     tinyint,
    @StartAt        datetime2(0),
    @DueAt          datetime2(0),
    @AssigneeID     int,
    @DepartmentID   int,
    @RecurrenceRule varchar(200),
    @Order          smallint,
    @OwnerType      smallint,
    @OwnerID        int,
    @Status         tinyint,
    @IconID         int,
    @UserId         int,
    @UserTerminal   nvarchar(60),
    @Request        varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel   int;
    DECLARE @FormID       int;
    DECLARE @Found        bit = 0;
    DECLARE @RowView      int;
    DECLARE @RowCategory  tinyint;
    DECLARE @RowPrivate   int;
    DECLARE @RowCompleted datetime2(0);
    DECLARE @RowRequester int;
    DECLARE @RowAssignee  int = 0;
    DECLARE @WasCompleted bit;
    DECLARE @Category     tinyint;
    DECLARE @PrivateFor   int;
    DECLARE @Progress     smallint;
    DECLARE @CompletedAt  datetime2(0);
    -- Gönderilen ekran: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).
    DECLARE @ViewIn       int;

    -- "Private" kutusu iş ekranları arasında seçim yapar; yeni kayıtta ekran verilmediyse de geçerlidir.
    IF @IsPrivate IS NOT NULL AND (@View IN (1, 2) OR (@Request = 'CREATE' AND ISNULL(@View, 0) = 0))
        SET @View = IIF(@IsPrivate = 1, 1, 2);

    SET @ViewIn = @View;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @Title = LTRIM(RTRIM(ISNULL(@Title, N'')));

            IF @Title = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The title is required.';

            IF @StartAt IS NOT NULL AND @DueAt IS NOT NULL AND @DueAt < @StartAt
                EXECUTE [system].[RaiseError] 400, 0, N'The due date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT @View           = IIF(ISNULL(@View, 0) BETWEEN 1 AND 4, @View, 2),
                   @ParentID       = ISNULL(@ParentID, 0),
                   @TaskTypeID     = ISNULL(@TaskTypeID, 0),
                   @Notes          = ISNULL(@Notes, N''),
                   @PriorityID     = ISNULL(@PriorityID, 0),
                   @ProgressID     = ISNULL(@ProgressID, 0),
                   @Completion     = ISNULL(@Completion, 0),
                   @AssigneeID     = ISNULL(@AssigneeID, 0),
                   @DepartmentID   = ISNULL(@DepartmentID, 0),
                   @RecurrenceRule = LTRIM(RTRIM(ISNULL(@RecurrenceRule, ''))),
                   @Order          = ISNULL(@Order, 0),
                   @OwnerType      = ISNULL(@OwnerType, 0),
                   @OwnerID        = ISNULL(@OwnerID, 0),
                   @Status         = ISNULL(@Status, 1),
                   @IconID         = ISNULL(@IconID, 0);

            -- Durum ve öncelik: verilmediyse Open (1) ve Normal (2); verildiyse kendi listesinin öğesi olmalı.
            IF @ProgressID = 0
                SET @ProgressID = [workspace].[LabelID](1061, 1);
            IF @PriorityID = 0
                SET @PriorityID = [workspace].[LabelID](1062, 2);

            SET @Progress = [workspace].[LabelOrder](@ProgressID, 1061);

            IF @Progress = 0
                EXECUTE [system].[RaiseError] 422, 0, N'The status is not a valid task status.';

            IF [workspace].[LabelOrder](@PriorityID, 1062) = 0
                EXECUTE [system].[RaiseError] 422, 0, N'The priority is not a valid task priority.';

            IF @OwnerType NOT BETWEEN 0 AND 5 OR @OwnerID < 0 OR (@OwnerType = 0 AND @OwnerID <> 0)
            OR (@OwnerType > 0 AND @OwnerID = 0)
                EXECUTE [system].[RaiseError] 400, 0, N'The card of the task is not valid.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found        = 1,
                   @RowCategory  = T.[Category],
                   @RowPrivate   = T.[PrivateUserID],
                   @RowCompleted = T.[CompletedAt],
                   @RowRequester = T.[RequesterID],
                   @RowAssignee  = T.[AssigneeID]
            FROM   [workspace].[Tasks] AS T WITH (UPDLOCK, ROWLOCK)
            WHERE  T.[TaskID] = @TaskID
            AND    T.[Active] = 1
            AND    T.[PrivateUserID] IN (0, @UserId);

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @RowView = [workspace].[TaskView](@RowCategory, @RowPrivate);

            -- Ekran değişikliği: güncellemede başka bir ekran gönderildiyse kayıt oraya taşınır (kişisel <-> ortak,
            -- iş <-> talep <-> şablon). Eski ekranın yetkisi burada, yeni ekranınki aşağıda denetlenir.
            IF @Request = 'UPDATE' AND ISNULL(@ViewIn, 0) BETWEEN 1 AND 4 AND @ViewIn <> @RowView
            BEGIN
                SELECT @Category   = CASE @ViewIn WHEN 3 THEN 2 WHEN 4 THEN 3 ELSE 1 END,
                       @PrivateFor = IIF(@ViewIn = 1, @UserId, 0);

                -- Ortak bir işi yalnızca açan kullanıcı kişisele çevirebilir (iş diğerlerinden gizlenir).
                IF @PrivateFor > 0 AND @RowPrivate = 0 AND ISNULL(@RowRequester, 0) <> @UserId
                    EXECUTE [system].[RaiseError] 422, 0,
                            N'Only the user who created the task can make it personal.';

                -- Alt işler üst işle aynı türdedir: üst işi ya da alt işi olan işin türü değişmez.
                IF @Category <> @RowCategory
                AND (@ParentID > 0
                     OR EXISTS (SELECT 1
                                FROM   [workspace].[Tasks] AS S
                                WHERE  S.[ParentID] = @TaskID
                                AND    S.[Active] = 1))
                    EXECUTE [system].[RaiseError] 422, 0,
                            N'A task with a parent or sub tasks cannot be moved to another type.';

                SET @FormID = [system].[EntityFormID]('Tasks', @RowView);
                EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

                SET @View = @ViewIn;
            END
            ELSE
                SELECT @View       = @RowView,
                       @Category   = @RowCategory,
                       @PrivateFor = @RowPrivate;
        END
        ELSE
            -- Yeni kayıt: tür ve görünürlük ekrandan gelir.
            SELECT @Category   = CASE @View WHEN 3 THEN 2 WHEN 4 THEN 3 ELSE 1 END,
                   @PrivateFor = IIF(@View = 1, @UserId, 0);

        -- Yetki, kaydın ekranının formuna göre denetlenir (ekran güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Tasks', @View);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Kişisel işte atanan, işin sahibidir.
            IF @PrivateFor > 0
                SET @AssigneeID = @PrivateFor;

            IF @ParentID > 0
            AND (@ParentID = @TaskID
                 OR NOT EXISTS (SELECT 1
                                FROM   [workspace].[Tasks] AS P
                                WHERE  P.[TaskID] = @ParentID
                                AND    P.[Active] = 1
                                AND    P.[Category] = @Category
                                AND    P.[PrivateUserID] IN (0, @UserId)))
                EXECUTE [system].[RaiseError] 422, 0, N'The parent task is not valid.';

            -- Tamamlanma: Completed (4) olunca tarih yazılır (doluysa korunur) ve yüzde 100 olur.
            IF @Progress = 4
                SELECT @CompletedAt = ISNULL(@RowCompleted, SYSUTCDATETIME()),
                       @Completion  = 100;
            ELSE
                SELECT @CompletedAt = NULL,
                       @Completion  = IIF(@Completion > 99, 99, @Completion);
        END;

        IF @Request = 'DELETE'
        AND EXISTS (SELECT 1
                    FROM   [workspace].[Tasks] AS S WITH (UPDLOCK, HOLDLOCK)
                    WHERE  S.[ParentID] = @TaskID
                    AND    S.[Active] = 1)
            EXECUTE [system].[RaiseError] 409, 0, N'The task has sub tasks and cannot be deleted.';

        IF @Request = 'CREATE'
        BEGIN
            SET @TaskID = NEXT VALUE FOR [workspace].[TaskID];

            INSERT INTO [workspace].[Tasks]
                ([TaskID], [Category], [ParentID], [TaskTypeID], [Title], [Notes], [PriorityID], [ProgressID],
                 [Completion], [StartAt], [DueAt], [CompletedAt], [RequesterID], [AssigneeID], [DepartmentID],
                 [RecurrenceRule], [Order], [OwnerType], [OwnerID], [PrivateUserID], [Status], [IconID], [Active],
                 [CreatedBy], [CreatedTerminal])
            VALUES
                (@TaskID, @Category, @ParentID, @TaskTypeID, @Title, @Notes, @PriorityID, @ProgressID,
                 @Completion, @StartAt, @DueAt, @CompletedAt, @UserId, @AssigneeID, @DepartmentID,
                 @RecurrenceRule, @Order, @OwnerType, @OwnerID, @PrivateFor, @Status, @IconID, 1,
                 @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [workspace].[Tasks]
            SET    [Category]        = @Category,
                   [PrivateUserID]   = @PrivateFor,
                   [ParentID]        = @ParentID,
                   [TaskTypeID]      = @TaskTypeID,
                   [Title]           = @Title,
                   [Notes]           = @Notes,
                   [PriorityID]      = @PriorityID,
                   [ProgressID]      = @ProgressID,
                   [Completion]      = @Completion,
                   [StartAt]         = @StartAt,
                   [DueAt]           = @DueAt,
                   [CompletedAt]     = @CompletedAt,
                   [AssigneeID]      = @AssigneeID,
                   [DepartmentID]    = @DepartmentID,
                   [RecurrenceRule]  = @RecurrenceRule,
                   [Order]           = @Order,
                   [OwnerType]       = @OwnerType,
                   [OwnerID]         = @OwnerID,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [TaskID] = @TaskID
            AND    [Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [workspace].[Tasks]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [TaskID] = @TaskID
            AND    [Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        -- Atama ve tamamlanma bildirimleri (kayıtla aynı transaction içinde).
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @WasCompleted = IIF(@RowCompleted IS NULL, 0, 1);
            EXECUTE [workspace].[NotifyTaskChange] @TaskID, @UserId, @RowAssignee, @WasCompleted;
        END;

        COMMIT TRANSACTION;

        SELECT @TaskID AS ItemID, 1 AS RequestResult;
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

/* Yetki satırları (ekran -> form). Script yalnızca eksik satırları ekler; var olan satırdaki numaraya dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Tasks', 0, 10231, 0, N'Tasks', NULL, N''),
            ('Tasks', 1, 10216, 1, N'My Tasks', NULL, N''),
            ('Tasks', 2, 10488, 2, N'Team Tasks', NULL, N''),
            ('Tasks', 3, 10485, 3, N'Requests', NULL, N''),
            ('Tasks', 4, 10486, 4, N'Checklists', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS F WHERE F.[Entity] = V.[Entity] AND F.[Type] = V.[Type]);
GO
