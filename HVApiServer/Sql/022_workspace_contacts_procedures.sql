/* ============================================================================
   HappyVerse - [workspace].[Contacts]: iletişim rehberi yordamları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-021 script'leri çalışmış olmalıdır.

   Yordamlar: GetContactsList, GetContactsItem, CrudContacts; fonksiyon: ContactType.
   Tür     : kaydın türü kategorisinden türer: kategorisi "acil" işaretli ([system].[Commons] 1141 kaydında
             [IsSpecial] = 1) olan kayıt acil numaradır (tür 1), diğerleri tür 0 ([workspace].[ContactType]).
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Contacts', tür) satırından gelir
             ([system].[EntityFormID]): tür 0 -> 10218 (Directory > Contacts), tür 1 -> 10219 (Directory >
             Emergency Numbers); satırlar bu dosyanın sonunda eklenir. Liste, açıldığı ekrana göre (@Emergency);
             tek kayıt ve yazma, kaydın türüne göre yetki ister. Liste ve tek kayıt Read (10444) ister.
   Görünüm : kişisel kayıtları ([PrivateUserID] > 0) yalnızca sahibi görür ve değiştirir; başkasına kayıt
             yok sayılır (404).
   Kaynak  : karttan gelen satırlar ([SourceType] > 0) kartta düzenlenir ve [workspace].[SyncContacts] ile
             yazılır; bu dosyadaki CrudContacts yalnızca kullanıcının rehbere girdiği kayıtları
             ([SourceType] = 0) yazar (422).
   Adlar   : [ContactName] / [OwnerName] düz metindir (çok dilli JSON değildir).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Rehber kategorisinin türü: kategori "acil" işaretliyse ([system].[Commons] CommonType 1141, [IsSpecial] = 1,
   aktif) 1, değilse (ya da kategori yoksa) 0. Yetki satırı bu türe göre seçilir. */
CREATE OR ALTER FUNCTION [workspace].[ContactType]
(
    @CategoryID int
)
RETURNS int
AS
BEGIN
    RETURN IIF(EXISTS (SELECT 1
                       FROM   [system].[Commons] AS K
                       WHERE  K.[CommonID] = @CategoryID
                       AND    K.[CommonType] = 1141
                       AND    K.[IsSpecial] = 1
                       AND    K.[Active] = 1), 1, 0);
END
GO

/* Rehber listesi: aktif ve kullanıcının görebildiği kayıtlar. Süzgeçler: <= 0 ise tümü; @SourceType < 0 ise
   tümü. @OwnerType / @OwnerID birlikte verilirse bir kartın kişileri gelir (kart ekranındaki "kişiler").
   @Emergency = 1: Emergency Numbers ekranı; yalnızca kategorisi "acil" işaretli kayıtlar gelir ve yetki o
   ekranın formundan istenir. [RegionText]: bölgenin ([GeographicID]) adı.
   [TitleText] / [CategoryText]: unvanın ve kategorinin @Language dilindeki adı (yoksa İngilizcesi); unvan tanımı
   olmayan kayıtta serbest metin ([Title]). Arama istemcide yapılır (liste küçüktür). */
CREATE OR ALTER PROCEDURE [workspace].[GetContactsList]
(
    @UserId     int,
    @Language   varchar(3),
    @OwnerType  smallint = 0,
    @OwnerID    int      = 0,
    @CategoryID int      = 0,
    @SourceType smallint = -1,
    @Emergency  tinyint  = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Emergency = IIF(ISNULL(@Emergency, 0) = 1, 1, 0);

    DECLARE @FormID int = [system].[EntityFormID]('Contacts', @Emergency);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[ContactID], C.[OwnerType], C.[OwnerID], C.[SourceType], C.[TitleID], C.[CategoryID],
           C.[GeographicID], C.[OwnerName], C.[ContactName], C.[Title], C.[Phone], C.[Phone2], C.[Fax],
           C.[Email], C.[Order], C.[IconID],
           CAST(IIF(C.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit)     AS [IsDefault],
           COALESCE(NULLIF(TN.TextUser, N''), NULLIF(TN.TextEN, N''), C.[Title]) AS [TitleText],
           COALESCE(NULLIF(CN.TextUser, N''), NULLIF(CN.TextEN, N''), N'')       AS [CategoryText],
           COALESCE(NULLIF(GN.TextUser, N''), NULLIF(GN.TextEN, N''), N'')       AS [RegionText]
    FROM   [workspace].[Contacts] AS C
           LEFT JOIN [system].[Commons] AS T
                  ON  T.[CommonID] = C.[TitleID]
                  AND C.[TitleID] > 0
           LEFT JOIN [system].[Commons] AS K
                  ON  K.[CommonID] = C.[CategoryID]
                  AND C.[CategoryID] > 0
           OUTER APPLY [system].[CaptionTexts](T.[CommonName], @Language) AS TN
           OUTER APPLY [system].[CaptionTexts](K.[CommonName], @Language) AS CN
           LEFT JOIN [system].[Geographics] AS G
                  ON  G.[GeographicID] = C.[GeographicID]
                  AND C.[GeographicID] > 0
           OUTER APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS GN
    WHERE  C.[Active] = 1
    AND    C.[PrivateUserID] IN (0, @UserId)
    AND    (ISNULL(@OwnerType, 0) <= 0 OR C.[OwnerType] = @OwnerType)
    AND    (ISNULL(@OwnerID, 0) <= 0 OR C.[OwnerID] = @OwnerID)
    AND    (ISNULL(@CategoryID, 0) <= 0 OR C.[CategoryID] = @CategoryID)
    AND    (ISNULL(@SourceType, -1) < 0 OR C.[SourceType] = @SourceType)
    AND    (@Emergency = 0 OR (K.[CommonType] = 1141 AND K.[IsSpecial] = 1 AND K.[Active] = 1))
    ORDER BY C.[OwnerName], C.[Order], C.[ContactName], C.[ContactID]
    OPTION (RECOMPILE);
END
GO

/* Tek rehber kaydının tüm alanları (giriş formu). Kayıt yoksa, silinmişse ya da başkasının kişisel kaydıysa
   satır dönmez. Yetki kaydın türünün formuna göre denetlenir (acil numara -> Emergency Numbers). */
CREATE OR ALTER PROCEDURE [workspace].[GetContactsItem]
(
    @UserId    int,
    @ContactID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowType int = ISNULL((SELECT [workspace].[ContactType](C.[CategoryID])
                                   FROM   [workspace].[Contacts] AS C
                                   WHERE  C.[ContactID] = @ContactID
                                   AND    C.[Active] = 1), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Contacts', @RowType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[ContactID], C.[OwnerType], C.[OwnerID], C.[SourceType], C.[TitleID], C.[CategoryID],
           C.[GeographicID], C.[OwnerName], C.[ContactName], C.[Title], C.[Phone], C.[Phone2], C.[Fax],
           C.[Email], C.[PostalAddress], C.[Notes], C.[Order], C.[IconID],
           CAST(IIF(C.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           CAST(IIF(C.[IsDefault] = 1, 1, 0) AS bit)     AS [IsDefault],
           CAST(IIF(C.[IsSpecial] = 1, 1, 0) AS bit)     AS [IsSpecial],
           C.[CreatedBy], C.[CreatedTerminal], C.[CreatedAt], C.[UpdatedBy], C.[UpdatedTerminal], C.[UpdatedAt]
    FROM   [workspace].[Contacts] AS C
    WHERE  C.[ContactID] = @ContactID
    AND    C.[Active] = 1
    AND    C.[PrivateUserID] IN (0, @UserId);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün formu (Create 10443, Update 10442, Delete 10441):
   var olan kayıtta bugünkü türü; yeni kayıtta ve kategorisi değişip türü değişen kayıtta ayrıca yeni türü.
   - Yalnızca kullanıcının rehbere girdiği kayıtlar ([SourceType] = 0) yazılır; karttan gelen kayıt kartında
     düzenlenir (422). [SourceType], [OwnerType] ve [OwnerID] bu yordamla değişmez: yeni kayıt bağımsızdır
     (OwnerType = 0) ya da @OwnerType / @OwnerID ile bir karta ek kişi olarak bağlanır; sonradan taşınmaz.
   - ContactName ya da OwnerName'den en az biri ve telefon / faks / e-posta alanlarından en az biri dolu
     olmalıdır (400).
   - @IsPrivate = 1 ise kayıt kişiseldir ([PrivateUserID] = @UserId): yalnızca sahibi görür ve değiştirir.
     Başkasının kişisel kaydı yok sayılır (404).
   - Aynı ad ve aynı telefon, kullanıcının görebildiği aktif bağımsız kayıtlar arasında tekildir (409).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır. DELETE kaydı silinmiş işaretler (Active = 9).
   - Yeni numara [workspace].[ContactID] sequence'inden alınır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [workspace].[CrudContacts]
(
    @ContactID     int,
    @OwnerType     smallint,
    @OwnerID       int,
    @TitleID       int,
    @CategoryID    int,
    @GeographicID  int,
    @OwnerName     nvarchar(160),
    @ContactName   nvarchar(160),
    @Title         nvarchar(100),
    @Phone         nvarchar(100),
    @Phone2        nvarchar(60),
    @Fax           nvarchar(60),
    @Email         nvarchar(240),
    @PostalAddress nvarchar(300),
    @Notes         nvarchar(1024),
    @Order         smallint,
    @IsPrivate     tinyint,
    @IsDefault     tinyint,
    @IsSpecial     tinyint,
    @IconID        int,
    @UserId        int,
    @UserTerminal  nvarchar(60),
    @Request       varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowType    int = 0;
    DECLARE @NewType    int = 0;
    DECLARE @Found      bit = 0;
    DECLARE @RowSource  tinyint;
    DECLARE @PrivateFor int;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT @OwnerType     = ISNULL(@OwnerType, 0),
                   @OwnerID       = ISNULL(@OwnerID, 0),
                   @TitleID       = ISNULL(@TitleID, 0),
                   @CategoryID    = ISNULL(@CategoryID, 0),
                   @GeographicID  = ISNULL(@GeographicID, 0),
                   @OwnerName     = LTRIM(RTRIM(ISNULL(@OwnerName, N''))),
                   @ContactName   = LTRIM(RTRIM(ISNULL(@ContactName, N''))),
                   @Title         = LTRIM(RTRIM(ISNULL(@Title, N''))),
                   @Phone         = LTRIM(RTRIM(ISNULL(@Phone, N''))),
                   @Phone2        = LTRIM(RTRIM(ISNULL(@Phone2, N''))),
                   @Fax           = LTRIM(RTRIM(ISNULL(@Fax, N''))),
                   @Email         = LTRIM(RTRIM(ISNULL(@Email, N''))),
                   @PostalAddress = ISNULL(@PostalAddress, N''),
                   @Notes         = ISNULL(@Notes, N''),
                   @Order         = ISNULL(@Order, 0),
                   @IsDefault     = ISNULL(@IsDefault, 0),
                   @IsSpecial     = ISNULL(@IsSpecial, 0),
                   @IconID        = ISNULL(@IconID, 0),
                   @PrivateFor    = IIF(ISNULL(@IsPrivate, 0) = 1, @UserId, 0);

            IF @ContactName = N'' AND @OwnerName = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The name is required.';

            IF @Phone = N'' AND @Phone2 = N'' AND @Fax = N'' AND @Email = N''
                EXECUTE [system].[RaiseError] 400, 0, N'At least one phone number or e-mail address is required.';

            IF @OwnerType NOT BETWEEN 0 AND 5 OR @OwnerID < 0 OR (@OwnerType = 0 AND @OwnerID <> 0)
            OR (@OwnerType > 0 AND @OwnerID = 0)
                EXECUTE [system].[RaiseError] 400, 0, N'The owner of the contact is not valid.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found     = 1,
                   @RowSource = C.[SourceType],
                   @RowType   = [workspace].[ContactType](C.[CategoryID]),
                   @OwnerType = C.[OwnerType],
                   @OwnerID   = C.[OwnerID]
            FROM   [workspace].[Contacts] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[ContactID] = @ContactID
            AND    C.[Active] = 1
            AND    C.[PrivateUserID] IN (0, @UserId);

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowSource <> 0
                EXECUTE [system].[RaiseError] 422, 0, N'This contact comes from a card and is edited on that card.';
        END;

        -- Yetki kaydın türünün formuna göre denetlenir: var olan kayıtta bugünkü türü; yeni kayıtta ve kategorisi
        -- değişen kayıtta yeni türü (kaydı acil numaraya çevirmek Emergency Numbers formunda da yetki ister).
        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SET @FormID = [system].[EntityFormID]('Contacts', @RowType);
            EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
        END;
        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SET @NewType = [workspace].[ContactType](@CategoryID);
            IF @Request = 'CREATE' OR @NewType <> @RowType
            BEGIN
                SET @FormID = [system].[EntityFormID]('Contacts', @NewType);
                EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
            END;
        END;

        -- Aynı ad + aynı telefon, görülebilen aktif bağımsız kayıtlar arasında tekildir (çift girişi önler).
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı kaydı ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE') AND @OwnerType = 0 AND @Phone <> N''
        AND EXISTS (SELECT 1
                    FROM   [workspace].[Contacts] AS C WITH (UPDLOCK, HOLDLOCK)
                    WHERE  C.[Active] = 1
                    AND    C.[SourceType] = 0
                    AND    C.[OwnerType] = 0
                    AND    C.[PrivateUserID] IN (0, @UserId)
                    AND    C.[ContactName] = @ContactName
                    AND    C.[OwnerName] = @OwnerName
                    AND    C.[Phone] = @Phone
                    AND    (@Request = 'CREATE' OR C.[ContactID] <> @ContactID))
            EXECUTE [system].[RaiseError] 409, 0, N'A contact with the same name and phone already exists.';

        IF @Request = 'CREATE'
        BEGIN
            SET @ContactID = NEXT VALUE FOR [workspace].[ContactID];

            INSERT INTO [workspace].[Contacts]
                ([ContactID], [OwnerType], [OwnerID], [SourceType], [TitleID], [CategoryID], [GeographicID],
                 [PrivateUserID], [OwnerName], [ContactName], [Title], [Phone], [Phone2], [Fax], [Email],
                 [PostalAddress], [Notes], [Order], [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy],
                 [CreatedTerminal])
            VALUES
                (@ContactID, @OwnerType, @OwnerID, 0, @TitleID, @CategoryID, @GeographicID,
                 @PrivateFor, @OwnerName, @ContactName, @Title, @Phone, @Phone2, @Fax, @Email,
                 @PostalAddress, @Notes, @Order, @IsDefault, @IsSpecial, @IconID, 1, @UserId,
                 @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [workspace].[Contacts]
            SET    [TitleID]         = @TitleID,
                   [CategoryID]      = @CategoryID,
                   [GeographicID]    = @GeographicID,
                   [PrivateUserID]   = @PrivateFor,
                   [OwnerName]       = @OwnerName,
                   [ContactName]     = @ContactName,
                   [Title]           = @Title,
                   [Phone]           = @Phone,
                   [Phone2]          = @Phone2,
                   [Fax]             = @Fax,
                   [Email]           = @Email,
                   [PostalAddress]   = @PostalAddress,
                   [Notes]           = @Notes,
                   [Order]           = @Order,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ContactID] = @ContactID
            AND    [Active]    = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [workspace].[Contacts]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ContactID] = @ContactID
            AND    [Active]    = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        COMMIT TRANSACTION;

        SELECT @ContactID AS ItemID, 1 AS RequestResult;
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

/* Yetki satırları (tür 0: form 10218 Contacts; tür 1: form 10219 Emergency Numbers). Script yalnızca eksik
   satırları ekler; var olan satırdaki numaraya dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Contacts', 0, 10218, 0, N'Contacts', NULL, N''),
            ('Contacts', 1, 10219, 1, N'Emergency Numbers', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS F WHERE F.[Entity] = V.[Entity] AND F.[Type] = V.[Type]);
GO

/* Başlangıç işareti (karar: 03.12.2026): Police (101) ve Hospital (103) kategorileri "acil"dir. İşaret sonradan
   Contact Categories ekranından ("Is special") değiştirilir; ekrandan değiştirilmiş kayda (UpdatedBy > 0) bu
   script yeniden dokunmaz. */
UPDATE [system].[Commons]
SET    [IsSpecial] = 1
WHERE  [CommonType] = 1141
AND    [CommonCode] IN (N'101', N'103')
AND    [IsSpecial] = 0
AND    [Active] = 1
AND    ISNULL([UpdatedBy], 0) = 0;
GO
