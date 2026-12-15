/* ============================================================================
   HappyVerse - [workspace].[Lists]: dağıtım listesi yordamları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-030 script'leri çalışmış olmalıdır.

   Yordamlar : GetListsList, GetListsItem, CrudLists.
   Üyeler    : [workspace].[Members] satırlarıdır (ItemType = 1, ItemID = ListID). Üye bir rehber kaydıdır
               ([ContactID]); rehber kaydı bir kullanıcıdan geliyorsa (Contacts.SourceType = 4) [UsersID] de
               yazılır. Üyeler ayrı yordamla değil liste kaydıyla birlikte gidip gelir:
                 GetListsItem -> MembersJson : [{"ContactID": 1001, "Name": "..."}, ...]
                 CrudLists    <- @MembersJson: [1001, 1002, ...]   (NULL = üyelere dokunulmaz)
   Yetki     : form numarası [system].[EntityForms] tablosundaki ('Lists', 0) satırından gelir
               ([system].[EntityFormID]); satır bu dosyanın sonunda eklenir (10220 Distribution Lists).
   Görünüm   : kişisel listeleri ([PrivateUserID] > 0) yalnızca sahibi görür ve değiştirir; başkasına kayıt
               yok sayılır (404).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Dağıtım listeleri: aktif ve kullanıcının görebildiği kayıtlar, ada göre. MemberCount: aktif üye
   sayısı. */
CREATE OR ALTER PROCEDURE [workspace].[GetListsList]
(
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Lists', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT L.[ListID], L.[ListName], L.[Notes], L.[Status], L.[IconID],
           CAST(IIF(L.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           ISNULL(MC.[MemberCount], 0) AS [MemberCount]
    FROM   [workspace].[Lists] AS L
           OUTER APPLY (SELECT COUNT(*) AS [MemberCount]
                        FROM   [workspace].[Members] AS M
                        WHERE  M.[ItemType] = 1
                        AND    M.[ItemID] = L.[ListID]
                        AND    M.[Active] = 1) AS MC
    WHERE  L.[Active] = 1
    AND    L.[PrivateUserID] IN (0, @UserId)
    ORDER BY L.[ListName], L.[ListID];
END
GO

/* Tek listenin tüm alanları ve üyeleri (giriş formu). Kayıt yoksa, silinmişse ya da başkasının kişisel
   listesiyse satır dönmez. MembersJson: aktif üyeler, ada göre; Name = kişi - kurum - e-posta (dolu olanlar).
   Rehberden silinmiş bir kaydın üyeliği de döner (adı boş kalabilir); kaydederken listeden düşer. */
CREATE OR ALTER PROCEDURE [workspace].[GetListsItem]
(
    @UserId int,
    @ListID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Lists', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT L.[ListID], L.[ListName], L.[Notes], L.[Status], L.[IconID],
           CAST(IIF(L.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           ISNULL((SELECT M.[ContactID] AS [ContactID],
                          CONCAT_WS(N' - ', NULLIF(C.[ContactName], N''), NULLIF(C.[OwnerName], N''),
                                    NULLIF(C.[Email], N'')) AS [Name]
                   FROM   [workspace].[Members] AS M
                          LEFT JOIN [workspace].[Contacts] AS C
                                 ON C.[ContactID] = M.[ContactID]
                   WHERE  M.[ItemType] = 1
                   AND    M.[ItemID] = L.[ListID]
                   AND    M.[Active] = 1
                   AND    M.[ContactID] > 0
                   ORDER BY C.[ContactName], C.[OwnerName], M.[ContactID]
                   FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]') AS [MembersJson],
           L.[CreatedBy], L.[CreatedTerminal], L.[CreatedAt], L.[UpdatedBy], L.[UpdatedTerminal], L.[UpdatedAt]
    FROM   [workspace].[Lists] AS L
    WHERE  L.[ListID] = @ListID
    AND    L.[Active] = 1
    AND    L.[PrivateUserID] IN (0, @UserId);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Distribution Lists formu (Create 10443, Update 10442,
   Delete 10441).
   - ListName zorunludur (400).
   - @IsPrivate: 1 = listeyi yalnızca açan görür; verilmezse yeni liste ortaktır, var olan olduğu gibi kalır.
     Ortak bir listeyi yalnızca açan kullanıcı kişisele çevirebilir (422).
   - @MembersJson: listenin üyesi olacak rehber kayıtlarının numaraları, JSON dizisi ([1001, 1002]). NULL ise
     üyelere dokunulmaz; '[]' bütün üyeleri çıkarır. Geçerli JSON dizisi değilse 400. Rehberde olmayan,
     silinmiş ya da başkasının kişisel kaydı olan numaralar alınmaz. Dizide olmayan üyeler çıkarılır
     (Active = 9), eksikler eklenir; zaten üye olanlara dokunulmaz.
   - Başkasının kişisel listesi yok sayılır (404). DELETE listeyi ve üyeliklerini silinmiş işaretler
     (Active = 9). Yeni numara [workspace].[ListID] sequence'inden alınır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [workspace].[CrudLists]
(
    @ListID       int,
    @ListName     nvarchar(160),
    @Notes        nvarchar(1024),
    @IsPrivate    tinyint,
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
    DECLARE @FormID     int = [system].[EntityFormID]('Lists', 0);
    DECLARE @Found      bit = 0;
    DECLARE @RowPrivate int = 0;
    DECLARE @RowCreator int;
    DECLARE @PrivateFor int;
    -- Listenin yeni üyeleri (yalnızca geçerli rehber kayıtları). UsersID: kayıt bir kullanıcıdan geliyorsa o.
    DECLARE @New TABLE ([ContactID] int NOT NULL PRIMARY KEY, [UsersID] int NOT NULL);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SELECT @ListName    = LTRIM(RTRIM(ISNULL(@ListName, N''))),
                   @Notes       = ISNULL(@Notes, N''),
                   @Status      = ISNULL(@Status, 1),
                   @IconID      = ISNULL(@IconID, 0),
                   @MembersJson = NULLIF(LTRIM(RTRIM(@MembersJson)), N'');

            IF @ListName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The name of the list is required.';

            IF @MembersJson IS NOT NULL AND (ISJSON(@MembersJson) = 0 OR LEFT(@MembersJson, 1) <> N'[')
                EXECUTE [system].[RaiseError] 400, 0, N'The members of the list are not valid.';

            IF @MembersJson IS NOT NULL
                INSERT INTO @New ([ContactID], [UsersID])
                SELECT C.[ContactID],
                       IIF(C.[SourceType] = 4 AND C.[OwnerType] = 4, C.[OwnerID], 0)
                FROM  (SELECT DISTINCT TRY_CONVERT(int, J.[value]) AS [ContactID]
                       FROM   OPENJSON(@MembersJson) AS J
                       WHERE  J.[type] IN (1, 2)) AS V
                       INNER JOIN [workspace].[Contacts] AS C
                               ON C.[ContactID] = V.[ContactID]
                WHERE  C.[Active] = 1
                AND    C.[PrivateUserID] IN (0, @UserId);
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowPrivate = L.[PrivateUserID],
                   @RowCreator = L.[CreatedBy]
            FROM   [workspace].[Lists] AS L WITH (UPDLOCK, ROWLOCK)
            WHERE  L.[ListID] = @ListID
            AND    L.[Active] = 1
            AND    L.[PrivateUserID] IN (0, @UserId);

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @PrivateFor = CASE WHEN @IsPrivate IS NOT NULL THEN IIF(@IsPrivate = 1, @UserId, 0)
                                   WHEN @Request = 'UPDATE' THEN @RowPrivate
                                   ELSE 0
                              END;

            -- Ortak bir listeyi yalnızca açan kullanıcı kişisele çevirebilir (liste diğerlerinden gizlenir).
            IF @Request = 'UPDATE' AND @PrivateFor > 0 AND @RowPrivate = 0 AND ISNULL(@RowCreator, 0) <> @UserId
                EXECUTE [system].[RaiseError] 422, 0, N'Only the user who created the record can make it personal.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @ListID = NEXT VALUE FOR [workspace].[ListID];

            INSERT INTO [workspace].[Lists]
                ([ListID], [ListName], [Notes], [PrivateUserID], [Status], [IconID], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@ListID, @ListName, @Notes, @PrivateFor, @Status, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [workspace].[Lists]
            SET    [ListName]        = @ListName,
                   [Notes]           = @Notes,
                   [PrivateUserID]   = @PrivateFor,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ListID] = @ListID
            AND    [Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [workspace].[Lists]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ListID] = @ListID
            AND    [Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        -- Üyeler: silmede hepsi, yazmada (dizi gönderildiyse) dizide olmayanlar çıkarılır.
        IF @Request = 'DELETE' OR (@Request = 'UPDATE' AND @MembersJson IS NOT NULL)
            UPDATE M
            SET    M.[Active]          = 9,
                   M.[UpdatedBy]       = @UserId,
                   M.[UpdatedTerminal] = @UserTerminal,
                   M.[UpdatedAt]       = SYSUTCDATETIME()
            FROM   [workspace].[Members] AS M
            WHERE  M.[ItemType] = 1
            AND    M.[ItemID] = @ListID
            AND    M.[Active] = 1
            AND    (@Request = 'DELETE'
                    OR NOT EXISTS (SELECT 1 FROM @New AS N WHERE N.[ContactID] = M.[ContactID]));

        -- Eksik üyeler eklenir (numara [workspace].[MemberID] sequence'inden, kolonun varsayılanıyla).
        IF @Request IN ('CREATE', 'UPDATE') AND @MembersJson IS NOT NULL
            INSERT INTO [workspace].[Members]
                ([ItemType], [ItemID], [UsersID], [ContactID], [Role], [Active], [CreatedBy], [CreatedTerminal])
            SELECT 1, @ListID, N.[UsersID], N.[ContactID], 1, 1, @UserId, @UserTerminal
            FROM   @New AS N
            WHERE  NOT EXISTS (SELECT 1
                               FROM   [workspace].[Members] AS M
                               WHERE  M.[ItemType] = 1
                               AND    M.[ItemID] = @ListID
                               AND    M.[ContactID] = N.[ContactID]
                               AND    M.[Active] = 1);

        COMMIT TRANSACTION;

        SELECT @ListID AS ItemID, 1 AS RequestResult;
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

/* Yetki satırı (liste -> form). Script yalnızca eksik satırı ekler; var olan satırdaki numaraya dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Lists', 0, 10220, 0, N'Distribution Lists', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[EntityForms] AS F
                   WHERE  F.[Entity] = V.[Entity]
                   AND    F.[Type] = V.[Type]);
GO
