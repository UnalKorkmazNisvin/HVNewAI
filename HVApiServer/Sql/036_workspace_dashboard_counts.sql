/* ============================================================================
   HappyVerse - Workspace: modül dashboard'u için kayıt sayıları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-035 script'leri çalışmış olmalıdır.

   Yordam    : [workspace].[GetEntityTypeCounts] (@Entity, @UserId). [system].[GetEntityTypeCounts] Workspace
               tablolarını buraya devreder (007); istemci entity "entitycounts" ile okur.
   Sonuç     : [Type] = ekran (alt tanım) numarası, RecordCount = o ekranda kullanıcının gördüğü aktif kayıt
               sayısı. Süzgeçler listelerdeki ekran kurallarıyla aynıdır (GetTasksList, GetEventsList,
               GetNotesList, GetListsList, GetContactsList); kişisel kayıtları yalnızca sahibi sayar.
                 Tasks         1 My Tasks, 2 Team Tasks, 3 Requests, 4 Checklists
                 Events        1 My Calendar, 2 Team Calendar, 3 Reminders, 4 Duty Roster
                 Notes         1 My Notes, 2 Handover Notes, 3 Message Templates
                 Lists         0
                 Contacts      0 bütün kişiler, 1 acil numaralar
                 Notifications 0 okunmamış bildirimler
               Yetki istenmez: sayı, kartı yetkisiz olan ekran için de döner (kart zaten açılmaz).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE [workspace].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Entity = 'Tasks'
        SELECT V.[View] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   (VALUES (1), (2), (3), (4)) AS V ([View])
               INNER JOIN [workspace].[Tasks] AS T
                       ON  T.[Active] = 1
                       AND T.[PrivateUserID] IN (0, @UserId)
                       AND (   (V.[View] = 1 AND T.[Category] = 1
                                AND (T.[PrivateUserID] = @UserId OR T.[AssigneeID] = @UserId))
                            OR (V.[View] = 2 AND T.[Category] = 1 AND T.[PrivateUserID] = 0)
                            OR (V.[View] = 3 AND T.[Category] = 2)
                            OR (V.[View] = 4 AND T.[Category] = 3))
        GROUP BY V.[View];
    ELSE IF @Entity = 'Events'
        SELECT V.[View] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   (VALUES (1), (2), (3), (4)) AS V ([View])
               INNER JOIN [workspace].[Events] AS E
                       ON  E.[Active] = 1
                       AND E.[PrivateUserID] IN (0, @UserId)
                       AND (   (V.[View] = 1
                                AND (   (E.[Category] = 1
                                         AND (   E.[PrivateUserID] = @UserId
                                              OR E.[OrganizerID] = @UserId
                                              OR EXISTS (SELECT 1
                                                         FROM   [workspace].[Members] AS M
                                                         WHERE  M.[ItemType] = 3
                                                         AND    M.[ItemID] = E.[EventID]
                                                         AND    M.[UsersID] = @UserId
                                                         AND    M.[Active] = 1)))
                                     OR (E.[Category] = 2 AND E.[PrivateUserID] = @UserId)
                                     OR (E.[Category] = 3 AND E.[OrganizerID] = @UserId)))
                            OR (V.[View] = 2 AND E.[Category] = 1 AND E.[PrivateUserID] = 0)
                            OR (V.[View] = 3 AND E.[Category] = 2)
                            OR (V.[View] = 4 AND E.[Category] = 3))
        GROUP BY V.[View];
    ELSE IF @Entity = 'Notes'
        SELECT CAST(N.[Category] AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [workspace].[Notes] AS N
        WHERE  N.[Active] = 1
        AND    N.[PrivateUserID] IN (0, @UserId)
        GROUP BY N.[Category];
    ELSE IF @Entity = 'Lists'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [workspace].[Lists] AS L
        WHERE  L.[Active] = 1
        AND    L.[PrivateUserID] IN (0, @UserId);
    ELSE IF @Entity = 'Contacts'
        SELECT V.[Emergency] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   (VALUES (0), (1)) AS V ([Emergency])
               INNER JOIN [workspace].[Contacts] AS C
                       ON  C.[Active] = 1
                       AND C.[PrivateUserID] IN (0, @UserId)
               LEFT JOIN [system].[Commons] AS K
                      ON  K.[CommonID] = C.[CategoryID]
                      AND C.[CategoryID] > 0
        WHERE  V.[Emergency] = 0
        OR     (K.[CommonType] = 1141 AND K.[IsSpecial] = 1 AND K.[Active] = 1)
        GROUP BY V.[Emergency];
    ELSE IF @Entity = 'Notifications'
        SELECT CAST(0 AS int) AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [workspace].[Notifications] AS N
        WHERE  N.[UsersID] = @UserId
        AND    N.[IsRead] = 0;
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO
