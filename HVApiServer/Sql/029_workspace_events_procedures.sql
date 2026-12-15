/* ============================================================================
   HappyVerse - [workspace].[Events]: ajanda yordamları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-027 script'leri çalışmış olmalıdır.

   Yordamlar : GetEventsList, GetEventsItem, CrudEvents; fonksiyon: EventView.
   Ekran     : kaydın ekranı (yetki türü) [Category] ve [PrivateUserID] alanlarından türer
               ([workspace].[EventView]):
                 1 My Calendar    (Category 1, kişisel)   form 10212
                 2 Team Calendar  (Category 1, ortak)     form 10213
                 3 Reminders      (Category 2)            form 10214
                 4 Duty Roster    (Category 3)            form 10215
               Kayıt sonradan başka bir ekrana taşınabilir (işlerdeki kural; bkz. CrudEvents).
   Yetki     : form numarası [system].[EntityForms] tablosundaki ('Events', ekran) satırından gelir
               ([system].[EntityFormID]); satırlar bu dosyanın sonunda eklenir (genel satır: 10230 Calendar).
               Liste açıldığı ekrana göre (@View); tek kayıt ve yazma kaydın ekranına göre yetki ister.
   Görünüm   : kişisel kayıtları ([PrivateUserID] > 0) yalnızca sahibi görür ve değiştirir; başkasına
               kayıt yok sayılır (404).
   Zaman     : aralık yarı açıktır: [StartAt, EndAt). Tüm gün süren kayıtta StartAt ilk günün, EndAt son
               günden sonraki günün 00:00'ıdır. Giriş formu tarih ve saati ayrı alanlarda taşır: yordamlar
               StartDate / StartTime / EndDate / EndTime ('HH:MM') alır ve döndürür.
   Tekrar    : [RecurrenceRule] saklanır ama listede açılmaz (tekrarlayan kayıt yalnızca ilk tarihinde
               görünür).
   Sorumlu   : [OrganizerID] kaydı açan kullanıcıdır; nöbet kaydında (Duty Roster) nöbetçidir ve seçilebilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Kaydın ekranı (yetki türü): 1 My Calendar, 2 Team Calendar, 3 Reminders, 4 Duty Roster. */
CREATE OR ALTER FUNCTION [workspace].[EventView]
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

/* Ajanda listesi: aktif ve kullanıcının görebildiği kayıtlar. Süzgeçler: <= 0 ise tümü.
   @View: listenin açıldığı ekran; yetki o ekranın formundan istenir.
     1 My Calendar   : kullanıcının kişisel kayıtları, sorumlusu ya da katılımcısı olduğu etkinlikler, kendi
                       hatırlatmaları ve nöbetleri
     2 Team Calendar : ortak etkinlikler
     3 Reminders     : hatırlatmalar          4 Duty Roster : nöbet / vardiya kayıtları
     0               : görülebilen tüm kayıtlar (yetki genel satırdan: 'Events', 0)
   @DateFrom / @DateTo: gün aralığı (iki uç dahil); aralıkla kesişen kayıtlar gelir. İkisi de verilmezse son 30
   günden bugüne ve ileriye olan kayıtlar gelir.
   WhenText: ekranda gösterilecek tarih / saat metni (gg.aa.yyyy ss:dd). TypeText @Language dilinde, yoksa
   İngilizce gelir. Tam yetkili profildeki kullanıcının adı, tam yetkili olmayana gösterilmez. */
CREATE OR ALTER PROCEDURE [workspace].[GetEventsList]
(
    @UserId      int,
    @Language    varchar(3),
    @View        int      = 0,
    @EventTypeID int      = 0,
    @DateFrom    date     = NULL,
    @DateTo      date     = NULL,
    @OrganizerID int      = 0,
    @OwnerType   smallint = 0,
    @OwnerID     int      = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @View = IIF(ISNULL(@View, 0) BETWEEN 1 AND 4, @View, 0);

    DECLARE @FormID       int = [system].[EntityFormID]('Events', @View);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    IF @DateFrom IS NULL AND @DateTo IS NULL
        SET @DateFrom = DATEADD(DAY, -30, CAST(GETDATE() AS date));

    -- Gün aralığı yarı açık saat aralığına çevrilir: [@From, @Until).
    DECLARE @From  datetime2(0) = CAST(@DateFrom AS datetime2(0));
    DECLARE @Until datetime2(0) = DATEADD(DAY, 1, CAST(@DateTo AS datetime2(0)));

    SELECT E.[EventID], E.[Category], E.[EventTypeID], E.[Title], E.[Location], E.[StartAt], E.[EndAt],
           CAST(IIF(E.[IsAllDay] = 1, 1, 0) AS bit) AS [IsAllDay],
           E.[ReminderMinutes], E.[OrganizerID], E.[DepartmentID], E.[GeographicID], E.[OwnerType],
           E.[OwnerID], E.[Status], E.[IconID],
           CAST(IIF(E.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           CAST(IIF(E.[RecurrenceRule] <> '', 1, 0) AS bit) AS [IsRecurring],
           [workspace].[EventView](E.[Category], E.[PrivateUserID]) AS [View],
           CASE WHEN E.[IsAllDay] = 1
                THEN W.[D1] + IIF(W.[D2] <> W.[D1], N' - ' + W.[D2], N'')
                ELSE W.[D1] + N' ' + W.[T1]
                     + IIF(E.[EndAt] > E.[StartAt],
                           N' - ' + IIF(W.[D2] <> W.[D1], W.[D2] + N' ', N'') + W.[T2], N'')
           END AS [WhenText],
           COALESCE(NULLIF(KN.TextUser, N''), NULLIF(KN.TextEN, N''), N'') AS [TypeText],
           ISNULL(UO.[FullName], N'') AS [OrganizerName]
    FROM   [workspace].[Events] AS E
           -- Gösterim parçaları: tüm gün süren kayıtta son gün, EndAt'tan bir gün öncesidir (yarı açık
           -- aralık).
           CROSS APPLY (SELECT CONVERT(nvarchar(10), E.[StartAt], 104) AS [D1],
                               CONVERT(nvarchar(5), E.[StartAt], 108)  AS [T1],
                               CONVERT(nvarchar(10), IIF(E.[IsAllDay] = 1 AND E.[EndAt] > E.[StartAt],
                                                         DATEADD(DAY, -1, E.[EndAt]), E.[EndAt]), 104) AS [D2],
                               CONVERT(nvarchar(5), E.[EndAt], 108)    AS [T2]) AS W
           LEFT JOIN [system].[Commons] AS K
                  ON  K.[CommonID] = E.[EventTypeID]
                  AND E.[EventTypeID] > 0
           LEFT JOIN [system].[Users] AS UO
                  ON  UO.[UsersID] = E.[OrganizerID]
                  AND E.[OrganizerID] > 0
                  AND (@IsSuper = 1 OR UO.[ProfileID] <> @SuperProfile)
           OUTER APPLY [system].[CaptionTexts](K.[CommonName], @Language) AS KN
    WHERE  E.[Active] = 1
    AND    E.[PrivateUserID] IN (0, @UserId)
    AND    (@View = 0
            OR (@View = 1
                AND ((E.[Category] = 1
                      AND (E.[PrivateUserID] = @UserId
                           OR E.[OrganizerID] = @UserId
                           OR EXISTS (SELECT 1
                                      FROM   [workspace].[Members] AS M
                                      WHERE  M.[ItemType] = 3
                                      AND    M.[ItemID] = E.[EventID]
                                      AND    M.[UsersID] = @UserId
                                      AND    M.[Active] = 1)))
                     OR (E.[Category] = 2 AND E.[PrivateUserID] = @UserId)
                     OR (E.[Category] = 3 AND E.[OrganizerID] = @UserId)))
            OR (@View = 2 AND E.[Category] = 1 AND E.[PrivateUserID] = 0)
            OR (@View = 3 AND E.[Category] = 2)
            OR (@View = 4 AND E.[Category] = 3))
    AND    (ISNULL(@EventTypeID, 0) <= 0 OR E.[EventTypeID] = @EventTypeID)
    AND    (ISNULL(@OrganizerID, 0) <= 0 OR E.[OrganizerID] = @OrganizerID)
    AND    (ISNULL(@OwnerType, 0) <= 0 OR E.[OwnerType] = @OwnerType)
    AND    (ISNULL(@OwnerID, 0) <= 0 OR E.[OwnerID] = @OwnerID)
    -- Aralıkla kesişme. Süresiz kayıt (EndAt = StartAt: hatırlatma) başlangıç anına göre süzülür.
    AND    (@Until IS NULL OR E.[StartAt] < @Until)
    AND    (@From IS NULL OR E.[EndAt] > @From OR E.[StartAt] >= @From)
    ORDER BY E.[StartAt], E.[EventID]
    OPTION (RECOMPILE);
END
GO

/* Tek ajanda kaydının tüm alanları (giriş formu). Kayıt yoksa, silinmişse ya da başkasının kişisel kaydıysa
   satır dönmez. Yetki kaydın ekranının formuna göre denetlenir. Tarih ve saat ayrı kolonlarda gelir; tüm gün
   süren kayıtta saatler boştur ve EndDate son gündür. */
CREATE OR ALTER PROCEDURE [workspace].[GetEventsItem]
(
    @UserId  int,
    @EventID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowView int = ISNULL((SELECT [workspace].[EventView](E.[Category], E.[PrivateUserID])
                                   FROM   [workspace].[Events] AS E
                                   WHERE  E.[EventID] = @EventID
                                   AND    E.[Active] = 1
                                   AND    E.[PrivateUserID] IN (0, @UserId)), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Events', @RowView);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT E.[EventID], E.[Category], E.[EventTypeID], E.[Title], E.[Notes], E.[Location], E.[StartAt], E.[EndAt],
           CAST(E.[StartAt] AS date) AS [StartDate],
           IIF(E.[IsAllDay] = 1, '', CONVERT(varchar(5), E.[StartAt], 108)) AS [StartTime],
           CAST(IIF(E.[IsAllDay] = 1 AND E.[EndAt] > E.[StartAt], DATEADD(DAY, -1, E.[EndAt]), E.[EndAt]) AS date)
               AS [EndDate],
           IIF(E.[IsAllDay] = 1 OR E.[EndAt] = E.[StartAt], '', CONVERT(varchar(5), E.[EndAt], 108)) AS [EndTime],
           CAST(IIF(E.[IsAllDay] = 1, 1, 0) AS bit) AS [IsAllDay],
           E.[RecurrenceRule], E.[ReminderMinutes], E.[OrganizerID], E.[DepartmentID], E.[GeographicID],
           E.[OwnerType], E.[OwnerID], E.[Status], E.[IconID],
           CAST(IIF(E.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           [workspace].[EventView](E.[Category], E.[PrivateUserID]) AS [View],
           E.[CreatedBy], E.[CreatedTerminal], E.[CreatedAt], E.[UpdatedBy], E.[UpdatedTerminal], E.[UpdatedAt]
    FROM   [workspace].[Events] AS E
    WHERE  E.[EventID] = @EventID
    AND    E.[Active] = 1
    AND    E.[PrivateUserID] IN (0, @UserId);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın ekranının formu (Create 10443, Update 10442, Delete 10441);
   ekran güncelleme ve silmede kayıttan gelir.
   - @View yeni kaydın ekranını belirler (1 My Calendar, 2 Team Calendar, 3 Reminders, 4 Duty Roster;
     verilmezse 2). @IsPrivate ("Private" kutusu) verilmişse takvim ekranları arasında (1 / 2) seçimi o
     yapar; hatırlatmada (3) kaydın kişisel mi ortak mı olduğunu belirler (verilmezse yeni hatırlatma
     kişiseldir). Nöbet (4) ortaktır.
   - Güncellemede kaydın ekranından farklı bir @View gönderilirse kayıt o ekrana taşınır; yetki hem eski hem
     yeni ekranın formundan istenir. Ortak bir kaydı yalnızca açan kullanıcı kişisele çevirebilir (422).
   - Title ve StartDate zorunludur (400). EndDate verilmezse StartDate'tir. Saatler 'HH:MM' biçimindedir (400);
     bitiş başlangıçtan önce olamaz (400).
   - Tüm gün: @IsAllDay = 1 ise ya da hiç saat verilmediyse kayıt tüm gün sürer (StartAt ilk günün, EndAt son
     günden sonraki günün 00:00'ı). Bitiş saati verilmezse ve günler aynıysa kayıt süresizdir
     (EndAt = StartAt).
   - Sorumlu ([OrganizerID]): yeni kayıtta verilmezse kaydı açan kullanıcıdır; kişisel kayıtta her zaman odur;
     güncellemede verilmezse değişmez.
   - ReminderMinutes: başlangıçtan kaç dakika önce hatırlatılacağı; -1 (ya da verilmezse) hatırlatma yok.
   - Başkasının kişisel kaydı yok sayılır (404). Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla
     yazılır. DELETE kaydı silinmiş işaretler (Active = 9). Yeni numara [workspace].[EventID]
     sequence'inden alınır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [workspace].[CrudEvents]
(
    @EventID         int,
    @View            int,
    @IsPrivate       tinyint,
    @EventTypeID     int,
    @Title           nvarchar(200),
    @Notes           nvarchar(2000),
    @Location        nvarchar(200),
    @StartDate       date,
    @StartTime       varchar(5),
    @EndDate         date,
    @EndTime         varchar(5),
    @IsAllDay        tinyint,
    @RecurrenceRule  varchar(200),
    @ReminderMinutes int,
    @OrganizerID     int,
    @DepartmentID    int,
    @GeographicID    int,
    @OwnerType       smallint,
    @OwnerID         int,
    @Status          tinyint,
    @IconID          int,
    @UserId          int,
    @UserTerminal    nvarchar(60),
    @Request         varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel   int;
    DECLARE @FormID       int;
    DECLARE @Found        bit = 0;
    DECLARE @RowView      int = 0;
    DECLARE @RowCategory  tinyint;
    DECLARE @RowPrivate   int = 0;
    DECLARE @RowCreator   int;
    DECLARE @RowOrganizer int;
    DECLARE @Category     tinyint;
    DECLARE @PrivateFor   int;
    DECLARE @T1           time(0);
    DECLARE @T2           time(0);
    DECLARE @StartAt      datetime2(0);
    DECLARE @EndAt        datetime2(0);
    -- Gönderilen ekran: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).
    DECLARE @ViewIn       int;

    -- "Private" kutusu takvim ekranları arasında seçim yapar; yeni kayıtta ekran verilmediyse de geçerlidir.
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

            IF @StartDate IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The start date is required.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT @View            = IIF(ISNULL(@View, 0) BETWEEN 1 AND 4, @View, 2),
                   @EventTypeID     = ISNULL(@EventTypeID, 0),
                   @Notes           = ISNULL(@Notes, N''),
                   @Location        = LTRIM(RTRIM(ISNULL(@Location, N''))),
                   @EndDate         = ISNULL(@EndDate, @StartDate),
                   @StartTime       = LTRIM(RTRIM(ISNULL(@StartTime, ''))),
                   @EndTime         = LTRIM(RTRIM(ISNULL(@EndTime, ''))),
                   @IsAllDay        = ISNULL(@IsAllDay, 0),
                   @RecurrenceRule  = LTRIM(RTRIM(ISNULL(@RecurrenceRule, ''))),
                   @ReminderMinutes = IIF(ISNULL(@ReminderMinutes, -1) < 0, -1, @ReminderMinutes),
                   @OrganizerID     = ISNULL(@OrganizerID, 0),
                   @DepartmentID    = ISNULL(@DepartmentID, 0),
                   @GeographicID    = ISNULL(@GeographicID, 0),
                   @OwnerType       = ISNULL(@OwnerType, 0),
                   @OwnerID         = ISNULL(@OwnerID, 0),
                   @Status          = ISNULL(@Status, 1),
                   @IconID          = ISNULL(@IconID, 0);

            -- Saatler: boş ya da 'HH:MM'. Hiç saat verilmediyse kayıt tüm gün sürer.
            SELECT @T1 = TRY_CONVERT(time(0), NULLIF(@StartTime, '')),
                   @T2 = TRY_CONVERT(time(0), NULLIF(@EndTime, ''));

            IF (@StartTime <> '' AND @T1 IS NULL) OR (@EndTime <> '' AND @T2 IS NULL)
                EXECUTE [system].[RaiseError] 400, 0, N'The time must be entered as HH:MM.';

            IF @T1 IS NULL AND @T2 IS NULL
                SET @IsAllDay = 1;

            IF @IsAllDay = 1
                SELECT @StartAt = CAST(@StartDate AS datetime2(0)),
                       @EndAt   = DATEADD(DAY, 1, CAST(@EndDate AS datetime2(0)));
            ELSE
                SELECT @StartAt = DATEADD(SECOND, DATEDIFF(SECOND, CAST('00:00' AS time(0)), ISNULL(@T1, '00:00')),
                                          CAST(@StartDate AS datetime2(0))),
                       @EndAt   = DATEADD(SECOND,
                                          DATEDIFF(SECOND, CAST('00:00' AS time(0)),
                                                   ISNULL(@T2, ISNULL(@T1, '00:00'))),
                                          CAST(@EndDate AS datetime2(0)));

            IF @EndDate < @StartDate OR @EndAt < @StartAt
                EXECUTE [system].[RaiseError] 400, 0, N'The end cannot be earlier than the start.';

            IF @OwnerType NOT BETWEEN 0 AND 5 OR @OwnerID < 0 OR (@OwnerType = 0 AND @OwnerID <> 0)
            OR (@OwnerType > 0 AND @OwnerID = 0)
                EXECUTE [system].[RaiseError] 400, 0, N'The card of the event is not valid.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found        = 1,
                   @RowCategory  = E.[Category],
                   @RowPrivate   = E.[PrivateUserID],
                   @RowCreator   = E.[CreatedBy],
                   @RowOrganizer = E.[OrganizerID]
            FROM   [workspace].[Events] AS E WITH (UPDLOCK, ROWLOCK)
            WHERE  E.[EventID] = @EventID
            AND    E.[Active] = 1
            AND    E.[PrivateUserID] IN (0, @UserId);

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @RowView = [workspace].[EventView](@RowCategory, @RowPrivate);

            -- Güncellemede başka bir ekran gönderilmediyse kayıt kendi ekranında kalır.
            IF @Request = 'DELETE' OR ISNULL(@ViewIn, 0) NOT BETWEEN 1 AND 4
                SET @View = @RowView;
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Tür ve görünürlük hedef ekrandan gelir. Hatırlatmada (3) "Private" kutusu belirler: verilmediyse
            -- yeni kayıt kişiseldir, var olan kayıt olduğu gibi kalır.
            SELECT @Category   = CASE @View WHEN 3 THEN 2 WHEN 4 THEN 3 ELSE 1 END,
                   @PrivateFor = CASE WHEN @View = 1 THEN @UserId
                                      WHEN @View = 3 AND @IsPrivate IS NOT NULL
                                          THEN IIF(@IsPrivate = 1, @UserId, 0)
                                      WHEN @View = 3 AND @Request = 'CREATE' THEN @UserId
                                      WHEN @View = 3 AND @RowView = 3 THEN @RowPrivate
                                      ELSE 0
                                 END;

            -- Ortak bir kaydı yalnızca açan kullanıcı kişisele çevirebilir (kayıt diğerlerinden gizlenir).
            IF @Request = 'UPDATE' AND @PrivateFor > 0 AND @RowPrivate = 0 AND ISNULL(@RowCreator, 0) <> @UserId
                EXECUTE [system].[RaiseError] 422, 0, N'Only the user who created the record can make it personal.';
        END;

        -- Yetki: var olan kayıtta bugünkü ekranının formu; yeni kayıtta ve taşınan kayıtta hedef ekranın
        -- formu.
        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SET @FormID = [system].[EntityFormID]('Events', @RowView);
            EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
        END;
        IF @Request = 'CREATE' OR (@Request = 'UPDATE' AND @View <> @RowView)
        BEGIN
            SET @FormID = [system].[EntityFormID]('Events', @View);
            EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
        END;

        -- Sorumlu: kişisel kayıtta sahibi; verilmediyse yeni kayıtta açan kullanıcı, güncellemede eskisi.
        IF @Request IN ('CREATE', 'UPDATE')
            SET @OrganizerID = CASE WHEN @PrivateFor > 0 THEN @PrivateFor
                                    WHEN @OrganizerID > 0 THEN @OrganizerID
                                    WHEN @Request = 'UPDATE' AND ISNULL(@RowOrganizer, 0) > 0 THEN @RowOrganizer
                                    ELSE @UserId
                               END;

        IF @Request = 'CREATE'
        BEGIN
            SET @EventID = NEXT VALUE FOR [workspace].[EventID];

            INSERT INTO [workspace].[Events]
                ([EventID], [Category], [EventTypeID], [Title], [Notes], [Location], [StartAt], [EndAt], [IsAllDay],
                 [RecurrenceRule], [ReminderMinutes], [OrganizerID], [DepartmentID], [GeographicID], [OwnerType],
                 [OwnerID], [PrivateUserID], [Status], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@EventID, @Category, @EventTypeID, @Title, @Notes, @Location, @StartAt, @EndAt, @IsAllDay,
                 @RecurrenceRule, @ReminderMinutes, @OrganizerID, @DepartmentID, @GeographicID, @OwnerType,
                 @OwnerID, @PrivateFor, @Status, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [workspace].[Events]
            SET    [Category]        = @Category,
                   [PrivateUserID]   = @PrivateFor,
                   [EventTypeID]     = @EventTypeID,
                   [Title]           = @Title,
                   [Notes]           = @Notes,
                   [Location]        = @Location,
                   [StartAt]         = @StartAt,
                   [EndAt]           = @EndAt,
                   [IsAllDay]        = @IsAllDay,
                   [RecurrenceRule]  = @RecurrenceRule,
                   [ReminderMinutes] = @ReminderMinutes,
                   [OrganizerID]     = @OrganizerID,
                   [DepartmentID]    = @DepartmentID,
                   [GeographicID]    = @GeographicID,
                   [OwnerType]       = @OwnerType,
                   [OwnerID]         = @OwnerID,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [EventID] = @EventID
            AND    [Active]  = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [workspace].[Events]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [EventID] = @EventID
            AND    [Active]  = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        COMMIT TRANSACTION;

        SELECT @EventID AS ItemID, 1 AS RequestResult;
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

/* Yetki satırları (ekran -> form). Script yalnızca eksik satırları ekler; var olan satırdaki numaraya
   dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Events', 0, 10230, 0, N'Calendar', NULL, N''),
            ('Events', 1, 10212, 1, N'My Calendar', NULL, N''),
            ('Events', 2, 10213, 2, N'Team Calendar', NULL, N''),
            ('Events', 3, 10214, 3, N'Reminders', NULL, N''),
            ('Events', 4, 10215, 4, N'Duty Roster', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[EntityForms] AS F
                   WHERE  F.[Entity] = V.[Entity]
                   AND    F.[Type] = V.[Type]);
GO
