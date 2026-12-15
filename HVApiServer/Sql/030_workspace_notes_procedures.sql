/* ============================================================================
   HappyVerse - [workspace].[Notes]: not yordamları
   Tekrar çalıştırılabilir (CREATE OR ALTER). Önce 000-029 script'leri çalışmış olmalıdır.

   Yordamlar : GetNotesList, GetNotesItem, CrudNotes.
   Ekran     : kaydın ekranı (yetki türü) [Category] alanıdır:
                 1 My Notes           form 10490
                 2 Handover Notes     form 10460   (vardiya devir notu; [NoteDate] = vardiya günü)
                 3 Message Templates  form 10456
               Kayıt sonradan başka bir ekrana taşınabilir (işlerdeki kural; bkz. CrudNotes).
   Yetki     : form numarası [system].[EntityForms] tablosundaki ('Notes', ekran) satırından gelir
               ([system].[EntityFormID]); satırlar bu dosyanın sonunda eklenir (genel satır: 10232 Notes).
               Liste açıldığı ekrana göre (@View); tek kayıt ve yazma kaydın ekranına göre yetki ister.
   Görünüm   : kişisel kayıtları ([PrivateUserID] > 0) yalnızca sahibi görür ve değiştirir; başkasına
               kayıt yok sayılır (404). My Notes ekranından açılan yeni not kişiseldir; "Private" kutusu
               kaldırılırsa o ekranın yetkisi olan herkes görür. Devir notu her zaman ortaktır.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* Not listesi: aktif ve kullanıcının görebildiği kayıtlar. Süzgeçler: <= 0 / boş ise tümü.
   @View: listenin açıldığı ekran (1 My Notes, 2 Handover Notes, 3 Message Templates; 0 = görülebilen tüm
   kayıtlar, yetki genel satırdan: 'Notes', 0); yetki o ekranın formundan istenir.
   @DateFrom / @DateTo: notun günü (NoteDate; yoksa yazıldığı gün) için gün aralığı, iki uç dahil.
   @Search: başlıkta ya da metinde geçen parça.
   Preview: metnin ilk 200 karakteri (satır sonları boşluğa çevrilir); metnin tamamı GetNotesItem'dadır.
   DepartmentText @Language dilinde, yoksa İngilizce gelir. Tam yetkili profildeki kullanıcının adı, tam
   yetkili olmayana gösterilmez. Sıra: sabitlenenler önce, sonra günü yeni olan. */
CREATE OR ALTER PROCEDURE [workspace].[GetNotesList]
(
    @UserId       int,
    @Language     varchar(3),
    @View         int           = 0,
    @DepartmentID int           = 0,
    @DateFrom     date          = NULL,
    @DateTo       date          = NULL,
    @OwnerType    smallint      = 0,
    @OwnerID      int           = 0,
    @Search       nvarchar(100) = N''
)
AS
BEGIN
    SET NOCOUNT ON;

    SET @View = IIF(ISNULL(@View, 0) BETWEEN 1 AND 3, @View, 0);

    DECLARE @FormID       int = [system].[EntityFormID]('Notes', @View);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    DECLARE @SuperProfile int = [system].[SuperProfileID]();
    DECLARE @IsSuper      bit = [system].[IsSuperUser](@UserId);

    -- LIKE kalıbı: aranan metindeki joker karakterler düz karakter sayılır.
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    -- Gün aralığı yarı açık saat aralığına çevrilir (CreatedAt için): [@From, @Until).
    DECLARE @From  datetime2(0) = CAST(@DateFrom AS datetime2(0));
    DECLARE @Until datetime2(0) = DATEADD(DAY, 1, CAST(@DateTo AS datetime2(0)));

    SELECT N.[NoteID], N.[Category], N.[Category] AS [View], N.[Title],
           LEFT(REPLACE(REPLACE(REPLACE(LEFT(N.[Body], 400), NCHAR(13) + NCHAR(10), N' '), NCHAR(10), N' '),
                        NCHAR(13), N' '), 200) AS [Preview],
           ISNULL(N.[NoteDate], CAST(N.[CreatedAt] AS date)) AS [NoteDate],
           N.[DepartmentID], N.[OwnerType], N.[OwnerID], N.[Status], N.[IconID],
           CAST(IIF(N.[IsPinned] = 1, 1, 0) AS bit) AS [IsPinned],
           CAST(IIF(N.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           N.[CreatedBy], N.[CreatedAt], N.[UpdatedAt],
           COALESCE(NULLIF(DN.TextUser, N''), NULLIF(DN.TextEN, N''), N'') AS [DepartmentText],
           ISNULL(UC.[FullName], N'') AS [AuthorName]
    FROM   [workspace].[Notes] AS N
           LEFT JOIN [system].[Commons] AS D
                  ON  D.[CommonID] = N.[DepartmentID]
                  AND N.[DepartmentID] > 0
           LEFT JOIN [system].[Users] AS UC
                  ON  UC.[UsersID] = N.[CreatedBy]
                  AND N.[CreatedBy] > 0
                  AND (@IsSuper = 1 OR UC.[ProfileID] <> @SuperProfile)
           OUTER APPLY [system].[CaptionTexts](D.[CommonName], @Language) AS DN
    WHERE  N.[Active] = 1
    AND    N.[PrivateUserID] IN (0, @UserId)
    AND    (@View = 0 OR N.[Category] = @View)
    AND    (ISNULL(@DepartmentID, 0) <= 0 OR N.[DepartmentID] = @DepartmentID)
    AND    (ISNULL(@OwnerType, 0) <= 0 OR N.[OwnerType] = @OwnerType)
    AND    (ISNULL(@OwnerID, 0) <= 0 OR N.[OwnerID] = @OwnerID)
    AND    (@DateFrom IS NULL
            OR N.[NoteDate] >= @DateFrom
            OR (N.[NoteDate] IS NULL AND N.[CreatedAt] >= @From))
    AND    (@DateTo IS NULL
            OR N.[NoteDate] <= @DateTo
            OR (N.[NoteDate] IS NULL AND N.[CreatedAt] < @Until))
    AND    (@Like IS NULL OR N.[Title] LIKE @Like ESCAPE N'\' OR N.[Body] LIKE @Like ESCAPE N'\')
    ORDER BY N.[IsPinned] DESC, ISNULL(N.[NoteDate], CAST(N.[CreatedAt] AS date)) DESC, N.[NoteID] DESC
    OPTION (RECOMPILE);
END
GO

/* Tek notun tüm alanları (giriş formu). Kayıt yoksa, silinmişse ya da başkasının kişisel kaydıysa satır
   dönmez. Yetki kaydın ekranının formuna göre denetlenir. */
CREATE OR ALTER PROCEDURE [workspace].[GetNotesItem]
(
    @UserId int,
    @NoteID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @RowView int = ISNULL((SELECT N.[Category]
                                   FROM   [workspace].[Notes] AS N
                                   WHERE  N.[NoteID] = @NoteID
                                   AND    N.[Active] = 1
                                   AND    N.[PrivateUserID] IN (0, @UserId)), 0);
    DECLARE @FormID  int = [system].[EntityFormID]('Notes', @RowView);
    EXECUTE [system].[RequireGrant] @UserId, @FormID, 10444;

    SELECT N.[NoteID], N.[Category], N.[Category] AS [View], N.[Title], N.[Body], N.[NoteDate],
           N.[DepartmentID], N.[OwnerType], N.[OwnerID], N.[Status], N.[IconID],
           CAST(IIF(N.[IsPinned] = 1, 1, 0) AS bit) AS [IsPinned],
           CAST(IIF(N.[PrivateUserID] > 0, 1, 0) AS bit) AS [IsPrivate],
           N.[CreatedBy], N.[CreatedTerminal], N.[CreatedAt], N.[UpdatedBy], N.[UpdatedTerminal], N.[UpdatedAt]
    FROM   [workspace].[Notes] AS N
    WHERE  N.[NoteID] = @NoteID
    AND    N.[Active] = 1
    AND    N.[PrivateUserID] IN (0, @UserId);
END
GO

/* @Request: CREATE | UPDATE | DELETE. Yetki: kaydın ekranının formu (Create 10443, Update 10442, Delete 10441);
   ekran güncelleme ve silmede kayıttan gelir.
   - @View kaydın ekranıdır (1 My Notes, 2 Handover Notes, 3 Message Templates; yeni kayıtta verilmezse 1).
     Güncellemede kaydın ekranından farklı bir @View gönderilirse kayıt o ekrana taşınır; yetki hem eski hem
     yeni ekranın formundan istenir.
   - @IsPrivate ("Private" kutusu): 1 = yalnızca kaydı yazan görür. Verilmezse yeni not (1) kişisel, yeni
     şablon (3) ortaktır; var olan kayıt olduğu gibi kalır. Devir notu (2) her zaman ortaktır. Ortak bir
     kaydı yalnızca açan kullanıcı kişisele çevirebilir (422).
   - Başlık ya da metinden en az biri dolu olmalıdır (400). Başlık boşsa metnin ilk satırından alınır.
   - NoteDate: devir notunda vardiya günü; verilmezse bugündür. Diğer ekranlarda boş kalabilir.
   - Başkasının kişisel kaydı yok sayılır (404). Gönderilmeyen (NULL) alanlar tablodaki varsayılanlarla
     yazılır. DELETE kaydı silinmiş işaretler (Active = 9). Yeni numara [workspace].[NoteID] sequence'inden
     alınır.
   Sonuç: ItemID, RequestResult = 1. */
CREATE OR ALTER PROCEDURE [workspace].[CrudNotes]
(
    @NoteID       int,
    @View         int,
    @IsPrivate    tinyint,
    @Title        nvarchar(200),
    @Body         nvarchar(max),
    @NoteDate     date,
    @DepartmentID int,
    @IsPinned     tinyint,
    @OwnerType    smallint,
    @OwnerID      int,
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

    DECLARE @GrantLevel int;
    DECLARE @FormID     int;
    DECLARE @Found      bit = 0;
    DECLARE @RowView    int = 0;
    DECLARE @RowPrivate int = 0;
    DECLARE @RowCreator int;
    DECLARE @PrivateFor int;
    DECLARE @FirstLine  nvarchar(2000);
    DECLARE @Start      int = 0;
    -- Gönderilen ekran: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).
    DECLARE @ViewIn     int = @View;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    BEGIN TRY
        IF @Request <> 'DELETE'
        BEGIN
            -- Gönderilmeyen alanlar tablodaki varsayılanlarla yazılır (kolonlar NOT NULL; NoteDate hariç).
            SELECT @View         = IIF(ISNULL(@View, 0) BETWEEN 1 AND 3, @View, 1),
                   @Title        = LTRIM(RTRIM(ISNULL(@Title, N''))),
                   @Body         = ISNULL(@Body, N''),
                   @DepartmentID = ISNULL(@DepartmentID, 0),
                   @IsPinned     = IIF(ISNULL(@IsPinned, 0) = 1, 1, 0),
                   @OwnerType    = ISNULL(@OwnerType, 0),
                   @OwnerID      = ISNULL(@OwnerID, 0),
                   @Status       = ISNULL(@Status, 1),
                   @IconID       = ISNULL(@IconID, 0);

            -- Başlık boşsa metnin ilk dolu satırı başlık olur (satır sonları tek tipe çevrilir; baştaki boş
            -- satırlar ve boşluklar atlanır).
            IF @Title = N''
            BEGIN
                SET @FirstLine = REPLACE(LEFT(@Body, 2000), NCHAR(13), NCHAR(10));
                SET @Start     = PATINDEX(N'%[^' + NCHAR(10) + NCHAR(9) + N' ]%', @FirstLine);

                IF @Start > 0
                BEGIN
                    SET @FirstLine = SUBSTRING(@FirstLine, @Start, 2000);
                    SET @Title     = LEFT(RTRIM(LEFT(@FirstLine,
                                                     ISNULL(NULLIF(CHARINDEX(NCHAR(10), @FirstLine), 0) - 1,
                                                            2000))), 200);
                END;
            END;

            IF @Title = N''
                EXECUTE [system].[RaiseError] 400, 0, N'The title or the text of the note is required.';

            IF @OwnerType NOT BETWEEN 0 AND 5 OR @OwnerID < 0 OR (@OwnerType = 0 AND @OwnerID <> 0)
            OR (@OwnerType > 0 AND @OwnerID = 0)
                EXECUTE [system].[RaiseError] 400, 0, N'The card of the note is not valid.';
        END;

        BEGIN TRANSACTION;

        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SELECT @Found      = 1,
                   @RowView    = N.[Category],
                   @RowPrivate = N.[PrivateUserID],
                   @RowCreator = N.[CreatedBy]
            FROM   [workspace].[Notes] AS N WITH (UPDLOCK, ROWLOCK)
            WHERE  N.[NoteID] = @NoteID
            AND    N.[Active] = 1
            AND    N.[PrivateUserID] IN (0, @UserId);

            IF @Found = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            -- Güncellemede başka bir ekran gönderilmediyse kayıt kendi ekranında kalır.
            IF @Request = 'DELETE' OR ISNULL(@ViewIn, 0) NOT BETWEEN 1 AND 3
                SET @View = @RowView;
        END;

        IF @Request IN ('CREATE', 'UPDATE')
        BEGIN
            -- Görünürlük: devir notu ortaktır; diğerlerinde "Private" kutusu, verilmediyse yeni not kişisel,
            -- yeni şablon ortak, var olan kayıt olduğu gibi.
            SET @PrivateFor = CASE WHEN @View = 2 THEN 0
                                   WHEN @IsPrivate IS NOT NULL THEN IIF(@IsPrivate = 1, @UserId, 0)
                                   WHEN @Request = 'CREATE' THEN IIF(@View = 1, @UserId, 0)
                                   ELSE @RowPrivate
                              END;

            -- Ortak bir kaydı yalnızca açan kullanıcı kişisele çevirebilir (kayıt diğerlerinden gizlenir).
            IF @Request = 'UPDATE' AND @PrivateFor > 0 AND @RowPrivate = 0 AND ISNULL(@RowCreator, 0) <> @UserId
                EXECUTE [system].[RaiseError] 422, 0, N'Only the user who created the record can make it personal.';

            -- Devir notunun günü boş kalmaz.
            IF @View = 2 AND @NoteDate IS NULL
                SET @NoteDate = CAST(GETDATE() AS date);
        END;

        -- Yetki: var olan kayıtta bugünkü ekranının formu; yeni kayıtta ve taşınan kayıtta hedef ekranın
        -- formu.
        IF @Request IN ('UPDATE', 'DELETE')
        BEGIN
            SET @FormID = [system].[EntityFormID]('Notes', @RowView);
            EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
        END;
        IF @Request = 'CREATE' OR (@Request = 'UPDATE' AND @View <> @RowView)
        BEGIN
            SET @FormID = [system].[EntityFormID]('Notes', @View);
            EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;
        END;

        IF @Request = 'CREATE'
        BEGIN
            SET @NoteID = NEXT VALUE FOR [workspace].[NoteID];

            INSERT INTO [workspace].[Notes]
                ([NoteID], [Category], [Title], [Body], [NoteDate], [DepartmentID], [IsPinned], [OwnerType],
                 [OwnerID], [PrivateUserID], [Status], [IconID], [Active], [CreatedBy], [CreatedTerminal])
            VALUES
                (@NoteID, @View, @Title, @Body, @NoteDate, @DepartmentID, @IsPinned, @OwnerType,
                 @OwnerID, @PrivateFor, @Status, @IconID, 1, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            UPDATE [workspace].[Notes]
            SET    [Category]        = @View,
                   [PrivateUserID]   = @PrivateFor,
                   [Title]           = @Title,
                   [Body]            = @Body,
                   [NoteDate]        = @NoteDate,
                   [DepartmentID]    = @DepartmentID,
                   [IsPinned]        = @IsPinned,
                   [OwnerType]       = @OwnerType,
                   [OwnerID]         = @OwnerID,
                   [Status]          = @Status,
                   [IconID]          = @IconID,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [NoteID] = @NoteID
            AND    [Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END
        ELSE
        BEGIN
            UPDATE [workspace].[Notes]
            SET    [Active]          = 9,
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [NoteID] = @NoteID
            AND    [Active] = 1;

            IF @@ROWCOUNT = 0
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        COMMIT TRANSACTION;

        SELECT @NoteID AS ItemID, 1 AS RequestResult;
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

/* Yetki satırları (ekran -> form). Script yalnızca eksik satırları ekler; var olan satırdaki numaraya
   dokunmaz. */
INSERT INTO [system].[EntityForms] ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
SELECT V.[Entity], V.[Type], V.[FormID], V.[Order], V.[Title], V.[Parent], V.[SubGroup]
FROM  (VALUES
            ('Notes', 0, 10232, 0, N'Notes', NULL, N''),
            ('Notes', 1, 10490, 1, N'My Notes', NULL, N''),
            ('Notes', 2, 10460, 2, N'Handover Notes', NULL, N''),
            ('Notes', 3, 10456, 3, N'Message Templates', NULL, N'')
      ) AS V ([Entity], [Type], [FormID], [Order], [Title], [Parent], [SubGroup])
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[EntityForms] AS F
                   WHERE  F.[Entity] = V.[Entity]
                   AND    F.[Type] = V.[Type]);
GO
