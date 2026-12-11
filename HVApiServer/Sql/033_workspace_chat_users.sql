/* ============================================================================
   HappyVerse - [workspace]: mesajlaşmada kişi seçimi
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 032 çalışmış olmalıdır.

   Yordam : GetChatUsersList - yeni birebir yazışma ya da kanal üyesi seçilirken listelenen kullanıcılar.
            Kaynak [workspace].[ChatUsers] fonksiyonudur (aktif sistem kullanıcıları; tam yetkili profildekiler
            yalnızca tam yetkili kullanıcıya görünür). İstemci ucu: entities/list, Entity = 'chatusers'.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* @View: listenin açıldığı ekran (1 Chat, 2 Channels, 3 Announcements; 0 = genel satır). Yetki o ekranın
   formundan istenir (Read 10444); Users ekranının yetkisi gerekmez. Kullanıcının kendisi listede yer almaz.
   Sıra: ad. */
CREATE OR ALTER PROCEDURE [workspace].[GetChatUsersList]
(
    @UserId int,
    @View   int = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @View = IIF(ISNULL(@View, 0) BETWEEN 1 AND 3, @View, 0);

    DECLARE @FormID int = [system].[EntityFormID]('Channels', @View);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT CU.[UsersID], CU.[FullName], CU.[IconID]
    FROM   [workspace].[ChatUsers](@UserId) AS CU
    WHERE  CU.[UsersID] <> @UserId
    ORDER BY CU.[FullName], CU.[UsersID];
END
GO
