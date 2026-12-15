/* ============================================================================
   HappyVerse - [operation].[Operations]: operasyon sözlüğü (araç ve uçak marka / model / tip, yakıt tipi; 06.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-050 script'leri çalışmış olmalıdır.
   Elle yazıldı (gen_common_sql.py kalıbı: çok dilli adlı kart, tür alanı Types).

   Yordamlar: GetOperationsList, GetOperationsItem, CrudOperations (eski [operation].[GetOperations] /
              [CrudOperations] tssystem tablolarını okuduğu için çalışmaz; yerine bunlar kullanılır. Eski
              CrudOperations bu dosyada yeni imzayla yeniden tanımlanır).
   Türler  : [Types] = form kaydının Lines değeri; [operation].[OperationTypes]() bu dosyada tanımlanır:
             1611 Aircraft Brands (11251), 1612 Aircraft Models (11252), 1631 Vehicle Brands (11244),
             1632 Vehicle Models (11245), 1633 Vehicle Types (11246), 1634 Vehicle Fuel Types (11247).
             Aktarılan veriden okundu (06.12.2026; 48 aktif kayıt).
   Bağlantı: ReferenceID model -> marka, araç tipi -> model; OptionsID araç tipinin kullanımı (VehicleUsage seti
             23254-23258), Category kullanımın sırası.
   Yetki   : [system].[EntityFormID]('Operations', Types); fonksiyon bu dosyada altı satırla yeniden tanımlanır
             (047'nin listesi + Operations). Genel ('Operations', 0) satırı yoktur: türsüz istek kapalıdır.
             Liste ve tek kayıt Read (10444) ister.
   Sayılar : [operation].[GetEntityTypeCounts] 'Operations' dalı (Type = Types). [system].[GetEntityTypeCounts]
             bütün operation tablolarını oraya devredecek şekilde yeniden tanımlanır (007'deki tanımla aynı +
             operation listesi; 007 de aynı biçimde güncellendi).
   Adlar   : [Name] / [Hint] çok dilli JSON'dur ({"names":[{"code":"EN","name":".."}]}).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* [system].[EntityFormID]: 047'deki sabit liste + Operations satırları (06.12.2026). En yüksek numaralı tanım
   geçerlidir; HVTests TestFormPagesContract listeyi bu dosyadan okur. */
-- EntityFormID: tek tanımı R001_system_entityformid.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Modül dashboard'u için: tablonun türlere göre aktif kayıt sayıları. Türü olmayan tabloda Type = 0 döner. */
-- system.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Operasyon sözlüğünün türleri: tür = form kaydının Lines değeri ([system].[System], Type 1013). Liste, sayılar,
   yetki ve kurallar bu eşlemeyi kullanır; yeni bir sözlük türü için buraya ve EntityFormID listesine satır eklenir.
     ParentType: ReferenceID alanının gösterdiği tür (model -> marka, araç tipi -> model); 0 ise bağlantı yok.
     PaxRange  : 1 ise Lines / Order en az / en çok kişi sayısıdır (aktarılan veride VITO 1-5, MIDI 14-22 ...);
                 0 ise Lines / Order yalnızca sıra numarasıdır.
     GroupNo   : formların grubu ([Group]; 1610 Flight Operation, 1630 Transfer Operation). */
CREATE OR ALTER FUNCTION [operation].[OperationTypes]()
RETURNS TABLE
AS
RETURN
    SELECT V.[Types], V.[ParentType], V.[PaxRange], V.[GroupNo]
    FROM   (VALUES (1611,    0, 0, 1610),    -- Aircraft Brands  (form 11251)
                   (1612, 1611, 0, 1610),    -- Aircraft Models  (form 11252): marka
                   (1631,    0, 0, 1630),    -- Vehicle Brands   (form 11244)
                   (1632, 1631, 1, 1630),    -- Vehicle Models   (form 11245): marka
                   (1633, 1632, 1, 1630),    -- Vehicle Types    (form 11246): model; kullanım OptionsID
                   (1634,    0, 0, 1630)     -- Vehicle Fuel Types (form 11247)
           ) AS V ([Types], [ParentType], [PaxRange], [GroupNo]);
GO

/* Modül dashboard'u: türe ([Type] = Types) göre aktif kayıt sayısı. Persons için ekran (View) başına sayı
   (019_operation_persons.sql'deki tanım korunur). Yetki istenmez (kart yetkisiz kullanıcıda zaten açılmaz).
   Bilinmeyen tablo için boş sonuç döner; [system].[GetEntityTypeCounts] operation tablolarını buraya devreder. */
-- operation.GetEntityTypeCounts: tek tanımı R002_entity_type_counts.sql dosyasındadır (tüm numaralı script'lerden sonra çalışır).

/* Aktif kayıtlar. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü. Adlar İngilizce ve @Language dilinde gelir.
   @Types      : sözlük türü ([operation].[OperationTypes]); yetki o türün formundan istenir.
   @ReferenceID: üst kayıt (ör. bir markanın modelleri).
   ReferenceName üst kaydın adı, UsageText araç tipinin kullanımı (VehicleUsage seti), ikisi de @Language dilinde
   (yoksa İngilizce). */
CREATE OR ALTER PROCEDURE [operation].[GetOperationsList]
(
    @UserId      int,
    @Language    varchar(3) = 'EN',
    @Types       int        = 0,
    @ReferenceID int        = 0,
    @Status      smallint   = -1
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Types = IIF(ISNULL(@Types, 0) < 0, 0, ISNULL(@Types, 0));

    DECLARE @FormID int = [system].[EntityFormID]('Operations', @Types);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[OperationID], C.[Types], C.[Code], C.[ReferenceID],
           ISNULL(NULLIF(R.TextUser, N''), R.TextEN) AS [ReferenceName],
           C.[OptionsID], ISNULL(NULLIF(U.TextUser, N''), U.TextEN) AS [UsageText],
           C.[Lines], C.[Order], C.[GroupCode], C.[AlterCode], C.[Category], C.[Level], C.[Status], C.[IconID],
           N.TextEN AS NameEN, N.TextUser AS NameUser
    FROM   [operation].[Operations] AS C
           CROSS APPLY [system].[CaptionTexts](C.[Name], @Language) AS N
           LEFT JOIN [operation].[Operations] AS P
                  ON  P.[OperationID] = C.[ReferenceID]
                  AND P.[Active]      = 1
           OUTER APPLY [system].[CaptionTexts](P.[Name], @Language) AS R
           LEFT JOIN [system].[Captions] AS L
                  ON  L.[CaptionID] = C.[OptionsID]
           OUTER APPLY [system].[CaptionTexts](L.[CaptionName], @Language) AS U
    WHERE  C.[Active] = 1
    AND    (@Types = 0 OR C.[Types] = @Types)
    AND    (ISNULL(@ReferenceID, 0) <= 0 OR C.[ReferenceID] = @ReferenceID)
    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    ORDER BY N.TextEN, C.[OperationID]
    OPTION (RECOMPILE);
END
GO

/* Tek kaydın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez.
   Yetki kaydın türünün (Types) formuna göre denetlenir. */
CREATE OR ALTER PROCEDURE [operation].[GetOperationsItem]
(
    @UserId      int,
    @OperationID int,
    @Language    varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowType int = ISNULL((SELECT C.[Types]
                                   FROM   [operation].[Operations] AS C
                                   WHERE  C.[OperationID] = @OperationID
                                   AND    C.[Active] = 1), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Operations', @RowType);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[OperationID], C.[Types], C.[Code], C.[GroupCode], C.[AlterCode], C.[Notes], C.[Details],
           C.[Group], C.[Lines], C.[Order], C.[TruvaID], C.[ReferenceID], C.[OptionsID], C.[DateFrom],
           C.[DateTo], C.[Category], C.[Level], C.[Status], C.[IconID],
           N.TextEN AS NameEN, N.TextTR AS NameTR, N.TextUser AS NameUser,
           H.TextEN AS HintEN, H.TextTR AS HintTR, H.TextUser AS HintUser,
           C.[Name] AS NamesJson, C.[Hint] AS HintsJson,
           C.[CreatedBy], C.[CreatedTerminal], C.[CreatedAt], C.[UpdatedBy], C.[UpdatedTerminal], C.[UpdatedAt]
    FROM   [operation].[Operations] AS C
           CROSS APPLY [system].[CaptionTexts](C.[Name], @Language) AS N
           CROSS APPLY [system].[CaptionTexts](C.[Hint], @Language) AS H
    WHERE  C.[OperationID] = @OperationID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın türünün (Types) formu (Create 10443, Update 10442,
   Delete 10441); tür güncelleme ve silmede kayıttan gelir.
   - Tür [operation].[OperationTypes] listesinde olmalıdır (400) ve sonradan değiştirilemez (422).
   - Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
     dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz (@NamesJson / @HintsJson: dil detayları).
   - İngilizce ad zorunludur. Kod (boş değilse), İngilizce ad ve (boş değilse) Türkçe ad aynı türdeki aktif
     kayıtlar arasında tekildir (409).
   - ReferenceID: türün üst türü varsa (model -> marka, araç tipi -> model) 0 ya da o türde aktif bir kayıt
     olmalıdır (400); denetim yalnızca değer değiştiğinde yapılır (aktarılan veride geçersiz bağlantı var:
     10028 DORUK). Üst türü olmayan türde 0 yazılır.
   - OptionsID yalnızca araç tiplerinde (1633) kullanılır: 0 ya da VehicleUsage setinin bir öğesi (400);
     Category kullanımın sırası olarak yazılır (aktarılan veride 23254 Normal -> 1 ... 23258 Other -> 5).
     Diğer türlerde 0 yazılır.
   - Kişi aralığı olan türlerde (1632, 1633) Lines en az, Order en çok kişidir: ikisi de > 0 ise Order, Lines'tan
     küçük olamaz (400).
   - DateFrom ve DateTo birlikte verilmişse DateTo, DateFrom'dan önce olamaz (400).
   - [Group] yeni kayıtta türün form grubudur (1610 / 1630), gönderilen değer yok sayılır; sonra değişmez.
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır.
   - DELETE kaydı silinmiş işaretler (Active = 9). Aktif bir alt kayıt (ReferenceID) ya da araç
     ([operation].[Vehicles] BrandID / ModelID / TypeID / FuelID) bağlıysa silinmez (409).
   - Yeni numara [operation].[OperationID] sequence'inden alınır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [operation].[CrudOperations]
(
    @OperationID  int,
    @Language     varchar(3),
    @NameEN       nvarchar(max),
    @NameTR       nvarchar(max),
    @NameUser     nvarchar(max),
    @HintEN       nvarchar(max),
    @HintTR       nvarchar(max),
    @HintUser     nvarchar(max),
    -- Dil detayları: [{"code":"DE","name":".."}, ...]; NULL = diğer dillere dokunulmaz.
    @NamesJson    nvarchar(max) = NULL,
    @HintsJson    nvarchar(max) = NULL,
    @Types        int,
    @Code         nvarchar(10),
    @GroupCode    nvarchar(20),
    @AlterCode    nvarchar(20),
    @Notes        nvarchar(240),
    @Details      nvarchar(4000),
    @Group        smallint      = NULL,
    @Lines        smallint,
    @Order        smallint,
    @TruvaID      int,
    @ReferenceID  int,
    @OptionsID    int,
    @DateFrom     date,
    @DateTo       date,
    @Category     tinyint,
    @Level        tinyint,
    @Status       tinyint,
    @IconID       int,
    @UserId       int,
    @UserTerminal nvarchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @NameJson   nvarchar(max);
    DECLARE @HintJson   nvarchar(max);
    DECLARE @Found      bit = 0;
    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @RowType    int;
    DECLARE @RowRef     int;
    DECLARE @RowGroup   smallint;
    DECLARE @ParentType int;
    DECLARE @PaxRange   bit;
    DECLARE @GroupNo    smallint;
    -- Gönderilen tür: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).
    DECLARE @TypeIn     int = @Types;

    SET @Language = UPPER(ISNULL(@Language, 'EN'));

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            SET @NameEN = LTRIM(RTRIM(ISNULL(@NameEN, N'')));
            SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));
            SET @Code   = LTRIM(RTRIM(ISNULL(@Code, N'')));

            IF @NameEN = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';

            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom
                EXECUTE [system].[RaiseError] 400, 0, N'The end date cannot be earlier than the start date.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır.
            SELECT @Types       = ISNULL(@Types, 0),
                   @GroupCode   = LTRIM(RTRIM(ISNULL(@GroupCode, N''))),
                   @AlterCode   = LTRIM(RTRIM(ISNULL(@AlterCode, N''))),
                   @Notes       = ISNULL(@Notes, N''),
                   @Details     = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), N''), N'{}'),
                   @Lines       = ISNULL(@Lines, 0),
                   @Order       = ISNULL(@Order, 0),
                   @TruvaID     = ISNULL(@TruvaID, 0),
                   @ReferenceID = IIF(ISNULL(@ReferenceID, 0) < 0, 0, ISNULL(@ReferenceID, 0)),
                   @OptionsID   = IIF(ISNULL(@OptionsID, 0) < 0, 0, ISNULL(@OptionsID, 0)),
                   @Category    = ISNULL(@Category, 1),
                   @Level       = ISNULL(@Level, 1),
                   @Status      = ISNULL(@Status, 1),
                   @IconID      = ISNULL(@IconID, 188);
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @RowType  = C.[Types],
                   @RowRef   = C.[ReferenceID],
                   @RowGroup = C.[Group],
                   @NameJson = C.[Name],
                   @HintJson = C.[Hint]
            FROM   [operation].[Operations] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[OperationID] = @OperationID
            AND    C.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @Request = 'UPDATE' AND ISNULL(@TypeIn, @RowType) <> @RowType
                EXECUTE [system].[RaiseError] 422, 0, N'The type of a record cannot be changed.';

            SET @Types = @RowType;
        END;

        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).
        SET @FormID = [system].[EntityFormID]('Operations', ISNULL(@Types, 0));
        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            SELECT @ParentType = T.[ParentType],
                   @PaxRange   = T.[PaxRange],
                   @GroupNo    = T.[GroupNo]
            FROM   [operation].[OperationTypes]() AS T
            WHERE  T.[Types] = @Types;

            IF @GroupNo IS NULL
                EXECUTE [system].[RaiseError] 400, 0, N'The type is not valid.';

            -- Üst kayıt: türün üst türü yoksa bağlantı yazılmaz; varsa değişen değer o türde aktif bir kayıt olmalı.
            IF @ParentType = 0
                SET @ReferenceID = 0;
            ELSE IF @ReferenceID > 0
                AND (@Request = 'CREATE' OR @ReferenceID <> @RowRef)
                AND NOT EXISTS (SELECT 1
                                FROM   [operation].[Operations] AS P
                                WHERE  P.[OperationID] = @ReferenceID
                                AND    P.[Types]       = @ParentType
                                AND    P.[Active]      = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The selected parent record is not valid.';

            -- Kullanım yalnızca araç tiplerinde: VehicleUsage setinin öğesi; Category kullanımın sırasıdır.
            IF @Types <> 1633
                SET @OptionsID = 0;
            ELSE IF @OptionsID > 0
            BEGIN
                SET @Category = (SELECT CAST(L.[Order] AS tinyint)
                                 FROM   [system].[Captions] AS L
                                 WHERE  L.[CaptionID] = @OptionsID
                                 AND    L.[Active]    = 1
                                 AND    N',' + REPLACE(L.[LabelSets], N' ', N'') + N',' LIKE N'%,VehicleUsage,%');
                IF @Category IS NULL
                    EXECUTE [system].[RaiseError] 400, 0, N'The selected usage is not valid.';
            END;

            IF @PaxRange = 1 AND @Lines > 0 AND @Order > 0 AND @Order < @Lines
                EXECUTE [system].[RaiseError] 400, 0, N'The maximum pax cannot be less than the minimum pax.';

            -- Grup türün form grubudur (yeni kayıtta yazılır, sonra değişmez).
            SET @Group = IIF(@Request = 'CREATE', @GroupNo, @RowGroup);

            -- Kod (boş değilse) ve adlar (İngilizce, boş değilse Türkçe) aynı türdeki aktif kayıtlar arasında
            -- tekildir. HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı kodu ya da adı ekleyemez.
            IF @Code <> N''
            AND EXISTS (SELECT 1
                        FROM   [operation].[Operations] AS C WITH (UPDLOCK, HOLDLOCK)
                        WHERE  C.[Active] = 1
                        AND    C.[Types]  = @Types
                        AND    C.[Code]   = @Code
                        AND    (@Request = 'CREATE' OR C.[OperationID] <> @OperationID))
                EXECUTE [system].[RaiseError] 409, 0, N'The code is already in use for this type.';

            IF EXISTS (SELECT 1
                       FROM   [operation].[Operations] AS C WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](C.[Name], 'TR') AS N
                       WHERE  C.[Active] = 1
                       AND    C.[Types]  = @Types
                       AND    (@Request = 'CREATE' OR C.[OperationID] <> @OperationID)
                       AND    (N.TextEN = @NameEN OR (@NameTR <> N'' AND N.TextTR = @NameTR)))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use for this type.';

            -- Dil detayları formundan gelen diğer dillerin metinleri tek seferde işlenir. Ardından
            -- İngilizce ve Türkçe (ve kullanıcının dili) formdaki kendi alanlarından yazılır: onlar önceliklidir.
            IF @NamesJson IS NOT NULL
                SET @NameJson = [system].[MergeCaptionTexts](@NameJson, @NamesJson);
            IF @HintsJson IS NOT NULL
                SET @HintJson = [system].[MergeCaptionTexts](@HintJson, @HintsJson);

            SET @NameJson = [system].[SetCaptionText](@NameJson, 'EN', @NameEN);
            SET @NameJson = [system].[SetCaptionText](@NameJson, 'TR', @NameTR);
            SET @HintJson = [system].[SetCaptionText](@HintJson, 'EN', @HintEN);
            SET @HintJson = [system].[SetCaptionText](@HintJson, 'TR', @HintTR);

            IF @Language NOT IN ('EN', 'TR')
            BEGIN
                SET @NameJson = [system].[SetCaptionText](@NameJson, @Language, @NameUser);
                SET @HintJson = [system].[SetCaptionText](@HintJson, @Language, @HintUser);
            END;
        END
        ELSE
        BEGIN
            -- Bağlı kayıt varken silinmez.
            IF EXISTS (SELECT 1
                       FROM   [operation].[Operations] AS C
                       WHERE  C.[ReferenceID] = @OperationID
                       AND    C.[Active] = 1)
            OR EXISTS (SELECT 1
                       FROM   [operation].[Vehicles] AS V
                       WHERE  V.[Active] = 1
                       AND    @OperationID IN (V.[BrandID], V.[ModelID], V.[TypeID], V.[FuelID]))
                EXECUTE [system].[RaiseError] 409, 0, N'The record is in use and cannot be deleted.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @OperationID = NEXT VALUE FOR [operation].[OperationID];

            INSERT INTO [operation].[Operations]
                ([OperationID], [Types], [Code], [Name], [Hint], [GroupCode], [AlterCode], [Notes], [Details],
                 [Group], [Lines], [Order], [TruvaID], [ReferenceID], [OptionsID], [DateFrom], [DateTo],
                 [Category], [Level], [Status], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@OperationID, @Types, @Code, @NameJson, @HintJson, @GroupCode, @AlterCode, @Notes, @Details,
                 @Group, @Lines, @Order, @TruvaID, @ReferenceID, @OptionsID, @DateFrom, @DateTo,
                 @Category, @Level, @Status, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [operation].[Operations]
            SET    [Code]            = @Code,
                   [Name]            = @NameJson,
                   [Hint]            = @HintJson,
                   [GroupCode]       = @GroupCode,
                   [AlterCode]       = @AlterCode,
                   [Notes]           = @Notes,
                   [Details]         = @Details,
                   [Lines]           = @Lines,
                   [Order]           = @Order,
                   [TruvaID]         = @TruvaID,
                   [ReferenceID]     = @ReferenceID,
                   [OptionsID]       = @OptionsID,
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [OperationID] = @OperationID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [operation].[Operations]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [OperationID] = @OperationID
            AND    [Active] = 1;
        END;

        COMMIT TRANSACTION;

        SELECT @OperationID AS ItemID, 1 AS RequestResult;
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

/* Kontrol: türlere göre kayıt sayıları ve yetki eşlemesi (beklenen formlar 11251, 11252, 11244, 11245, 11246,
   11247; 1630 = 0: bilinmeyen tür). */
SELECT T.[Types], [system].[EntityFormID]('Operations', T.[Types]) AS [FormID],
       (SELECT COUNT(*) FROM [operation].[Operations] AS C WHERE C.[Types] = T.[Types] AND C.[Active] = 1) AS [Records]
FROM   (SELECT [Types] FROM [operation].[OperationTypes]() UNION ALL SELECT 1630) AS T
ORDER BY T.[Types];
GO
