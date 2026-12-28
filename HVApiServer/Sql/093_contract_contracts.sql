/* ============================================================================
   HappyVerse - Otel kontratları, 1. aşama: kontrat başlığı, revizyonlar, paylaşımlar, pazarlar, iptal koşulları
   (form 10240 Contract Entry; 10239 Contract Monitor yalnızca okur; 25.12.2026)
   Tekrar çalıştırılabilir. Önce 000-092 script'leri çalışmış olmalıdır; ardından R001 ve R002 yeniden çalışır.

   Tablolar: [contract].[Contracts]             otel + operatör + sezon + pansiyon + döviz (eski MainID)
             [contract].[ContractRevisions]     fiyatın geçerli olduğu tarihler; RevisionNo 0 ilk fiyattır
             [contract].[ContractShares]        kontratı kullanabilen diğer operatörler
             [contract].[ContractMarkets]       kontratın geçerli olduğu ülkeler
             [contract].[ContractCancellations] iptal koşulları (girişe kalan gün, ceza gecesi)
   Numaralar: eski sistemden gelen kayıt eski numarasını korur (kontrat = MainID, revizyon = ContractID,
             paylaşım = ShareID); yeni kayıtlar 1.000.001'den başlar.
   UsageID : 13806 alış, 13807 satış. Satış kontratı [BuyingContractID] ile alış kontratına bağlanır.
   Status  : revizyonun durumu; 1 yayında, 2 incelemede, 3 beklemede
   HotelStatus: otelle durum; 1 onaylandı, 2 imzalandı, 3 taslak, 4 roll over
   Kurallar: - Yayındaki iki kontrat aynı otel, döviz ve kullanımda, ortak bir ülke ve ortak bir operatörle hem
               satış hem konaklama tarihinde çakışamaz (409). Kendi şirketlerimiz (Operators.CategoryID 21926)
               operatör karşılaştırmasına girmez.
             - Revizyonun konaklama tarihleri ilk fiyatın tarihleri içinde kalır; yayındaki revizyonların satış
               tarihleri birbiriyle çakışamaz (ilk fiyat bu karşılaştırmaya girmez).
             - Kaydedilen kontratın oteli değişmez. Satış kontratı bağlı olan alış kontratı silinemez.
             - Dönemler ve odalar 096'dadır: yeni revizyon seçilen (yoksa bir önceki) revizyonun dönem, oda ve
               fiyatlarıyla başlar; fiyatlar yüzdeyle değişebilir (115). Silineni geri alma 116'dadır. Revizyonun
               tarihi değişince dönemler yeni tarihlere uyar; paylaşım değişince odaların operatörleri güncellenir.
             - Serbest satış ([IsFreeSale]) kontratta kontenjan sayısı satışı sınırlamaz; stop sale, release ve minimum
               konaklama geçerli kalır, satılan oda sayılır. İşaretsiz kontratta 0 kontenjan "yer yok" demektir.
   Kayıt   : kontrat girişi 5. aşamaya kadar eski sistemdedir (karar 25.12.2026). [system].[SystemParameters]
             'ContractEntryOpen' = 0 iken Crud yordamları 422 döner; 1 olunca aktarım (094) çalışmaz.
   Şirket  : yeni kontratta önerilen şirket 'ContractCompanyID' parametresidir; her müşteri kendi numarasını yazar,
             0 ise şirket boş gelir. Ekrana @View = 1 listesinde 'ContractCompany' satırıyla gider.
   Yetki   : [contract].[RequireContractsGrant]; yazma 10240, okumada 10239 ve 10241 - 10245 de yeter.
   ============================================================================ */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;
GO

IF SCHEMA_ID(N'contract') IS NULL
    EXECUTE (N'CREATE SCHEMA [contract] AUTHORIZATION [dbo]');
GO

IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ContractID]'))
    CREATE SEQUENCE [contract].[ContractID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[RevisionID]'))
    CREATE SEQUENCE [contract].[RevisionID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ShareID]'))
    CREATE SEQUENCE [contract].[ShareID] AS int START WITH 1000001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[ContractMarketID]'))
    CREATE SEQUENCE [contract].[ContractMarketID] AS int START WITH 1001 INCREMENT BY 1;
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE [object_id] = OBJECT_ID(N'[contract].[CancellationID]'))
    CREATE SEQUENCE [contract].[CancellationID] AS int START WITH 1001 INCREMENT BY 1;
GO

IF OBJECT_ID(N'[contract].[Contracts]', N'U') IS NULL
    CREATE TABLE [contract].[Contracts]
    (
        [ContractID]       int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ContractID]),
        [CompanyID]        int            NOT NULL,
        [HotelID]          int            NOT NULL,
        [OperatorID]       int            NOT NULL,
        [SeasonID]         int            NOT NULL,
        [BoardID]          int            NOT NULL,
        [CurrencyID]       int            NOT NULL,
        [UsageID]          int            NOT NULL,
        [MarketID]         int            NOT NULL,
        [BuyingContractID] int            NULL,
        [ApplicationID]    int            NOT NULL DEFAULT ((14129)),
        [PricingID]        int            NOT NULL DEFAULT ((13950)),
        [DurationID]       int            NOT NULL DEFAULT ((14170)),
        [ChildrenID]       int            NOT NULL DEFAULT ((21922)),
        [PaymentID]        int            NOT NULL DEFAULT ((13914)),
        [PaymentDayID]     int            NOT NULL DEFAULT ((13919)),
        [PaymentDay]       smallint       NOT NULL DEFAULT ((0)),
        [InfantAge]        decimal(5, 2)  NOT NULL DEFAULT ((0)),
        [MinRooms]         smallint       NOT NULL DEFAULT ((0)),
        [MinStay]          smallint       NOT NULL DEFAULT ((0)),
        [IsDirectPayment]  tinyint        NOT NULL DEFAULT ((0)),
        [IsExporting]      tinyint        NOT NULL DEFAULT ((1)),
        [IsShareable]      tinyint        NOT NULL DEFAULT ((0)),
        [IsSharing]        tinyint        NOT NULL DEFAULT ((0)),
        [IsFreeSale]       tinyint        NOT NULL DEFAULT ((0)),   -- 1: kontenjan sayısı satışı sınırlamaz
        [SignedBy]         nvarchar(80)   NOT NULL DEFAULT (N''),
        [HotelSignedBy]    nvarchar(80)   NOT NULL DEFAULT (N''),
        [HotelSignedByEx]  nvarchar(80)   NOT NULL DEFAULT (N''),
        [TruvaID]          int            NOT NULL DEFAULT ((0)),
        [ReferenceID]      int            NOT NULL DEFAULT ((0)),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_Contracts] PRIMARY KEY CLUSTERED ([ContractID]),
        CONSTRAINT [FK_contract_Contracts_Company] FOREIGN KEY ([CompanyID])
            REFERENCES [common].[Company] ([CompanyID]),
        CONSTRAINT [FK_contract_Contracts_Hotels] FOREIGN KEY ([HotelID]) REFERENCES [common].[Hotels] ([HotelID]),
        CONSTRAINT [FK_contract_Contracts_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [FK_contract_Contracts_Season] FOREIGN KEY ([SeasonID]) REFERENCES [system].[Commons] ([CommonID]),
        CONSTRAINT [FK_contract_Contracts_Board] FOREIGN KEY ([BoardID]) REFERENCES [system].[Commons] ([CommonID]),
        CONSTRAINT [FK_contract_Contracts_Currency] FOREIGN KEY ([CurrencyID])
            REFERENCES [system].[Financials] ([FinancialID]),
        CONSTRAINT [FK_contract_Contracts_Market] FOREIGN KEY ([MarketID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        CONSTRAINT [FK_contract_Contracts_Buying] FOREIGN KEY ([BuyingContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        CONSTRAINT [CK_contract_Contracts_Buying]
            CHECK ([BuyingContractID] IS NULL OR ([UsageID] = 13807 AND [BuyingContractID] <> [ContractID])),
        CONSTRAINT [CK_contract_Contracts_Options]
            CHECK ([UsageID] IN (13806, 13807) AND [ApplicationID] IN (14128, 14129) AND [PricingID] = 13950
                   AND [DurationID] IN (14170, 14171) AND [ChildrenID] IN (21922, 21923)
                   AND [PaymentID] IN (13914, 13915) AND [PaymentDayID] IN (13918, 13919, 13920)),
        CONSTRAINT [CK_contract_Contracts_Numbers]
            CHECK ([PaymentDay] >= 0 AND [InfantAge] BETWEEN 0 AND 18 AND [MinRooms] >= 0 AND [MinStay] >= 0),
        CONSTRAINT [CK_contract_Contracts_Flags]
            CHECK ([IsDirectPayment] <= 1 AND [IsExporting] <= 1 AND [IsShareable] <= 1 AND [IsSharing] <= 1),
        CONSTRAINT [CK_contract_Contracts_FreeSale] CHECK ([IsFreeSale] <= 1),
        INDEX [IX_contract_Contracts_Hotel] ([HotelID], [Active], [UsageID], [CurrencyID]) INCLUDE ([OperatorID]),
        INDEX [IX_contract_Contracts_Season] ([SeasonID], [Active]) INCLUDE ([HotelID], [OperatorID], [UsageID]),
        INDEX [IX_contract_Contracts_Operator] ([OperatorID], [Active], [SeasonID]),
        INDEX [IX_contract_Contracts_Buying] ([BuyingContractID]) WHERE [BuyingContractID] IS NOT NULL,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractsHistory]));
GO

-- Serbest satış işareti 28.12.2026'da eklendi; geçmiş tablosuna da kendiliğinden eklenir.
IF COL_LENGTH(N'[contract].[Contracts]', N'IsFreeSale') IS NULL
    ALTER TABLE [contract].[Contracts]
        ADD [IsFreeSale] tinyint NOT NULL DEFAULT ((0))
            CONSTRAINT [CK_contract_Contracts_FreeSale] CHECK ([IsFreeSale] <= 1);
GO

IF OBJECT_ID(N'[contract].[ContractRevisions]', N'U') IS NULL
    CREATE TABLE [contract].[ContractRevisions]
    (
        [RevisionID]       int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[RevisionID]),
        [ContractID]       int            NOT NULL,
        [RevisionNo]       smallint       NOT NULL,
        [DateFrom]         date           NOT NULL,
        [DateTo]           date           NOT NULL,
        [SalesFrom]        date           NOT NULL,
        [SalesTo]          date           NOT NULL,
        [Signed]           date           NULL,
        [Status]           tinyint        NOT NULL DEFAULT ((3)),
        [HotelStatus]      tinyint        NOT NULL DEFAULT ((3)),
        [Notes]            nvarchar(400)  NOT NULL DEFAULT (N''),
        [Remarks]          nvarchar(3200) NOT NULL DEFAULT (N''),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractRevisions] PRIMARY KEY CLUSTERED ([RevisionID]),
        CONSTRAINT [FK_contract_ContractRevisions_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        CONSTRAINT [CK_contract_ContractRevisions_Dates]
            CHECK ([DateFrom] <= [DateTo] AND [SalesFrom] <= [SalesTo]),
        CONSTRAINT [CK_contract_ContractRevisions_Status]
            CHECK ([RevisionNo] >= 0 AND [Status] BETWEEN 1 AND 3 AND [HotelStatus] BETWEEN 1 AND 4),
        INDEX [UX_contract_ContractRevisions_No] UNIQUE ([ContractID], [RevisionNo]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractRevisions_Contract] ([ContractID], [Active], [Status])
            INCLUDE ([RevisionNo], [DateFrom], [DateTo], [SalesFrom], [SalesTo]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractRevisionsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractShares]', N'U') IS NULL
    CREATE TABLE [contract].[ContractShares]
    (
        [ShareID]          int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ShareID]),
        [ContractID]       int            NOT NULL,
        [OperatorID]       int            NOT NULL,
        [SharingID]        int            NOT NULL DEFAULT ((14319)),
        [IsExporting]      tinyint        NOT NULL DEFAULT ((1)),
        [DateFrom]         date           NULL,      -- NULL: kontratın ilk fiyatının tarihi
        [DateTo]           date           NULL,
        [SalesFrom]        date           NULL,
        [SalesTo]          date           NULL,
        [Remarks]          nvarchar(200)  NOT NULL DEFAULT (N''),
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractShares] PRIMARY KEY CLUSTERED ([ShareID]),
        CONSTRAINT [FK_contract_ContractShares_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        CONSTRAINT [FK_contract_ContractShares_Operators] FOREIGN KEY ([OperatorID])
            REFERENCES [common].[Operators] ([OperatorID]),
        CONSTRAINT [CK_contract_ContractShares_Dates]
            CHECK (([DateFrom] <= [DateTo] OR [DateFrom] IS NULL OR [DateTo] IS NULL)
                   AND ([SalesFrom] <= [SalesTo] OR [SalesFrom] IS NULL OR [SalesTo] IS NULL)),
        CONSTRAINT [CK_contract_ContractShares_Options]
            CHECK ([SharingID] IN (14319, 14321) AND [IsExporting] <= 1),
        INDEX [UX_contract_ContractShares_Operator] UNIQUE ([ContractID], [OperatorID]) WHERE [Active] = 1,
        INDEX [IX_contract_ContractShares_Operator] ([OperatorID], [Active]) INCLUDE ([ContractID]),
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractSharesHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractMarkets]', N'U') IS NULL
    CREATE TABLE [contract].[ContractMarkets]
    (
        [ContractMarketID] int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[ContractMarketID]),
        [ContractID]       int            NOT NULL,
        [CountryID]        int            NOT NULL,
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractMarkets] PRIMARY KEY CLUSTERED ([ContractMarketID]),
        CONSTRAINT [FK_contract_ContractMarkets_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        CONSTRAINT [FK_contract_ContractMarkets_Country] FOREIGN KEY ([CountryID])
            REFERENCES [system].[Geographics] ([GeographicID]),
        INDEX [UX_contract_ContractMarkets_Country] UNIQUE ([ContractID], [CountryID]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractMarketsHistory]));
GO

IF OBJECT_ID(N'[contract].[ContractCancellations]', N'U') IS NULL
    CREATE TABLE [contract].[ContractCancellations]
    (
        [CancellationID]   int            NOT NULL DEFAULT (NEXT VALUE FOR [contract].[CancellationID]),
        [ContractID]       int            NOT NULL,
        [LineNo]           tinyint        NOT NULL,
        [DaysBefore]       smallint       NOT NULL,  -- girişe kalan gün
        [Nights]           smallint       NOT NULL,  -- ceza olarak alınan gece
        [Version]          rowversion     NOT NULL,
        [Active]           tinyint        NOT NULL DEFAULT ((1)),
        [CreatedBy]        int            NULL     DEFAULT ((0)),
        [CreatedTerminal]  varchar(60)    NOT NULL DEFAULT ('HVSERVER'),
        [CreatedAt]        datetime2(0)   NOT NULL DEFAULT (SYSUTCDATETIME()),
        [UpdatedBy]        int            NULL     DEFAULT ((0)),
        [UpdatedTerminal]  varchar(60)    NOT NULL DEFAULT (''),
        [UpdatedAt]        datetime2(0)   NULL     DEFAULT (SYSUTCDATETIME()),
        [ValidFrom]        datetime2(7)   GENERATED ALWAYS AS ROW START NOT NULL,
        [ValidTo]          datetime2(7)   GENERATED ALWAYS AS ROW END   NOT NULL,
        CONSTRAINT [PK_contract_ContractCancellations] PRIMARY KEY CLUSTERED ([CancellationID]),
        CONSTRAINT [FK_contract_ContractCancellations_Contracts] FOREIGN KEY ([ContractID])
            REFERENCES [contract].[Contracts] ([ContractID]),
        CONSTRAINT [CK_contract_ContractCancellations_Values]
            CHECK ([LineNo] >= 1 AND [DaysBefore] >= 0 AND [Nights] >= 0),
        INDEX [UX_contract_ContractCancellations_Line] UNIQUE ([ContractID], [LineNo]) WHERE [Active] = 1,
        PERIOD FOR SYSTEM_TIME ([ValidFrom], [ValidTo])
    )
    WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = [contract].[ContractCancellationsHistory]));
GO

-- Eksikse eklenir; var olan değer korunur (giriş açıldıktan sonra script yeniden çalışırsa kapanmaz).
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'ContractEntryOpen', 0, N'0: contracts are entered in the old system and imported; 1: contracts are entered here'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'ContractEntryOpen');

-- Suntalya'nın veritabanında 1381 ile başlar (karar 25.12.2026), başka müşteride 0; sonradan yazılan değer korunur.
INSERT INTO [system].[SystemParameters] ([Code], [IntValue], [Notes])
SELECT 'ContractCompanyID',
       ISNULL((SELECT Y.[CompanyID] FROM [common].[Company] AS Y
               WHERE Y.[CompanyID] = 1381 AND Y.[CompanyName] = N'SUNTALYA'), 0),
       N'Company suggested for a new contract and used by the contract import (common.Company); 0: none'
WHERE  NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P WHERE P.[Code] = 'ContractCompanyID');
GO

/* Kontrat kartının sabit seçenekleri: değer -> CaptionID. Ekranın listesi ve Crud denetimi aynı yerden okur. */
CREATE OR ALTER FUNCTION [contract].[ContractOptions] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[Kind], V.[ID], V.[CaptionID]
    FROM  (VALUES ('Usage', 13806, 13806), ('Usage', 13807, 13807),
                  ('Application', 14128, 14128), ('Application', 14129, 14129),
                  ('Pricing', 13950, 13950),
                  ('Duration', 14170, 14170), ('Duration', 14171, 14171),
                  ('Children', 21922, 21922), ('Children', 21923, 21923),
                  ('Payment', 13914, 13914), ('Payment', 13915, 13915),
                  ('PaymentDay', 13918, 13918), ('PaymentDay', 13919, 13919), ('PaymentDay', 13920, 13920),
                  ('Sharing', 14319, 14319), ('Sharing', 14321, 14321),
                  ('Status', 1, 13895), ('Status', 2, 13896), ('Status', 3, 13897),
                  ('HotelStatus', 1, 21931), ('HotelStatus', 2, 21932), ('HotelStatus', 3, 21933),
                  ('HotelStatus', 4, 21934),
                  -- Dönem değişiminde fiyat (Sql\096): ilk gün, günlük, son gün
                  ('PeriodChange', 14312, 14312), ('PeriodChange', 14313, 14313), ('PeriodChange', 14314, 14314),
                  -- Aksiyonlar (Sql\102): tür, uygulama, tutar türü, etkilediği, alınışı, ilişki, seçenek, not, salon
                  ('ActionCategory', 14106, 14106), ('ActionCategory', 14107, 14107),
                  ('ActionCategory', 14108, 14108), ('ActionCategory', 14109, 14109),
                  ('ActionCategory', 14110, 14110), ('ActionCategory', 14111, 14111),
                  ('ActionCategory', 14112, 14112), ('ActionCategory', 14113, 14113),
                  ('ActionCategory', 14114, 14114), ('ActionCategory', 14115, 14115),
                  ('ActionCategory', 14116, 14116), ('ActionCategory', 14117, 14117),
                  ('ActionCategory', 14118, 14118), ('ActionCategory', 14119, 14119),
                  ('ActionCategory', 14120, 14120), ('ActionCategory', 14121, 14121),
                  ('ActionCategory', 14122, 14122), ('ActionCategory', 14123, 14123),
                  ('ActionCategory', 22317, 22317),
                  ('ActionApplication', 14128, 14128), ('ActionApplication', 14129, 14129),
                  ('ActionApplication', 14130, 14130), ('ActionApplication', 14131, 14131),
                  ('ActionApplication', 14132, 14132),
                  ('ActionAmount', 14040, 14040), ('ActionAmount', 14041, 14041),
                  ('ActionAffecting', 13962, 13962), ('ActionAffecting', 13963, 13963),
                  ('ActionAffecting', 13964, 13964), ('ActionAffecting', 13965, 13965),
                  ('ActionAffecting', 13966, 13966), ('ActionAffecting', 13971, 13971),
                  ('ActionAffecting', 13972, 13972), ('ActionAffecting', 13973, 13973),
                  ('ActionAffecting', 13974, 13974), ('ActionAffecting', 13975, 13975),
                  ('ActionAffecting', 13976, 13976),
                  ('ActionTaken', 14308, 14308), ('ActionTaken', 14309, 14309), ('ActionTaken', 14310, 14310),
                  ('ActionRelation', 13978, 13978), ('ActionRelation', 13979, 13979),
                  ('ActionRelation', 13980, 13980), ('ActionRelation', 13981, 13981),
                  ('ActionRelation', 13982, 13982), ('ActionRelation', 14050, 14050),
                  ('ActionRelation', 14051, 14051), ('ActionRelation', 14052, 14052),
                  ('ActionRelation', 14053, 14053), ('ActionRelation', 14054, 14054),
                  ('ActionRelation', 14055, 14055),
                  ('ActionOption', 14034, 14034), ('ActionOption', 14035, 14035), ('ActionOption', 14064, 14064),
                  ('ActionOption', 14065, 14065), ('ActionOption', 14066, 14066),
                  ('ActionNote', 22310, 22310), ('ActionNote', 22311, 22311), ('ActionNote', 22312, 22312),
                  ('ActionNote', 22313, 22313), ('ActionNote', 22314, 22314), ('ActionNote', 22315, 22315),
                  ('ActionNote', 22316, 22316), ('ActionNote', 22518, 22518), ('ActionNote', 22519, 22519),
                  ('ActionPlace', 22657, 22657), ('ActionPlace', 22658, 22658),
                  ('ActionStatus', 1, 21931), ('ActionStatus', 3, 21933),
                  -- Kontenjan işlemleri (Sql\107): tür ve otelin stop sale yanıtı
                  ('AllotmentType', 14207, 14207), ('AllotmentType', 14209, 14209), ('AllotmentType', 14210, 14210),
                  ('AllotmentType', 14211, 14211), ('AllotmentType', 14212, 14212), ('AllotmentType', 14213, 14213),
                  ('AllotmentType', 14214, 14214), ('AllotmentType', 14215, 14215), ('AllotmentType', 14216, 14216),
                  ('AllotmentConfirmation', 0, 14866), ('AllotmentConfirmation', 1, 21931),
                  ('AllotmentConfirmation', 3, 14869))
           AS V ([Kind], [ID], [CaptionID]);
GO

/* Kontrat yetkisi: Contract Entry (10240). Okumada (10444) aynı ekranı açan Contract Monitor (10239), Contract
   Rooms (10241), Contract Periods (10242), Contract Rates (10243), Actions (10244), Special Offers (10245) ve
   Yield (10247) formlarından birinin yetkisi de yeter. */
CREATE OR ALTER PROCEDURE [contract].[RequireContractsGrant]
(
    @UserId int,
    @Level  int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FormID int = [system].[EntityFormID]('Contracts', 0);   -- 10240

    IF @Level = 10444
        SELECT TOP (1) @FormID = G.[Form]
        FROM   [system].[UserGrantRows](@UserId) AS G
               INNER JOIN (VALUES (0), (1), (2), (3), (4), (5), (6), (7)) AS T ([EntityType])
                       ON [system].[EntityFormID]('Contracts', T.[EntityType]) = G.[Form]
        WHERE  G.[Grants] BETWEEN 10439 AND @Level;

    EXECUTE [system].[RequireGrant] @UserId, @FormID, @Level;
END
GO

/* Kontrat girişi bu sistemde açık mı? Kapalıyken elle yazılan kayıt bir sonraki aktarımda ezilirdi. */
CREATE OR ALTER PROCEDURE [contract].[RequireEntryOpen]
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'ContractEntryOpen' AND P.[IntValue] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'Contracts are still entered in the old system.';
END
GO

/* Bir otelin kontratlarını yazan işlemleri sıraya koyar (çağıranın transaction'ı bitene kadar): iki kullanıcı aynı
   anda çakışan iki kontratı yayına alamaz. Kontrat yoksa 404. @HotelID verilirse kontrata bakılmaz. */
CREATE OR ALTER PROCEDURE [contract].[LockContractHotel]
(
    @ContractID int,
    @HotelID    int = NULL OUTPUT
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Resource nvarchar(255);
    DECLARE @Result   int;

    IF @HotelID IS NULL
        SELECT @HotelID = C.[HotelID]
        FROM   [contract].[Contracts] AS C
        WHERE  C.[ContractID] = @ContractID
        AND    C.[Active] = 1;

    IF @HotelID IS NULL
        EXECUTE [system].[RaiseError] 404, 0, N'The contract was not found.';

    SET @Resource = CONCAT(N'contract.hotel.', @HotelID);
    EXECUTE @Result = sys.sp_getapplock @Resource = @Resource, @LockMode = 'Exclusive',
                                        @LockOwner = 'Transaction', @LockTimeout = 15000;
    IF @Result < 0
        EXECUTE [system].[RaiseError] 409, 0,
            N'Another user is saving a contract of this hotel. Please try again.';
END
GO

/* Kontratın operatörleri: kontratın kendi operatörü ve paylaşımdaki operatörler. */
CREATE OR ALTER FUNCTION [contract].[ContractOperators] ()
RETURNS TABLE
AS
RETURN
    SELECT C.[ContractID], C.[OperatorID]
    FROM   [contract].[Contracts] AS C
    WHERE  C.[Active] = 1
    UNION
    SELECT S.[ContractID], S.[OperatorID]
    FROM   [contract].[ContractShares] AS S
    WHERE  S.[Active] = 1;
GO

/* Verilen kontratla çakışan yayındaki kontratlar (@ContractID NULL ise bütün çiftler). Çakışma: aynı otel, döviz ve
   kullanım; ortak ülke; ortak operatör (kendi şirketlerimiz hariç); satış ve konaklama tarihleri birlikte kesişir. */
CREATE OR ALTER FUNCTION [contract].[OverlappingContracts]
(
    @ContractID int
)
RETURNS TABLE
AS
RETURN
    SELECT DISTINCT C.[ContractID], X.[ContractID] AS [OtherContractID]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[Active] = 1
                   AND R.[Status] = 1
           INNER JOIN [contract].[Contracts] AS X
                   ON  X.[HotelID] = C.[HotelID]
                   AND X.[CurrencyID] = C.[CurrencyID]
                   AND X.[UsageID] = C.[UsageID]
                   AND X.[ContractID] <> C.[ContractID]
                   AND X.[Active] = 1
           INNER JOIN [contract].[ContractRevisions] AS Y
                   ON  Y.[ContractID] = X.[ContractID]
                   AND Y.[Active] = 1
                   AND Y.[Status] = 1
                   AND Y.[DateFrom] <= R.[DateTo]
                   AND Y.[DateTo] >= R.[DateFrom]
                   AND Y.[SalesFrom] <= R.[SalesTo]
                   AND Y.[SalesTo] >= R.[SalesFrom]
    WHERE  C.[Active] = 1
    AND    (@ContractID IS NULL OR C.[ContractID] = @ContractID)
    AND    EXISTS (SELECT 1
                   FROM   [contract].[ContractMarkets] AS M
                          INNER JOIN [contract].[ContractMarkets] AS N
                                  ON  N.[CountryID] = M.[CountryID]
                                  AND N.[ContractID] = X.[ContractID]
                                  AND N.[Active] = 1
                   WHERE  M.[ContractID] = C.[ContractID]
                   AND    M.[Active] = 1)
    AND    EXISTS (SELECT 1
                   FROM   [contract].[ContractOperators]() AS A
                          INNER JOIN [contract].[ContractOperators]() AS B
                                  ON  B.[OperatorID] = A.[OperatorID]
                                  AND B.[ContractID] = X.[ContractID]
                          INNER JOIN [common].[Operators] AS O
                                  ON  O.[OperatorID] = A.[OperatorID]
                                  AND O.[CategoryID] <> 21926
                   WHERE  A.[ContractID] = C.[ContractID]);
GO

/* Kontrat yazıldıktan sonra, COMMIT'ten önce çağrılır: revizyon ve çakışma kuralları. */
CREATE OR ALTER PROCEDURE [contract].[RequireValidContract]
(
    @ContractID int
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Other   int = NULL;
    DECLARE @Message nvarchar(1000);

    IF EXISTS (SELECT 1
               FROM   [contract].[ContractRevisions] AS R
                      INNER JOIN [contract].[ContractRevisions] AS F
                              ON  F.[ContractID] = R.[ContractID]
                              AND F.[RevisionNo] = 0
                              AND F.[Active] = 1
               WHERE  R.[ContractID] = @ContractID
               AND    R.[Active] = 1
               AND    R.[RevisionNo] > 0
               AND    (R.[DateFrom] < F.[DateFrom] OR R.[DateTo] > F.[DateTo]))
        EXECUTE [system].[RaiseError] 422, 0, N'The stay dates of a revision must be within the contract dates.';

    IF EXISTS (SELECT 1
               FROM   [contract].[ContractRevisions] AS R
                      INNER JOIN [contract].[ContractRevisions] AS X
                              ON  X.[ContractID] = R.[ContractID]
                              AND X.[RevisionID] > R.[RevisionID]
                              AND X.[RevisionNo] > 0
                              AND X.[Active] = 1
                              AND X.[Status] = 1
                              AND X.[SalesFrom] <= R.[SalesTo]
                              AND X.[SalesTo] >= R.[SalesFrom]
               WHERE  R.[ContractID] = @ContractID
               AND    R.[Active] = 1
               AND    R.[Status] = 1
               AND    R.[RevisionNo] > 0)
        EXECUTE [system].[RaiseError] 409, 0, N'The sales dates of two published revisions overlap.';

    SELECT TOP (1) @Other = O.[OtherContractID]
    FROM   [contract].[OverlappingContracts](@ContractID) AS O
    ORDER BY O.[OtherContractID];

    IF @Other IS NOT NULL
    BEGIN
        SET @Message = CONCAT(N'Contract ', @Other,
                              N' is already published for the same hotel, market, operator and dates.');
        EXECUTE [system].[RaiseError] 409, 0, @Message;
    END;
END
GO

/* Bir revizyonun kendi tarih kuralları (eski CheckDates, tür 0). */
CREATE OR ALTER PROCEDURE [contract].[RequireContractDates]
(
    @DateFrom  date,
    @DateTo    date,
    @SalesFrom date,
    @SalesTo   date,
    @Signed    date
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @DateFrom > @DateTo
        EXECUTE [system].[RaiseError] 400, 21051, N'The start date cannot be later than the end date.';

    IF @SalesFrom > @SalesTo
        EXECUTE [system].[RaiseError] 400, 21085, N'The sales start date cannot be later than the sales end date.';

    IF @Signed > @DateFrom
        EXECUTE [system].[RaiseError] 400, 22328, N'The contract cannot start before its signature date.';

    IF @SalesFrom > @DateFrom OR @SalesTo > @DateTo
        EXECUTE [system].[RaiseError] 400, 21507, N'The sales dates cannot be later than the contract dates.';
END
GO

/* Satış kontratının bağlandığı kontrat: aynı otelin aktif alış kontratı olmalıdır. NULL ve 0 bağlantı yok demektir. */
CREATE OR ALTER PROCEDURE [contract].[RequireBuyingContract]
(
    @ContractID       int,
    @UsageID          int,
    @BuyingContractID int,
    @HotelID          int
)
AS
BEGIN
    SET NOCOUNT ON;

    IF @UsageID = 13807
       AND EXISTS (SELECT 1 FROM [contract].[Contracts] AS X
                   WHERE X.[BuyingContractID] = @ContractID AND X.[Active] = 1)
        EXECUTE [system].[RaiseError] 422, 0, N'A selling contract is linked to this contract.';

    IF ISNULL(@BuyingContractID, 0) <= 0
        RETURN;

    IF @UsageID <> 13807
       OR NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS X
                      WHERE X.[ContractID] = @BuyingContractID AND X.[UsageID] = 13806 AND X.[HotelID] = @HotelID
                      AND   X.[Active] = 1)
        EXECUTE [system].[RaiseError] 422, 0,
            N'A selling contract can only be linked to a buying contract of the same hotel.';
END
GO

/* Eski ekranların birlikte işaretlenen operatörleri (ContractUtils.pas PWGroupOperators): VTO, DERG, DERA ve DERS.
   Birinde açılan paylaşım, export ve aksiyon tarafı diğerlerinde de açılır; kapatmak tek operatör içindir. */
CREATE OR ALTER FUNCTION [contract].[JointOperators] ()
RETURNS TABLE
AS
RETURN
    SELECT V.[OperatorID]
    FROM  (VALUES (1127), (1076), (1160), (1159)) AS V ([OperatorID]);
GO

/* Kontratlar: otel adı, sonra en yeni dönem başta. Tarihler ve durumlar ilk fiyatındır (RevisionNo 0); RevisionCount
   sonraki revizyonların, ShareCount paylaşımdaki operatörlerin sayısıdır. Süzgeçler: <= 0 ise tümü.
     @OperatorID : kontratın operatörü; paylaşımla kullanan operatörler de bulunur.
     @StayOn     : bu günde konaklamaya açık kontratlar.
     @Search     : otel adı / kodu, operatör kodu ya da kontrat numarası.
     @SortBy     : Hotel (varsayılan), Operator, Date, Sales, Status, Id; başına '-' azalan sıra.
     @Page       : 1'den başlar. @PageSize: boş ya da <= 0 ise sayfalama yok; en çok 500.
   @View = 1: ekranın seçim listeleri. Kolonlar: Kind (Season, Board, Currency, Market, Country, Operator, Company ve
     [contract].[ContractOptions] türleri), ID, Code, Name, DateFrom / DateTo (sezonun dönemi). Market ve Country
     satırlarında ayrıca IconID, IsOperational (operasyonel ülke: Geographics.IsSpecial; pazar grubunda 1) ve pazar
     grubunun CountryIDs'i (virgülle).
     Currency satırında IsOperational: operasyonel döviz (Financials.IsSpecial). Operator satırında GroupCode: ortak
    işaretlenen operatörlerde ([contract].[JointOperators]) '#JOINT', diğerlerinde ana kod (AlterCode ya da kendi kodu).
     Pazar grupları ülkelerden önce gelir. */
CREATE OR ALTER PROCEDURE [contract].[GetContractsList]
(
    @UserId      int,
    @Language    varchar(3)    = 'EN',
    @CompanyID   int           = 0,
    @HotelID     int           = 0,
    @OperatorID  int           = 0,
    @SeasonID    int           = 0,
    @UsageID     int           = 0,
    @MarketID    int           = 0,
    @Status      smallint      = 0,
    @HotelStatus smallint      = 0,
    @StayOn      date          = NULL,
    @Exported    tinyint       = 0,   -- 1: export edilenler; @OperatorID doluysa onun paylaşımında da export açık
    @View        tinyint       = 0,
    @Search      nvarchar(100) = NULL,
    @SortBy      varchar(20)   = NULL,
    @Page        int           = NULL,
    @PageSize    int           = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    IF @View = 1
    BEGIN
        SELECT L.[Kind], L.[ID], L.[Code], L.[Name], L.[DateFrom], L.[DateTo], ISNULL(M.[IconID], 0) AS [IconID],
               COALESCE(M.[IsOperational], IIF(X.[IsSpecial] = 1, 1, 0)) AS [IsOperational],
               ISNULL(M.[CountryIDs], '') AS [CountryIDs],
               IIF(J.[OperatorID] IS NULL, ISNULL(NULLIF(A.[AlterCode], N''), ISNULL(A.[OperatorCode], N'')),
                   N'#JOINT') AS [GroupCode]
        FROM  (SELECT IIF(C.[CommonType] = 1197, 'Season', 'Board') AS [Kind], C.[CommonID] AS [ID],
                      ISNULL(C.[CommonCode], N'') AS [Code],
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), C.[CommonCode], N'') AS [Name],
                      IIF(C.[CommonType] = 1197, CONVERT(varchar(10), C.[DateFrom], 23), '') AS [DateFrom],
                      IIF(C.[CommonType] = 1197, CONVERT(varchar(10), C.[DateTo], 23), '') AS [DateTo],
                      IIF(C.[CommonType] = 1197, -C.[Order], C.[Order]) AS [Order]
               FROM   [system].[Commons] AS C
                      CROSS APPLY [system].[CaptionTexts](C.[CommonName], @Language) AS N
               WHERE  C.[CommonType] IN (1151, 1197)
               AND    C.[Active] = 1
               AND    C.[Status] = 1
               UNION ALL
               SELECT 'Currency', F.[FinancialID], ISNULL(F.[FinancialCode], N''),
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), F.[FinancialCode], N''), '', '',
                      F.[Order]
               FROM   [system].[Financials] AS F
                      CROSS APPLY [system].[CaptionTexts](F.[FinancialName], @Language) AS N
               WHERE  F.[FinancialType] = 1132
               AND    F.[Active] = 1
               AND    F.[Status] = 1
               UNION ALL
               -- Pazar ülke ya da pazar grubu olabilir; ülke listesi (Country) kontratın geçerli olduğu ülkelerdir.
               SELECT K.[Kind], G.[GeographicID], ISNULL(G.[GeographicCode], N''),
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), G.[GeographicCode], N''), '', '',
                      IIF(K.[Type] = 1123, 0, 1)
               FROM   [system].[Geographics] AS G
                      CROSS APPLY [system].[CaptionTexts](G.[GeographicName], @Language) AS N
                      CROSS JOIN (VALUES ('Market', 1112), ('Market', 1123), ('Country', 1112)) AS K ([Kind], [Type])
               WHERE  G.[GeographicType] = K.[Type]
               AND    G.[Active] = 1
               AND    G.[Status] = 1
               UNION ALL
               SELECT 'Operator', O.[OperatorID], ISNULL(O.[OperatorCode], N''),
                      COALESCE(NULLIF(N.TextUser, N''), NULLIF(N.TextEN, N''), O.[OperatorCode], N''), '', '', 0
               FROM   [common].[Operators] AS O
                      CROSS APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
               WHERE  O.[Active] = 1
               AND    O.[Status] = 1
               UNION ALL
               SELECT 'Company', Y.[CompanyID], Y.[CompanyCode], Y.[CompanyName], '', '', 0
               FROM   [common].[Company] AS Y
               WHERE  Y.[CategoryID] = 10392
               AND    Y.[Active] = 1
               UNION ALL
               -- Yeni kontratta önerilen şirket; tanımlı değilse satır yoktur.
               SELECT 'ContractCompany', P.[IntValue], N'', N'', '', '', 0
               FROM   [system].[SystemParameters] AS P
               WHERE  P.[Code] = 'ContractCompanyID'
               AND    P.[IntValue] > 0
               UNION ALL
               SELECT P.[Kind], P.[ID], N'', COALESCE(NULLIF(N.TextUser, N''), N.TextEN, N''), '', '', P.[ID]
               FROM   [contract].[ContractOptions]() AS P
                      LEFT JOIN [system].[Captions] AS T
                             ON T.[CaptionID] = P.[CaptionID]
                      OUTER APPLY [system].[CaptionTexts](T.[CaptionName], @Language) AS N) AS L
               -- Pazar grubunun ülkeleri kartındaki kodlardır (["AT","DE"]; Sql\120 ile aynı kural).
               OUTER APPLY (SELECT G.[IconID],
                                   IIF(G.[GeographicType] = 1123 OR G.[IsSpecial] = 1, 1, 0) AS [IsOperational],
                                   (SELECT STRING_AGG(CONVERT(varchar(max), X.[GeographicID]), ',')
                                               WITHIN GROUP (ORDER BY X.[GeographicCode])
                                    FROM   [system].[Geographics] AS X
                                    WHERE  G.[GeographicType] = 1123
                                    AND    X.[GeographicType] = 1112
                                    AND    X.[Active] = 1
                                    AND    EXISTS (SELECT 1
                                                   FROM   OPENJSON(IIF(ISJSON(G.[Details]) = 1, G.[Details],
                                                                       N'[]')) AS E
                                                   WHERE  E.[type] = 1
                                                   AND    E.[value] = X.[GeographicCode]
                                                              COLLATE DATABASE_DEFAULT)) AS [CountryIDs]
                            FROM   [system].[Geographics] AS G
                            WHERE  L.[Kind] IN ('Market', 'Country')
                            AND    G.[GeographicID] = L.[ID]) AS M
               LEFT JOIN [system].[Financials] AS X
                      ON X.[FinancialID] = L.[ID]
                     AND L.[Kind] = 'Currency'
               LEFT JOIN [common].[Operators] AS A
                      ON A.[OperatorID] = L.[ID]
                     AND L.[Kind] = 'Operator'
               LEFT JOIN [contract].[JointOperators]() AS J
                      ON J.[OperatorID] = A.[OperatorID]
        ORDER BY L.[Kind], L.[Order], L.[Name], L.[ID];

        RETURN;
    END;

    DECLARE @Size int    = IIF(ISNULL(@PageSize, 0) <= 0, NULL, IIF(@PageSize > 500, 500, @PageSize));
    DECLARE @Skip bigint = IIF(@Size IS NULL OR ISNULL(@Page, 1) < 1, 0, CAST(ISNULL(@Page, 1) - 1 AS bigint) * @Size);
    DECLARE @Sort varchar(20) = UPPER(LTRIM(RTRIM(ISNULL(@SortBy, ''))));
    DECLARE @Like nvarchar(210) = NULL;
    SET @Search = LTRIM(RTRIM(ISNULL(@Search, N'')));
    IF @Search <> N''
        SET @Like = N'%' + REPLACE(REPLACE(REPLACE(REPLACE(@Search, N'\', N'\\'), N'%', N'\%'), N'_', N'\_'),
                                   N'[', N'\[') + N'%';

    SELECT C.[ContractID], C.[CompanyID], C.[HotelID], ISNULL(H.[HotelCode], '') AS [HotelCode],
           ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName], C.[OperatorID],
           ISNULL(O.[OperatorCode], N'') AS [OperatorCode],
           ISNULL(NULLIF(ONM.TextUser, N''), ISNULL(ONM.TextEN, N'')) AS [OperatorName], C.[SeasonID],
           ISNULL(S.[CommonCode], N'') AS [SeasonCode], C.[BoardID], ISNULL(B.[CommonCode], N'') AS [BoardCode],
           C.[CurrencyID], ISNULL(F.[FinancialCode], N'') AS [CurrencyCode], C.[UsageID], C.[MarketID],
           ISNULL(G.[GeographicCode], N'') AS [MarketCode], ISNULL(C.[BuyingContractID], 0) AS [BuyingContractID],
           R.[DateFrom], R.[DateTo], R.[SalesFrom], R.[SalesTo],
           ISNULL(CONVERT(varchar(10), R.[Signed], 23), '') AS [Signed], R.[Status], R.[HotelStatus],
           (SELECT COUNT(*) FROM [contract].[ContractRevisions] AS X
            WHERE X.[ContractID] = C.[ContractID] AND X.[RevisionNo] > 0 AND X.[Active] = 1) AS [RevisionCount],
           (SELECT COUNT(*) FROM [contract].[ContractShares] AS X
            WHERE X.[ContractID] = C.[ContractID] AND X.[Active] = 1) AS [ShareCount],
           COUNT(*) OVER () AS [TotalCount]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [contract].[ContractRevisions] AS R
                   ON  R.[ContractID] = C.[ContractID]
                   AND R.[RevisionNo] = 0
                   AND R.[Active] = 1
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS ONM
           INNER JOIN [system].[Commons] AS S
                   ON S.[CommonID] = C.[SeasonID]
           INNER JOIN [system].[Commons] AS B
                   ON B.[CommonID] = C.[BoardID]
           INNER JOIN [system].[Financials] AS F
                   ON F.[FinancialID] = C.[CurrencyID]
           INNER JOIN [system].[Geographics] AS G
                   ON G.[GeographicID] = C.[MarketID]
    WHERE  C.[Active] = 1
    AND    (ISNULL(@CompanyID, 0) <= 0 OR C.[CompanyID] = @CompanyID)
    AND    (ISNULL(@HotelID, 0) <= 0 OR C.[HotelID] = @HotelID)
    AND    (ISNULL(@SeasonID, 0) <= 0 OR C.[SeasonID] = @SeasonID)
    AND    (ISNULL(@UsageID, 0) <= 0 OR C.[UsageID] = @UsageID)
    AND    (ISNULL(@MarketID, 0) <= 0 OR C.[MarketID] = @MarketID)
    AND    (ISNULL(@Status, 0) <= 0 OR R.[Status] = @Status)
    AND    (ISNULL(@HotelStatus, 0) <= 0 OR R.[HotelStatus] = @HotelStatus)
    AND    (@StayOn IS NULL OR @StayOn BETWEEN R.[DateFrom] AND R.[DateTo])
    AND    (ISNULL(@OperatorID, 0) <= 0 OR C.[OperatorID] = @OperatorID
            OR EXISTS (SELECT 1 FROM [contract].[ContractShares] AS X
                       WHERE X.[ContractID] = C.[ContractID] AND X.[OperatorID] = @OperatorID AND X.[Active] = 1))
    AND    (ISNULL(@Exported, 0) = 0
            OR (C.[IsExporting] = 1
                AND (ISNULL(@OperatorID, 0) <= 0 OR C.[OperatorID] = @OperatorID
                     OR EXISTS (SELECT 1 FROM [contract].[ContractShares] AS X
                                WHERE X.[ContractID] = C.[ContractID] AND X.[OperatorID] = @OperatorID
                                AND   X.[IsExporting] = 1 AND X.[Active] = 1))))
    AND    (@Like IS NULL OR HN.TextEN LIKE @Like ESCAPE N'\' OR HN.TextUser LIKE @Like ESCAPE N'\'
            OR H.[HotelCode] LIKE @Like ESCAPE N'\' OR O.[OperatorCode] LIKE @Like ESCAPE N'\'
            OR C.[ContractID] = TRY_CONVERT(int, @Search))
    ORDER BY CASE WHEN @Sort = 'OPERATOR' THEN O.[OperatorCode] END,
             CASE WHEN @Sort = '-OPERATOR' THEN O.[OperatorCode] END DESC,
             CASE WHEN @Sort = 'DATE' THEN R.[DateFrom] END,
             CASE WHEN @Sort = '-DATE' THEN R.[DateFrom] END DESC,
             CASE WHEN @Sort = 'SALES' THEN R.[SalesFrom] END,
             CASE WHEN @Sort = '-SALES' THEN R.[SalesFrom] END DESC,
             CASE WHEN @Sort = 'STATUS' THEN R.[Status] END,
             CASE WHEN @Sort = '-STATUS' THEN R.[Status] END DESC,
             CASE WHEN @Sort = 'ID' THEN C.[ContractID] END,
             CASE WHEN @Sort = '-ID' THEN C.[ContractID] END DESC,
             CASE WHEN @Sort = '-HOTEL' THEN HN.TextEN END DESC,
             HN.TextEN, C.[HotelID], R.[DateFrom] DESC, C.[ContractID]
    OFFSET @Skip ROWS FETCH NEXT ISNULL(@Size, 2147483647) ROWS ONLY
    OPTION (RECOMPILE);
END
GO

/* Tek kontrat. CountryIDs: geçerli olduğu ülkeler (virgülle), Countries: kodları. EntryOpen 0 ise kontrat yalnızca
   okunur (giriş eski sistemdedir). Kayıt yoksa ya da silinmişse satır dönmez. */
CREATE OR ALTER PROCEDURE [contract].[GetContractsItem]
(
    @ContractID int,
    @UserId     int,
    @Language   varchar(3) = 'EN'
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT C.[ContractID], C.[CompanyID], C.[HotelID],
           ISNULL(NULLIF(HN.TextUser, N''), ISNULL(HN.TextEN, N'')) AS [HotelName], C.[OperatorID],
           ISNULL(NULLIF(ONM.TextUser, N''), ISNULL(ONM.TextEN, N'')) AS [OperatorName], C.[SeasonID], C.[BoardID],
           C.[CurrencyID], C.[UsageID], C.[MarketID], ISNULL(C.[BuyingContractID], 0) AS [BuyingContractID],
           C.[ApplicationID], C.[PricingID], C.[DurationID], C.[ChildrenID], C.[PaymentID], C.[PaymentDayID],
           C.[PaymentDay], C.[InfantAge], C.[MinRooms], C.[MinStay], C.[IsDirectPayment], C.[IsExporting],
           C.[IsShareable], C.[IsSharing], C.[IsFreeSale], C.[SignedBy], C.[HotelSignedBy], C.[HotelSignedByEx],
           C.[TruvaID], C.[ReferenceID],
           ISNULL(M.[CountryIDs], '') AS [CountryIDs], ISNULL(M.[Countries], N'') AS [Countries],
           (SELECT COUNT(*) FROM [common].[Rooms] AS X
            WHERE X.[HotelID] = C.[HotelID] AND X.[Active] = 1 AND X.[Status] = 1 AND X.[Order] <> 99) AS [RoomCount],
           ISNULL(H.[TotalRooms], 0) AS [TotalRooms],
           ISNULL((SELECT MAX(X.[ContractID]) FROM [contract].[Contracts] AS X
                   WHERE X.[BuyingContractID] = C.[ContractID] AND X.[Active] = 1), 0) AS [SellingContractID],
           ISNULL((SELECT P.[IntValue] FROM [system].[SystemParameters] AS P
                   WHERE P.[Code] = 'ContractEntryOpen'), 0) AS [EntryOpen],
           CONVERT(bigint, C.[Version]) AS [RowVersion]
    FROM   [contract].[Contracts] AS C
           INNER JOIN [common].[Hotels] AS H
                   ON H.[HotelID] = C.[HotelID]
           OUTER APPLY [system].[CaptionTexts](H.[HotelName], @Language) AS HN
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = C.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS ONM
           OUTER APPLY (SELECT STRING_AGG(CONVERT(varchar(max), X.[CountryID]), ',')
                                   WITHIN GROUP (ORDER BY G.[GeographicCode]) AS [CountryIDs],
                               STRING_AGG(CONVERT(nvarchar(max), G.[GeographicCode]), N', ')
                                   WITHIN GROUP (ORDER BY G.[GeographicCode]) AS [Countries]
                        FROM   [contract].[ContractMarkets] AS X
                               INNER JOIN [system].[Geographics] AS G
                                       ON G.[GeographicID] = X.[CountryID]
                        WHERE  X.[ContractID] = C.[ContractID]
                        AND    X.[Active] = 1) AS M
    WHERE  C.[ContractID] = @ContractID
    AND    C.[Active] = 1;
END
GO

/* Kontratla birlikte kaydedilen paylaşımlar (CrudContracts @Shares). Yalnızca değişen operatörler gelir:
     [{"OperatorID":1,"IsShared":1,"SharingID":14319,"IsExporting":1,"DateFrom":"2027-04-01","DateTo":null,
       "SalesFrom":null,"SalesTo":null,"Remarks":"","RowVersion":123}]
   IsShared 0 paylaşımı kaldırır. Listede olmayan operatörün paylaşımına dokunulmaz; boş tarih kontratın tarihidir.
   RowVersion verilmişse satır o günden beri değişmemiş olmalıdır. İç yordam: transaction'ı ve yetkiyi çağıran
   yönetir. */
CREATE OR ALTER PROCEDURE [contract].[SetContractShares]
(
    @ContractID   int,
    @Shares       nvarchar(max),
    @UserId       int,
    @UserTerminal varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISJSON(@Shares) = 0
        EXECUTE [system].[RaiseError] 400, 0, N'The operator list is not valid.';

    CREATE TABLE #Shares
    (
        [OperatorID]  int           NULL,
        [IsShared]    tinyint       NULL,
        [SharingID]   int           NOT NULL,
        [IsExporting] tinyint       NOT NULL,
        [DateFrom]    date          NULL,
        [DateTo]      date          NULL,
        [SalesFrom]   date          NULL,
        [SalesTo]     date          NULL,
        [Remarks]     nvarchar(200) NOT NULL,
        [RowVersion]  bigint        NULL,
        [IsBadDate]   bit           NOT NULL
    );

    INSERT INTO #Shares
    SELECT J.[OperatorID], ISNULL(J.[IsShared], 1), ISNULL(J.[SharingID], 14319), ISNULL(J.[IsExporting], 1),
           D.[DateFrom], D.[DateTo], D.[SalesFrom], D.[SalesTo], ISNULL(J.[Remarks], N''), J.[RowVersion],
           IIF((NULLIF(J.[DateFrom], '') IS NOT NULL AND D.[DateFrom] IS NULL)
               OR (NULLIF(J.[DateTo], '') IS NOT NULL AND D.[DateTo] IS NULL)
               OR (NULLIF(J.[SalesFrom], '') IS NOT NULL AND D.[SalesFrom] IS NULL)
               OR (NULLIF(J.[SalesTo], '') IS NOT NULL AND D.[SalesTo] IS NULL), 1, 0)
    FROM   OPENJSON(@Shares)
           WITH ([OperatorID] int, [IsShared] tinyint, [SharingID] int, [IsExporting] tinyint, [DateFrom] varchar(10),
                 [DateTo] varchar(10), [SalesFrom] varchar(10), [SalesTo] varchar(10), [Remarks] nvarchar(200),
                 [RowVersion] bigint) AS J
           CROSS APPLY (SELECT TRY_CONVERT(date, NULLIF(J.[DateFrom], ''), 23) AS [DateFrom],
                               TRY_CONVERT(date, NULLIF(J.[DateTo], ''), 23) AS [DateTo],
                               TRY_CONVERT(date, NULLIF(J.[SalesFrom], ''), 23) AS [SalesFrom],
                               TRY_CONVERT(date, NULLIF(J.[SalesTo], ''), 23) AS [SalesTo]) AS D;

    IF EXISTS (SELECT 1 FROM #Shares AS S
               WHERE S.[IsShared] > 1 OR S.[IsExporting] > 1 OR S.[SharingID] NOT IN (14319, 14321)
               OR    S.[IsBadDate] = 1)
        EXECUTE [system].[RaiseError] 400, 0, N'One of the sharing values is not valid.';

    IF EXISTS (SELECT 1 FROM #Shares AS S GROUP BY S.[OperatorID] HAVING COUNT(*) > 1)
       OR EXISTS (SELECT 1 FROM #Shares AS S
                  WHERE S.[IsShared] = 1
                  AND   NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O
                                    WHERE O.[OperatorID] = S.[OperatorID] AND O.[Active] = 1))
        EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';

    IF EXISTS (SELECT 1
               FROM   #Shares AS S
                      INNER JOIN [contract].[Contracts] AS C
                              ON  C.[ContractID] = @ContractID
                              AND C.[OperatorID] = S.[OperatorID]
               WHERE  S.[IsShared] = 1)
        EXECUTE [system].[RaiseError] 409, 0, N'The operator already uses this contract.';

    IF EXISTS (SELECT 1
               FROM   #Shares AS S
                      LEFT JOIN [contract].[ContractShares] AS X WITH (UPDLOCK, HOLDLOCK)
                             ON  X.[ContractID] = @ContractID
                             AND X.[OperatorID] = S.[OperatorID]
                             AND X.[Active] = 1
               WHERE  S.[RowVersion] IS NOT NULL
               AND    (X.[ShareID] IS NULL OR CONVERT(bigint, X.[Version]) <> S.[RowVersion]))
        EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

    -- Eski kural (CheckDates, tür 9): paylaşımın tarihleri kontratın tarihleri içinde kalır.
    IF EXISTS (SELECT 1
               FROM   #Shares AS S
                      INNER JOIN [contract].[ContractRevisions] AS R
                              ON  R.[ContractID] = @ContractID
                              AND R.[RevisionNo] = 0
                              AND R.[Active] = 1
               WHERE  S.[IsShared] = 1
               AND    (S.[DateFrom] > S.[DateTo]
                       OR S.[SalesFrom] > S.[SalesTo]
                       OR S.[DateFrom] NOT BETWEEN R.[DateFrom] AND R.[DateTo]
                       OR S.[DateTo] NOT BETWEEN R.[DateFrom] AND R.[DateTo]
                       OR S.[SalesFrom] NOT BETWEEN R.[SalesFrom] AND R.[SalesTo]
                       OR S.[SalesTo] NOT BETWEEN R.[SalesFrom] AND R.[SalesTo]))
        EXECUTE [system].[RaiseError] 400, 22421, N'The sharing dates must be within the contract dates.';

    UPDATE X
    SET    [Active]          = IIF(S.[IsShared] = 1, 1, 9),
           [SharingID]       = IIF(S.[IsShared] = 1, S.[SharingID], X.[SharingID]),
           [IsExporting]     = IIF(S.[IsShared] = 1, S.[IsExporting], X.[IsExporting]),
           [DateFrom]        = IIF(S.[IsShared] = 1, S.[DateFrom], X.[DateFrom]),
           [DateTo]          = IIF(S.[IsShared] = 1, S.[DateTo], X.[DateTo]),
           [SalesFrom]       = IIF(S.[IsShared] = 1, S.[SalesFrom], X.[SalesFrom]),
           [SalesTo]         = IIF(S.[IsShared] = 1, S.[SalesTo], X.[SalesTo]),
           [Remarks]         = IIF(S.[IsShared] = 1, S.[Remarks], X.[Remarks]),
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractShares] AS X
           INNER JOIN #Shares AS S
                   ON S.[OperatorID] = X.[OperatorID]
    WHERE  X.[ContractID] = @ContractID
    AND    X.[Active] = 1;

    INSERT INTO [contract].[ContractShares]
           ([ContractID], [OperatorID], [SharingID], [IsExporting], [DateFrom], [DateTo], [SalesFrom], [SalesTo],
            [Remarks], [CreatedBy], [CreatedTerminal])
    SELECT @ContractID, S.[OperatorID], S.[SharingID], S.[IsExporting], S.[DateFrom], S.[DateTo], S.[SalesFrom],
           S.[SalesTo], S.[Remarks], @UserId, @UserTerminal
    FROM   #Shares AS S
    WHERE  S.[IsShared] = 1
    AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractShares] AS X
                       WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = S.[OperatorID] AND X.[Active] = 1);
END
GO

/* Kontratla birlikte kaydedilen iptal koşulları (CrudContracts @Cancellations): listenin tamamı, sırasıyla
     [{"DaysBefore":0,"Nights":3},{"DaysBefore":3,"Nights":1}]
   Aynı günün koşulu güncellenir, listede olmayan kaldırılır. İki değeri de 0 olan satır koşul değildir (eski ekranın
   boş satırları). İç yordam: transaction'ı ve yetkiyi çağıran yönetir. */
CREATE OR ALTER PROCEDURE [contract].[SetContractCancellations]
(
    @ContractID    int,
    @Cancellations nvarchar(max),
    @UserId        int,
    @UserTerminal  varchar(60)
)
AS
BEGIN
    SET NOCOUNT ON;

    IF ISJSON(@Cancellations) = 0
        EXECUTE [system].[RaiseError] 400, 0, N'The cancellation rules are not valid.';

    CREATE TABLE #Rules
    (
        [LineNo]     tinyint  NOT NULL PRIMARY KEY,
        [DaysBefore] smallint NOT NULL,
        [Nights]     smallint NOT NULL
    );

    INSERT INTO #Rules
    SELECT ROW_NUMBER() OVER (ORDER BY CONVERT(int, A.[key])), J.[DaysBefore], J.[Nights]
    FROM   OPENJSON(@Cancellations) AS A
           CROSS APPLY (SELECT ISNULL(CONVERT(smallint, JSON_VALUE(A.[value], '$.DaysBefore')), 0) AS [DaysBefore],
                               ISNULL(CONVERT(smallint, JSON_VALUE(A.[value], '$.Nights')), 0) AS [Nights]) AS J
    WHERE  A.[type] = 5
    AND    (J.[DaysBefore] <> 0 OR J.[Nights] <> 0);

    IF EXISTS (SELECT 1 FROM #Rules AS U WHERE U.[DaysBefore] < 0 OR U.[Nights] < 0)
        EXECUTE [system].[RaiseError] 400, 0, N'The days before check-in and the nights must be zero or more.';

    IF EXISTS (SELECT 1 FROM #Rules AS U GROUP BY U.[DaysBefore] HAVING COUNT(*) > 1)
        EXECUTE [system].[RaiseError] 409, 0, N'There is already a cancellation rule for this day.';

    UPDATE X
    SET    [Active]          = 9,
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractCancellations] AS X
    WHERE  X.[ContractID] = @ContractID
    AND    X.[Active] = 1
    AND    NOT EXISTS (SELECT 1 FROM #Rules AS U WHERE U.[DaysBefore] = X.[DaysBefore]);

    UPDATE X
    SET    [LineNo]          = U.[LineNo],
           [Nights]          = U.[Nights],
           [UpdatedBy]       = @UserId,
           [UpdatedTerminal] = @UserTerminal,
           [UpdatedAt]       = SYSUTCDATETIME()
    FROM   [contract].[ContractCancellations] AS X
           INNER JOIN #Rules AS U
                   ON U.[DaysBefore] = X.[DaysBefore]
    WHERE  X.[ContractID] = @ContractID
    AND    X.[Active] = 1
    AND    (X.[LineNo] <> U.[LineNo] OR X.[Nights] <> U.[Nights]);

    INSERT INTO [contract].[ContractCancellations]
           ([ContractID], [LineNo], [DaysBefore], [Nights], [CreatedBy], [CreatedTerminal])
    SELECT @ContractID, U.[LineNo], U.[DaysBefore], U.[Nights], @UserId, @UserTerminal
    FROM   #Rules AS U
    WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractCancellations] AS X
                       WHERE X.[ContractID] = @ContractID AND X.[DaysBefore] = U.[DaysBefore] AND X.[Active] = 1);
END
GO

/* @Request: CREATE | UPDATE | DELETE.
   CREATE: kontrat, ilk fiyatı (RevisionNo 0) ve varsayılan paylaşımları (operatör kartındaki
     Details.operationals.operators kodları) birlikte ekler. @DateFrom ... @Remarks ilk fiyatın alanlarıdır; sonradan
     [contract].[CrudContractRevisions] ile değişir, UPDATE'te verilirse 400.
   UPDATE: NULL gelen alan değişmez. Otel değiştirilemez (422). @BuyingContractID 0 ise bağlantı kaldırılır.
   @CountryIDs: geçerli ülkeler, virgülle ayrılmış GeographicID; CREATE'te zorunludur.
   DELETE: Active = 9 (alt kayıtlarıyla). Satış kontratı bağlı alış kontratı silinemez (422). Rezervasyon denetimi
     rezervasyon modülüyle eklenecektir; o tablolar bu veritabanında henüz yoktur. */
CREATE OR ALTER PROCEDURE [contract].[CrudContracts]
(
    @ContractID       int,
    @CompanyID        int            = NULL,
    @HotelID          int            = NULL,
    @OperatorID       int            = NULL,
    @SeasonID         int            = NULL,
    @BoardID          int            = NULL,
    @CurrencyID       int            = NULL,
    @UsageID          int            = NULL,
    @MarketID         int            = NULL,
    @BuyingContractID int            = NULL,
    @ApplicationID    int            = NULL,
    @PricingID        int            = NULL,
    @DurationID       int            = NULL,
    @ChildrenID       int            = NULL,
    @PaymentID        int            = NULL,
    @PaymentDayID     int            = NULL,
    @PaymentDay       smallint       = NULL,
    @InfantAge        decimal(5, 2)  = NULL,
    @MinRooms         smallint       = NULL,
    @MinStay          smallint       = NULL,
    @IsDirectPayment  tinyint        = NULL,
    @IsExporting      tinyint        = NULL,
    @IsShareable      tinyint        = NULL,
    @IsSharing        tinyint        = NULL,
    @IsFreeSale       tinyint        = NULL,
    @SignedBy         nvarchar(80)   = NULL,
    @HotelSignedBy    nvarchar(80)   = NULL,
    @HotelSignedByEx  nvarchar(80)   = NULL,
    @CountryIDs       varchar(4000)  = NULL,
    @DateFrom         date           = NULL,
    @DateTo           date           = NULL,
    @SalesFrom        date           = NULL,
    @SalesTo          date           = NULL,
    @Signed           date           = NULL,
    @Status           tinyint        = NULL,
    @HotelStatus      tinyint        = NULL,
    @Notes            nvarchar(400)  = NULL,
    @Remarks          nvarchar(3200) = NULL,
    @Shares           nvarchar(max)  = NULL,   -- değişen paylaşımlar (SetContractShares)
    @Cancellations    nvarchar(max)  = NULL,   -- iptal koşullarının tamamı (SetContractCancellations)
    @RowVersion       bigint         = NULL,
    @UserId           int,
    @UserTerminal     varchar(60),
    @Request          varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @RowHotel   int = NULL;
    DECLARE @RowVer     bigint;
    DECLARE @Countries  TABLE ([CountryID] int NOT NULL PRIMARY KEY);

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [contract].[RequireContractsGrant] @UserId, @GrantLevel;
    EXECUTE [contract].[RequireEntryOpen];

    IF @Request <> 'DELETE'
    BEGIN
        IF @Request = 'CREATE'
           AND (@CompanyID IS NULL OR @HotelID IS NULL OR @OperatorID IS NULL OR @SeasonID IS NULL OR @BoardID IS NULL
                OR @CurrencyID IS NULL OR @UsageID IS NULL OR @MarketID IS NULL OR @DateFrom IS NULL
                OR @DateTo IS NULL OR @SalesFrom IS NULL OR @SalesTo IS NULL OR ISNULL(@CountryIDs, '') = '')
            EXECUTE [system].[RaiseError] 400, 0,
                N'Company, hotel, operator, season, board, currency, usage, market, countries and dates are required.';

        IF @Request = 'UPDATE'
           AND (@DateFrom IS NOT NULL OR @DateTo IS NOT NULL OR @SalesFrom IS NOT NULL OR @SalesTo IS NOT NULL
                OR @Signed IS NOT NULL OR @Status IS NOT NULL OR @HotelStatus IS NOT NULL OR @Notes IS NOT NULL
                OR @Remarks IS NOT NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'Dates, status and notes are changed on the revision.';

        IF @CompanyID IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM [common].[Company] AS X WHERE X.[CompanyID] = @CompanyID AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The company is not valid.';

        IF @OperatorID IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM [common].[Operators] AS X
                           WHERE X.[OperatorID] = @OperatorID AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';

        IF @SeasonID IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS X
                           WHERE X.[CommonID] = @SeasonID AND X.[CommonType] = 1197 AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The season is not valid.';

        IF @BoardID IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM [system].[Commons] AS X
                           WHERE X.[CommonID] = @BoardID AND X.[CommonType] = 1151 AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The board is not valid.';

        IF @CurrencyID IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM [system].[Financials] AS X
                           WHERE X.[FinancialID] = @CurrencyID AND X.[FinancialType] = 1132 AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The currency is not valid.';

        IF @MarketID IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS X
                           WHERE X.[GeographicID] = @MarketID AND X.[GeographicType] IN (1112, 1123) AND X.[Active] = 1)
            EXECUTE [system].[RaiseError] 400, 0, N'The market is not valid.';

        IF EXISTS (SELECT 1
                   FROM  (VALUES ('Usage', @UsageID), ('Application', @ApplicationID), ('Pricing', @PricingID),
                                 ('Duration', @DurationID), ('Children', @ChildrenID), ('Payment', @PaymentID),
                                 ('PaymentDay', @PaymentDayID), ('Status', @Status), ('HotelStatus', @HotelStatus))
                          AS V ([Kind], [ID])
                   WHERE  V.[ID] IS NOT NULL
                   AND    NOT EXISTS (SELECT 1 FROM [contract].[ContractOptions]() AS P
                                      WHERE P.[Kind] = V.[Kind] AND P.[ID] = V.[ID]))
            EXECUTE [system].[RaiseError] 400, 0, N'One of the contract options is not valid.';

        IF @PaymentDay < 0 OR @MinRooms < 0 OR @MinStay < 0 OR @InfantAge NOT BETWEEN 0 AND 18
           OR @IsDirectPayment > 1 OR @IsExporting > 1 OR @IsShareable > 1 OR @IsSharing > 1
           OR @IsFreeSale > 1
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

        IF EXISTS (SELECT 1 FROM STRING_SPLIT(ISNULL(@CountryIDs, ''), ',') AS S
                   WHERE LTRIM(RTRIM(S.[value])) <> '' AND TRY_CONVERT(int, S.[value]) IS NULL)
            EXECUTE [system].[RaiseError] 400, 0, N'The country list is not valid.';

        INSERT INTO @Countries ([CountryID])
        SELECT DISTINCT TRY_CONVERT(int, S.[value])
        FROM   STRING_SPLIT(ISNULL(@CountryIDs, ''), ',') AS S
        WHERE  LTRIM(RTRIM(S.[value])) <> '';

        IF @CountryIDs IS NOT NULL
           AND (NOT EXISTS (SELECT 1 FROM @Countries)
                OR EXISTS (SELECT 1 FROM @Countries AS S
                           WHERE NOT EXISTS (SELECT 1 FROM [system].[Geographics] AS X
                                             WHERE X.[GeographicID] = S.[CountryID] AND X.[GeographicType] = 1112
                                             AND   X.[Active] = 1)))
            EXECUTE [system].[RaiseError] 400, 0, N'The country list is not valid.';
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Hotels] AS H WHERE H.[HotelID] = @HotelID AND H.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The hotel is not valid.';

            IF NOT EXISTS (SELECT 1 FROM [common].[Rooms] AS R
                           WHERE R.[HotelID] = @HotelID AND R.[Active] = 1 AND R.[Status] = 1 AND R.[Order] <> 99)
                EXECUTE [system].[RaiseError] 422, 0, N'The hotel has no active room.';

            EXECUTE [contract].[RequireContractDates] @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed;
            EXECUTE [contract].[LockContractHotel] 0, @HotelID;
            SET @ContractID = NEXT VALUE FOR [contract].[ContractID];
            EXECUTE [contract].[RequireBuyingContract] @ContractID, @UsageID, @BuyingContractID, @HotelID;

            INSERT INTO [contract].[Contracts]
                   ([ContractID], [CompanyID], [HotelID], [OperatorID], [SeasonID], [BoardID], [CurrencyID], [UsageID],
                    [MarketID], [BuyingContractID], [ApplicationID], [PricingID], [DurationID], [ChildrenID],
                    [PaymentID], [PaymentDayID], [PaymentDay], [InfantAge], [MinRooms], [MinStay], [IsDirectPayment],
                    [IsExporting], [IsShareable], [IsSharing], [IsFreeSale], [SignedBy], [HotelSignedBy],
                    [HotelSignedByEx], [CreatedBy], [CreatedTerminal])
            VALUES (@ContractID, @CompanyID, @HotelID, @OperatorID, @SeasonID, @BoardID, @CurrencyID, @UsageID,
                    @MarketID, NULLIF(@BuyingContractID, 0), ISNULL(@ApplicationID, 14129), ISNULL(@PricingID, 13950),
                    ISNULL(@DurationID, 14170), ISNULL(@ChildrenID, 21922), ISNULL(@PaymentID, 13914),
                    ISNULL(@PaymentDayID, 13919), ISNULL(@PaymentDay, 0), ISNULL(@InfantAge, 0), ISNULL(@MinRooms, 0),
                    ISNULL(@MinStay, 0), ISNULL(@IsDirectPayment, 0), ISNULL(@IsExporting, 1), ISNULL(@IsShareable, 0),
                    ISNULL(@IsSharing, 0), ISNULL(@IsFreeSale, 0), ISNULL(@SignedBy, N''), ISNULL(@HotelSignedBy, N''),
                    ISNULL(@HotelSignedByEx, N''), @UserId, @UserTerminal);

            INSERT INTO [contract].[ContractRevisions]
                   ([ContractID], [RevisionNo], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed], [Status],
                    [HotelStatus], [Notes], [Remarks], [CreatedBy], [CreatedTerminal])
            VALUES (@ContractID, 0, @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed, ISNULL(@Status, 3),
                    ISNULL(@HotelStatus, 3), ISNULL(@Notes, N''), ISNULL(@Remarks, N''), @UserId, @UserTerminal);

            INSERT INTO [contract].[ContractShares] ([ContractID], [OperatorID], [CreatedBy], [CreatedTerminal])
            SELECT DISTINCT @ContractID, X.[OperatorID], @UserId, @UserTerminal
            FROM   [common].[Operators] AS O
                   CROSS APPLY OPENJSON(IIF(ISJSON(O.[Details]) = 1, O.[Details], NULL),
                                        N'$.operationals.operators') AS J
                   INNER JOIN [common].[Operators] AS X
                           ON  X.[OperatorCode] = J.[value]
                           AND X.[Active] = 1
                           AND X.[Status] = 1
            WHERE  O.[OperatorID] = @OperatorID
            AND    X.[OperatorID] <> @OperatorID
            AND    @Shares IS NULL;   -- ekranda seçilmişse kartın listesi kullanılmaz

            IF @Shares IS NOT NULL
                EXECUTE [contract].[SetContractShares] @ContractID, @Shares, @UserId, @UserTerminal;
        END
        ELSE
        BEGIN
            EXECUTE [contract].[LockContractHotel] @ContractID, @RowHotel OUTPUT;

            SELECT @RowVer           = CONVERT(bigint, C.[Version]),
                   @UsageID          = ISNULL(@UsageID, C.[UsageID]),
                   @BuyingContractID = ISNULL(@BuyingContractID, C.[BuyingContractID])
            FROM   [contract].[Contracts] AS C WITH (UPDLOCK, HOLDLOCK)
            WHERE  C.[ContractID] = @ContractID
            AND    C.[Active] = 1;

            IF @RowVer IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            IF @Request = 'DELETE'
            BEGIN
                IF EXISTS (SELECT 1 FROM [contract].[Contracts] AS X
                           WHERE X.[BuyingContractID] = @ContractID AND X.[Active] = 1)
                    EXECUTE [system].[RaiseError] 422, 0, N'A selling contract is linked to this contract.';

                UPDATE [contract].[ContractCancellations]
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID AND [Active] = 1;

                UPDATE [contract].[ContractMarkets]
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID AND [Active] = 1;

                UPDATE [contract].[ContractShares]
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID AND [Active] = 1;

                UPDATE [contract].[ContractRevisions]
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID AND [Active] = 1;

                UPDATE [contract].[Contracts]
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID;
            END
            ELSE
            BEGIN
                IF ISNULL(NULLIF(@HotelID, 0), @RowHotel) <> @RowHotel
                    EXECUTE [system].[RaiseError] 422, 0, N'The hotel of a contract cannot be changed.';

                EXECUTE [contract].[RequireBuyingContract] @ContractID, @UsageID, @BuyingContractID, @RowHotel;

                -- Kontratın operatörü olan paylaşım satırı gereksizdir; operatör değişince kaldırılır.
                UPDATE [contract].[ContractShares]
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID AND [OperatorID] = @OperatorID AND [Active] = 1;

                UPDATE [contract].[Contracts]
                SET    [CompanyID]        = ISNULL(@CompanyID, [CompanyID]),
                       [OperatorID]       = ISNULL(@OperatorID, [OperatorID]),
                       [SeasonID]         = ISNULL(@SeasonID, [SeasonID]),
                       [BoardID]          = ISNULL(@BoardID, [BoardID]),
                       [CurrencyID]       = ISNULL(@CurrencyID, [CurrencyID]),
                       [UsageID]          = @UsageID,
                       [MarketID]         = ISNULL(@MarketID, [MarketID]),
                       [BuyingContractID] = NULLIF(@BuyingContractID, 0),
                       [ApplicationID]    = ISNULL(@ApplicationID, [ApplicationID]),
                       [PricingID]        = ISNULL(@PricingID, [PricingID]),
                       [DurationID]       = ISNULL(@DurationID, [DurationID]),
                       [ChildrenID]       = ISNULL(@ChildrenID, [ChildrenID]),
                       [PaymentID]        = ISNULL(@PaymentID, [PaymentID]),
                       [PaymentDayID]     = ISNULL(@PaymentDayID, [PaymentDayID]),
                       [PaymentDay]       = ISNULL(@PaymentDay, [PaymentDay]),
                       [InfantAge]        = ISNULL(@InfantAge, [InfantAge]),
                       [MinRooms]         = ISNULL(@MinRooms, [MinRooms]),
                       [MinStay]          = ISNULL(@MinStay, [MinStay]),
                       [IsDirectPayment]  = ISNULL(@IsDirectPayment, [IsDirectPayment]),
                       [IsExporting]      = ISNULL(@IsExporting, [IsExporting]),
                       [IsShareable]      = ISNULL(@IsShareable, [IsShareable]),
                       [IsSharing]        = ISNULL(@IsSharing, [IsSharing]),
                       [IsFreeSale]       = ISNULL(@IsFreeSale, [IsFreeSale]),
                       [SignedBy]         = ISNULL(@SignedBy, [SignedBy]),
                       [HotelSignedBy]    = ISNULL(@HotelSignedBy, [HotelSignedBy]),
                       [HotelSignedByEx]  = ISNULL(@HotelSignedByEx, [HotelSignedByEx]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [ContractID] = @ContractID;

                IF @Shares IS NOT NULL
                    EXECUTE [contract].[SetContractShares] @ContractID, @Shares, @UserId, @UserTerminal;

                EXECUTE [contract].[FitContractRoomShares] @ContractID, @UserId, @UserTerminal;
            END;
        END;

        IF @Request <> 'DELETE'
        BEGIN
            IF @CountryIDs IS NOT NULL
            BEGIN
                UPDATE X
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                FROM   [contract].[ContractMarkets] AS X
                WHERE  X.[ContractID] = @ContractID
                AND    X.[Active] = 1
                AND    NOT EXISTS (SELECT 1 FROM @Countries AS S WHERE S.[CountryID] = X.[CountryID]);

                INSERT INTO [contract].[ContractMarkets] ([ContractID], [CountryID], [CreatedBy], [CreatedTerminal])
                SELECT @ContractID, S.[CountryID], @UserId, @UserTerminal
                FROM   @Countries AS S
                WHERE  NOT EXISTS (SELECT 1 FROM [contract].[ContractMarkets] AS X
                                   WHERE X.[ContractID] = @ContractID AND X.[CountryID] = S.[CountryID]
                                   AND   X.[Active] = 1);
            END;

            IF @Cancellations IS NOT NULL
                EXECUTE [contract].[SetContractCancellations] @ContractID, @Cancellations, @UserId, @UserTerminal;

            EXECUTE [contract].[RequireValidContract] @ContractID;

            -- Yayındaki kontratın kontenjan satırları (Sql\107).
            EXECUTE [contract].[FitContractAllotments] @ContractID;
        END;

        COMMIT TRANSACTION;

        SELECT @ContractID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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

/* Kontratın revizyonları; ilk fiyat (RevisionNo 0) başta. */
CREATE OR ALTER PROCEDURE [contract].[GetContractRevisionsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT R.[RevisionID], R.[ContractID], R.[RevisionNo], R.[DateFrom], R.[DateTo], R.[SalesFrom], R.[SalesTo],
           ISNULL(CONVERT(varchar(10), R.[Signed], 23), '') AS [Signed], R.[Status], R.[HotelStatus], R.[Notes],
           R.[Remarks], CONVERT(bigint, R.[Version]) AS [RowVersion]
    FROM   [contract].[ContractRevisions] AS R
    WHERE  R.[ContractID] = @ContractID
    AND    R.[Active] = 1
    ORDER BY R.[RevisionNo];
END
GO

/* @Request: CREATE | UPDATE | DELETE. CREATE sıradaki revizyon numarasını alır; verilmeyen konaklama tarihleri ilk
   fiyattan gelir. UPDATE'te NULL gelen alan değişmez. İlk fiyat (RevisionNo 0) silinemez (422).
   Yalnızca CREATE'te: @SourceRevisionID dönemleri, odaları ve fiyatları kopyalanacak revizyondur (verilmezse
   sonuncusu); @PriceRate fiyatların değişim yüzdesidir (5 = yüzde 5 artar), -99 ile 900 arası (Sql\115). */
CREATE OR ALTER PROCEDURE [contract].[CrudContractRevisions]
(
    @RevisionID       int,
    @ContractID       int            = NULL,
    @DateFrom         date           = NULL,
    @DateTo           date           = NULL,
    @SalesFrom        date           = NULL,
    @SalesTo          date           = NULL,
    @Signed           date           = NULL,
    @Status           tinyint        = NULL,
    @HotelStatus      tinyint        = NULL,
    @Notes            nvarchar(400)  = NULL,
    @Remarks          nvarchar(3200) = NULL,
    @SourceRevisionID int            = NULL,
    @PriceRate        numeric(7, 3)  = 0,
    @RowVersion       bigint         = NULL,
    @UserId           int,
    @UserTerminal     varchar(60),
    @Request          varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @RowNo      smallint = NULL;
    DECLARE @RowVer     bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [contract].[RequireContractsGrant] @UserId, @GrantLevel;
    EXECUTE [contract].[RequireEntryOpen];

    IF @Status NOT BETWEEN 1 AND 3 OR @HotelStatus NOT BETWEEN 1 AND 4
        EXECUTE [system].[RaiseError] 400, 0, N'The status is not valid.';

    IF @Request = 'CREATE' AND (@SalesFrom IS NULL OR @SalesTo IS NULL)
        EXECUTE [system].[RaiseError] 400, 0, N'The sales dates are required.';

    IF @Request = 'CREATE' AND @PriceRate NOT BETWEEN -99 AND 900
        EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SET @ContractID = NULL;
            SELECT @ContractID = R.[ContractID]
            FROM   [contract].[ContractRevisions] AS R
            WHERE  R.[RevisionID] = @RevisionID
            AND    R.[Active] = 1;

            IF @ContractID IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF @Request = 'CREATE'
        BEGIN
            SELECT @DateFrom = ISNULL(@DateFrom, R.[DateFrom]),
                   @DateTo   = ISNULL(@DateTo, R.[DateTo])
            FROM   [contract].[ContractRevisions] AS R
            WHERE  R.[ContractID] = @ContractID
            AND    R.[RevisionNo] = 0
            AND    R.[Active] = 1;

            SET @SourceRevisionID = NULLIF(@SourceRevisionID, 0);
            IF @SourceRevisionID IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                               WHERE R.[RevisionID] = @SourceRevisionID AND R.[ContractID] = @ContractID
                               AND   R.[Active] = 1)
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @SourceRevisionID IS NULL
                SELECT TOP (1) @SourceRevisionID = R.[RevisionID]
                FROM   [contract].[ContractRevisions] AS R
                WHERE  R.[ContractID] = @ContractID
                AND    R.[Active] = 1
                ORDER BY R.[RevisionNo] DESC;

            -- Silinen revizyonun numarası yeniden kullanılmaz.
            SELECT @RowNo = MAX(R.[RevisionNo]) + 1
            FROM   [contract].[ContractRevisions] AS R
            WHERE  R.[ContractID] = @ContractID;

            EXECUTE [contract].[RequireContractDates] @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed;
            SET @RevisionID = NEXT VALUE FOR [contract].[RevisionID];

            INSERT INTO [contract].[ContractRevisions]
                   ([RevisionID], [ContractID], [RevisionNo], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed],
                    [Status], [HotelStatus], [Notes], [Remarks], [CreatedBy], [CreatedTerminal])
            VALUES (@RevisionID, @ContractID, @RowNo, @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed,
                    ISNULL(@Status, 3), ISNULL(@HotelStatus, 3), ISNULL(@Notes, N''), ISNULL(@Remarks, N''), @UserId,
                    @UserTerminal);

            EXECUTE [contract].[CopyRevisionRows] @RevisionID, @UserId, @UserTerminal, @SourceRevisionID;

            IF NOT EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                           WHERE P.[RevisionID] = @RevisionID AND P.[Active] = 1)
               AND EXISTS (SELECT 1 FROM [contract].[ContractPeriods] AS P
                           WHERE P.[RevisionID] = @SourceRevisionID AND P.[Active] = 1)
                EXECUTE [system].[RaiseError] 422, 0,
                    N'None of the periods of the source revision is within the new dates.';

            IF ISNULL(@PriceRate, 0) <> 0
                EXECUTE [contract].[ChangeRevisionPrices] @RevisionID, @PriceRate, @UserId, @UserTerminal;
        END
        ELSE
        BEGIN
            SELECT @RowNo     = R.[RevisionNo],
                   @RowVer    = CONVERT(bigint, R.[Version]),
                   @DateFrom  = ISNULL(@DateFrom, R.[DateFrom]),
                   @DateTo    = ISNULL(@DateTo, R.[DateTo]),
                   @SalesFrom = ISNULL(@SalesFrom, R.[SalesFrom]),
                   @SalesTo   = ISNULL(@SalesTo, R.[SalesTo]),
                   @Signed    = ISNULL(@Signed, R.[Signed])
            FROM   [contract].[ContractRevisions] AS R WITH (UPDLOCK, HOLDLOCK)
            WHERE  R.[RevisionID] = @RevisionID
            AND    R.[Active] = 1;

            IF @RowNo IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';

            IF @Request = 'DELETE'
            BEGIN
                IF @RowNo = 0
                    EXECUTE [system].[RaiseError] 422, 0,
                        N'The first price cannot be deleted. Delete the contract instead.';

                UPDATE [contract].[ContractRevisions]
                SET    [Active] = 9, [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [RevisionID] = @RevisionID;
            END
            ELSE
            BEGIN
                EXECUTE [contract].[RequireContractDates] @DateFrom, @DateTo, @SalesFrom, @SalesTo, @Signed;

                UPDATE [contract].[ContractRevisions]
                SET    [DateFrom]        = @DateFrom,
                       [DateTo]          = @DateTo,
                       [SalesFrom]       = @SalesFrom,
                       [SalesTo]         = @SalesTo,
                       [Signed]          = @Signed,
                       [Status]          = ISNULL(@Status, [Status]),
                       [HotelStatus]     = ISNULL(@HotelStatus, [HotelStatus]),
                       [Notes]           = ISNULL(@Notes, [Notes]),
                       [Remarks]         = ISNULL(@Remarks, [Remarks]),
                       [UpdatedBy]       = @UserId,
                       [UpdatedTerminal] = @UserTerminal,
                       [UpdatedAt]       = SYSUTCDATETIME()
                WHERE  [RevisionID] = @RevisionID;

                EXECUTE [contract].[FitContractPeriods] @RevisionID, @UserId, @UserTerminal;
            END;
        END;

        IF @Request <> 'DELETE'
            EXECUTE [contract].[RequireValidContract] @ContractID;

        -- Yayındaki kontratın kontenjan satırları (Sql\107).
        EXECUTE [contract].[FitContractAllotments] @ContractID;

        COMMIT TRANSACTION;

        SELECT @RevisionID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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

/* Kontratı kullanabilen diğer operatörler. Tarihler boşsa kontratın ilk fiyatının tarihleri geçerlidir. */
CREATE OR ALTER PROCEDURE [contract].[GetContractSharesList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT S.[ShareID], S.[ContractID], S.[OperatorID], ISNULL(O.[OperatorCode], N'') AS [OperatorCode],
           ISNULL(NULLIF(N.TextUser, N''), ISNULL(N.TextEN, N'')) AS [OperatorName], S.[SharingID], S.[IsExporting],
           ISNULL(CONVERT(varchar(10), S.[DateFrom], 23), '') AS [DateFrom],
           ISNULL(CONVERT(varchar(10), S.[DateTo], 23), '') AS [DateTo],
           ISNULL(CONVERT(varchar(10), S.[SalesFrom], 23), '') AS [SalesFrom],
           ISNULL(CONVERT(varchar(10), S.[SalesTo], 23), '') AS [SalesTo], S.[Remarks],
           CONVERT(bigint, S.[Version]) AS [RowVersion]
    FROM   [contract].[ContractShares] AS S
           INNER JOIN [common].[Operators] AS O
                   ON O.[OperatorID] = S.[OperatorID]
           OUTER APPLY [system].[CaptionTexts](O.[OperatorName], @Language) AS N
    WHERE  S.[ContractID] = @ContractID
    AND    S.[Active] = 1
    ORDER BY O.[OperatorCode], S.[ShareID];
END
GO

/* @Request: CREATE | UPDATE | DELETE. UPDATE dört tarihi de yazar: NULL gelen tarih kontratın tarihine döner; diğer
   alanlarda NULL değişmez demektir. Operatör değişmez; başka operatör yeni satırdır. */
CREATE OR ALTER PROCEDURE [contract].[CrudContractShares]
(
    @ShareID      int,
    @ContractID   int            = NULL,
    @OperatorID   int            = NULL,
    @SharingID    int            = NULL,
    @IsExporting  tinyint        = NULL,
    @DateFrom     date           = NULL,
    @DateTo       date           = NULL,
    @SalesFrom    date           = NULL,
    @SalesTo      date           = NULL,
    @Remarks      nvarchar(200)  = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel  int;
    DECLARE @RowOperator int = NULL;
    DECLARE @RowVer      bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [contract].[RequireContractsGrant] @UserId, @GrantLevel;
    EXECUTE [contract].[RequireEntryOpen];

    IF @SharingID NOT IN (14319, 14321) OR @IsExporting > 1
        EXECUTE [system].[RaiseError] 400, 0, N'One of the contract options is not valid.';

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SET @ContractID = NULL;
            SELECT @ContractID = S.[ContractID]
            FROM   [contract].[ContractShares] AS S
            WHERE  S.[ShareID] = @ShareID
            AND    S.[Active] = 1;

            IF @ContractID IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @RowOperator = S.[OperatorID],
                   @RowVer      = CONVERT(bigint, S.[Version])
            FROM   [contract].[ContractShares] AS S WITH (UPDLOCK, HOLDLOCK)
            WHERE  S.[ShareID] = @ShareID
            AND    S.[Active] = 1;

            IF @RowOperator IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request <> 'DELETE'
        BEGIN
            -- Eski kural (CheckDates, tür 9): paylaşımın tarihleri kontratın tarihleri içinde kalır.
            IF @DateFrom > @DateTo OR @SalesFrom > @SalesTo
               OR EXISTS (SELECT 1 FROM [contract].[ContractRevisions] AS R
                          WHERE R.[ContractID] = @ContractID AND R.[RevisionNo] = 0 AND R.[Active] = 1
                          AND  (@DateFrom NOT BETWEEN R.[DateFrom] AND R.[DateTo]
                                OR @DateTo NOT BETWEEN R.[DateFrom] AND R.[DateTo]
                                OR @SalesFrom NOT BETWEEN R.[SalesFrom] AND R.[SalesTo]
                                OR @SalesTo NOT BETWEEN R.[SalesFrom] AND R.[SalesTo]))
                EXECUTE [system].[RaiseError] 400, 22421, N'The sharing dates must be within the contract dates.';
        END;

        IF @Request = 'CREATE'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM [common].[Operators] AS O
                           WHERE O.[OperatorID] = @OperatorID AND O.[Active] = 1)
                EXECUTE [system].[RaiseError] 400, 0, N'The operator is not valid.';

            IF EXISTS (SELECT 1 FROM [contract].[ContractOperators]() AS X
                       WHERE X.[ContractID] = @ContractID AND X.[OperatorID] = @OperatorID)
                EXECUTE [system].[RaiseError] 409, 0, N'The operator already uses this contract.';

            SET @ShareID = NEXT VALUE FOR [contract].[ShareID];

            INSERT INTO [contract].[ContractShares]
                   ([ShareID], [ContractID], [OperatorID], [SharingID], [IsExporting], [DateFrom], [DateTo],
                    [SalesFrom], [SalesTo], [Remarks], [CreatedBy], [CreatedTerminal])
            VALUES (@ShareID, @ContractID, @OperatorID, ISNULL(@SharingID, 14319), ISNULL(@IsExporting, 1), @DateFrom,
                    @DateTo, @SalesFrom, @SalesTo, ISNULL(@Remarks, N''), @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
        BEGIN
            IF ISNULL(NULLIF(@OperatorID, 0), @RowOperator) <> @RowOperator
                EXECUTE [system].[RaiseError] 422, 0, N'The operator of a sharing row cannot be changed.';

            UPDATE [contract].[ContractShares]
            SET    [SharingID]       = ISNULL(@SharingID, [SharingID]),
                   [IsExporting]     = ISNULL(@IsExporting, [IsExporting]),
                   [DateFrom]        = @DateFrom,
                   [DateTo]          = @DateTo,
                   [SalesFrom]       = @SalesFrom,
                   [SalesTo]         = @SalesTo,
                   [Remarks]         = ISNULL(@Remarks, [Remarks]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ShareID] = @ShareID;
        END
        ELSE
            UPDATE [contract].[ContractShares]
            SET    [Active] = 9, [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [ShareID] = @ShareID;

        IF @Request = 'CREATE'
            EXECUTE [contract].[RequireValidContract] @ContractID;

        IF @Request <> 'UPDATE'
            EXECUTE [contract].[FitContractRoomShares] @ContractID, @UserId, @UserTerminal;

        COMMIT TRANSACTION;

        SELECT @ShareID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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

/* Kontratın iptal koşulları: girişe @DaysBefore gün kala iptalde @Nights gece alınır. */
CREATE OR ALTER PROCEDURE [contract].[GetContractCancellationsList]
(
    @UserId     int,
    @Language   varchar(3) = 'EN',
    @ContractID int        = 0
)
AS
BEGIN
    SET NOCOUNT ON;

    EXECUTE [contract].[RequireContractsGrant] @UserId, 10444;

    SELECT L.[CancellationID], L.[ContractID], L.[LineNo], L.[DaysBefore], L.[Nights],
           CONVERT(bigint, L.[Version]) AS [RowVersion]
    FROM   [contract].[ContractCancellations] AS L
    WHERE  L.[ContractID] = @ContractID
    AND    L.[Active] = 1
    ORDER BY L.[LineNo];
END
GO

/* @Request: CREATE | UPDATE | DELETE. CREATE sıradaki satır numarasını alır. Aynı gün iki kez girilemez (409). */
CREATE OR ALTER PROCEDURE [contract].[CrudContractCancellations]
(
    @CancellationID int,
    @ContractID   int            = NULL,
    @DaysBefore   smallint       = NULL,
    @Nights       smallint       = NULL,
    @RowVersion   bigint         = NULL,
    @UserId       int,
    @UserTerminal varchar(60),
    @Request      varchar(12)
)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @GrantLevel int;
    DECLARE @LineNo     tinyint = NULL;
    DECLARE @RowVer     bigint;

    SET @GrantLevel = CASE @Request WHEN 'CREATE' THEN 10443   -- Create
                                    WHEN 'UPDATE' THEN 10442   -- Update
                                    WHEN 'DELETE' THEN 10441   -- Delete
                      END;
    IF @GrantLevel IS NULL
        EXECUTE [system].[RaiseError] 400, 0, N'Request must be CREATE, UPDATE or DELETE.';

    EXECUTE [contract].[RequireContractsGrant] @UserId, @GrantLevel;
    EXECUTE [contract].[RequireEntryOpen];

    IF (@Request = 'CREATE' AND (@DaysBefore IS NULL OR @Nights IS NULL)) OR @DaysBefore < 0 OR @Nights < 0
        EXECUTE [system].[RaiseError] 400, 0, N'The days before check-in and the nights must be zero or more.';

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Request <> 'CREATE'
        BEGIN
            SET @ContractID = NULL;
            SELECT @ContractID = L.[ContractID]
            FROM   [contract].[ContractCancellations] AS L
            WHERE  L.[CancellationID] = @CancellationID
            AND    L.[Active] = 1;

            IF @ContractID IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';
        END;

        EXECUTE [contract].[LockContractHotel] @ContractID;

        IF @Request <> 'CREATE'
        BEGIN
            SELECT @LineNo     = L.[LineNo],
                   @RowVer     = CONVERT(bigint, L.[Version]),
                   @DaysBefore = ISNULL(@DaysBefore, L.[DaysBefore])
            FROM   [contract].[ContractCancellations] AS L WITH (UPDLOCK, HOLDLOCK)
            WHERE  L.[CancellationID] = @CancellationID
            AND    L.[Active] = 1;

            IF @LineNo IS NULL
                EXECUTE [system].[RaiseError] 404, 0, N'Record not found.';

            IF @RowVersion IS NOT NULL AND @RowVersion <> @RowVer
                EXECUTE [system].[RaiseError] 409, 0, N'The record was changed by another user. Reload it.';
        END;

        IF @Request <> 'DELETE'
           AND EXISTS (SELECT 1 FROM [contract].[ContractCancellations] AS X
                       WHERE X.[ContractID] = @ContractID AND X.[DaysBefore] = @DaysBefore AND X.[Active] = 1
                       AND  (@Request = 'CREATE' OR X.[CancellationID] <> @CancellationID))
            EXECUTE [system].[RaiseError] 409, 0, N'There is already a cancellation rule for this day.';

        IF @Request = 'CREATE'
        BEGIN
            SELECT @LineNo = ISNULL(MAX(X.[LineNo]), 0) + 1
            FROM   [contract].[ContractCancellations] AS X
            WHERE  X.[ContractID] = @ContractID
            AND    X.[Active] = 1;

            SET @CancellationID = NEXT VALUE FOR [contract].[CancellationID];

            INSERT INTO [contract].[ContractCancellations]
                   ([CancellationID], [ContractID], [LineNo], [DaysBefore], [Nights], [CreatedBy], [CreatedTerminal])
            VALUES (@CancellationID, @ContractID, @LineNo, @DaysBefore, @Nights, @UserId, @UserTerminal);
        END
        ELSE IF @Request = 'UPDATE'
            UPDATE [contract].[ContractCancellations]
            SET    [DaysBefore]      = @DaysBefore,
                   [Nights]          = ISNULL(@Nights, [Nights]),
                   [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [CancellationID] = @CancellationID;
        ELSE
            UPDATE [contract].[ContractCancellations]
            SET    [Active] = 9, [UpdatedBy]       = @UserId,
                   [UpdatedTerminal] = @UserTerminal,
                   [UpdatedAt]       = SYSUTCDATETIME()
            WHERE  [CancellationID] = @CancellationID;

        COMMIT TRANSACTION;

        SELECT @CancellationID AS ItemID, 1 AS RequestResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        IF ERROR_NUMBER() IN (2628, 8152, 220, 8115)
            EXECUTE [system].[RaiseError] 400, 0, N'One of the values is too long or out of range.';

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
