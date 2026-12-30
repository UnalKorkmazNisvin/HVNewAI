/* ============================================================================
   HappyVerse - Kontrat dashboard'unun özeti (Kontratlar > Otel, modül 10135; 30.12.2026)
   Tekrar çalıştırılabilir. Önce 093, 094, 102 ve 103 çalışmış olmalıdır.

   [contract].[ImportedActivity]        eski sistemde kontrat ve aksiyonların girildiği / değiştirildiği günler
   [contract].[ImportOldActivity]       bu günleri eski sistemin geçmişinden okur; 094 ve 103'ten sonra çalıştırılır:
              EXECUTE [contract].[ImportOldActivity];               -- deneme: yalnızca sayıları gösterir
              EXECUTE [contract].[ImportOldActivity] @Apply = 1;    -- yazar
   [contract].[GetContractSummaryList]  özet; tek çağrı, satırın türü [Kind]'dadır

   Neden ayrı tablo: aktarılan kaydın CreatedAt / UpdatedAt değeri aktarımın saatidir; günlük sayılar bunlarla
   aktarım gününde yığılırdı. Bu sistemde girilen kayıtlar kendi geçmişlerinden sayılır, aktarımın ve
   script'lerin yazdıkları (kullanıcısı olmayan) sayılmaz.

   Sayım kuralları
     Girilen     : dönemde ilk kez kaydedilen kontrat / aksiyon.
     Değiştirilen: dönemde kaydedilen ama daha önce girilmiş olan. Her kayıt dönemde bir kez sayılır. Kontratta
                   kontrat kartı ve revizyonları sayılır; dönem, oda, fiyat ve kontenjan kayıtları sayılmaz.
     Dağılımlar  : yalnızca bugün ve sonrasında geçerli olanlar: konaklama bitişi (DateTo) bugün ya da daha ileri
                   (kullanıcı kararı 30.12.2026). Başlangıcı ileride olanlar da sayılır. Kontratta ana revizyonun
                   (RevisionNo 0) tarihi ve durumu, aksiyonda aksiyonun kendi tarihi; silinenler sayılmaz.
     Hafta pazartesi başlar; günler Türkiye saatine göredir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'[contract].[ImportedActivity]', N'U') IS NULL
    CREATE TABLE [contract].[ImportedActivity]
    (
        [Kind]     tinyint NOT NULL,   -- 1 kontrat, 2 aksiyon
        [Day]      date    NOT NULL,
        [RecordID] int     NOT NULL,   -- ContractID ya da ActionID
        [IsNew]    bit     NOT NULL,   -- 1: o gün girildi, 0: o gün değiştirildi
        CONSTRAINT [PK_contract_ImportedActivity] PRIMARY KEY CLUSTERED ([Kind], [Day], [RecordID]),
        CONSTRAINT [CK_contract_ImportedActivity_Kind] CHECK ([Kind] IN (1, 2))
    );
GO

/* Eski sistemdeki günler. Eski tablolar geçmişlidir; ilk sürüm giriş, sonrakiler değişikliktir. Yalnızca burada
   da olan kontrat ve aksiyonlar, son 400 gün. Yinelenebilir: sonuç her seferinde baştan yazılır. */
CREATE OR ALTER PROCEDURE [contract].[ImportOldActivity]
(
    @Apply bit = 0
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @FirstNewID int  = 1000001;   -- bu sistemin ilk numarası (093, 102)
    DECLARE @Since      date = DATEADD(DAY, -400, CONVERT(date, SYSUTCDATETIME()));
    DECLARE @Result     int;

    IF EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
               WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are entered in this system now; the import is closed.';

    CREATE TABLE #Versions ([Kind] tinyint NOT NULL, [RecordID] int NOT NULL, [Day] date NOT NULL,
                            [FirstDay] date NOT NULL);

    WITH Versions AS
    (
        SELECT CONVERT(tinyint, 1) AS [Kind], O.[MainID] AS [RecordID], O.[ValidFrom]
        FROM   [HAPPYCONTRACTS].[tscontract].[Contracts] FOR SYSTEM_TIME ALL AS O
        WHERE  EXISTS (SELECT 1 FROM [contract].[Contracts] AS C
                       WHERE C.[ContractID] = O.[MainID] AND C.[ContractID] < @FirstNewID)
        UNION ALL
        SELECT CONVERT(tinyint, 2), O.[PromoID], O.[ValidFrom]
        FROM   [HAPPYCONTRACTS].[tscontract].[Promos] FOR SYSTEM_TIME ALL AS O
        WHERE  EXISTS (SELECT 1 FROM [contract].[ContractActions] AS A
                       WHERE A.[ActionID] = O.[PromoID] AND A.[ActionID] < @FirstNewID)
    ),
    Days AS
    (
        SELECT V.[Kind], V.[RecordID],
               CONVERT(date, V.[ValidFrom] AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time') AS [Day]
        FROM   Versions AS V
    )
    INSERT INTO #Versions ([Kind], [RecordID], [Day], [FirstDay])
    SELECT D.[Kind], D.[RecordID], D.[Day], MIN(D.[Day]) OVER (PARTITION BY D.[Kind], D.[RecordID])
    FROM   Days AS D
    GROUP BY D.[Kind], D.[RecordID], D.[Day];

    IF (SELECT COUNT(DISTINCT V.[Kind]) FROM #Versions AS V) < 2
        EXECUTE [system].[RaiseError] 422, 0, N'The old system has no history in scope. Nothing was imported.';

    IF @Apply = 1
    BEGIN
        BEGIN TRANSACTION;

        EXECUTE @Result = sys.sp_getapplock @Resource = N'contract.import', @LockMode = 'Exclusive',
                                            @LockOwner = 'Transaction', @LockTimeout = 0;
        IF @Result < 0
            EXECUTE [system].[RaiseError] 409, 0, N'The import is already running.';

        DELETE FROM [contract].[ImportedActivity];

        INSERT INTO [contract].[ImportedActivity] ([Kind], [Day], [RecordID], [IsNew])
        SELECT V.[Kind], V.[Day], V.[RecordID], IIF(V.[Day] = V.[FirstDay], 1, 0)
        FROM   #Versions AS V
        WHERE  V.[Day] >= @Since;

        COMMIT TRANSACTION;
    END;

    SELECT IIF(V.[Kind] = 1, 'Contracts', 'Actions') AS [Kind],
           SUM(IIF(V.[Day] = V.[FirstDay], 1, 0)) AS [Entered], SUM(IIF(V.[Day] > V.[FirstDay], 1, 0)) AS [Changed],
           MIN(V.[Day]) AS [FirstDay], MAX(V.[Day]) AS [LastDay], IIF(@Apply = 1, 'Applied', 'Trial') AS [Mode]
    FROM   #Versions AS V
    WHERE  V.[Day] >= @Since
    GROUP BY V.[Kind]
    ORDER BY V.[Kind];
END
GO

/* Dashboard özeti. Yetki: kontrat okuma (093). Satır türleri:
     Text           : ekrandaki başlıklar; [Code] ve [Name]
     Total          : [Code] Today, ThisWeek, LastWeek; dört sayı
     Day, Week      : son 14 gün, son 12 hafta (içinde bulunulan dahil), eskiden yeniye; [Date] gün / pazartesi
     ContractStatus, HotelStatus, ActionStatus, ActionCategory: [Name] ve [Count]
     Imported       : kontratlar eski sistemde girilirken aktarılan son hareketin günü; hareket yoksa satır yoktur */
CREATE OR ALTER PROCEDURE [contract].[GetContractSummaryList]
(
    @UserId   int,
    @Language varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    DECLARE @Days     int  = 14;
    DECLARE @Weeks    int  = 12;
    DECLARE @TopTypes int  = 7;
    DECLARE @Today    date = CONVERT(date, SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time');
    -- 01.01.1900 pazartesidir; DATEFIRST ayarından bağımsızdır.
    DECLARE @Monday   date = DATEADD(DAY, -(DATEDIFF(DAY, '19000101', @Today) % 7), @Today);
    DECLARE @Since    date = DATEADD(WEEK, 1 - @Weeks, @Monday);
    DECLARE @SinceUtc datetime2(7) = DATEADD(DAY, -1, CONVERT(datetime2(7), @Since));

    CREATE TABLE #Periods
    (
        [Kind]     varchar(20) COLLATE DATABASE_DEFAULT NOT NULL,
        [Code]     varchar(20) COLLATE DATABASE_DEFAULT NOT NULL,
        [DateFrom] date        NOT NULL,
        [DateTo]   date        NOT NULL,
        PRIMARY KEY ([Kind], [DateFrom], [Code])
    );

    WITH Numbers AS
    (
        SELECT V.[No]
        FROM  (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9), (10), (11), (12), (13)) AS V ([No])
    )
    INSERT INTO #Periods ([Kind], [Code], [DateFrom], [DateTo])
    SELECT 'Day', '', DATEADD(DAY, -N.[No], @Today), DATEADD(DAY, -N.[No], @Today)
    FROM   Numbers AS N
    WHERE  N.[No] < @Days
    UNION ALL
    SELECT 'Week', '', DATEADD(WEEK, -N.[No], @Monday), DATEADD(DAY, 6, DATEADD(WEEK, -N.[No], @Monday))
    FROM   Numbers AS N
    WHERE  N.[No] < @Weeks
    UNION ALL
    SELECT 'Total', 'Today', @Today, @Today
    UNION ALL
    SELECT 'Total', 'ThisWeek', @Monday, DATEADD(DAY, 6, @Monday)
    UNION ALL
    SELECT 'Total', 'LastWeek', DATEADD(DAY, -7, @Monday), DATEADD(DAY, -1, @Monday);

    /* Hareketler: aktarılan günler ve bu sistemde kullanıcının yazdığı sürümler. */
    CREATE TABLE #Activity ([Kind] tinyint NOT NULL, [RecordID] int NOT NULL, [Day] date NOT NULL,
                            [IsNew] int NOT NULL);

    WITH Versions AS
    (
        SELECT 1 AS [Kind], C.[ContractID] AS [RecordID], C.[ValidFrom], C.[CreatedAt], C.[CreatedBy], C.[UpdatedBy],
               C.[UpdatedTerminal]
        FROM   [contract].[Contracts] FOR SYSTEM_TIME ALL AS C
        WHERE  C.[ValidTo] > @SinceUtc
        AND    C.[ValidFrom] >= @SinceUtc
        UNION ALL
        -- Revizyonun kaydı kontratın değişikliğidir; giriş tarihi boş bırakılır.
        SELECT 1, R.[ContractID], R.[ValidFrom], NULL, R.[CreatedBy], R.[UpdatedBy], R.[UpdatedTerminal]
        FROM   [contract].[ContractRevisions] FOR SYSTEM_TIME ALL AS R
        WHERE  R.[ValidTo] > @SinceUtc
        AND    R.[ValidFrom] >= @SinceUtc
        UNION ALL
        SELECT 2, A.[ActionID], A.[ValidFrom], A.[CreatedAt], A.[CreatedBy], A.[UpdatedBy], A.[UpdatedTerminal]
        FROM   [contract].[ContractActions] FOR SYSTEM_TIME ALL AS A
        WHERE  A.[ValidTo] > @SinceUtc
        AND    A.[ValidFrom] >= @SinceUtc
    ),
    Written AS
    (
        SELECT V.[Kind], V.[RecordID], V.[CreatedBy],
               CONVERT(date, V.[ValidFrom] AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time') AS [Day],
               CONVERT(date, V.[CreatedAt] AT TIME ZONE 'UTC' AT TIME ZONE 'Turkey Standard Time') AS [Created]
        FROM   Versions AS V
        WHERE  IIF(V.[UpdatedTerminal] = '', V.[CreatedBy], V.[UpdatedBy]) > 0
    ),
    Moves AS
    (
        SELECT W.[Kind], W.[RecordID], W.[Day], IIF(W.[CreatedBy] > 0 AND W.[Created] = W.[Day], 1, 0) AS [IsNew]
        FROM   Written AS W
        UNION ALL
        SELECT I.[Kind], I.[RecordID], I.[Day], I.[IsNew]
        FROM   [contract].[ImportedActivity] AS I
        WHERE  I.[Day] >= @Since
    )
    INSERT INTO #Activity ([Kind], [RecordID], [Day], [IsNew])
    SELECT M.[Kind], M.[RecordID], M.[Day], MAX(M.[IsNew])
    FROM   Moves AS M
    WHERE  M.[Day] BETWEEN @Since AND @Today
    GROUP BY M.[Kind], M.[RecordID], M.[Day];

    WITH Records AS
    (
        -- Kayıt dönemde bir kez: dönem içinde girildiyse girilen, yoksa değiştirilen.
        SELECT P.[Kind], P.[Code], P.[DateFrom], A.[Kind] AS [RecordKind], A.[RecordID], MAX(A.[IsNew]) AS [IsNew]
        FROM   #Periods AS P
               INNER JOIN #Activity AS A
                       ON A.[Day] BETWEEN P.[DateFrom] AND P.[DateTo]
        GROUP BY P.[Kind], P.[Code], P.[DateFrom], A.[Kind], A.[RecordID]
    ),
    Moves AS
    (
        SELECT P.[Kind], P.[Code], P.[DateFrom],
               SUM(IIF(R.[RecordKind] = 1 AND R.[IsNew] = 1, 1, 0)) AS [ContractNew],
               SUM(IIF(R.[RecordKind] = 1 AND R.[IsNew] = 0, 1, 0)) AS [ContractChanged],
               SUM(IIF(R.[RecordKind] = 2 AND R.[IsNew] = 1, 1, 0)) AS [ActionNew],
               SUM(IIF(R.[RecordKind] = 2 AND R.[IsNew] = 0, 1, 0)) AS [ActionChanged]
        FROM   #Periods AS P
               LEFT JOIN Records AS R
                      ON  R.[Kind]     = P.[Kind]
                      AND R.[Code]     = P.[Code]
                      AND R.[DateFrom] = P.[DateFrom]
        GROUP BY P.[Kind], P.[Code], P.[DateFrom]
    ),
    Actions AS
    (
        SELECT A.[Status], A.[CategoryID]
        FROM   [contract].[ContractActions] AS A
               INNER JOIN [contract].[Contracts] AS C
                       ON  C.[ContractID] = A.[ContractID]
                       AND C.[Active] = 1
        WHERE  A.[Active] = 1
        AND    A.[DateTo] >= @Today
    ),
    Revisions AS
    (
        SELECT R.[Status], R.[HotelStatus]
        FROM   [contract].[Contracts] AS C
               INNER JOIN [contract].[ContractRevisions] AS R
                       ON  R.[ContractID] = C.[ContractID]
                       AND R.[RevisionNo] = 0
                       AND R.[Active] = 1
                       AND R.[DateTo] >= @Today
        WHERE  C.[Active] = 1
    ),
    Categories AS
    (
        SELECT A.[CategoryID], COUNT(*) AS [Count], ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC, A.[CategoryID]) AS [Rank]
        FROM   Actions AS A
        GROUP BY A.[CategoryID]
    ),
    Shares AS
    (
        -- Durumlar sabit sıradadır ve kaydı olmayan durum da görünür; türler sayıya göre sıralıdır.
        SELECT IIF(O.[Kind] = 'Status', 'ContractStatus', O.[Kind]) AS [Kind], O.[ID], O.[CaptionID], O.[ID] AS [Order],
               CASE O.[Kind]
                   WHEN 'Status'      THEN (SELECT COUNT(*) FROM Revisions AS R WHERE R.[Status] = O.[ID])
                   WHEN 'HotelStatus' THEN (SELECT COUNT(*) FROM Revisions AS R WHERE R.[HotelStatus] = O.[ID])
                   ELSE (SELECT COUNT(*) FROM Actions AS A WHERE A.[Status] = O.[ID]) END AS [Count]
        FROM   [contract].[ContractOptions]() AS O
        WHERE  O.[Kind] IN ('Status', 'HotelStatus', 'ActionStatus')
        UNION ALL
        SELECT 'ActionCategory', G.[CategoryID], O.[CaptionID], G.[Rank], G.[Count]
        FROM   Categories AS G
               LEFT JOIN [contract].[ContractOptions]() AS O
                      ON  O.[Kind] = 'ActionCategory'
                      AND O.[ID]   = G.[CategoryID]
        WHERE  G.[Rank] <= @TopTypes
        UNION ALL
        SELECT 'ActionCategory', 0, NULL, @TopTypes + 1, SUM(G.[Count])
        FROM   Categories AS G
        WHERE  G.[Rank] > @TopTypes
        HAVING COUNT(*) > 0
    )
    SELECT L.[Kind], L.[Code], L.[ID], L.[Name], ISNULL(CONVERT(varchar(10), L.[Date], 23), '') AS [Date],
           L.[ContractNew], L.[ContractChanged], L.[ActionNew], L.[ActionChanged], L.[Count]
    FROM  (SELECT 1 AS [Part], 'Text' AS [Kind], T.[Code], 0 AS [ID],
                  IIF(@Language = 'TR', T.[TextTR], T.[TextEN]) AS [Name], CONVERT(date, NULL) AS [Date],
                  0 AS [ContractNew], 0 AS [ContractChanged], 0 AS [ActionNew], 0 AS [ActionChanged], 0 AS [Count],
                  0 AS [Order]
           FROM  (VALUES ('Summary', N'Summary', N'Özet'),
                         ('ContractNew', N'Contracts entered', N'Girilen kontrat'),
                         ('ContractChanged', N'Contracts changed', N'Değiştirilen kontrat'),
                         ('ActionNew', N'Actions entered', N'Girilen aksiyon'),
                         ('ActionChanged', N'Actions changed', N'Değiştirilen aksiyon'),
                         ('Contracts', N'Contracts', N'Kontratlar'),
                         ('Actions', N'Actions', N'Aksiyonlar'),
                         ('Entered', N'Entered', N'Girilen'),
                         ('Changed', N'Changed', N'Değiştirilen'),
                         ('Today', N'today', N'bugün'),
                         ('ThisWeek', N'This week', N'Bu hafta'),
                         ('LastWeek', N'Last week', N'Geçen hafta'),
                         ('Daily', N'Daily', N'Günlük'),
                         ('Weekly', N'Weekly', N'Haftalık'),
                         ('ContractStatus', N'Valid contracts by status', N'Durumuna göre geçerli kontratlar'),
                         ('HotelStatus', N'Valid contracts by hotel status', N'Otel durumuna göre geçerli kontratlar'),
                         ('ActionStatus', N'Valid actions by status', N'Durumuna göre geçerli aksiyonlar'),
                         ('ActionCategory', N'Valid actions by type', N'Türüne göre geçerli aksiyonlar'),
                         ('Imported', N'Last entry transferred from the old system:',
                          N'Eski sistemden aktarılan son hareket:')) AS T ([Code], [TextEN], [TextTR])
           UNION ALL
           SELECT 2, M.[Kind], M.[Code], 0, N'', M.[DateFrom], M.[ContractNew], M.[ContractChanged], M.[ActionNew],
                  M.[ActionChanged], 0, 0
           FROM   Moves AS M
           UNION ALL
           SELECT 3, S.[Kind], '', S.[ID],
                  COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''),
                           IIF(S.[ID] > 0, CONVERT(nvarchar(20), S.[ID]), IIF(@Language = 'TR', N'Diğer', N'Other'))),
                  NULL, 0, 0, 0, 0, S.[Count], S.[Order]
           FROM   Shares AS S
                  LEFT JOIN [system].[Captions] AS T
                         ON T.[CaptionID] = S.[CaptionID]
                  OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N
           UNION ALL
           SELECT 4, 'Imported', '', 0, N'', MAX(I.[Day]), 0, 0, 0, 0, 0, 0
           FROM   [contract].[ImportedActivity] AS I
           WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                              WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
           HAVING COUNT(*) > 0) AS L
    ORDER BY L.[Part], L.[Kind], L.[Date], L.[Order], L.[Code]
    OPTION (RECOMPILE);
END
GO

/* Kontrol: aktarılmış gün yoksa sayılar 0 görünür; ImportOldActivity çalıştırılmalıdır. */
SELECT COUNT(*) AS [ImportedDays], MIN(I.[Day]) AS [FirstDay], MAX(I.[Day]) AS [LastDay]
FROM   [contract].[ImportedActivity] AS I;
GO
