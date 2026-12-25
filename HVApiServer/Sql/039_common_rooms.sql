/* ============================================================================
   HappyVerse - [common].[Rooms]: otellerin oda tanımları (temel oda tanımı; 05.12.2026)
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-019 script'leri çalışmış olmalıdır.

   Yordamlar: GetRoomsList, GetRoomsItem, CrudRooms. Kayıt sayısı: 007 GetEntityTypeCounts ('Rooms').
   Anahtar : [RoomID]; yeni numara [common].[RoomID] sequence'inden alınır.
   Yetki   : form numarası [system].[EntityForms] tablosundaki ('Rooms', 0) satırından gelir (Hotel Rooms
             10184; başlangıç satırı bu dosyanın sonunda eklenir). Liste ve tek kayıt Read (10444) ister.
   Adlar   : [RoomName] / [RoomHint] çok dilli JSON'dur ({"names":[{"code":"EN","name":".."}]}).
   Kurallar: eski [tscommon].[tspCrudRooms] yordamının temel kuralları taşındı (kullanıcı kararları
             2026-07 .. 2026-11, o yordamın açıklamalarından):
             - Oda kodu = RoomID: yeni oda oluşurken bir kez verilir, gelen kod yok sayılır, sonra değişmez.
               Aktarılan eski odaların kodları (DBL, FAM ...) olduğu gibi kalır.
             - Sıra: aynı otelin normal odaları (Order < 90, aktif, Status = 1) her yazmadan sonra 1..N
               ardışık numaralanır; 90 ve üstü (taslak / özel) dokunulmaz. Yeni oda sıra verilmezse en sona.
             - Yeni odada boş gelen alanlar: Category 100508 Standard Room (Commons 1152), View oda adından
               (Land / Side + Sea / Sea / Garden / Pool / Side) yoksa 100592 Land View (Commons 1177),
               Duration 14170 Daily, Allotment 14203 Standard, Children 21922 Age Descending,
               Building 100579 Main Building (Commons 1175), bebek yaşı otelin diğer odalarından.
             - Alter / Group / Hotel kodu boşsa sıra yazılır; BaseCode boşsa ya da aynı otelde bir odanın
               koduna denk gelmiyorsa odanın kendi kodu yazılır (fiyat türetmesinin anahtarı).
             - Standart yatak = en az yetişkin (AdultMin > 0 ise).
             - Single oda (AdultMax = 1): Details.Adults içindeki tek yetişkin çarpanı 1 ise 1,5 yazılır.
             - Güncellemede Category / View / Building 0 ya da NULL gelirse kayıttaki değer korunur.
             - Oda yazıldıktan sonra kişi kombinasyonları üretilir ([common].[SetRoomPaxes], 041).
             - Bir kontratta açık olan oda silinemez (409; [contract].[ContractRooms], Sql\096).
             Taşınmayanlar (ayrı adım): çocuk yaş bantlarının onarımı, rezervasyonda kullanılan odanın
             silinmemesi (rezervasyon tabloları yeni sistemde henüz yok).
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Aktif odalar, otel ve sıraya göre. Süzgeçler: <= 0 ise tümü; @Status < 0 ise tümü.
   Adlar İngilizce ve @Language dilinde gelir; oda tipi ve manzara adları @Language dilinde.
   Sayfalama (isteğe bağlı; gönderilmezse tüm kayıtlar döner):
     @Search   : oda adında (İngilizce / kullanıcı dili), oda kodunda ya da otel adında geçen parça.
     @SortBy   : Hotel (varsayılan: otel, sıra), Name, Code, Id; başına '-' azalan sıra.
     @Page     : 1'den başlar. @PageSize: boş ya da <= 0 ise sayfalama yok; en çok 500.
   TotalCount: süzgeçlere uyan toplam kayıt sayısı (API bunu "total" olarak ayırır). */
CREATE OR ALTER PROCEDURE [common].[GetRoomsList]
(
    @UserId     int,
    @Language   varchar(3),
    @HotelID    int      = 0,
    @CategoryID int      = 0,
    @Status     smallint = -1,
    @Search     nvarchar(100) = NULL,
    @SortBy     varchar(20)   = NULL,
    @Page       int           = NULL,
    @PageSize   int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Rooms', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, NULL, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(@Size IS NULL OR ISNULL(@Page, 1) < 1, 0, CAST(@Page - 1 AS bigint) * @Size);
    DECLARE @Sort varchar(20) = UPPER(LTRIM(RTRIM(ISNULL(@SortBy, ''))));
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    SELECT C.[RoomID], C.[HotelID], HN.TextEN AS [HotelName], C.[RoomCode], C.[Order], C.[CategoryID],
           ISNULL(NULLIF(CT.TextUser, N''), CT.TextEN) AS [CategoryText], C.[ViewID],
           ISNULL(NULLIF(VT.TextUser, N''), VT.TextEN) AS [ViewText], C.[AdultMin], C.[AdultMax],
           C.[ChildMax], C.[InfantMax], C.[MaxPax], C.[RoomCount], C.[Level], C.[Status], C.[IconID],
           N.TextEN AS NameEN, N.TextUser AS NameUser,
           COUNT(*) OVER () AS [TotalCount]
    FROM   [common].[Rooms] AS C
           CROSS APPLY [system].[CaptionTexts](C.[RoomName], @Language) AS N
           LEFT JOIN [common].[Hotels] AS H
                  ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           LEFT JOIN [system].[Commons] AS CC
                  ON CC.[CommonID] = C.[CategoryID]
           OUTER APPLY [system].[CaptionTexts](CC.[CommonName], @Language) AS CT
           LEFT JOIN [system].[Commons] AS VC
                  ON VC.[CommonID] = C.[ViewID]
           OUTER APPLY [system].[CaptionTexts](VC.[CommonName], @Language) AS VT
    WHERE  C.[Active] = 1
    AND    (ISNULL(@HotelID, 0) <= 0 OR C.[HotelID] = @HotelID)
    AND    (ISNULL(@CategoryID, 0) <= 0 OR C.[CategoryID] = @CategoryID)
    AND    (ISNULL(@Status, -1) < 0 OR C.[Status] = @Status)
    AND    (@Like IS NULL OR N.TextEN LIKE @Like ESCAPE N'\' OR N.TextUser LIKE @Like ESCAPE N'\'
            OR C.[RoomCode] LIKE @Like ESCAPE N'\' OR HN.TextEN LIKE @Like ESCAPE N'\')
    ORDER BY CASE WHEN @Sort = 'NAME' THEN N.TextEN END,
             CASE WHEN @Sort = '-NAME' THEN N.TextEN END DESC,
             CASE WHEN @Sort = 'CODE' THEN C.[RoomCode] END,
             CASE WHEN @Sort = '-CODE' THEN C.[RoomCode] END DESC,
             CASE WHEN @Sort = 'ID' THEN C.[RoomID] END,
             CASE WHEN @Sort = '-ID' THEN C.[RoomID] END DESC,
             CASE WHEN @Sort = '-HOTEL' THEN HN.TextEN END DESC,
             HN.TextEN, C.[HotelID], C.[Order], C.[RoomID]
    OFFSET @Skip ROWS FETCH NEXT ISNULL(@Size, 2147483647) ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Tek odanın tüm alanları (giriş formu). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [common].[GetRoomsItem]
(
    @UserId   int,
    @RoomID   int,
    @Language varchar(3)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Rooms', 0);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT C.[RoomID], C.[HotelID], C.[RoomCode], C.[Details], C.[Features], C.[Mappings], C.[Notes],
           C.[Order], C.[CategoryID], C.[ViewID], C.[AllotmentID], C.[PricingID], C.[DurationID],
           C.[ChildrenID], C.[BuildingID], C.[SellingID], C.[BaseID], C.[GroupID], C.[CommonID], C.[GiataCode],
           C.[AlterCode], C.[GroupCode], C.[HotelCode], C.[BaseCode], C.[BaseValues], C.[TruvaID],
           C.[ReferenceID], C.[RateMin], C.[RateMax], C.[InfantAge], C.[ChildAge], C.[ChildAges],
           C.[RoomCount], C.[BedRooms], C.[StandartBed], C.[AdultMin], C.[AdultMax], C.[ChildMin],
           C.[ChildMax], C.[InfantMin], C.[InfantMax], C.[InfantSts], C.[TotalBed], C.[CalcAdult],
           C.[CalcChild], C.[Adult], C.[Child], C.[MinPax], C.[MaxPax], C.[RoomMin], C.[RoomMax],
           C.[Forecast], C.[OneMale], C.[TwoMale], C.[Category], C.[Level], C.[Status], C.[IsBase],
           C.[IsCommon], C.[IsDefault], C.[IsSpecial], C.[IconID],
           N.TextEN AS NameEN, N.TextTR AS NameTR, N.TextUser AS NameUser, H.TextEN AS HintEN,
           H.TextTR AS HintTR, H.TextUser AS HintUser, C.[RoomName] AS NamesJson, C.[RoomHint] AS HintsJson,
           CONVERT(bigint, C.[Version]) AS [RowVersion], C.[CreatedBy], C.[CreatedTerminal], C.[CreatedAt], C.[UpdatedBy], C.[UpdatedTerminal],
           C.[UpdatedAt]
    FROM   [common].[Rooms] AS C
           CROSS APPLY [system].[CaptionTexts](C.[RoomName], @Language) AS N
           CROSS APPLY [system].[CaptionTexts](C.[RoomHint], @Language) AS H
    WHERE  C.[RoomID] = @RoomID
    AND    C.[Active] = 1;
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: Rooms formu (Create 10443, Update 10442, Delete 10441).
   - Metinler dil dil alınır ve JSON'a sunucuda işlenir: İngilizce ve Türkçe her zaman, @Language bunların
     dışındaysa o dil de yazılır; diğer dillerin metnine dokunulmaz (@NamesJson / @HintsJson: dil detayları).
   - Otel zorunludur ve aktif bir otel olmalıdır (400); odanın oteli sonradan değiştirilemez (422).
   - İngilizce ad zorunludur. İngilizce ad ve (boş değilse) Türkçe ad aynı otelin aktif odaları arasında
     tekildir (409); güncellemede yalnızca değişen ad denetlenir.
   - Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla yazılır; diğer kurallar dosya başında.
   - DELETE kaydı silinmiş işaretler (Active = 9).
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [common].[CrudRooms]
(
    @RoomID       int,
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
    @HotelID      int,
    @RoomCode     nvarchar(20),
    @Details      varchar(max),
    @Features     varchar(4000),
    @Mappings     varchar(8000),
    @Notes        nvarchar(200),
    @Order        smallint,
    @CategoryID   int,
    @ViewID       int,
    @AllotmentID  int,
    @PricingID    int,
    @DurationID   int,
    @ChildrenID   int,
    @BuildingID   int,
    @SellingID    int,
    @BaseID       int,
    @GroupID      int,
    @CommonID     int,
    @GiataCode    varchar(14),
    @AlterCode    varchar(20),
    @GroupCode    nvarchar(20),
    @HotelCode    varchar(14),
    @BaseCode     varchar(14),
    @BaseValues   varchar(20),
    @TruvaID      int,
    @ReferenceID  int,
    @RateMin      numeric(15, 2),
    @RateMax      numeric(15, 2),
    @InfantAge    numeric(6, 2),
    @ChildAge     numeric(6, 2),
    @ChildAges    tinyint,
    @RoomCount    smallint,
    @BedRooms     tinyint,
    @StandartBed  tinyint,
    @AdultMin     tinyint,
    @AdultMax     tinyint,
    @ChildMin     tinyint,
    @ChildMax     tinyint,
    @InfantMin    tinyint,
    @InfantMax    tinyint,
    @InfantSts    tinyint,
    @TotalBed     tinyint,
    @CalcAdult    tinyint,
    @CalcChild    tinyint,
    @Adult        tinyint,
    @Child        tinyint,
    @MinPax       tinyint,
    @MaxPax       tinyint,
    @RoomMin      tinyint,
    @RoomMax      tinyint,
    @Forecast     tinyint,
    @OneMale      tinyint,
    @TwoMale      tinyint,
    @Category     tinyint,
    @Level        tinyint,
    @Status       tinyint,
    @IsBase       tinyint,
    @IsCommon     tinyint,
    @IsDefault    tinyint,
    @IsSpecial    tinyint,
    @IconID       int,
    -- Eşzamanlı düzenleme: kaydın okunduğu andaki sürüm (GetRoomsItem RowVersion = [Version]). Kayıt arada
    -- başka bir oturumda değiştiyse güncelleme ve silme yapılmaz (409). NULL ise denetlenmez.
    @RowVersion   bigint = NULL,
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
    DECLARE @CurrentVer bigint;
    DECLARE @FormID     int = [system].[EntityFormID]('Rooms', 0);
    DECLARE @RowHotel   int;
    DECLARE @OrderOld   smallint;
    DECLARE @RowCode    nvarchar(20);
    DECLARE @RowCat     int;
    DECLARE @RowView    int;
    DECLARE @RowBuild   int;
    DECLARE @HotelIn    int = @HotelID;
    DECLARE @OrderIn    smallint = @Order;
    DECLARE @SingleKey  int;
    DECLARE @OldEN      nvarchar(max) = N'';
    DECLARE @OldTR      nvarchar(max) = N'';
    -- Sırası 90 ve üstü olan odalar (taslak / özel) yeniden numaralanmaz.
    DECLARE @SentinelOrder smallint = 90;

    SET @Language = UPPER(@Language);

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
            SET @NameEN = LTRIM(RTRIM(ISNULL(@NameEN, N'')));
            SET @NameTR = LTRIM(RTRIM(ISNULL(@NameTR, N'')));

            IF @NameEN = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The English name is required.';

            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL).
            SELECT @Details     = ISNULL(NULLIF(LTRIM(RTRIM(@Details)), ''), '{}'),
                   @Features    = ISNULL(NULLIF(LTRIM(RTRIM(@Features)), ''), '{}'),
                   @Mappings    = ISNULL(@Mappings, ''),
                   @Notes       = ISNULL(@Notes, N''),
                   @AllotmentID = ISNULL(@AllotmentID, 0),
                   @PricingID   = ISNULL(@PricingID, 0),
                   @DurationID  = ISNULL(@DurationID, 0),
                   @ChildrenID  = ISNULL(@ChildrenID, 0),
                   @SellingID   = ISNULL(@SellingID, 0),
                   @BaseID      = ISNULL(@BaseID, 0),
                   @GroupID     = ISNULL(@GroupID, 0),
                   @CommonID    = ISNULL(@CommonID, 0),
                   @GiataCode   = LTRIM(RTRIM(ISNULL(@GiataCode, ''))),
                   @AlterCode   = LTRIM(RTRIM(ISNULL(@AlterCode, ''))),
                   @GroupCode   = LTRIM(RTRIM(ISNULL(@GroupCode, N''))),
                   @HotelCode   = LTRIM(RTRIM(ISNULL(@HotelCode, ''))),
                   @BaseCode    = LTRIM(RTRIM(ISNULL(@BaseCode, ''))),
                   @BaseValues  = ISNULL(@BaseValues, ''),
                   @TruvaID     = ISNULL(@TruvaID, 0),
                   @ReferenceID = ISNULL(@ReferenceID, 0),
                   @RateMin     = ISNULL(@RateMin, 0),
                   @RateMax     = ISNULL(@RateMax, 0),
                   @InfantAge   = ISNULL(@InfantAge, 0),
                   @ChildAge    = ISNULL(@ChildAge, 0),
                   @ChildAges   = ISNULL(@ChildAges, 0),
                   @RoomCount   = ISNULL(@RoomCount, 0),
                   @BedRooms    = ISNULL(@BedRooms, 0),
                   @StandartBed = ISNULL(@StandartBed, 0),
                   @AdultMin    = ISNULL(@AdultMin, 0),
                   @AdultMax    = ISNULL(@AdultMax, 0),
                   @ChildMin    = ISNULL(@ChildMin, 0),
                   @ChildMax    = ISNULL(@ChildMax, 0),
                   @InfantMin   = ISNULL(@InfantMin, 0),
                   @InfantMax   = ISNULL(@InfantMax, 0),
                   @InfantSts   = ISNULL(@InfantSts, 0),
                   @TotalBed    = ISNULL(@TotalBed, 0),
                   @CalcAdult   = ISNULL(@CalcAdult, 0),
                   @CalcChild   = ISNULL(@CalcChild, 0),
                   @Adult       = ISNULL(@Adult, 0),
                   @Child       = ISNULL(@Child, 0),
                   @MinPax      = ISNULL(@MinPax, 0),
                   @MaxPax      = ISNULL(@MaxPax, 0),
                   @RoomMin     = ISNULL(@RoomMin, 0),
                   @RoomMax     = ISNULL(@RoomMax, 0),
                   @Forecast    = ISNULL(@Forecast, 0),
                   @OneMale     = ISNULL(@OneMale, 0),
                   @TwoMale     = ISNULL(@TwoMale, 0),
                   @Category    = ISNULL(@Category, 1),
                   @Level       = ISNULL(@Level, 1),
                   @Status      = ISNULL(@Status, 1),
                   @IsBase      = ISNULL(@IsBase, 0),
                   @IsCommon    = ISNULL(@IsCommon, 0),
                   @IsDefault   = ISNULL(@IsDefault, 0),
                   @IsSpecial   = ISNULL(@IsSpecial, 0),
                   @IconID      = ISNULL(@IconID, 0);

            IF ISJSON(@Details) = 0 OR ISJSON(@Features) = 0
                EXECUTE [system].[RaiseError] 400, 0, N'The room details are not valid JSON.';

            -- Standart yatak = en az yetişkin.
            IF @AdultMin > 0
                SET @StandartBed = @AdultMin;

            -- Single oda: tek yetişkin çarpanı 1 gelirse 1,5 yazılır (numeric(7,3): JSON'a üstel yazılmasın).
            IF @AdultMax = 1
            BEGIN
                SET @SingleKey = (SELECT TOP (1) CAST(A.[key] AS int)
                                  FROM   OPENJSON(@Details, N'$.Adults') AS A
                                         CROSS APPLY OPENJSON(A.[value])
                                                     WITH ([Adult] smallint, [Multi] numeric(7, 3)) AS W
                                  WHERE  W.[Adult] = 1
                                  AND    W.[Multi] = 1
                                  ORDER BY CAST(A.[key] AS int));
                IF @SingleKey IS NOT NULL
                    SET @Details = JSON_MODIFY(@Details, CONCAT(N'$.Adults[', @SingleKey, N'].Multi'),
                                               CAST(1.5 AS numeric(7, 3)));
            END;
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found    = 1,
                   @CurrentVer = CONVERT(bigint, C.[Version]),
                   @RowHotel = C.[HotelID],
                   @OrderOld = C.[Order],
                   @RowCode  = C.[RoomCode],
                   @RowCat   = C.[CategoryID],
                   @RowView  = C.[ViewID],
                   @RowBuild = C.[BuildingID],
                   @NameJson = C.[RoomName],
                   @HintJson = C.[RoomHint]
            FROM   [common].[Rooms] AS C WITH (UPDLOCK, ROWLOCK)
            WHERE  C.[RoomID] = @RoomID
            AND    C.[Active] = 1;

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            -- Eşzamanlı düzenleme: istemcinin okuduğu sürüm artık güncel değilse yazılmaz.
            IF @RowVersion IS NOT NULL AND @RowVersion <> @CurrentVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            IF @Request = 'UPDATE' AND ISNULL(NULLIF(@HotelIn, 0), @RowHotel) <> @RowHotel
                EXECUTE [system].[RaiseError] 422, 0, N'The hotel of a room cannot be changed.';

            IF @Request = 'DELETE'
               AND EXISTS (SELECT 1
                           FROM   [contract].[ContractRooms] AS X WITH (UPDLOCK, HOLDLOCK)
                                  INNER JOIN [contract].[ContractRevisions] AS V
                                          ON  V.[RevisionID] = X.[RevisionID]
                                          AND V.[Active] = 1
                                  INNER JOIN [contract].[Contracts] AS K
                                          ON  K.[ContractID] = V.[ContractID]
                                          AND K.[Active] = 1
                           WHERE  X.[RoomID] = @RoomID
                           AND    X.[Active] = 1)
                EXECUTE [system].[RaiseError] 409, 0, N'The room is used by a contract and cannot be deleted.';

            SET @HotelID = @RowHotel;

            SELECT @OldEN = ISNULL(T.TextEN, N''),
                   @OldTR = ISNULL(T.TextTR, N'')
            FROM   [system].[CaptionTexts](@NameJson, 'TR') AS T;
        END
        ELSE IF NOT EXISTS (SELECT 1
                            FROM   [common].[Hotels] AS H
                            WHERE  H.[HotelID] = ISNULL(@HotelID, 0)
                            AND    H.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The hotel is required.';

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Adlar (İngilizce, boş değilse Türkçe) aynı otelin aktif odaları arasında tekildir. Güncellemede
            -- yalnızca değişen ad denetlenir: aktarılan veride aynı otelde aynı adı taşıyan odalar var (05.12.2026:
            -- 269 İngilizce, 154 Türkçe ad grubu); adı değişmeyen bu odalar düzenlenebilmeli.
            -- HOLDLOCK: denetim ile yazma arasında başka bir oturum aynı adı ekleyemez.
            IF EXISTS (SELECT 1
                       FROM   [common].[Rooms] AS C WITH (UPDLOCK, HOLDLOCK)
                       CROSS APPLY [system].[CaptionTexts](C.[RoomName], 'TR') AS N
                       WHERE  C.[Active] = 1
                       AND    C.[HotelID] = @HotelID
                       AND    (@Request = 'CREATE' OR C.[RoomID] <> @RoomID)
                       AND    ((N.TextEN = @NameEN AND (@Request = 'CREATE' OR @NameEN <> @OldEN))
                               OR (@NameTR <> N'' AND N.TextTR = @NameTR
                                   AND (@Request = 'CREATE' OR @NameTR <> @OldTR))))
                EXECUTE [system].[RaiseError] 409, 0, N'The name is already in use for this hotel.';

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
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @RoomID   = NEXT VALUE FOR [common].[RoomID];
            -- Oda kodu = RoomID (gelen kod yok sayılır; sonradan değişmez).
            SET @RoomCode = CAST(@RoomID AS nvarchar(20));

            -- Sıra verilmezse otelin normal odalarının sonuna; yeniden numaralama aşağıda.
            IF ISNULL(@Order, 0) <= 0
                SET @Order = ISNULL((SELECT MAX(C.[Order])
                                     FROM   [common].[Rooms] AS C
                                     WHERE  C.[HotelID] = @HotelID
                                     AND    C.[Active] = 1
                                     AND    C.[Order] < @SentinelOrder), 0) + 1;

            -- Boş gelen bağlantılar için varsayılanlar (eski sistemin kararları).
            IF ISNULL(@CategoryID, 0) <= 0
                SET @CategoryID = 100508;   -- Standard Room (Commons 1152)
            IF ISNULL(@ViewID, 0) <= 0
                SET @ViewID = CASE WHEN @NameEN LIKE N'%Land%'                          THEN 100592
                                   WHEN @NameEN LIKE N'%Side%' AND @NameEN LIKE N'%Sea%' THEN 100596
                                   WHEN @NameEN LIKE N'%Sea%'                           THEN 100588
                                   WHEN @NameEN LIKE N'%Garden%'                        THEN 100601
                                   WHEN @NameEN LIKE N'%Pool%'                          THEN 100593
                                   WHEN @NameEN LIKE N'%Side%'                          THEN 100596
                                   ELSE 100592                                          -- Land View
                              END;
            IF @DurationID <= 0
                SET @DurationID = 14170;    -- Daily (DurationType)
            IF @AllotmentID <= 0
                SET @AllotmentID = 14203;   -- Standard (AllotmentType)
            IF @ChildrenID <= 0
                SET @ChildrenID = 21922;    -- Age Descending (ChildCalculation)
            IF ISNULL(@BuildingID, 0) <= 0
                SET @BuildingID = 100579;   -- Main Building (Commons 1175)
            IF @InfantAge <= 0
                SET @InfantAge = ISNULL((SELECT MAX(C.[InfantAge])
                                         FROM   [common].[Rooms] AS C
                                         WHERE  C.[HotelID] = @HotelID
                                         AND    C.[Active] = 1
                                         AND    C.[InfantAge] > 0), 0);

            -- Kardeş kodlar (kullanıcının kısaltması) boşsa sıra yazılır.
            IF @AlterCode = ''
                SET @AlterCode = CAST(@Order AS varchar(20));
            IF @GroupCode = N''
                SET @GroupCode = CAST(@Order AS nvarchar(20));
            IF @HotelCode = ''
                SET @HotelCode = CAST(@Order AS varchar(14));
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            SET @RoomCode = @RowCode;
            IF ISNULL(@Order, 0) <= 0
                SET @Order = @OrderOld;
            -- 0 / NULL gelen oda tipi, manzara ve bina kayıttaki değeri korur.
            SELECT @CategoryID = IIF(ISNULL(@CategoryID, 0) <= 0, @RowCat, @CategoryID),
                   @ViewID     = IIF(ISNULL(@ViewID, 0) <= 0, @RowView, @ViewID),
                   @BuildingID = IIF(ISNULL(@BuildingID, 0) <= 0, @RowBuild, @BuildingID);
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- BaseCode: boşsa ya da aynı otelde bir odanın koduna denk gelmiyorsa odanın kendi kodu.
            IF @BaseCode = ''
            OR (@BaseCode <> @RoomCode
                AND NOT EXISTS (SELECT 1
                                FROM   [common].[Rooms] AS C
                                WHERE  C.[HotelID] = @HotelID
                                AND    C.[Active] = 1
                                AND    LTRIM(RTRIM(C.[RoomCode])) = @BaseCode))
                SET @BaseCode = LEFT(@RoomCode, 14);
        END;

        IF @Request = 'CREATE'
        BEGIN
            INSERT INTO [common].[Rooms]
                ([RoomID], [HotelID], [RoomCode], [RoomName], [RoomHint], [Details], [Features], [Mappings],
                 [Notes], [Order], [CategoryID], [ViewID], [AllotmentID], [PricingID], [DurationID], [ChildrenID],
                 [BuildingID], [SellingID], [BaseID], [GroupID], [CommonID], [GiataCode], [AlterCode],
                 [GroupCode], [HotelCode], [BaseCode], [BaseValues], [TruvaID], [ReferenceID], [RateMin],
                 [RateMax], [InfantAge], [ChildAge], [ChildAges], [RoomCount], [BedRooms], [StandartBed],
                 [AdultMin], [AdultMax], [ChildMin], [ChildMax], [InfantMin], [InfantMax], [InfantSts],
                 [TotalBed], [CalcAdult], [CalcChild], [Adult], [Child], [MinPax], [MaxPax], [RoomMin],
                 [RoomMax], [Forecast], [OneMale], [TwoMale], [Category], [Level], [Status], [IsBase],
                 [IsCommon], [IsDefault], [IsSpecial], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@RoomID, @HotelID, @RoomCode, @NameJson, ISNULL(@HintJson, N'{}'), @Details, @Features,
                 @Mappings, @Notes, @Order, @CategoryID, @ViewID, @AllotmentID, @PricingID, @DurationID,
                 @ChildrenID, @BuildingID, @SellingID, @BaseID, @GroupID, @CommonID, @GiataCode, @AlterCode,
                 @GroupCode, @HotelCode, @BaseCode, @BaseValues, @TruvaID, @ReferenceID, @RateMin, @RateMax,
                 @InfantAge, @ChildAge, @ChildAges, @RoomCount, @BedRooms, @StandartBed, @AdultMin, @AdultMax,
                 @ChildMin, @ChildMax, @InfantMin, @InfantMax, @InfantSts, @TotalBed, @CalcAdult, @CalcChild,
                 @Adult, @Child, @MinPax, @MaxPax, @RoomMin, @RoomMax, @Forecast, @OneMale, @TwoMale,
                 @Category, @Level, @Status, @IsBase, @IsCommon, @IsDefault, @IsSpecial, @IconID, 1, @UserId,
                 @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [common].[Rooms]
            SET    [RoomName]        = @NameJson,
                   [RoomHint]        = @HintJson,
                   [Details]         = @Details,
                   [Features]        = @Features,
                   [Mappings]        = @Mappings,
                   [Notes]           = @Notes,
                   [Order]           = @Order,
                   [CategoryID]      = @CategoryID,
                   [ViewID]          = @ViewID,
                   [AllotmentID]     = @AllotmentID,
                   [PricingID]       = @PricingID,
                   [DurationID]      = @DurationID,
                   [ChildrenID]      = @ChildrenID,
                   [BuildingID]      = @BuildingID,
                   [SellingID]       = @SellingID,
                   [BaseID]          = @BaseID,
                   [GroupID]         = @GroupID,
                   [CommonID]        = @CommonID,
                   [GiataCode]       = @GiataCode,
                   [AlterCode]       = @AlterCode,
                   [GroupCode]       = @GroupCode,
                   [HotelCode]       = @HotelCode,
                   [BaseCode]        = @BaseCode,
                   [BaseValues]      = @BaseValues,
                   [TruvaID]         = @TruvaID,
                   [ReferenceID]     = @ReferenceID,
                   [RateMin]         = @RateMin,
                   [RateMax]         = @RateMax,
                   [InfantAge]       = @InfantAge,
                   [ChildAge]        = @ChildAge,
                   [ChildAges]       = @ChildAges,
                   [RoomCount]       = @RoomCount,
                   [BedRooms]        = @BedRooms,
                   [StandartBed]     = @StandartBed,
                   [AdultMin]        = @AdultMin,
                   [AdultMax]        = @AdultMax,
                   [ChildMin]        = @ChildMin,
                   [ChildMax]        = @ChildMax,
                   [InfantMin]       = @InfantMin,
                   [InfantMax]       = @InfantMax,
                   [InfantSts]       = @InfantSts,
                   [TotalBed]        = @TotalBed,
                   [CalcAdult]       = @CalcAdult,
                   [CalcChild]       = @CalcChild,
                   [Adult]           = @Adult,
                   [Child]           = @Child,
                   [MinPax]          = @MinPax,
                   [MaxPax]          = @MaxPax,
                   [RoomMin]         = @RoomMin,
                   [RoomMax]         = @RoomMax,
                   [Forecast]        = @Forecast,
                   [OneMale]         = @OneMale,
                   [TwoMale]         = @TwoMale,
                   [Category]        = @Category,
                   [Level]           = @Level,
                   [Status]          = @Status,
                   [IsBase]          = @IsBase,
                   [IsCommon]        = @IsCommon,
                   [IsDefault]       = @IsDefault,
                   [IsSpecial]       = @IsSpecial,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [RoomID] = @RoomID
            AND    [Active] = 1;
        END
        ELSE
        BEGIN
            UPDATE [common].[Rooms]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [RoomID] = @RoomID
            AND    [Active] = 1;
        END;

        -- Sıra: otelin normal odaları (Order < 90, aktif, Status = 1) mevcut sırayla 1..N. Aynı sırada iki oda
        -- varsa yazılan oda, sırasını küçülttüyse öne, büyüttüyse arkaya geçer ("2 nolu oda için 1 yazıyorum,
        -- 1. oda 2 olmalı"). Değeri değişmeyen satır güncellenmez (temporal geçmiş şişmesin).
        WITH Ranked AS
        (
            SELECT C.[RoomID], C.[Order],
                   CAST(ROW_NUMBER() OVER (ORDER BY C.[Order],
                                                    CASE WHEN C.[RoomID] <> @RoomID THEN 1
                                                         WHEN @Request = 'CREATE'
                                                          AND ISNULL(@OrderIn, 0) > 0 THEN 0
                                                         WHEN @Request = 'UPDATE' AND C.[Order] < @OrderOld THEN 0
                                                         ELSE 2
                                                    END,
                                                    C.[RoomID]) AS smallint) AS NewOrder
            FROM   [common].[Rooms] AS C
            WHERE  C.[HotelID] = @HotelID
            AND    C.[Active] = 1
            AND    C.[Status] = 1
            AND    C.[Order] < @SentinelOrder
        )
        UPDATE R
        SET    R.[Order] = K.NewOrder
        FROM   [common].[Rooms] AS R
               INNER JOIN Ranked AS K
                       ON K.[RoomID] = R.[RoomID]
        WHERE  R.[Order] <> K.NewOrder;

        -- Kişi kombinasyonları (041_common_roompaxes.sql): oda yazıldıktan sonra yeniden üretilir; yeniden
        -- numaralanan odaların kombinasyonları yeni sırayı alır.
        IF @Request IN ('CREATE', 'UPDATE')
            EXECUTE [common].[SetRoomPaxes] @RoomID = @RoomID, @HotelID = 0, @UserId = @UserId,
                                            @UserTerminal = @UserTerminal;

        UPDATE X
        SET    X.[Order]           = R.[Order],
               X.[UpdatedBy]       = @UserId,
               X.[UpdatedTerminal] = @UserTerminal,
               X.[UpdatedAt]       = SYSUTCDATETIME()
        FROM   [common].[RoomPaxes] AS X
               INNER JOIN [common].[Rooms] AS R
                       ON R.[RoomID] = X.[RoomID]
        WHERE  R.[HotelID] = @HotelID
        AND    X.[Active] = 1
        AND    X.[Order] <> R.[Order];

        COMMIT TRANSACTION;

        SELECT @RoomID AS ItemID, 1 AS RequestResult;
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

/* Yetki satırı. Script yalnızca eksik satırı ekler; var olan satırdaki numaraya dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Rooms', 0, 10184, 0, N'Hotel Rooms', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1 FROM [system].[EntityForms] AS F WHERE F.[Entity] = V.[Entity] AND F.[Type] = V.[Type]);
GO

/* Sequence: veri aktarımından sonra [common].[RoomID] tablodaki en büyük numaranın gerisinde kalabilir (05.12.2026:
   sequence 10001, tabloda 69439). Yeni oda numarası çakışmasın diye en büyük numaranın bir fazlasından başlatılır;
   sequence zaten ilerideyse dokunulmaz. */
DECLARE @NextRoomID bigint = (SELECT ISNULL(MAX(R.[RoomID]), 0) + 1 FROM [common].[Rooms] AS R);
DECLARE @SeqRoomID  bigint = (SELECT CAST(S.[current_value] AS bigint)
                              FROM   sys.sequences AS S
                              WHERE  S.[object_id] = OBJECT_ID(N'[common].[RoomID]'));
IF @NextRoomID > @SeqRoomID
BEGIN
    DECLARE @SqlRoomID nvarchar(200) = N'ALTER SEQUENCE [common].[RoomID] RESTART WITH '
                                       + CAST(@NextRoomID AS nvarchar(20)) + N';';
    EXECUTE sys.sp_executesql @SqlRoomID;
END;
GO
