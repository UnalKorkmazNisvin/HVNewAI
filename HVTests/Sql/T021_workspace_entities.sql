/* ============================================================================
   HappyVerse - SQL kabul testi T021: Workspace yordamları ve tabloları (İ12)
   Salt okunur: hiçbir tabloya yazmaz; yalnızca katalogu ve tabloları okur, hata fırlatan yordamları
   ve (süper kullanıcıyla) okuma yordamlarını çağırır. Tekrar tekrar çalıştırılabilir. SSMS'te ya da sqlcmd ile:
     sqlcmd -S . -d HAPPYCORES -E -b -i T021_workspace_entities.sql
   Kapsam:
     - Şema: ana tablolar temporal ve rowversion (Version) kolonlu
     - Crud yordamları: geçersiz Request 400; yetkisiz kullanıcı 403
     - Get yordamları: yetkisiz kullanıcı 403
     - [workspace].[GetMessagesList] (süper kullanıcıyla): olmayan konuşma 404
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @Results TABLE
(
    [TestNo]   int IDENTITY(1, 1) NOT NULL,
    [Test]     nvarchar(200)      NOT NULL,
    [Expected] nvarchar(400)      NULL,
    [Actual]   nvarchar(400)      NULL,
    [Passed]   bit                NOT NULL
);

DECLARE @Number  int;
DECLARE @Message nvarchar(4000);
DECLARE @Count   int;
DECLARE @Super   int = (SELECT TOP (1) U.[UsersID]
                        FROM   [system].[Users] AS U
                        WHERE  U.[ProfileID] = [system].[SuperProfileID]()
                        AND    U.[Active] = 1
                        AND    U.[Status] = 1
                        ORDER BY U.[UsersID]);

/* ---------- Şema: temporal tablo ve satır sürümü (Ö5, K3) ---------- */
INSERT @Results ([Test], [Expected], [Actual], [Passed])
SELECT CONCAT(N'workspace.', E.[Name], N' is system-versioned with a rowversion column'), N'temporal 2, rowversion',
       CONCAT(N'temporal ', ISNULL(CONVERT(int, T.[temporal_type]), -1), N', ',
              IIF(EXISTS (SELECT 1 FROM sys.columns AS C WHERE C.[object_id] = T.[object_id] AND C.[system_type_id] = 189),
                  N'rowversion', N'no rowversion')),
       IIF(T.[temporal_type] = 2
           AND EXISTS (SELECT 1 FROM sys.columns AS C WHERE C.[object_id] = T.[object_id] AND C.[system_type_id] = 189), 1, 0)
FROM   (VALUES (N'Channels'), (N'Contacts'), (N'Events'), (N'Files'), (N'Lists'), (N'Members'), (N'Notes'), (N'Tasks')) AS E ([Name])
LEFT JOIN sys.tables AS T ON T.[object_id] = OBJECT_ID(QUOTENAME(N'workspace') + N'.' + QUOTENAME(E.[Name]));

/* ---------- Crud yordamları: geçersiz Request 400 ---------- */
BEGIN TRY
    EXECUTE [workspace].[CrudChannels] @ChannelID = 0, @View = NULL, @ChannelName = NULL, @Topic = NULL, @PeerUserID = NULL, @IsClosed = NULL, @Status = NULL, @IconID = NULL, @MembersJson = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudChannels invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudContacts] @ContactID = 0, @OwnerType = NULL, @OwnerID = NULL, @TitleID = NULL, @CategoryID = NULL, @GeographicID = NULL, @OwnerName = NULL, @ContactName = NULL, @Title = NULL, @Phone = NULL, @Phone2 = NULL, @Fax = NULL, @Email = NULL, @PostalAddress = NULL, @Notes = NULL, @Order = NULL, @IsPrivate = NULL, @IsDefault = NULL, @IsSpecial = NULL, @IconID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudContacts invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudEvents] @EventID = 0, @View = NULL, @IsPrivate = NULL, @EventTypeID = NULL, @Title = NULL, @Notes = NULL, @Location = NULL, @StartDate = NULL, @StartTime = NULL, @EndDate = NULL, @EndTime = NULL, @IsAllDay = NULL, @RecurrenceRule = NULL, @ReminderMinutes = NULL, @OrganizerID = NULL, @DepartmentID = NULL, @GeographicID = NULL, @OwnerType = NULL, @OwnerID = NULL, @Status = NULL, @IconID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudEvents invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudLists] @ListID = 0, @ListName = NULL, @Notes = NULL, @IsPrivate = NULL, @Status = NULL, @IconID = NULL, @MembersJson = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudLists invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudMessages] @MessageID = 0, @ChannelID = NULL, @Body = NULL, @ReplyToID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudMessages invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudNotes] @NoteID = 0, @View = NULL, @IsPrivate = NULL, @Title = NULL, @Body = NULL, @NoteDate = NULL, @DepartmentID = NULL, @IsPinned = NULL, @OwnerType = NULL, @OwnerID = NULL, @Status = NULL, @IconID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudNotes invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudNotifications] @NotificationID = 0, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudNotifications invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudNotificationSettings] @UsersID = 0, @NotifyTaskAssigned = NULL, @NotifyTaskCompleted = NULL, @NotifyReminders = NULL, @DefaultReminderMinutes = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudNotificationSettings invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudTasks] @TaskID = 0, @View = NULL, @IsPrivate = NULL, @ParentID = NULL, @TaskTypeID = NULL, @Title = NULL, @Notes = NULL, @PriorityID = NULL, @ProgressID = NULL, @Completion = NULL, @StartAt = NULL, @DueAt = NULL, @AssigneeID = NULL, @DepartmentID = NULL, @RecurrenceRule = NULL, @Order = NULL, @OwnerType = NULL, @OwnerID = NULL, @Status = NULL, @IconID = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'XX';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudTasks invalid Request -> 400', N'50400', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50400, 1, 0));

/* ---------- Crud yordamları: yetkisiz kullanıcı 403 (yetki denetimi Request denetiminin hemen ardından) ---------- */
BEGIN TRY
    EXECUTE [workspace].[CrudLists] @ListID = 0, @ListName = NULL, @Notes = NULL, @IsPrivate = NULL, @Status = NULL, @IconID = NULL, @MembersJson = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudLists DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudNotifications] @NotificationID = 0, @UserId = -1, @UserTerminal = N'TEST', @Request = 'DELETE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudNotifications DELETE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[CrudNotificationSettings] @UsersID = 0, @NotifyTaskAssigned = NULL, @NotifyTaskCompleted = NULL, @NotifyReminders = NULL, @DefaultReminderMinutes = NULL, @UserId = -1, @UserTerminal = N'TEST', @Request = 'UPDATE';
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'CrudNotificationSettings UPDATE unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

/* ---------- Okuma yordamları: yetkisiz kullanıcı 403 ---------- */
BEGIN TRY
    EXECUTE [workspace].[GetChannelsItem] @UserId = -1, @ChannelID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetChannelsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetChannelsList] @UserId = -1, @Language = 'EN', @View = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetChannelsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetChatUsersList] @UserId = -1, @View = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetChatUsersList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetContactsItem] @UserId = -1, @ContactID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetContactsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetContactsList] @UserId = -1, @Language = 'EN', @OwnerType = NULL, @OwnerID = NULL, @CategoryID = NULL, @SourceType = NULL, @Emergency = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetContactsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetEventsItem] @UserId = -1, @EventID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEventsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetEventsList] @UserId = -1, @Language = 'EN', @View = NULL, @EventTypeID = NULL, @DateFrom = NULL, @DateTo = NULL, @OrganizerID = NULL, @OwnerType = NULL, @OwnerID = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetEventsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetListsItem] @UserId = -1, @ListID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetListsItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetListsList] @UserId = -1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetListsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetMessagesList] @UserId = -1, @ChannelID = NULL, @AfterID = NULL, @BeforeID = NULL, @Take = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetMessagesList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetNotesItem] @UserId = -1, @NoteID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetNotesItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetNotesList] @UserId = -1, @Language = 'EN', @View = NULL, @DepartmentID = NULL, @DateFrom = NULL, @DateTo = NULL, @OwnerType = NULL, @OwnerID = NULL, @Search = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetNotesList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetNotificationsList] @UserId = -1, @UnreadOnly = NULL, @BeforeID = NULL, @Take = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetNotificationsList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetTasksItem] @UserId = -1, @TaskID = 1;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetTasksItem unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

BEGIN TRY
    EXECUTE [workspace].[GetTasksList] @UserId = -1, @Language = 'EN', @View = NULL, @TaskTypeID = NULL, @ProgressID = NULL, @AssigneeID = NULL, @OwnerType = NULL, @OwnerID = NULL, @ParentID = NULL, @OpenOnly = NULL;
    SELECT @Number = 0, @Message = N'(no error)';
END TRY
BEGIN CATCH
    SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
END CATCH;
INSERT @Results ([Test], [Expected], [Actual], [Passed])
VALUES (N'GetTasksList unknown user -> 403', N'50403', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50403, 1, 0));

/* ---------- Mesajlar: olmayan konuşma (süper kullanıcıyla, salt okuma) ---------- */
IF @Super IS NULL
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'Super user for message tests', N'an active user in the super profile', N'(none)', 0);
ELSE
BEGIN
    BEGIN TRY
        EXECUTE [workspace].[GetMessagesList] @UserId = @Super, @ChannelID = -1, @AfterID = NULL, @BeforeID = NULL, @Take = NULL;
        SELECT @Number = 0, @Message = N'(no error)';
    END TRY
    BEGIN CATCH
        SELECT @Number = ERROR_NUMBER(), @Message = ERROR_MESSAGE();
    END CATCH;
    INSERT @Results ([Test], [Expected], [Actual], [Passed])
    VALUES (N'GetMessagesList unknown channel -> 404', N'50404', LEFT(CONCAT(@Number, N' ', @Message), 400), IIF(@Number = 50404, 1, 0));
END;

/* ---------- Sonuç ---------- */
SELECT R.[TestNo], R.[Test], R.[Expected], R.[Actual], R.[Passed]
FROM   @Results AS R
ORDER BY R.[Passed], R.[TestNo];

DECLARE @Failed int = (SELECT COUNT(*) FROM @Results WHERE [Passed] = 0);
DECLARE @Total  int = (SELECT COUNT(*) FROM @Results);
IF @Failed > 0
BEGIN
    SET @Message = CONCAT(N'T021: ', @Failed, N' of ', @Total, N' tests failed.');
    THROW 50000, @Message, 1;
END
ELSE
    PRINT CONCAT(N'T021: all ', @Total, N' tests passed.');
GO
