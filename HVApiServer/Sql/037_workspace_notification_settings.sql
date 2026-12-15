/* ============================================================================
   HappyVerse - Workspace: bildirim ayarları (Notification Settings, form 10170)
   Tekrar çalıştırılabilir. Önce 000-036 script'leri çalışmış olmalıdır; 034 yeniden çalıştırılır
   (tercih süzgeci NotifyTaskChange ve DispatchNotifications içindedir).

   Saklama  : [workspace].[Settings] (kullanıcı başına bir satır, [Settings] JSON). Bildirim anahtarları:
                NotifyTaskAssigned     0/1  bana iş atandığında (varsayılan 1)
                NotifyTaskCompleted    0/1  açtığım iş tamamlandığında (varsayılan 1)
                NotifyReminders        0/1  ajanda hatırlatmaları (varsayılan 1)
                DefaultReminderMinutes int  yeni ajanda kaydında hatırlatma (varsayılan 5; -1 yok)
              JSON'daki diğer anahtarlara dokunulmaz (ileride başka ayarlar da bu satırda durur).
   Yordamlar: GetNotificationSettings (kullanıcının kendi ayarları; yetki istemez, ajanda formu varsayılanı
              buradan okur), CrudNotificationSettings (CREATE / UPDATE aynıdır: kendi satırını yazar;
              yetki 10170 Update). EntityForms ('NotificationSettings', 0 → 10170).
   Caption  : ekran metinleri [Group] 1003, [Lines] 1003, [Order] 1352-1355.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

CREATE OR ALTER PROCEDURE [workspace].[GetNotificationSettings]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT CAST(IIF(ISNULL(JSON_VALUE(S.[Settings], '$.NotifyTaskAssigned'), N'1') = N'0', 0, 1) AS bit)
               AS [NotifyTaskAssigned],
           CAST(IIF(ISNULL(JSON_VALUE(S.[Settings], '$.NotifyTaskCompleted'), N'1') = N'0', 0, 1) AS bit)
               AS [NotifyTaskCompleted],
           CAST(IIF(ISNULL(JSON_VALUE(S.[Settings], '$.NotifyReminders'), N'1') = N'0', 0, 1) AS bit)
               AS [NotifyReminders],
           ISNULL(TRY_CAST(JSON_VALUE(S.[Settings], '$.DefaultReminderMinutes') AS int), 5)
               AS [DefaultReminderMinutes]
    FROM   (SELECT @UserId AS [UsersID]) AS U
           LEFT JOIN [workspace].[Settings] AS S
                  ON S.[UsersID] = U.[UsersID];
END
GO

CREATE OR ALTER PROCEDURE [workspace].[CrudNotificationSettings]
(
    @UsersID                int,
    @NotifyTaskAssigned     tinyint,
    @NotifyTaskCompleted    tinyint,
    @NotifyReminders        tinyint,
    @DefaultReminderMinutes int,
    @UserId                 int,
    @UserTerminal           nvarchar(60),
    @Request                varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FormID int = [system].[EntityFormID]('NotificationSettings', 0);

    IF @Request NOT IN ('CREATE', 'UPDATE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE or UPDATE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10442;

    SET @NotifyTaskAssigned     = IIF(ISNULL(@NotifyTaskAssigned, 1) = 0, 0, 1);
    SET @NotifyTaskCompleted    = IIF(ISNULL(@NotifyTaskCompleted, 1) = 0, 0, 1);
    SET @NotifyReminders        = IIF(ISNULL(@NotifyReminders, 1) = 0, 0, 1);
    SET @DefaultReminderMinutes = ISNULL(@DefaultReminderMinutes, 5);

    IF @DefaultReminderMinutes NOT BETWEEN -1 AND 43200
        EXECUTE [system].[RaiseError] 400, 0, N'Default reminder must be between -1 and 43200 minutes.';

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE S
        SET    S.[Settings] = JSON_MODIFY(JSON_MODIFY(JSON_MODIFY(JSON_MODIFY(
                                  IIF(ISJSON(S.[Settings]) = 1, S.[Settings], N'{}'),
                                  '$.NotifyTaskAssigned', @NotifyTaskAssigned),
                                  '$.NotifyTaskCompleted', @NotifyTaskCompleted),
                                  '$.NotifyReminders', @NotifyReminders),
                                  '$.DefaultReminderMinutes', @DefaultReminderMinutes),
               S.[UpdatedTerminal] = LEFT(ISNULL(@UserTerminal, N''), 60),
               S.[UpdatedAt] = SYSUTCDATETIME()
        FROM   [workspace].[Settings] AS S WITH (UPDLOCK, HOLDLOCK)
        WHERE  S.[UsersID] = @UserId;

        IF @@ROWCOUNT = 0
            INSERT INTO [workspace].[Settings] ([UsersID], [Settings], [UpdatedTerminal], [UpdatedAt])
            VALUES (@UserId,
                    JSON_MODIFY(JSON_MODIFY(JSON_MODIFY(JSON_MODIFY(N'{}',
                        '$.NotifyTaskAssigned', @NotifyTaskAssigned),
                        '$.NotifyTaskCompleted', @NotifyTaskCompleted),
                        '$.NotifyReminders', @NotifyReminders),
                        '$.DefaultReminderMinutes', @DefaultReminderMinutes),
                    LEFT(ISNULL(@UserTerminal, N''), 60),
                    SYSUTCDATETIME());

        COMMIT;

        SELECT @UserId AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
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

/* Yetki satırı (ekran -> form). Script yalnızca eksik satırı ekler; var olan satırdaki numaraya dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('NotificationSettings', 0, 10170, 0, N'Notification Settings', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[EntityForms] AS F
                   WHERE  F.[Entity] = V.[Entity]
                   AND    F.[Type] = V.[Type]);
GO

/* Ekran metinleri (caption kayıtları). Aynı [Group] + [Lines] + [Order] değerinde kayıt varsa eklenmez. */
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
        ([CaptionType], [CaptionName], [Group], [Lines], [Order], [ReferenceID], [Category], [Level], [IconID])
    SELECT 1003,
           [system].[SetCaptionText]([system].[SetCaptionText](N'{"names":[]}', 'EN', V.[NameEN]), 'TR', V.[NameTR]),
           1003, 1003, V.[Order], 0, 1, 0, 0
    FROM  (VALUES
                (1352, N'Notify me when a task is assigned to me',
                       N'Bana bir iş atandığında bildir'),
                (1353, N'Notify me when a task I requested is completed',
                       N'Açtığım bir iş tamamlandığında bildir'),
                (1354, N'Notify me of calendar reminders',
                       N'Ajanda hatırlatmalarını bildir'),
                (1355, N'Default reminder for new calendar entries (minutes before start, -1 = none)',
                       N'Yeni ajanda kaydında hatırlatma (başlangıçtan kaç dakika önce, -1 = yok)')
          ) AS V ([Order], [NameEN], [NameTR])
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [system].[Captions] AS C
                       WHERE  C.[Group] = 1003
                       AND    C.[Lines] = 1003
                       AND    C.[Order] = V.[Order]);

    UPDATE [system].[Captions]
    SET    [CaptionCode] = CONCAT(N'CAP', [CaptionID])
    WHERE  [Group] = 1003
    AND    [Lines] = 1003
    AND    [Order] BETWEEN 1352 AND 1355
    AND    ISNULL([CaptionCode], N'') = N'';
END;
GO

-- Denetim: eklenen kayıtlar.
SELECT C.[CaptionID], C.[CaptionCode], C.[Order], T.TextEN, T.TextTR
FROM   [system].[Captions] AS C
       CROSS APPLY [system].[CaptionTexts](C.[CaptionName], 'TR') AS T
WHERE  C.[Group] = 1003
AND    C.[Lines] = 1003
AND    C.[Order] BETWEEN 1352 AND 1355
ORDER BY C.[Order];
GO
