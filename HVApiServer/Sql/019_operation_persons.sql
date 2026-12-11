/* ============================================================================
   HappyVerse - [operation].[Persons]: operasyon personeli (tur rehberi, otel rehberi, transferman, sürücü)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-017 script'leri çalışmış olmalıdır.

   Yordamlar: GetPersonsList, GetPersonsItem, CrudPersons (eski CrudPersons'ın yerini alır; eski
              [operation].[GetPersons] tabloda artık olmayan kolonları okuduğu için çalışmaz, yerine
              GetPersonsList / GetPersonsItem kullanılır).
   Tür     : kişiler [TypeID] alanıyla alt tanımlara ayrılır; değer OperationPersons seçim listesindeki
             caption numarasıdır: 10345 Tour Guide, 10346 Hotel Guide, 10347 Transferist, 10348 Driver.
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Persons', <TypeID>) satırından, o satır
             yoksa ya da numarası girilmemişse ('Persons', 0) satırından gelir ([system].[EntityFormID]).
             Başlangıç satırları bu dosyanın sonunda eklenir: rehberler 10206 (Guides), diğerleri ve genel
             satır 12241 (Operation Persons). Liste ve tek kayıt Read (10444) ister.
   Adlar   : [Name] düz metindir (çok dilli JSON değildir).
   Token   : [Token] kolonu bu yordamlarla okunmaz ve yazılmaz (oturum / giriş bilgisi).
   Ekranlar: liste @View ile hangi menü öğesinden açıldığını alır ([operation].[PersonViews]):
             1 Guides (form 10206; Tour Guide + Hotel Guide), 2 Transferists (12241), 3 Drivers (12242).
             0 = bütün kişiler (yetki @TypeID'nin, o da yoksa genel satırın formundan).
   Tarihler: eski sistemin boş tarih değeri (1899-12-30) okuma yordamlarında NULL döner.
   Sayılar : [operation].[GetEntityTypeCounts] (modül dashboard'u; 007'deki [system].[GetEntityTypeCounts]
             'Persons' için buna devreder).
   Rehber  : yazmadan sonra kişinin telefonu ve e-postası iletişim rehberine eşitlenir
             ([workspace].[SyncContacts], 017_workspace_contacts.sql).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Menü ekranları (View) ve kapsadıkları kişi türleri (TypeID). Liste, sayılar ve yetki bu eşlemeyi kullanır;
   yeni bir ekran için buraya satır eklenir. Ekranın yetkisi ilk türünün ('Persons', TypeID) formundandır. */
CREATE OR ALTER FUNCTION [operation].[PersonViews]()
RETURNS TABLE
AS
RETURN
    SELECT V.[View], V.[TypeID]
    FROM   (VALUES (1, 10345),    -- Guides: Tour Guide
                   (1, 10346),    -- Guides: Hotel Guide
                   (2, 10347),    -- Transferists
                   (3, 10348)     -- Drivers
           ) AS V ([View], [TypeID]);
GO

/* Aktif kişiler. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   @View  : menüdeki ekran ([operation].[PersonViews]); 0 ise ekran süzgeci yoktur.
   @TypeID: kişi türü (ekrandaki tür seçim kutusu); 0 ise ekranın bütün türleri.
   Yetki: @TypeID verilmişse o türün, verilmemişse ekranın ilk türünün formu; ikisi de yoksa tablonun genel
   formu ('Persons', 0). TypeText türün adıdır (@Language dilinde, yoksa İngilizce). Ad PersonName kolonundadır:
   istemcide "Name" adlı sütun çok dilli tabloların İngilizce adı (NameEN) sayılır. */
CREATE OR ALTER PROCEDURE [operation].[GetPersonsList]
(
    @UserId    int,
    @Language  varchar(3) = 'EN',
    @View      int        = 0,
    @TypeID    int        = 0,
    @CompanyID int        = 0,
    @Status    smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @View   = IIF(ISNULL(@View, 0) < 0, 0, ISNULL(@View, 0));
    SET @TypeID = IIF(ISNULL(@TypeID, 0) < 0, 0, ISNULL(@TypeID, 0));

    DECLARE @GrantType int = @TypeID;
    IF @GrantType = 0 AND @View > 0
        SET @GrantType = ISNULL((SELECT MIN(V.[TypeID]) FROM [operation].[PersonViews]() AS V
                                 WHERE V.[View] = @View), 0);

    DECLARE @FormID int = [system].[EntityFormID]('Persons', @GrantType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT P.[PersonID], P.[Name] AS [PersonName], P.[TypeID],
           ISNULL(NULLIF(T.[TextUser], N''), T.[TextEN]) AS [TypeText],
           P.[CompanyID], ISNULL(C.[CompanyName], N'') AS [CompanyName], P.[GenderID], P.[LanguageID],
           P.[NationalityID], NULLIF(P.[DateFrom], '18991230') AS [DateFrom],
           NULLIF(P.[DateTo], '18991230') AS [DateTo], P.[EMail], P.[Phone], P.[UserCode], P.[Codes],
           P.[Category], P.[Level], P.[Status], P.[IconID]
    FROM   [operation].[Persons] AS P
           LEFT JOIN [common].[Company] AS C
                  ON  C.[CompanyID] = P.[CompanyID]
                  AND C.[Active]    = 1
           LEFT JOIN [system].[Captions] AS L
                  ON  L.[CaptionID] = P.[TypeID]
           OUTER APPLY [system].[CaptionTexts](L.[CaptionName], @Language) AS T
    WHERE  P.[Active] = 1
    AND    (@View = 0 OR EXISTS (SELECT 1
                                 FROM   [operation].[PersonViews]() AS V
                                 WHERE  V.[View] = @View
                                 AND    V.[TypeID] = P.[TypeID]))
    AND    (@TypeID = 0 OR P.[TypeID] = @TypeID)
    AND    (ISNULL(@CompanyID, 0) <= 0 OR P.[CompanyID] = @CompanyID)
    AND    (ISNULL(@Status, -1) < 0 OR P.[Status] = @Status)
    ORDER BY P.[Name], P.[PersonID]
    OPTION (RECOMPILE);
END
GO

/* Tek kişinin tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez.
   Yetki kaydın türünün (TypeID) formuna göre denetlenir. */
CREATE OR ALTER PROCEDURE [operation].[GetPersonsItem]
(
    @UserId   int,
    @PersonID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowType int = ISNULL((SELECT P.[TypeID]
                                   FROM   [operation].[Persons] AS P
                                   WHERE  P.[PersonID] = @PersonID
                                   AND    P.[Active] = 1), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Persons', @RowType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT P.[PersonID], P.[Name], P.[TypeID], NULLIF(P.[BirthDate], '18991230') AS [BirthDate],
           NULLIF(P.[DateFrom], '18991230') AS [DateFrom], NULLIF(P.[DateTo], '18991230') AS [DateTo],
           P.[CompanyID], P.[GenderID], P.[LanguageID], P.[ProfileID], P.[NationalityID], P.[TruvaID], P.[ReferenceID],
           P.[EMail], P.[Phone], P.[UserCode], P.[Items], P.[Codes], P.[Details], P.[Notes], P.[Category],
           P.[Level], P.[Status], P.[IconID], P.[CreatedBy], P.[CreatedTerminal], P.[CreatedAt], P.[UpdatedBy],
           P.[UpdatedTerminal], P.[UpdatedAt]
    FROM   [operation].[Persons] AS P
    WHERE  P.[PersonID] = @PersonID
    AND    P.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün (TypeID) formu (Create 10443, Update 10442,
   Delete 10441); tür güncelleme ve silmede kayıttan gelir.
   - Kaydın türü (TypeID) sonradan değiştirilemez (422).
   - Name zorunludur ve aynı türdeki (TypeID) aktif kişiler arasında tekildir (409).
   - DateFrom ve DateTo birlikte verilmişse DateTo, DateFrom'dan önce olamaz (400).
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır: metin '', sayı 0, Details '{}',
     Category / Level / Status 1, IconID 1722. BirthDate, DateFrom ve DateTo boş (NULL) kalabilir.
   - [Token] yazılmaz: CREATE'te tablodaki varsayılanla ('') kalır, UPDATE'te değişmez.
   - DELETE kişiyi silinmiş işaretler (Active = 9).
   - Yeni numara [operation].[PersonID] sequence'inden alınır.
   - Yazmadan sonra kişinin telefonu ve e-postası rehbere eşitlenir: [workspace].[SyncContacts].
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudPersons]
(
    @PersonID      int,
    @Name          nvarchar(80),
    @TypeID        int,
    @BirthDate     date,
    @DateFrom      date,
    @DateTo        date,
    @CompanyID     int,
    @GenderID      int,
    @LanguageID    int,
    @ProfileID     int,
    @NationalityID int,
    @TruvaID       int,
    @ReferenceID   int,
    @EMail         varchar(80),
    @Phone         varchar(20),
    @UserCode      varchar(80),
    @Items         varchar(12),
    @Codes         varchar(80),
    @Details       varchar(2000),
    @Notes         nvarchar(400),
    @Category      tinyint,
    @Level         tinyint,
    @Status        tinyint,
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
    DECLARE @Found      bit = 0;
    DECLARE @RowType    int;
    -- Gönderilen tür: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).
    DECLARE @TypeIn     int = @TypeID;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @Name = LTRIM(RTRIM(ISNULL(@Name, N'')));

            IF @Name = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The name is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT @TypeID        = ISNULL(@TypeID, 0),
                   @CompanyID     = ISNULL(@CompanyID, 0),
                   @GenderID      = ISNULL(@GenderID, 0),
                   @LanguageID    = ISNULL(@LanguageID, 0),
                   @ProfileID     = ISNULL(@ProfileID, 0),
                   @NationalityID = ISNULL(@NationalityID, 0),
                   @TruvaID       = ISNULL(@TruvaID, 0),
                   @ReferenceID   = ISNULL(@ReferenceID, 0),
                   @EMail         = LTRIM(RTRIM(ISNULL(@EMail, ''))),
                   @Phone         = LTRIM(RTRIM(ISNULL(@Phone, ''))),
                   @UserCode      = LTRIM(RTRIM(ISNULL(@UserCode, ''))),
                   @Items         = ISNULL(@Items, ''),
                   @Codes         = ISNULL(@Codes, ''),
                   @Details       = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Notes         = ISNULL(@Notes, N''),
                   @Category      = ISNULL(@Category, 1),
                   @Level         = ISNULL(@Level, 1),
                   @Status        = ISNULL(@Status, 1),
                   @IconID        = ISNULL(@IconID, 1722);
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found   = 1,
                   @RowType = P.[TypeID]
            FROM   [operation].[Persons] AS P WITH (UPDLOCK, ROWLOCK)
            WHERE  P.[PersonID] = @PersonID
            AND    P.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@TypeIn, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @TypeID = @RowType;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Persons', ISNULL(@TypeID, 0));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        -- Ad, aynı türdeki (TypeID) aktif kişiler arasında tekildir: aynı kişi farklı türlerde (ör. hem tur
        -- hem otel rehberi) açılabilir. @TypeID bu noktada kaydın türüdür.
        -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı adı ekleyemez.
        IF @Request IN ('CREATE', 'UPDATE')
        AND EXISTS (SELECT 1
                    FROM   [operation].[Persons] AS P WITH (UPDLOCK, HOLDLOCK)
                    WHERE  P.[Active] = 1
                    AND    P.[TypeID] = @TypeID
                    AND    P.[Name] = @Name
                    AND    (@Request = 'CREATE' OR P.[PersonID] <> @PersonID))
            EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use for this type.';

        IF @Request = 'CREATE'
        BEGIN
            SET @PersonID = NEXT VALUE FOR [operation].[PersonID];

            INSERT INTO [operation].[Persons]
                ([PersonID], [Name], [TypeID], [BirthDate], [DateFrom], [DateTo], [CompanyID], [GenderID],
                 [LanguageID], [ProfileID], [NationalityID], [TruvaID], [ReferenceID], [EMail], [Phone],
                 [UserCode], [Items], [Codes], [Details], [Notes], [Category], [Level], [Status], [IconID],
                 [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@PersonID, @Name, @TypeID, @BirthDate, @DateFrom, @DateTo, @CompanyID, @GenderID,
                 @LanguageID, @ProfileID, @NationalityID, @TruvaID, @ReferenceID, @EMail, @Phone,
                 @UserCode, @Items, @Codes, @Details, @Notes, @Category, @Level, @Status, @IconID,
                 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Persons]
            SET    [Name]            = @Name,
                   [BirthDate]       = @BirthDate,
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [CompanyID]       = @CompanyID,
                   [GenderID]        = @GenderID,
                   [LanguageID]      = @LanguageID,
                   [ProfileID]       = @ProfileID,
                   [NationalityID]   = @NationalityID,
                   [TruvaID]         = @TruvaID,
                   [ReferenceID]     = @ReferenceID,
                   [EMail]           = @EMail,
                   [Phone]           = @Phone,
                   [UserCode]        = @UserCode,
                   [Items]           = @Items,
                   [Codes]           = @Codes,
                   [Details]         = @Details,
                   [Notes]           = @Notes,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [PersonID] = @PersonID
            AND    [Active]   = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [operation].[Persons]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = GETDATE()
            WHERE  [PersonID] = @PersonID
            AND    [Active]   = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        -- Telefon ve e-posta rehbere eşitlenir (silmede kişinin rehber satırı da silinmiş işaretlenir).
        EXECUTE [workspace].[SyncContacts] 5, @PersonID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @PersonID AS ItemID, 1 AS RequestResult;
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

/* Yetki satırları. Script yalnızca eksik satırları ekler; var olan satırlardaki numaralara dokunmaz
   (numaralar System > Entities ekranından değiştirilebilir). Sürücülerin menüde kendi formu vardır (12242,
   05.12.2026); ilk sürümün yazdığı 12241 değeri bir kez düzeltilir. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Persons',     0,  12241,   0, N'Operation Persons', NULL, N''),
            ('Persons', 10345,  10206,   1, N'Tour Guides', NULL, N''),
            ('Persons', 10346,  10206,   2, N'Hotel Guides', NULL, N''),
            ('Persons', 10347,  12241,   3, N'Transferists', NULL, N''),
            ('Persons', 10348,  12242,   4, N'Drivers', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS F WHERE F.[Entity] = V.[Entity] AND F.[Type] = V.[Type]);

UPDATE F
SET    F.[FormID] = 12242
FROM   [system].[EntityForms] AS F
WHERE  F.[Entity] = 'Persons'
AND    F.[Type]   = 10348
AND    F.[FormID] = 12241;
GO

/* Modül dashboard'u: ekran başına aktif kişi sayısı ([Type] = View; [operation].[PersonViews]).
   Yetki istenmez (kart yetkisiz kullanıcıda zaten açılmaz). */
CREATE OR ALTER PROCEDURE [operation].[GetEntityTypeCounts]
(
    @Entity varchar(40),
    @UserId int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @Entity = 'Persons'
        SELECT V.[View] AS [Type], COUNT_BIG(*) AS RecordCount
        FROM   [operation].[PersonViews]() AS V
               INNER JOIN [operation].[Persons] AS P
                       ON  P.[TypeID] = V.[TypeID]
                       AND P.[Active] = 1
        GROUP BY V.[View];
    ELSE
        SELECT CAST(0 AS int) AS [Type], CAST(0 AS bigint) AS RecordCount WHERE 1 = 0;
END
GO

/* API kullanıcısı şemadaki yordamları çalıştırabilir ([workspace] şemasındaki gibi). Kullanıcı yoksa atlanır. */
IF DATABASE_PRINCIPAL_ID(N'hv_api') IS NOT NULL
    GRANT EXECUTE ON SCHEMA::[operation] TO [hv_api];
GO
