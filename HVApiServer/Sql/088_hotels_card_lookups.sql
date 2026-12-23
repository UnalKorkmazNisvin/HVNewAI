/* ============================================================================
   HappyVerse - Otel kartının seçim alanları (23.12.2026)
   Kullanıcı isteği 23.12.2026: operatör kartındaki düzenleme otel kartında da yapılacak; [Details] kolonundaki JSON
   ("Operationals") ayrı sekmede düzenlenecek.
     LocationID   -> HotelPositions seçim listesi (13417 Sakin, 13418 Merkezde ...). Alan, kaydı olmayan commons 1179
                     tipine bağlı olduğu için ad yerine numara görünüyordu.
     GroupID      -> Otel Zinciri: Category = 2 (Hotel Group) olan oteller (kullanıcı kararı 23.12.2026). Otellerin
                     çoğu kendi numarasını taşır; istemciler bu listede olmayan kayıtlı değerin adını da gösterir.
     Details.<x>  -> [Details] JSON'ındaki dizilerin seçim listesi; dizide kaydın numarası değil kodu saklanır.
     Category     -> 3 Other ve 4 Round Trips seçenekleri eklenir (kullanıcı kararı 23.12.2026; 1 Hotel ve 2 Hotel Group
                     vardı). Listedeki seçim kutusu ve karttaki Category alanı aynı seçenekleri kullanır.
   Ekran tanımı masaüstü ve web için ortaktır; istemciler yeniden oturum açınca yeni tanımı okur.
   Otel kayıtları değişmez. Önce 075 ve 085 çalışmış olmalıdır. Tekrar çalıştırılabilir.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @Lookups TABLE
(
    [Field]        varchar(50)  NOT NULL PRIMARY KEY,
    [TargetEntity] varchar(50)  NOT NULL,
    [TargetType]   int          NOT NULL,
    [FilterField]  varchar(50)  NOT NULL,
    [FilterValue]  int          NOT NULL,
    [LabelSets]    varchar(200) NOT NULL
);

INSERT INTO @Lookups ([Field], [TargetEntity], [TargetType], [FilterField], [FilterValue], [LabelSets])
VALUES ('LocationID',          '',            0,    '', 0, 'HotelPositions'),
       ('GroupID',             'hotels',      0,    'Category', 2, ''),
       ('Details.markets',     'geographics', 1112, '', 0, ''),
       ('Details.languages',   'geographics', 1118, '', 0, ''),
       ('Details.currencies',  'financials',  1132, '', 0, ''),
       ('Details.creditCards', 'financials',  1137, '', 0, ''),
       ('Details.boards',      'commons',     1151, '', 0, ''),
       ('Details.groups',      'commons',     1153, '', 0, ''),
       ('Details.operators',   'operators',   0,    '', 0, '');

-- Yeni satırların sahibi olan form, tablonun var olan bağlantılarındakiyle aynıdır.
DECLARE @FormID  int = ISNULL((SELECT MAX(L.[FormID])
                               FROM   [system].[ScreenLookups] AS L
                               WHERE  L.[Entity] = 'hotels'
                               AND    L.[Active] = 1), 0);
DECLARE @Updated int;
DECLARE @Added   int;
DECLARE @Options int;

BEGIN TRANSACTION;

UPDATE L
SET    L.[TargetEntity]    = N.[TargetEntity],
       L.[TargetType]      = N.[TargetType],
       L.[FilterField]     = N.[FilterField],
       L.[FilterValue]     = N.[FilterValue],
       L.[LabelSets]       = N.[LabelSets],
       L.[UpdatedTerminal] = 'HVSERVER',
       L.[UpdatedAt]       = SYSUTCDATETIME()
FROM   [system].[ScreenLookups] AS L WITH (UPDLOCK, HOLDLOCK)
       INNER JOIN @Lookups AS N
               ON N.[Field] = L.[Field]
WHERE  L.[Entity] = 'hotels'
AND    L.[RecordType] = 0
AND    L.[Active] = 1
AND   (L.[TargetEntity] <> N.[TargetEntity] OR L.[TargetType] <> N.[TargetType] OR L.[FilterField] <> N.[FilterField]
       OR L.[FilterValue] <> N.[FilterValue] OR L.[LabelSets] <> N.[LabelSets]);
SET @Updated = @@ROWCOUNT;

INSERT INTO [system].[ScreenLookups]
    ([Entity], [Field], [RecordType], [TargetEntity], [TargetType], [FilterField], [FilterValue], [LabelSets], [FormID])
SELECT 'hotels', N.[Field], 0, N.[TargetEntity], N.[TargetType], N.[FilterField], N.[FilterValue], N.[LabelSets],
       @FormID
FROM   @Lookups AS N
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[ScreenLookups] AS L
                   WHERE  L.[Entity] = 'hotels'
                   AND    L.[Field] = N.[Field]
                   AND    L.[RecordType] = 0
                   AND    L.[Active] = 1);
SET @Added = @@ROWCOUNT;

INSERT INTO [system].[ScreenFilterOptions]
    ([ScreenDefID], [OptionOrder], [Value], [CaptionID], [Text], [FormID])
SELECT D.[ScreenDefID], N.[Value], N.[Value], N.[CaptionID], N.[Text], D.[FormID]
FROM   [system].[ScreenDefs] AS D
       CROSS JOIN (VALUES (3, 21948, N'Other'),
                          (4, 15308, N'Round Trips')) AS N ([Value], [CaptionID], [Text])
WHERE  D.[Entity] = 'hotels'
AND    D.[TypeValue] = 0
AND    D.[Active] = 1
AND    NOT EXISTS (SELECT 1
                   FROM   [system].[ScreenFilterOptions] AS O WITH (UPDLOCK, HOLDLOCK)
                   WHERE  O.[ScreenDefID] = D.[ScreenDefID]
                   AND    O.[Active] = 1
                   AND   (O.[Value] = N.[Value] OR O.[OptionOrder] = N.[Value]));
SET @Options = @@ROWCOUNT;

COMMIT TRANSACTION;

PRINT CONCAT(N'088: hotels seçim alanları, eklenen satır: ', @Added, N', güncellenen satır: ', @Updated,
             N'; Category seçeneği, eklenen: ', @Options);
GO
