/* ============================================================================
   HappyVerse - İletişim rehberi: [workspace].[Contacts] tablosu ve [workspace].[SyncContacts] yordamı
   Kartlardaki iletişim detayları (Commons JSON'ı) esastır (karar: 01.12.2026); bu tablo onların rehberde
   aranabilen kopyasıdır (karar: 03.12.2026). Kart satırlarını yalnızca [workspace].[SyncContacts] yazar.

   Bir satır = rehberde görünen bir kayıt.
   - OwnerType / OwnerID : kaydın bağlı olduğu kart. 0 bağımsız (polis, hastane, belediye, kişisel),
                           1 [common].[Company], 2 [common].[Hotels], 3 [common].[Operators],
                           4 [system].[Users], 5 [operation].[Persons].
   - SourceType          : 0 kullanıcı rehberden girdi (rehberde düzenlenir),
                           1 kartın genel iletişimi (commonaddress: phone / other / fax / email .main),
                           2 kartın muhasebe adresi  (commonaddress.email.accountinghs),
                           3 kartın yetkilisi        (contactnames[]; TitleID = title),
                           4 kullanıcı               ([system].[Users], UserType 1031 ve 1033),
                           5 kişi                    ([operation].[Persons]: Name, Phone, EMail).
                           SourceType > 0 satırlar kartta düzenlenir; rehberde salt okunurdur.
   - Anahtar             : (OwnerType, OwnerID, SourceType, TitleID). Kartta bir unvan bir kez geçer; iki kez
                           geçerse ilki alınır.
   - OwnerName           : kartın adı (otel / operatörde İngilizce ad, boşsa Türkçe).
   - ContactName         : kişinin adı; genel ve muhasebe satırlarında boştur.
   - TitleID             : [system].[Commons] CommonType 1193 (Contact Names).
   - CategoryID          : rehber kategorisi ([system].[Commons] CommonType 1141, Contact Categories).
   - PrivateUserID       : 0 herkes görür; > 0 yalnızca o kullanıcı (kişisel kayıt).
   - Silme               : Active = 9.
   Tekrar çalıştırılabilir. İlk aktarım: 018_workspace_contacts_sync.sql.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- Workspace modülünün şeması (diğer tabloları: 021_workspace_tables.sql).
IF SCHEMA_ID(N'workspace') IS NULL
    EXECUTE (N'CREATE SCHEMA [workspace] AUTHORIZATION [dbo]');
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[workspace].[ContactID]'))
    CREATE SEQUENCE [workspace].[ContactID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[workspace].[Contacts]', N'U') IS NULL
    CREATE TABLE [workspace].[Contacts]
    (
        [ContactID]       int            NOT NULL DEFAULT (NEXT VALUE FOR [workspace].[ContactID]),
        [OwnerType]       smallint       NOT NULL DEFAULT ((0)),
        [OwnerID]         int            NOT NULL DEFAULT ((0)),
        [SourceType]      tinyint        NOT NULL DEFAULT ((0)),
        [TitleID]         int            NOT NULL DEFAULT ((0)),
        [CategoryID]      int            NOT NULL DEFAULT ((0)),
        [GeographicID]    int            NOT NULL DEFAULT ((0)),
        [PrivateUserID]   int            NOT NULL DEFAULT ((0)),
        [OwnerName]       nvarchar(160)  NOT NULL DEFAULT (''),
        [ContactName]     nvarchar(160)  NOT NULL DEFAULT (''),
        [Title]           nvarchar(100)  NOT NULL DEFAULT (''),
        [Phone]           nvarchar(100)  NOT NULL DEFAULT (''),
        [Phone2]          nvarchar(60)   NOT NULL DEFAULT (''),
        [Fax]             nvarchar(60)   NOT NULL DEFAULT (''),
        [Email]           nvarchar(240)  NOT NULL DEFAULT (''),
        [PostalAddress]   nvarchar(300)  NOT NULL DEFAULT (''),
        [Notes]           nvarchar(1024) NOT NULL DEFAULT (''),
        [Order]           smallint       NOT NULL DEFAULT ((0)),
        [IsDefault]       tinyint        NOT NULL DEFAULT ((0)),
        [IsSpecial]       tinyint        NOT NULL DEFAULT ((0)),
        [IconID]          int            NOT NULL DEFAULT ((0)),
        [Version]         rowversion     NOT NULL,
        [Active]          tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]       int            NULL     DEFAULT ((0)),
        [CreatedTerminal] varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]       datetime2(0)   NOT NULL DEFAULT (getdate()),
        [UpdatedBy]       int            NULL     DEFAULT ((0)),
        [UpdatedTerminal] varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]       datetime2(0)   NULL     DEFAULT (getdate()),
        [ValidFrom]       datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]         datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_workspace_Contacts] PRIMARY KEY CLUSTERED ([ContactID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [workspace].[ContactsHistory]));
GO

-- Kart ekranı ("bu otelin kişileri") ve [workspace].[SyncContacts] bu anahtarla arar.
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE [object_id] = OBJECT_ID(N'[workspace].[Contacts]') AND [name] = N'IX_workspace_Contacts_Owner')
    CREATE INDEX [IX_workspace_Contacts_Owner]
        ON [workspace].[Contacts] ([OwnerType], [OwnerID], [SourceType], [TitleID])
        INCLUDE ([Active]);
GO

/* Kartlardaki iletişim detaylarını [workspace].[Contacts] tablosuna eşitler: eksik satır eklenir, değişen
   güncellenir, kartta artık olmayan (ya da kartı silinmiş) satır silinmiş işaretlenir (Active = 9).
   Yalnızca SourceType > 0 satırlara dokunur; kullanıcının rehbere girdiği kayıtlar (SourceType 0) değişmez.
   @OwnerType = 0 : tüm kartlar (ilk aktarım / toplu eşitleme).
   @OwnerType > 0 ve @OwnerID = 0 : o türdeki tüm kartlar.
   @OwnerType > 0 ve @OwnerID > 0 : tek kart. Crud yordamları yazmadan sonra, kendi transaction'ı içinde çağırır:
       EXECUTE [workspace].[SyncContacts] 2, @HotelID, @UserId, @UserTerminal;
   - Şirket ve operatörde other.main faks numarasıdır ([common].[CrudCompany] de böyle yazar); otelde ayrı
     bir fax anahtarı olduğu için other.main ikinci telefondur (Phone2).
   - E-fatura adresleri (email.eInvoice / einvoice) rehbere alınmaz.
   - Yalnızca aktif kartlar ve en az bir iletişim bilgisi dolu olan satırlar alınır. Metinler kolon uzunluğuna
     kesilir. Geçersiz JSON'lı kartın satırı çıkmaz (var olan satırları silinmiş işaretlenir).
   Sonuç: yok. Yetki denetimi çağıran yordamdadır; istemci bu yordamı doğrudan çağırmaz. */
CREATE OR ALTER PROCEDURE [workspace].[SyncContacts]
(
    @OwnerType    smallint     = 0,
    @OwnerID      int          = 0,
    @UserId       int          = 0,
    @UserTerminal nvarchar(60) = N'HVSERVER'
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SELECT @OwnerType    = ISNULL(@OwnerType, 0),
           @OwnerID      = ISNULL(@OwnerID, 0),
           @UserId       = ISNULL(@UserId, 0),
           @UserTerminal = ISNULL(@UserTerminal, N'');

    IF @OwnerType NOT BETWEEN 0 AND 5 OR @OwnerID < 0 OR (@OwnerType = 0 AND @OwnerID <> 0)
        EXECUTE [system].[RaiseError] 400, 0, N'Invalid owner for contact synchronization.';

    CREATE TABLE #Src
    (
        [OwnerType]     smallint      NOT NULL,
        [OwnerID]       int           NOT NULL,
        [SourceType]    tinyint       NOT NULL,
        [TitleID]       int           NOT NULL,
        [OwnerName]     nvarchar(160) NOT NULL,
        [ContactName]   nvarchar(160) NOT NULL,
        [Title]         nvarchar(100) NOT NULL,
        [Phone]         nvarchar(100) NOT NULL,
        [Phone2]        nvarchar(60)  NOT NULL,
        [Fax]           nvarchar(60)  NOT NULL,
        [Email]         nvarchar(240) NOT NULL,
        [PostalAddress] nvarchar(300) NOT NULL,
        PRIMARY KEY ([OwnerType], [OwnerID], [SourceType], [TitleID])
    );

    -- Geçersiz JSON'da JSON_VALUE / OPENJSON hata verir: metin CASE ile süzülür (geçersizse NULL,
    -- satır çıkmaz).
    WITH Cards AS
    (
        SELECT CAST(1 AS smallint) AS [OwnerType], C.[CompanyID] AS [OwnerID],
               CAST(C.[CompanyName] AS nvarchar(160)) AS [OwnerName],
               CASE WHEN ISJSON(C.[Commons]) = 1 THEN C.[Commons] END AS [Doc]
        FROM   [common].[Company] AS C
        WHERE  C.[Active] = 1
        AND    @OwnerType IN (0, 1)
        AND    (@OwnerID = 0 OR C.[CompanyID] = @OwnerID)
        UNION ALL
        SELECT CAST(2 AS smallint), H.[HotelID],
               CAST(LEFT(ISNULL(NULLIF(T.[TextEN], N''), T.[TextTR]), 160) AS nvarchar(160)),
               CASE WHEN ISJSON(H.[Commons]) = 1 THEN H.[Commons] END
        FROM   [common].[Hotels] AS H
               CROSS APPLY [system].[CaptionTexts](H.[HotelName], 'EN') AS T
        WHERE  H.[Active] = 1
        AND    @OwnerType IN (0, 2)
        AND    (@OwnerID = 0 OR H.[HotelID] = @OwnerID)
        UNION ALL
        SELECT CAST(3 AS smallint), O.[OperatorID],
               CAST(LEFT(ISNULL(NULLIF(T.[TextEN], N''), T.[TextTR]), 160) AS nvarchar(160)),
               CASE WHEN ISJSON(O.[Commons]) = 1 THEN O.[Commons] END
        FROM   [common].[Operators] AS O
               CROSS APPLY [system].[CaptionTexts](O.[OperatorName], 'EN') AS T
        WHERE  O.[Active] = 1
        AND    @OwnerType IN (0, 3)
        AND    (@OwnerID = 0 OR O.[OperatorID] = @OwnerID)
    ),
    Addr AS
    (
        SELECT K.[OwnerType], K.[OwnerID], K.[OwnerName], K.[Doc],
               LTRIM(RTRIM(ISNULL(JSON_VALUE(K.[Doc], '$.commonaddress.phone.main'), N'')))         AS [PhoneMain],
               LTRIM(RTRIM(ISNULL(JSON_VALUE(K.[Doc], '$.commonaddress.other.main'), N'')))         AS [OtherMain],
               LTRIM(RTRIM(ISNULL(JSON_VALUE(K.[Doc], '$.commonaddress.fax.main'), N'')))           AS [FaxMain],
               LTRIM(RTRIM(ISNULL(JSON_VALUE(K.[Doc], '$.commonaddress.email.main'), N'')))         AS [EmailMain],
               LTRIM(RTRIM(ISNULL(JSON_VALUE(K.[Doc], '$.commonaddress.email.accountinghs'), N''))) AS [EmailHs],
               LTRIM(RTRIM(ISNULL(JSON_VALUE(K.[Doc], '$.commonaddress.address'), N'')))            AS [Address]
        FROM   Cards AS K
        WHERE  K.[Doc] IS NOT NULL
    ),
    Lines AS
    (
        -- 1: kartın genel iletişimi
        SELECT A.[OwnerType], A.[OwnerID], CAST(1 AS tinyint) AS [SourceType], 0 AS [TitleID], 0 AS [Seq],
               A.[OwnerName], N'' AS [ContactName], N'' AS [Title],
               LEFT(A.[PhoneMain], 100) AS [Phone],
               LEFT(IIF(A.[OwnerType] = 2, A.[OtherMain], N''), 60) AS [Phone2],
               LEFT(IIF(A.[FaxMain] <> N'', A.[FaxMain], IIF(A.[OwnerType] <> 2, A.[OtherMain], N'')), 60) AS [Fax],
               LEFT(A.[EmailMain], 240) AS [Email],
               LEFT(A.[Address], 300) AS [PostalAddress]
        FROM   Addr AS A
        WHERE  A.[PhoneMain] <> N'' OR A.[OtherMain] <> N'' OR A.[FaxMain] <> N'' OR A.[EmailMain] <> N''
        UNION ALL
        -- 2: kartın muhasebe (HS) e-posta adresi
        SELECT A.[OwnerType], A.[OwnerID], CAST(2 AS tinyint), 0, 0, A.[OwnerName], N'', N'Accounting (HS)',
               N'', N'', N'', LEFT(A.[EmailHs], 240), N''
        FROM   Addr AS A
        WHERE  A.[EmailHs] <> N''
        UNION ALL
        -- 3: kartın yetkilileri (title JSON'da sayı ya da metin olarak durur)
        SELECT A.[OwnerType], A.[OwnerID], CAST(3 AS tinyint), ISNULL(TRY_CAST(X.[title] AS int), 0),
               CAST(E.[key] AS int), A.[OwnerName],
               LEFT(LTRIM(RTRIM(ISNULL(X.[cname], N''))), 160), N'',
               LEFT(LTRIM(RTRIM(ISNULL(X.[phone], N''))), 100),
               LEFT(LTRIM(RTRIM(ISNULL(X.[other], N''))), 60),
               LEFT(LTRIM(RTRIM(ISNULL(X.[fax], N''))), 60),
               LEFT(LTRIM(RTRIM(ISNULL(X.[email], N''))), 240), N''
        FROM   Addr AS A
               CROSS APPLY OPENJSON(A.[Doc], '$.contactnames') AS E
               CROSS APPLY OPENJSON(CASE WHEN E.[type] = 5 THEN E.[value] END)
                           WITH ([title] nvarchar(40)  '$.title',
                                 [cname] nvarchar(400) '$.name',
                                 [phone] nvarchar(400) '$.phone',
                                 [email] nvarchar(400) '$.email',
                                 [fax]   nvarchar(400) '$.fax',
                                 [other] nvarchar(400) '$.other') AS X
        WHERE  LTRIM(RTRIM(ISNULL(X.[cname], N''))) <> N''
        OR     LTRIM(RTRIM(ISNULL(X.[phone], N''))) <> N''
        OR     LTRIM(RTRIM(ISNULL(X.[email], N''))) <> N''
        OR     LTRIM(RTRIM(ISNULL(X.[fax], N'')))   <> N''
        OR     LTRIM(RTRIM(ISNULL(X.[other], N''))) <> N''
        UNION ALL
        -- 4: kullanıcılar (1031 kullanıcı, 1033 otel online kullanıcısı)
        SELECT CAST(4 AS smallint), U.[UsersID], CAST(4 AS tinyint), 0, 0, N'',
               LEFT(LTRIM(RTRIM(U.[FullName])), 160), LEFT(ISNULL(U.[Title], N''), 100),
               LEFT(LTRIM(RTRIM(ISNULL(U.[PhoneNumber], N''))), 100), N'', N'',
               LEFT(LTRIM(RTRIM(ISNULL(U.[EmailAddress], N''))), 240), N''
        FROM   [system].[Users] AS U
        WHERE  U.[Active] = 1
        AND    U.[UserType] IN (1031, 1033)
        AND    @OwnerType IN (0, 4)
        AND    (@OwnerID = 0 OR U.[UsersID] = @OwnerID)
        AND    (LTRIM(RTRIM(ISNULL(U.[PhoneNumber], N''))) <> N'' OR LTRIM(RTRIM(ISNULL(U.[EmailAddress], N''))) <> N'')
        UNION ALL
        -- 5: kişiler. Tür (TypeID) unvan olarak yazılır; bağlı şirket (CompanyID) alınmadı.
        SELECT CAST(5 AS smallint), P.[PersonID], CAST(5 AS tinyint), 0, 0, N'',
               LEFT(LTRIM(RTRIM(P.[Name])), 160),
               CASE P.[TypeID] WHEN 10345 THEN N'Tour Guide'
                               WHEN 10346 THEN N'Hotel Guide'
                               WHEN 10347 THEN N'Transferist'
                               WHEN 10348 THEN N'Driver'
                               ELSE N''
               END,
               CAST(LTRIM(RTRIM(P.[Phone])) AS nvarchar(100)), N'', N'',
               CAST(LTRIM(RTRIM(P.[EMail])) AS nvarchar(240)), N''
        FROM   [operation].[Persons] AS P
        WHERE  P.[Active] = 1
        AND    @OwnerType IN (0, 5)
        AND    (@OwnerID = 0 OR P.[PersonID] = @OwnerID)
        AND    (LTRIM(RTRIM(P.[Phone])) <> '' OR LTRIM(RTRIM(P.[EMail])) <> '')
    ),
    Ranked AS
    (
        SELECT R.*,
               ROW_NUMBER() OVER (PARTITION BY R.[OwnerType], R.[OwnerID], R.[SourceType], R.[TitleID]
                                  ORDER BY R.[Seq]) AS [Rn]
        FROM   Lines AS R
    )
    INSERT INTO #Src
        ([OwnerType], [OwnerID], [SourceType], [TitleID], [OwnerName], [ContactName], [Title], [Phone], [Phone2],
         [Fax], [Email], [PostalAddress])
    SELECT R.[OwnerType], R.[OwnerID], R.[SourceType], R.[TitleID], R.[OwnerName], R.[ContactName], R.[Title],
           R.[Phone], R.[Phone2], R.[Fax], R.[Email], R.[PostalAddress]
    FROM   Ranked AS R
    WHERE  R.[Rn] = 1
    OPTION (RECOMPILE);

    BEGIN TRANSACTION;

    -- 1) Değişen satırlar. Karşılaştırma ikili (BIN2): yalnızca büyük/küçük harfi değişen metin de
    --    eşitlenir.
    UPDATE C
    SET    C.[OwnerName]       = S.[OwnerName],
           C.[ContactName]     = S.[ContactName],
           C.[Title]           = S.[Title],
           C.[Phone]           = S.[Phone],
           C.[Phone2]          = S.[Phone2],
           C.[Fax]             = S.[Fax],
           C.[Email]           = S.[Email],
           C.[PostalAddress]   = S.[PostalAddress],
           C.[UpdatedBy]       = @UserId,
           C.[UpdatedTerminal] = @UserTerminal,
           C.[UpdatedAt]       = SYSUTCDATETIME()
    FROM   [workspace].[Contacts] AS C WITH (UPDLOCK, HOLDLOCK)
           INNER JOIN #Src AS S
                   ON  S.[OwnerType]  = C.[OwnerType]
                   AND S.[OwnerID]    = C.[OwnerID]
                   AND S.[SourceType] = C.[SourceType]
                   AND S.[TitleID]    = C.[TitleID]
    WHERE  C.[Active] = 1
    AND    C.[SourceType] > 0
    AND    (C.[OwnerName]        <> S.[OwnerName]     COLLATE Latin1_General_BIN2
            OR C.[ContactName]   <> S.[ContactName]   COLLATE Latin1_General_BIN2
            OR C.[Title]         <> S.[Title]         COLLATE Latin1_General_BIN2
            OR C.[Phone]         <> S.[Phone]         COLLATE Latin1_General_BIN2
            OR C.[Phone2]        <> S.[Phone2]        COLLATE Latin1_General_BIN2
            OR C.[Fax]           <> S.[Fax]           COLLATE Latin1_General_BIN2
            OR C.[Email]         <> S.[Email]         COLLATE Latin1_General_BIN2
            OR C.[PostalAddress] <> S.[PostalAddress] COLLATE Latin1_General_BIN2);

    -- 2) Kartta artık olmayan satırlar (kart silinmişse tümü) silinmiş işaretlenir.
    UPDATE C
    SET    C.[Active]          = 9,
           C.[UpdatedBy]       = @UserId,
           C.[UpdatedTerminal] = @UserTerminal,
           C.[UpdatedAt]       = SYSUTCDATETIME()
    FROM   [workspace].[Contacts] AS C
    WHERE  C.[Active] = 1
    AND    C.[SourceType] > 0
    AND    (@OwnerType = 0 OR C.[OwnerType] = @OwnerType)
    AND    (@OwnerID = 0 OR C.[OwnerID] = @OwnerID)
    AND    NOT EXISTS (SELECT 1
                       FROM   #Src AS S
                       WHERE  S.[OwnerType]  = C.[OwnerType]
                       AND    S.[OwnerID]    = C.[OwnerID]
                       AND    S.[SourceType] = C.[SourceType]
                       AND    S.[TitleID]    = C.[TitleID]);

    -- 3) Eksik satırlar eklenir.
    INSERT INTO [workspace].[Contacts]
        ([OwnerType], [OwnerID], [SourceType], [TitleID], [OwnerName], [ContactName], [Title], [Phone], [Phone2],
         [Fax], [Email], [PostalAddress], [Active], [CreatedBy], [CreatedTerminal])
    SELECT S.[OwnerType], S.[OwnerID], S.[SourceType], S.[TitleID], S.[OwnerName], S.[ContactName], S.[Title],
           S.[Phone], S.[Phone2], S.[Fax], S.[Email], S.[PostalAddress], 1, @UserId, @UserTerminal
    FROM   #Src AS S
    WHERE  NOT EXISTS (SELECT 1
                       FROM   [workspace].[Contacts] AS C WITH (UPDLOCK, HOLDLOCK)
                       WHERE  C.[OwnerType]  = S.[OwnerType]
                       AND    C.[OwnerID]    = S.[OwnerID]
                       AND    C.[SourceType] = S.[SourceType]
                       AND    C.[TitleID]    = S.[TitleID]
                       AND    C.[Active]     = 1);

    COMMIT TRANSACTION;
END
GO
