/* ============================================================================
   HappyVerse - [workspace].[Channels] / [Messages]: mesajlaşma yordamları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-031 script'leri çalışmış olmalıdır.

   Yordamlar : ChatUsers (fonksiyon), GetChannelsList, GetChannelsItem, CrudChannels, GetMessagesList,
               CrudMessages, GetChannelAudience, GetUnreadSummary.
   Ekran     : konuşmanın ekranı (yetki türü) [Channels].[Category] alanıdır:
                 1 Chat           form 10221   iki kullanıcı arasında birebir yazışma
                 2 Channels       form 10222   çok üyeli kanal
                 3 Announcements  form 11242   duyuru: yalnızca yöneticiler yazar, yetkisi olan herkes okur
               Genel satır: 10228 (Messaging). Konuşmanın türü sonradan değişmez.
   Üyeler    : [workspace].[Members] (ItemType = 2, ItemID = ChannelID, UsersID). Role: 1 üye, 2 yönetici.
               LastReadID: kullanıcının o konuşmada okuduğu son mesaj; okunmamış sayısı buradan hesaplanır.
   Kimlerle  : yalnızca sistem kullanıcıları (aktif, Status = 1, kullanıcı grubu 1031) üye olabilir
               ([workspace].[ChatUsers]). Tam yetkili profildeki kullanıcı, tam yetkili olmayana gösterilmez
               ve onun tarafından üye yapılamaz.
   Anlık     : yordamlar yalnızca veriyi yazar ve okur. Yeni mesajın üyelere bildirilmesi servisin işidir
               (WebSocket); servis alıcıları [workspace].[GetChannelAudience] ile öğrenir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* @UserId kullanıcısının yazışabileceği / üye yapabileceği kullanıcılar: aktif sistem kullanıcıları. Tam
   yetkili profildekiler yalnızca tam yetkili kullanıcıya döner. */
CREATE OR ALTER FUNCTION [workspace].[ChatUsers]
(
    @UserId int
)
RETURNS TABLE
AS
RETURN
(
    SELECT U.[UsersID], U.[FullName], U.[IconID]
    FROM   [system].[Users] AS U
    WHERE  U.[Active] = 1
    AND    U.[Status] = 1
    AND    [system].[UserGroupOf](U.[ProfileID]) = 1031
    AND    ([system].[IsSuperUser](@UserId) = 1 OR U.[ProfileID] <> [system].[SuperProfileID]())
);
GO

/* Konuşma listesi: kullanıcının üyesi olduğu konuşmalar; duyurularda (3) yetkisi olan herkes hepsini
   görür.
   @View: listenin açıldığı ekran (1 Chat, 2 Channels, 3 Announcements; 0 = hepsi, yetki genel satırdan).
   Birebir yazışmada ChannelName ve IconID karşı tarafın adı ve ikonudur; PeerUserID karşı taraftır.
   LastText: son mesajın ilk 100 karakteri. UnreadCount: kullanıcının okumadığı, başkasının yazdığı mesajlar.
   MyRole: 0 üye değil (duyuru okuyucusu), 1 üye, 2 yönetici. Sıra: son yazışılan en üstte. */
CREATE OR ALTER PROCEDURE [workspace].[GetChannelsList]
(
    @UserId   int,
    @Language varchar(3) = NULL,
    @View     int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @View = IIF(ISNULL(@View, 0) BETWEEN 1 AND 3, @View, 0);

    DECLARE @FormID int = [system].[EntityFormID]('Channels', @View);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[ChannelID], C.[Category], C.[Category] AS [View],
           IIF(C.[Category] = 1, ISNULL(P.[FullName], N''), C.[ChannelName]) AS [ChannelName],
           C.[Topic],
           CAST(IIF(C.[IsClosed] = 1, 1, 0) AS bit) AS [IsClosed],
           C.[LastMessageID], ISNULL(C.[LastMessageAt], C.[CreatedAt]) AS [LastMessageAt], C.[Status],
           IIF(C.[Category] = 1, ISNULL(P.[IconID], 0), C.[IconID]) AS [IconID],
           ISNULL(P.[UsersID], 0) AS [PeerUserID],
           ISNULL(LEFT(REPLACE(REPLACE(LEFT(LM.[Body], 200), NCHAR(13), N' '), NCHAR(10), N' '), 100), N'')
               AS [LastText],
           ISNULL(UR.[UnreadCount], 0) AS [UnreadCount],
           ISNULL(ME.[Role], 0) AS [MyRole]
    FROM   [workspace].[Channels] AS C
           LEFT JOIN [workspace].[Members] AS ME
                  ON  ME.[ItemType] = 2
                  AND ME.[ItemID] = C.[ChannelID]
                  AND ME.[UsersID] = @UserId
                  AND ME.[Active] = 1
           -- Birebir yazışmada karşı taraf (görünmemesi gereken kullanıcıysa adı boş kalır).
           OUTER APPLY (SELECT TOP (1) CU.[UsersID], CU.[FullName], CU.[IconID]
                        FROM   [workspace].[Members] AS PM
                               INNER JOIN [workspace].[ChatUsers](@UserId) AS CU
                                       ON CU.[UsersID] = PM.[UsersID]
                        WHERE  C.[Category] = 1
                        AND    PM.[ItemType] = 2
                        AND    PM.[ItemID] = C.[ChannelID]
                        AND    PM.[UsersID] <> @UserId
                        AND    PM.[Active] = 1
                        ORDER BY PM.[MemberID]) AS P
           LEFT JOIN [workspace].[Messages] AS LM
                  ON  LM.[MessageID] = C.[LastMessageID]
                  AND LM.[Active] = 1
           OUTER APPLY (SELECT COUNT(*) AS [UnreadCount]
                        FROM   [workspace].[Messages] AS M
                        WHERE  M.[ChannelID] = C.[ChannelID]
                        AND    M.[Active] = 1
                        AND    M.[MessageID] > ISNULL(ME.[LastReadID], 0)
                        AND    M.[SenderID] <> @UserId) AS UR
    WHERE  C.[Active] = 1
    AND    (@View = 0 OR C.[Category] = @View)
    AND    (ME.[MemberID] IS NOT NULL OR C.[Category] = 3)
    ORDER BY ISNULL(C.[LastMessageAt], C.[CreatedAt]) DESC, C.[ChannelID] DESC
    OPTION (RECOMPILE);
END
GO

/* Tek konuşmanın alanları ve üyeleri (kanal / duyuru giriş formu). Kullanıcı üye değilse (duyuru hariç) ya
   da konuşma yoksa satır dönmez. MembersJson: [{"UsersID": 1, "Name": "...", "Role": 1}], ada göre; kullanıcıya
   gösterilmemesi gereken üyeler listede yer almaz. */
CREATE OR ALTER PROCEDURE [workspace].[GetChannelsItem]
(
    @UserId    int,
    @ChannelID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowView int = ISNULL((SELECT C.[Category]
                                   FROM   [workspace].[Channels] AS C
                                   WHERE  C.[ChannelID] = @ChannelID
                                   AND    C.[Active] = 1), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Channels', @RowView);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[ChannelID], C.[Category], C.[Category] AS [View], C.[ChannelName], C.[Topic],
           CAST(IIF(C.[IsClosed] = 1, 1, 0) AS bit) AS [IsClosed],
           C.[Status], C.[IconID], ISNULL(ME.[Role], 0) AS [MyRole],
           ISNULL((SELECT M.[UsersID] AS [UsersID], CU.[FullName] AS [Name], M.[Role] AS [Role]
                   FROM   [workspace].[Members] AS M
                          INNER JOIN [workspace].[ChatUsers](@UserId) AS CU
                                  ON CU.[UsersID] = M.[UsersID]
                   WHERE  M.[ItemType] = 2
                   AND    M.[ItemID] = C.[ChannelID]
                   AND    M.[Active] = 1
                   ORDER BY CU.[FullName], M.[UsersID]
                   FOR JSON PATH), N'[]') AS [MembersJson],
           C.[CreatedBy], C.[CreatedAt]
    FROM   [workspace].[Channels] AS C
           LEFT JOIN [workspace].[Members] AS ME
                  ON  ME.[ItemType] = 2
                  AND ME.[ItemID] = C.[ChannelID]
                  AND ME.[UsersID] = @UserId
                  AND ME.[Active] = 1
    WHERE  C.[ChannelID] = @ChannelID
    AND    C.[Active] = 1
    AND    (ME.[MemberID] IS NOT NULL OR C.[Category] = 3);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: konuşmanın ekranının formu (Create 10443, Update 10442,
   Delete 10441).
   - Birebir yazışma (@View = 1): yalnızca CREATE. @PeerUserID zorunludur ve yazışılabilir bir kullanıcı
     olmalıdır (422); kendisiyle yazışma açılamaz (400). İki kullanıcı arasında açık bir yazışma varsa yenisi
     açılmaz, var olanın numarası döner. Birebir yazışma değiştirilemez ve silinemez (422).
   - Kanal / duyuru (@View = 2 / 3): ChannelName zorunludur (400). Kanalı açan yöneticidir (Role = 2).
     UPDATE ve DELETE yalnızca yöneticiye (ya da tam yetkili kullanıcıya) açıktır (403). Tür değişmez.
   - @MembersJson: üye olacak kullanıcıların numaraları, JSON dizisi ([10001, 10002]). NULL ise üyelere
     dokunulmaz. Geçerli JSON dizisi değilse 400. Yazışılabilir olmayan numaralar alınmaz. Dizide olmayan
     üyeler çıkarılır (Active = 9), eksikler eklenir (Role = 1); yöneticiler ve işlemi yapan kullanıcı
     listeden çıkarılamaz.
   - DELETE konuşmayı ve üyeliklerini silinmiş işaretler (Active = 9); mesajlar tabloda kalır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [workspace].[CrudChannels]
(
    @ChannelID    int,
    @View         int,
    @ChannelName  nvarchar(160),
    @Topic        nvarchar(400),
    @PeerUserID   int,
    @IsClosed     tinyint,
    @Status       tinyint,
    @IconID       int,
    @MembersJson  nvarchar(max),
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @Found      bit = 0;
    DECLARE @RowView    int = 0;
    DECLARE @MyRole     int = 0;
    DECLARE @Existing   int = 0;
    DECLARE @LockName   nvarchar(100);
    DECLARE @LockResult int;
    -- Kanalın yeni üyeleri (yalnızca yazışılabilir kullanıcılar).
    DECLARE @New TABLE ([UsersID] int NOT NULL PRIMARY KEY);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @View        = IIF(ISNULL(@View, 0) BETWEEN 1 AND 3, @View, 2),
                   @ChannelName = LTRIM(RTRIM(ISNULL(@ChannelName, N''))),
                   @Topic       = LTRIM(RTRIM(ISNULL(@Topic, N''))),
                   @PeerUserID  = ISNULL(@PeerUserID, 0),
                   @IsClosed    = IIF(ISNULL(@IsClosed, 0) = 1, 1, 0),
                   @Status      = ISNULL(@Status, 1),
                   @IconID      = ISNULL(@IconID, 0),
                   @MembersJson = NULLIF(LTRIM(RTRIM(@MembersJson)), N'');

            IF @MembersJson IS NOT NULL AND (ISJSON(@MembersJson) = 0 OR LEFT(@MembersJson, 1) <> N'[')
                EXECUTE [system].[RaiseError] 400, 0, N'The members of the channel are not valid.';

            IF @MembersJson IS NOT NULL
                INSERT INTO @New ([UsersID])
                SELECT CU.[UsersID]
                FROM  (SELECT DISTINCT TRY_CONVERT(int, J.[value]) AS [UsersID]
                       FROM   OPENJSON(@MembersJson) AS J
                       WHERE  J.[type] IN (1, 2)) AS V
                       INNER JOIN [workspace].[ChatUsers](@UserId) AS CU
                               ON CU.[UsersID] = V.[UsersID];
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found   = 1,
                   @RowView = C.[Category]
            FROM   [workspace].[Channels] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[ChannelID] = @ChannelID
            AND    C.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            SET @View = @RowView;

            IF @RowView = 1
                EXECUTE [system].[RaiseError] 422, 0, N'A direct conversation cannot be changed or deleted.';

            SET @MyRole = ISNULL((SELECT MAX(M.[Role])
                                  FROM   [workspace].[Members] AS M
                                  WHERE  M.[ItemType] = 2
                                  AND    M.[ItemID] = @ChannelID
                                  AND    M.[UsersID] = @UserId
                                  AND    M.[Active] = 1), 0);
        END;

        SET @FormID = [system].[EntityFormID]('Channels', @View);
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        IF @Request IN ('UPDATE', 'DELETE') AND @MyRole < 2 AND [system].[IsSuperUser](@UserId) = 0
            EXECUTE [system].[RaiseError] 403, 0, N'Only an administrator of the channel can change it.';

        IF @Request = 'CREATE' AND @View = 1
        BEGIN
            IF @PeerUserID = @UserId OR @PeerUserID <= 0
                EXECUTE [system].[RaiseError] 400, 0, N'Select the user to chat with.';

            IF NOT EXISTS (SELECT 1 FROM [workspace].[ChatUsers](@UserId) AS CU WHERE CU.[UsersID] = @PeerUserID)
                EXECUTE [system].[RaiseError] 422, 0, N'This user is not available for chat.';

            -- Aynı iki kullanıcı için aynı anda iki yazışma açılmasın: çift, transaction boyunca kilitlenir.
            SET @LockName = CONCAT(N'hv.workspace.chat.', IIF(@UserId < @PeerUserID, @UserId, @PeerUserID), N'.',
                                   IIF(@UserId < @PeerUserID, @PeerUserID, @UserId));
            EXECUTE @LockResult = sp_getapplock @Resource = @LockName, @LockMode = 'Exclusive',
                                                @LockOwner = 'Transaction', @LockTimeout = 5000;
            IF @LockResult < 0
                EXECUTE [system].[RaiseError] 409, 0, N'The conversation is being created. Please try again.';

            SET @Existing = ISNULL((SELECT TOP (1) C.[ChannelID]
                                    FROM   [workspace].[Channels] AS C
                                           INNER JOIN [workspace].[Members] AS A
                                                   ON  A.[ItemType] = 2
                                                   AND A.[ItemID] = C.[ChannelID]
                                                   AND A.[UsersID] = @UserId
                                                   AND A.[Active] = 1
                                           INNER JOIN [workspace].[Members] AS B
                                                   ON  B.[ItemType] = 2
                                                   AND B.[ItemID] = C.[ChannelID]
                                                   AND B.[UsersID] = @PeerUserID
                                                   AND B.[Active] = 1
                                    WHERE  C.[Category] = 1
                                    AND    C.[Active] = 1
                                    ORDER BY C.[ChannelID]), 0);

            IF @Existing > 0
                SET @ChannelID = @Existing;
            ELSE
            BEGIN
                SET @ChannelID = NEXT VALUE FOR [workspace].[ChannelID];

                INSERT INTO [workspace].[Channels]
                    ([ChannelID], [Category], [ChannelName], [Topic], [Status], [IconID], [Active], [CreatedBy],
                     [CreatedTerminal])
                VALUES
                    (@ChannelID, 1, N'', N'', 1, 0, 1, @UserId, @UserTerminal);

                INSERT INTO [workspace].[Members]
                    ([ItemType], [ItemID], [UsersID], [Role], [Active], [CreatedBy], [CreatedTerminal])
                VALUES
                    (2, @ChannelID, @UserId, 1, 1, @UserId, @UserTerminal),
                    (2, @ChannelID, @PeerUserID, 1, 1, @UserId, @UserTerminal);
            END;
        END
        ELSE IF @Request = 'CREATE'
        BEGIN
            IF @ChannelName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The name of the channel is required.';

            SET @ChannelID = NEXT VALUE FOR [workspace].[ChannelID];

            INSERT INTO [workspace].[Channels]
                ([ChannelID], [Category], [ChannelName], [Topic], [IsClosed], [Status], [IconID], [Active],
                 [CreatedBy], [CreatedTerminal])
            VALUES
                (@ChannelID, @View, @ChannelName, @Topic, @IsClosed, @Status, @IconID, 1, @UserId, @UserTerminal);

            -- Kanalı açan yöneticidir.
            INSERT INTO [workspace].[Members]
                ([ItemType], [ItemID], [UsersID], [Role], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (2, @ChannelID, @UserId, 2, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            IF @ChannelName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The name of the channel is required.';

            UPDATE [workspace].[Channels]
            SET    [ChannelName]     = @ChannelName,
                   [Topic]           = @Topic,
                   [IsClosed]        = @IsClosed,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ChannelID] = @ChannelID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [workspace].[Channels]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ChannelID] = @ChannelID
            AND    [Active] = 1;
        END;

        -- Üyeler (kanal / duyuru): silmede hepsi; yazmada dizide olmayanlar çıkarılır. Yöneticiler ve işlemi
        -- yapan kullanıcı çıkarılmaz.
        IF @View <> 1 AND (@Request = 'DELETE' OR (@Request = 'UPDATE' AND @MembersJson IS NOT NULL))
            UPDATE M
            SET    M.[Active]          = 9,
                   M.[UpdatedBy]       = @UserId,
                   M.[UpdatedTerminal] = @UserTerminal,
                   M.[UpdatedAt]       = SYSUTCDATETIME()
            FROM   [workspace].[Members] AS M
            WHERE  M.[ItemType] = 2
            AND    M.[ItemID] = @ChannelID
            AND    M.[Active] = 1
            AND    (@Request = 'DELETE'
                    OR (M.[Role] < 2
                        AND M.[UsersID] <> @UserId
                        AND NOT EXISTS (SELECT 1 FROM @New AS N WHERE N.[UsersID] = M.[UsersID])));

        IF @View <> 1 AND @Request IN ('CREATE', 'UPDATE') AND @MembersJson IS NOT NULL
            INSERT INTO [workspace].[Members]
                ([ItemType], [ItemID], [UsersID], [Role], [Active], [CreatedBy], [CreatedTerminal])
            SELECT 2, @ChannelID, N.[UsersID], 1, 1, @UserId, @UserTerminal
            FROM   @New AS N
            WHERE  NOT EXISTS (SELECT 1
                               FROM   [workspace].[Members] AS M
                               WHERE  M.[ItemType] = 2
                               AND    M.[ItemID] = @ChannelID
                               AND    M.[UsersID] = N.[UsersID]
                               AND    M.[Active] = 1);

        COMMIT TRANSACTION;

        SELECT @ChannelID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long.';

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

/* Bir konuşmanın mesajları, eskiden yeniye. Kullanıcı konuşmanın üyesi değilse (duyuru hariç) 404.
   @AfterID  > 0 : bu numaradan sonraki mesajlar (yeni gelenleri çekmek için).
   @BeforeID > 0 : bu numaradan önceki son @Take mesaj (yukarı kaydırınca eski mesajlar).
   İkisi de 0    : son @Take mesaj. @Take 1-200 arasıdır (varsayılan 50).
   Okundu: @BeforeID = 0 iken yordam, dönen en yeni mesajı kullanıcının okuduğu son mesaj olarak yazar
   ([Members].[LastReadID]); duyuruyu ilk kez okuyan kullanıcı için üyelik satırı açılır (Role = 1).
   Tam yetkili profildeki gönderenin adı, tam yetkili olmayana gösterilmez. */
CREATE OR ALTER PROCEDURE [workspace].[GetMessagesList]
(
    @UserId    int,
    @ChannelID int,
    @AfterID   bigint = 0,
    @BeforeID  bigint = 0,
    @Take      int    = 50
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Category tinyint;
    DECLARE @MemberID int;
    DECLARE @FormID   int;
    DECLARE @MaxID    bigint;
    DECLARE @Rows TABLE ([MessageID] bigint NOT NULL PRIMARY KEY);

    SELECT @AfterID  = ISNULL(@AfterID, 0),
           @BeforeID = ISNULL(@BeforeID, 0),
           @Take     = IIF(ISNULL(@Take, 0) BETWEEN 1 AND 200, @Take, 50);

    SELECT @Category = C.[Category]
    FROM   [workspace].[Channels] AS C
    WHERE  C.[ChannelID] = @ChannelID
    AND    C.[Active] = 1;

    SET @FormID = [system].[EntityFormID]('Channels', ISNULL(@Category, 0));
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT @MemberID = M.[MemberID]
    FROM   [workspace].[Members] AS M
    WHERE  M.[ItemType] = 2
    AND    M.[ItemID] = @ChannelID
    AND    M.[UsersID] = @UserId
    AND    M.[Active] = 1;

    IF @Category IS NULL OR (@MemberID IS NULL AND @Category <> 3)
        EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

    IF @AfterID > 0
        INSERT INTO @Rows ([MessageID])
        SELECT TOP (@Take) M.[MessageID]
        FROM   [workspace].[Messages] AS M
        WHERE  M.[ChannelID] = @ChannelID
        AND    M.[Active] = 1
        AND    M.[MessageID] > @AfterID
        ORDER BY M.[MessageID];
    ELSE
        INSERT INTO @Rows ([MessageID])
        SELECT TOP (@Take) M.[MessageID]
        FROM   [workspace].[Messages] AS M
        WHERE  M.[ChannelID] = @ChannelID
        AND    M.[Active] = 1
        AND    (@BeforeID = 0 OR M.[MessageID] < @BeforeID)
        ORDER BY M.[MessageID] DESC;

    -- Okundu bilgisi (eski mesajlara bakarken değişmez).
    SET @MaxID = (SELECT MAX(R.[MessageID]) FROM @Rows AS R);

    IF @BeforeID = 0 AND @MaxID IS NOT NULL
    BEGIN
        IF @MemberID IS NULL
            INSERT INTO [workspace].[Members]
                ([ItemType], [ItemID], [UsersID], [Role], [LastReadID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (2, @ChannelID, @UserId, 1, @MaxID, 1, @UserId, 'HVSERVER');
        ELSE
            UPDATE [workspace].[Members]
            SET    [LastReadID] = @MaxID
            WHERE  [MemberID] = @MemberID
            AND    [LastReadID] < @MaxID;
    END;

    SELECT M.[MessageID], M.[ChannelID], M.[SenderID], M.[Body], M.[ReplyToID], M.[CreatedAt],
           CAST(IIF(M.[SenderID] = @UserId, 1, 0) AS bit) AS [IsMine],
           ISNULL(CU.[FullName], N'') AS [SenderName], ISNULL(CU.[IconID], 0) AS [SenderIconID]
    FROM   @Rows AS R
           INNER JOIN [workspace].[Messages] AS M
                   ON M.[MessageID] = R.[MessageID]
           LEFT JOIN [workspace].[ChatUsers](@UserId) AS CU
                  ON CU.[UsersID] = M.[SenderID]
    ORDER BY M.[MessageID];
END
GO

/* Mesaj gönderme. @Request: yalnızca CREATE (mesaj düzenleme ve silme bu sürümde yok: 422).
   - Kullanıcı konuşmanın üyesi olmalıdır (404); duyuruya yalnızca yöneticiler yazar (403); kapalı konuşmaya
     yazılamaz (422). Yetki: konuşmanın ekranının formunda Read (10444) yeterlidir; yazma hakkını üyelik verir.
   - Body zorunludur (400) ve en çok 4000 karakterdir (400).
   - Konuşmanın son mesajı ([LastMessageID], [LastMessageAt]) ve gönderenin okundu bilgisi güncellenir.
   Sonuç: ItemID (mesajın numarası), RequestResult = 1. Üyelere bildirimi servis yapar. */
CREATE OR ALTER PROCEDURE [workspace].[CrudMessages]
(
    @MessageID    bigint,
    @ChannelID    int,
    @Body         nvarchar(max),
    @ReplyToID    bigint,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Category tinyint;
    DECLARE @IsClosed tinyint;
    DECLARE @MemberID int;
    DECLARE @MyRole   int;
    DECLARE @FormID   int;

    IF @Request IS NULL OR @Request NOT IN ('CREATE', 'UPDATE', 'DELETE')
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    IF @Request <> 'CREATE'
        EXECUTE [system].[RaiseError] 422, 0, N'Messages cannot be changed or deleted.';

    BEGIN TRY
        SELECT @Body      = LTRIM(RTRIM(ISNULL(@Body, N''))),
               @ReplyToID = ISNULL(@ReplyToID, 0);

        IF @Body = N''
            EXECUTE [system].[RaiseError] 400, 0, N'The message is empty.';

        IF LEN(@Body) > 4000
            EXECUTE [system].[RaiseError] 400, 0, N'The message is too long.';

        BEGIN TRANSACTION;

        SELECT @Category = C.[Category],
               @IsClosed = C.[IsClosed]
        FROM   [workspace].[Channels] AS C WITH (UPDLOCK, ROWLOCK)
        WHERE  C.[ChannelID] = @ChannelID
        AND    C.[Active] = 1;

        SET @FormID = [system].[EntityFormID]('Channels', ISNULL(@Category, 0));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

        SELECT @MemberID = M.[MemberID],
               @MyRole   = M.[Role]
        FROM   [workspace].[Members] AS M
        WHERE  M.[ItemType] = 2
        AND    M.[ItemID] = @ChannelID
        AND    M.[UsersID] = @UserId
        AND    M.[Active] = 1;

        IF @Category IS NULL OR (@MemberID IS NULL AND @Category <> 3)
            EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

        IF @Category = 3 AND ISNULL(@MyRole, 0) < 2
            EXECUTE [system].[RaiseError] 403, 0, N'Only an administrator can post an announcement.';

        IF @IsClosed = 1
            EXECUTE [system].[RaiseError] 422, 0, N'This conversation is closed.';

        SET @MessageID = NEXT VALUE FOR [workspace].[MessageID];

        INSERT INTO [workspace].[Messages]
            ([MessageID], [ChannelID], [SenderID], [Body], [ReplyToID], [Active])
        VALUES
            (@MessageID, @ChannelID, @UserId, @Body, @ReplyToID, 1);

        UPDATE [workspace].[Channels]
        SET    [LastMessageID] = @MessageID,
               [LastMessageAt] = SYSUTCDATETIME()
        WHERE  [ChannelID] = @ChannelID;

        UPDATE [workspace].[Members]
        SET    [LastReadID] = @MessageID
        WHERE  [MemberID] = @MemberID;

        COMMIT TRANSACTION;

        SELECT @MessageID AS ItemID, 1 AS RequestResult;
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

/* Servis içindir (istemci ucu yoktur): bir konuşmadaki yeni mesajın bildirileceği kullanıcılar. Birebir
   yazışma ve kanalda aktif üyeler; duyuruda bütün sistem kullanıcıları (duyuruyu herkes okur). */
CREATE OR ALTER PROCEDURE [workspace].[GetChannelAudience]
(
    @ChannelID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Category tinyint = (SELECT C.[Category]
                                 FROM   [workspace].[Channels] AS C
                                 WHERE  C.[ChannelID] = @ChannelID
                                 AND    C.[Active] = 1);

    SELECT M.[UsersID]
    FROM   [workspace].[Members] AS M
    WHERE  @Category IN (1, 2)
    AND    M.[ItemType] = 2
    AND    M.[ItemID] = @ChannelID
    AND    M.[Active] = 1
    AND    M.[UsersID] > 0
    UNION
    SELECT U.[UsersID]
    FROM   [system].[Users] AS U
    WHERE  @Category = 3
    AND    U.[Active] = 1
    AND    U.[Status] = 1
    AND    [system].[UserGroupOf](U.[ProfileID]) = 1031;
END
GO

/* Kullanıcının okunmamış mesaj sayıları, ekran başına bir satır (View: 1 Chat, 2 Channels, 3 Announcements).
   Yetki istemez: sayı yalnızca kullanıcının kendi konuşmalarından hesaplanır. Duyurularda yalnızca
   kullanıcının daha önce açtığı (üyelik satırı olan) duyuru konuşmaları sayılır. */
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
    GROUP BY C.[Category];
END
GO

/* Yetki satırları (ekran -> form). Script yalnızca eksik satırları ekler; var olan satırdaki numaraya
   dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Channels', 0, 10228, 0, N'Messaging', NULL, N''),
            ('Channels', 1, 10221, 1, N'Chat', NULL, N''),
            ('Channels', 2, 10222, 2, N'Channels', NULL, N''),
            ('Channels', 3, 11242, 3, N'Announcements', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[EntityForms] AS F
                   WHERE  F.[Entity] = V.[Entity]
                   AND    F.[Type] = V.[Type]);
GO
