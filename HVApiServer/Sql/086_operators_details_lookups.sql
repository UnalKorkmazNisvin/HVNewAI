/* ============================================================================
   HappyVerse - Operatör kartının seçim alanları (23.12.2026)
   Kullanıcı isteği 23.12.2026: Group, Operation ve Accounting, Invoicing gibi seçimli olacak; [Details] kolonundaki
   JSON ("operationals") ayrı sekmede düzenlenecek.
     GroupID      -> operatörler
     OperationID  -> operasyon şirketleri: operatör tipi 21926 (Operation Company) olan operatörler
     AccountingID -> muhasebe şirketleri: işyeri ve muhasebe ayarları kartları ([common].[Compania])
     Details.<x>  -> [Details] JSON'ındaki operationals.<x> alanının seçim listesi. markets, languages, currencies ve
                     operators dizilerinde kaydın numarası değil kodu saklanır.
   Ekran tanımı masaüstü ve web için ortaktır; istemciler yeniden oturum açınca yeni tanımı okur.
   Operatör kayıtları değişmez. Önce 075 ve 084 çalışmış olmalıdır. Tekrar çalıştırılabilir.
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
VALUES ('GroupID',                   'operators',   0,    '',           0,     ''),
       ('OperationID',               'operators',   0,    'CategoryID', 21926, ''),
       ('AccountingID',              'compania',    0,    '',           0,     ''),
       ('Details.clientCountry',     'geographics', 1112, '',           0,     ''),
       ('Details.clientLanguage',    'geographics', 1118, '',           0,     ''),
       ('Details.apiLanguage',       'geographics', 1118, '',           0,     ''),
       ('Details.currency',          'financials',  1132, '',           0,     ''),
       ('Details.serviceType',       'commons',     1156, '',           0,     ''),
       ('Details.transferHotel',     'hotels',      0,    '',           0,     ''),
       ('Details.flightOnly',        'hotels',      0,    '',           0,     ''),
       ('Details.roundTrip',         'hotels',      0,    '',           0,     ''),
       ('Details.reservationStatus', '',            0,    '',           0,     'ReservationStatus'),
       ('Details.salesType',         '',            0,    '',           0,     'SellingStyle'),
       ('Details.applicationType',   '',            0,    '',           0,     'ApplicationStyle'),
       ('Details.contractUsage',     '',            0,    '',           0,     'ContractUsage'),
       ('Details.transferPolicy',    '',            0,    '',           0,     'TransferPolicy'),
       ('Details.paymentMethod',     '',            0,    '',           0,     'PaymentType'),
       ('Details.paymentDayType',    '',            0,    '',           0,     'PaymentDayType'),
       ('Details.markets',           'geographics', 1112, '',           0,     ''),
       ('Details.languages',         'geographics', 1118, '',           0,     ''),
       ('Details.currencies',        'financials',  1132, '',           0,     ''),
       ('Details.operators',         'operators',   0,    '',           0,     '');

-- Yeni satırların sahibi olan form, tablonun var olan bağlantılarındakiyle aynıdır.
DECLARE @FormID  int = ISNULL((SELECT MAX(L.[FormID])
                               FROM   [system].[ScreenLookups] AS L
                               WHERE  L.[Entity] = 'operators'
                               AND    L.[Active] = 1), 0);
DECLARE @Updated int;
DECLARE @Added   int;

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
WHERE  L.[Entity] = 'operators'
AND    L.[RecordType] = 0
AND    L.[Active] = 1
AND   (L.[TargetEntity] <> N.[TargetEntity] OR L.[TargetType] <> N.[TargetType] OR L.[FilterField] <> N.[FilterField]
       OR L.[FilterValue] <> N.[FilterValue] OR L.[LabelSets] <> N.[LabelSets]);
SET @Updated = @@ROWCOUNT;

INSERT INTO [system].[ScreenLookups]
    ([Entity], [Field], [RecordType], [TargetEntity], [TargetType], [FilterField], [FilterValue], [LabelSets], [FormID])
SELECT 'operators', N.[Field], 0, N.[TargetEntity], N.[TargetType], N.[FilterField], N.[FilterValue], N.[LabelSets],
       @FormID
FROM   @Lookups AS N
WHERE  NOT EXISTS (SELECT 1
                   FROM   [system].[ScreenLookups] AS L
                   WHERE  L.[Entity] = 'operators'
                   AND    L.[Field] = N.[Field]
                   AND    L.[RecordType] = 0
                   AND    L.[Active] = 1);
SET @Added = @@ROWCOUNT;

COMMIT TRANSACTION;

PRINT CONCAT(N'086: operators seçim alanları, eklenen satır: ', @Added, N', güncellenen satır: ', @Updated);
GO
