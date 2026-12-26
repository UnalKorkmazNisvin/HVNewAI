/* ============================================================================
   HappyVerse - Karşılaştırma K112: satış sorgusu, eski hesapla aynı mı?
   Önce 112 çalışmış olmalıdır. Kalıcı tabloya yazmaz; tekrar çalıştırılabilir.
     sqlcmd -S NISWIN52\MSSQLSERVER01 -d HAPPYCORES -E -b -I -f 65001 -W -s "|" -i K112_compare_old_stay_offers.sql

   Ne yapar: yayındaki revizyonlardan rastgele @Count konaklama kurar (oda, operatör, ülke, yaşlar, tarih), her birini
             hem [contract].[FillStayOffers] hem eski hesapla fiyatlar ve karşılaştırır.
   Eski hesap: HAPPYBOOKS.calculation.Rates (03.12.2026) metninin geçici yordama alınmış halidir (#OldRates). Kontrat
             seçimi, misafir eşleştirme ve gecelik fiyat bölümleri olduğu gibidir. Rezervasyon tablolarını okuyan ve
             yazan bölümler, vergi ve metin okumaları çıkarıldı: yeni HAPPYCORES'ta eski tablolar yoktur. Geçmiş giriş
             tarihinde eski yordam başka bir dala girer; burada her tarih satış dalıyla hesaplanır.
             Aksiyonlar HAPPYBOOKS.calculation.Promos ile (@Category = 2, yalnızca sonuç döndürür) hesaplanır.
   Sonuç   : 1) sayılar   2) farklı çıkan konaklamalar (en çok 50)
             [Known] 1: kontratta tarihi ters girilmiş eski aksiyon vardır (K104'teki gibi) ya da odanın çocuk tanımı
             eksiktir (yaş sınırı elle girilmiş veya en çok çocuk 0 iken çocuk kombinasyonu açık).
             [DifferentMany]: operatöre aynı günde birden çok kontrat uyuyor; eski yordam rastgele birini seçer, yeni
             sistem hepsini döndürür.
             [NoCombination]: iki sistem de kombinasyon bulmadı.   Beklenen: [Different] 0.
             [IsPair] 1: uç uca gelen iki kontrata yayılan konaklamalar (@PairCount). Çiftin hangi kontratları olduğu
             [ContractID] ve [NextContractID] sütunlarındadır. Bilinen fark: misafir sayısını eski sistem en eski
             imzalı kontrattan alır, yeni sistem ilk kontrattan; bebek yaşları farklı birkaç kontratta fark verebilir.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT OFF;
GO

DROP PROCEDURE IF EXISTS #OldRates;
GO

CREATE PROCEDURE #OldRates
(
    @Parameters    nvarchar(max),
    @Country       varchar(6),
    @BuyingAmount  numeric(15, 2) OUTPUT,
    @SellingAmount numeric(15, 2) OUTPUT,
    @OutContracts  int            OUTPUT,
    @OutPax        int            OUTPUT
)
AS
BEGIN
    DECLARE @BookingID    int = 0;
    DECLARE @HotelsID     int = 0;
    DECLARE @Category     int = 2;
    DECLARE @UserID       int = 0;
    DECLARE @UserTerminal varchar(60) = 'K112';
    DECLARE @Request      varchar(30) = 'ApplyBaseRates';
    DECLARE @ParameterOut nvarchar(max) = N'';

SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
  SET NOCOUNT ON
    DECLARE @NoShows [varchar] (220) = ''
    DECLARE @DatesMin [smallint] = 0
    DECLARE @DatesMax [smallint] = 0
    DECLARE @ContractMin [smallint] = 0
    DECLARE @ContractMax [smallint] = 0
    DECLARE @PromoMin [smallint] = 0
    DECLARE @PromoMax [smallint] = 0
    DECLARE @Days [smallint] = 0
    DECLARE @DayMin [smallint] = 0
    DECLARE @DayMax [smallint] = 0
    DECLARE @ChdMin [smallint] = 0
    DECLARE @ChdMax [smallint] = 0
    DECLARE @ChdIndex [smallint] = 0
    DECLARE @ChdAge [smallint] = 0
    DECLARE @ChdMaxAge [numeric] (15, 2) = 0
  DECLARE @RoomChdMaxAge [numeric] (15, 2) = 0
    DECLARE @PaxCount [smallint] = 0
    DECLARE @OperatorID [int] = 0
    DECLARE @ContOperatorID [int] = 0
    DECLARE @BuyingID [int] = 0
    DECLARE @SellingID [int] = 0
    DECLARE @ContractID [int] = 0
    DECLARE @AllotmentContractID [int] = 0
    DECLARE @PromoID [int] = 0
    DECLARE @PeriodID [int] = 0
    DECLARE @ChangeID [int] = 0
    DECLARE @ArvPeriodID [int] = 0
    DECLARE @ArvChangeID [int] = 0
    DECLARE @DepPeriodID [int] = 0
    DECLARE @DepChangeID [int] = 0
    DECLARE @SArvPeriodID [int] = 0
    DECLARE @SArvChangeID [int] = 0
    DECLARE @SDepPeriodID [int] = 0
    DECLARE @SDepChangeID [int] = 0
    DECLARE @BoardID [int] = 0
    DECLARE @MarketID [int] = 0
    DECLARE @ContBoardID [int] = 0
    DECLARE @ContMarketID [int] = 0
    DECLARE @CurrencyID [int] = 0
    DECLARE @CategoryID [int] = 0
    DECLARE @ApplicationID [int] = 0
    DECLARE @PromoBoardID [int] = 0
    DECLARE @CalculationID [int] = 0
    DECLARE @Calculation [smallint] = 0
    DECLARE @CalculationEx [smallint] = 0
    DECLARE @MainID [int] = 0
    DECLARE @UsageID [int] = 0
    DECLARE @HotelID [int] = 0
    DECLARE @RoomID [int] = 0
    DECLARE @ViewID [int] = 0
    DECLARE @PriceID [int] = 0
    DECLARE @HoneyMooner [smallint] = 0
    DECLARE @CompanyCard [smallint] = 0
    DECLARE @Expedient [smallint] = 0
    DECLARE @NSDay1 [smallint] = 0
    DECLARE @NSDay2 [smallint] = 0
    DECLARE @NSDay3 [smallint] = 0
    DECLARE @NSDay4 [smallint] = 0
    DECLARE @NSDay5 [smallint] = 0
    DECLARE @NSPay1 [smallint] = 0
    DECLARE @NSPay2 [smallint] = 0
    DECLARE @NSPay3 [smallint] = 0
    DECLARE @NSPay4 [smallint] = 0
    DECLARE @NSPay5 [smallint] = 0
    DECLARE @NSFrom [date] = GETDATE()
    DECLARE @NSTo [date] = GETDATE()
    DECLARE @ChildrenID [int] = 0
    DECLARE @StayDate [date] = GETDATE()
    DECLARE @SoldDate [date] = GETDATE()
    DECLARE @SoldDateOld [date] = GETDATE()
    DECLARE @ArrivalDate [date] = GETDATE()
    DECLARE @DepartureDate [date] = GETDATE()
    DECLARE @DateFrom [date] = '20000101'
    DECLARE @DateTo [date] = GETDATE()
    DECLARE @SalesFrom [date] = GETDATE()
    DECLARE @SalesTo [date] = GETDATE()
  DECLARE @Signed [date] = GETDATE()
    DECLARE @VaTax [numeric] (5, 2) = 0
    DECLARE @AcTax [numeric] (5, 2) = 0
    DECLARE @UnitRate [numeric] (15, 2) = 0
    DECLARE @AdultRate [numeric] (15, 2) = 0
    DECLARE @ChildRate [numeric] (15, 2) = 0
    DECLARE @RoomRate [numeric] (15, 2) = 0
    DECLARE @TotalRate [numeric] (15, 2) = 0
    DECLARE @NetRate [numeric] (15, 2) = 0
    DECLARE @TaxTotal [numeric] (15, 2) = 0
    DECLARE @PaxOrder [smallint] = 0
    DECLARE @SPaxOrder [smallint] = 0
    DECLARE @SAdult [smallint] = 0
    DECLARE @SChild [smallint] = 0
    DECLARE @Nights [smallint] = 0
    DECLARE @Type [smallint] = 0
    DECLARE @Rooms [smallint] = 0
    DECLARE @Adult [smallint] = 0
    DECLARE @Child [smallint] = 0
    DECLARE @ChildMax [smallint] = 0
    DECLARE @Infant [smallint] = 0
    DECLARE @InfantMax [smallint] = 0
    DECLARE @InfantSts [smallint] = 0
    DECLARE @RoomAdult [smallint] = 0
    DECLARE @RoomChild [smallint] = 0
    DECLARE @ContractAdult [smallint] = 0
    DECLARE @ContractChild [smallint] = 0
    DECLARE @PromoAdult [smallint] = 0
    DECLARE @PromoChild [smallint] = 0
  DECLARE @ClientID [int] = 0
    DECLARE @ClientOrder [smallint] = 0
    DECLARE @ChdAge1 [smallint] = 0
    DECLARE @ChdAge2 [smallint] = 0
    DECLARE @ChdAge3 [smallint] = 0
    DECLARE @ChdAge4 [smallint] = 0
    DECLARE @ChdAge5 [smallint] = 0
    DECLARE @ChdAgeMax [smallint] = 0
    DECLARE @Paxes [tinyint] = 0
    DECLARE @TruvaID [int] = 0
    DECLARE @ReferenceID [int] = 0
    DECLARE @RoomCode [varchar] (12) = ''
    DECLARE @RoomCodex [varchar] (12) = ''
    DECLARE @HotelRoomCodeEx [varchar] (12) = ''
    DECLARE @Codes [varchar] (180) = ''
    DECLARE @ItemID [int] = 0
    DECLARE @Result [tinyint] = 1
    DECLARE @HotelCode [varchar] (12) = ''
    DECLARE @BoardCode [varchar] (6) = ''
    DECLARE @CurrencyCode [varchar] (6) = ''
    DECLARE @MarketCode [varchar] (6) = ''
    DECLARE @MarketName [nvarchar] (120) = ''
    DECLARE @HotelName [nvarchar] (120) = ''
    DECLARE @OperatorName [nvarchar] (120) = ''
    DECLARE @RoomName [nvarchar] (120) = ''
    DECLARE @BoardName [nvarchar] (120) = ''
    DECLARE @CurrencyName [nvarchar] (120) = ''
    DECLARE @OperatorCode [varchar] (6) = ''
    DECLARE @SeasonID [int] = 0
    DECLARE @DateType [smallint] = 0
    DECLARE @DateAges [varchar] (180) = '0,0,0'
    DECLARE @PaymentID [int] = 0
    DECLARE @IsDirectPayment [smallint] = 0
    DECLARE @ErrorMessage [nvarchar] (300) = ''
    DECLARE @ErrorID [int] = 0
    DECLARE @PaxAdult [smallint] = 0
    DECLARE @PaxChild [smallint] = 0
    DECLARE @PaxInfant [smallint] = 0
    DECLARE @ClientNationalityID [int] = 0
    DECLARE @ClientMarketCode [varchar] (6) = ''
    DECLARE @tblRates AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [Date] [date],
            [Days] [smallint],
            [Type] [smallint],
            [TotalRate] [numeric] (15, 2),
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([Date]),
            INDEX IX12 NONCLUSTERED ([Type]),
            INDEX IX13 NONCLUSTERED ([Days])
            )
    DECLARE @tblContracts AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ContractID] [int],
            [OperatorID] [int],
            [HotelID] [int],
            [SeasonID] [int],
            [DateFrom] [date],
            [DateTo] [date],
            [SalesFrom] [date],
            [SalesTo] [date],
            [Signed] [date],
            [MainID] [int],
            [BuyingID] [int],
            [SellingID] [int],
            [BoardID] [int],
            [MarketID] [int],
            [CurrencyID] [int],
            [UsageID] [int],
            [PaxOrder] [smallint],
            [Adult] [smallint],
            [Child] [smallint],
            [SPaxOrder] [smallint],
            [SAdult] [smallint],
            [SChild] [smallint],
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ContractID]),
            INDEX IX12 NONCLUSTERED ([DateFrom])
            )
    DECLARE @tblPeriods AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ContractID] [int],
            [PromoID] [int],
            [PeriodID] [int],
            [DateFrom] [date],
            [DateTo] [date],
            [ChangeID] [int],
            [MainID] [int]
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ContractID]),
            INDEX IX12 NONCLUSTERED ([PromoID]),
            INDEX IX13 NONCLUSTERED ([PeriodID]),
            INDEX IX14 NONCLUSTERED ([DateFrom])
            )
    DECLARE @tblRooms AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ContractID] [int],
            [PromoID] [int],
            [PricingID] [int],
            [ChildrenID] [int],
      [ChildAge] [smallint],
            [ChildMax] [smallint],
            [InfantMax] [smallint],
            [InfantSts] [smallint],
            [ContractCode] [varchar] (12),
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ContractID]),
            INDEX IX12 NONCLUSTERED ([PromoID]),
            INDEX IX13 NONCLUSTERED ([ChildrenID])
            )
    DECLARE @tblRoomPaxes AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ContractID] [int],
            [PromoID] [int],
            [Adult] [int],
            [Child] [int],
            [PaxOrder] [int],
            [Child1From] [smallint],
            [Child1To] [numeric](15, 2),
            [Child2From] [numeric](15, 2),
            [Child2To] [numeric](15, 2),
            [Child3From] [numeric](15, 2),
            [Child3To] [numeric](15, 2),
            [Child4From] [numeric](15, 2),
            [Child4To] [numeric](15, 2),
            [Child5From] [numeric](15, 2),
            [Child5To] [numeric](15, 2),
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ContractID]),
            INDEX IX12 NONCLUSTERED ([PromoID]),
            INDEX IX13 NONCLUSTERED ([Adult]),
            INDEX IX14 NONCLUSTERED ([Child])
            )
    DECLARE @tblRoomRates AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ContractID] [int],
            [RoomID] [int],
            [PeriodID] [int],
            [PromoID] [int],
            [PaxOrder] [smallint],
            [Adult] [smallint],
            [Child] [smallint],
            [BaseRate] [numeric](15, 2),
            [UnitRate] [numeric](15, 2),
            [RoomRate] [numeric](15, 2),
            [AdultRate] [numeric](15, 3),
            [ChildRate] [numeric](15, 3),
            [TotalRate] [numeric](15, 3),
            [AdultMultiply] [numeric](6, 2),
            [ChildMultiply] [numeric](6, 2),
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ContractID]),
            INDEX IX12 NONCLUSTERED ([RoomID]),
            INDEX IX13 NONCLUSTERED ([PeriodID]),
            INDEX IX14 NONCLUSTERED ([PromoID]),
            INDEX IX15 NONCLUSTERED ([PaxOrder]),
            INDEX IX16 NONCLUSTERED ([Adult])
            )
    DECLARE @tblDates AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [Date] [date],
            [Days] [smallint],
            [Type] [smallint],
            [ContractID] [int],
            [CurrencyID] [int],
            [PeriodID] [int],
            [RoomID] [int],
            [BoardID] [int],
            [PaxOrder] [int],
            [Adult] [smallint],
            [Child] [smallint],
            [UnitRate] [numeric] (15, 2),
            [AdultRate] [numeric] (15, 2),
            [ChildRate] [numeric] (15, 2),
            [RoomRate] [numeric] (15, 2),
            [TotalRate] [numeric] (15, 2),
            [VATax] [numeric] (5, 2),
            [ACTax] [numeric] (5, 2),
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([Date]),
            INDEX IX12 NONCLUSTERED ([Type]),
            INDEX IX13 NONCLUSTERED ([ContractID]),
            INDEX IX14 NONCLUSTERED ([PeriodID])
            )
    DECLARE @tblProDates AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [Date] [date],
            [Days] [smallint],
            [Type] [smallint],
            [ContractID] [int],
            [CurrencyID] [int],
            [PeriodID] [int],
            [RoomID] [int],
            [BoardID] [int],
            [PaxOrder] [int],
            [Adult] [smallint],
            [Child] [smallint],
            [UnitRate] [numeric] (15, 2),
            [AdultRate] [numeric] (15, 2),
            [ChildRate] [numeric] (15, 2),
            [RoomRate] [numeric] (15, 2),
            [TotalRate] [numeric] (15, 2),
            [FinalRate] [numeric] (15, 2),
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([Date]),
            INDEX IX12 NONCLUSTERED ([Type]),
            INDEX IX13 NONCLUSTERED ([ContractID]),
            INDEX IX14 NONCLUSTERED ([PeriodID])
            )
    DECLARE @tblPaxes AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ClientID] [int],
            [ClientOrder] [smallint],
            [ClientType] [int],
            [oldClientType] [int],
            [ClientGender] [int],
            [Age] [smallint],
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ClientID]),
            INDEX IX12 NONCLUSTERED ([ClientOrder]),
            INDEX IX13 NONCLUSTERED ([Age])
            )
    DECLARE @tblAdults AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ClientID] [int],
            [ClientOrder] [smallint],
            [Age] [smallint],
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ClientID]),
            INDEX IX12 NONCLUSTERED ([ClientOrder]),
            INDEX IX13 NONCLUSTERED ([Age])
            )
    DECLARE @tblChildren AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ClientID] [int],
            [ClientOrder] [smallint],
            [Age] [smallint]
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ClientID]),
            INDEX IX12 NONCLUSTERED ([ClientOrder]),
            INDEX IX13 NONCLUSTERED ([Age])
            )
    DECLARE @tblChildExt AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ClientID] [int],
            [ClientOrder] [smallint],
            [Age] [smallint]
            )
    DECLARE @tblTaxRates AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ProductType] [int],
            [DateFrom] [Date],
            [DateTo] [Date],
            [VAT] [numeric] (5, 2),
            [ACT] [numeric] (5, 2)
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([ProductType]),
            INDEX IX12 NONCLUSTERED ([DateFrom]),
            INDEX IX13 NONCLUSTERED ([DateTo])
            )
    DECLARE @tblWarnings AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [BookingID] [int],
            [HotelsID] [int],
            [CalculationID] [int],
            [ContractID] [int],
            [PromoID] [int],
            [Type] [smallint],
            [WarningID] [int],
            [WarningDesc] [nvarchar] (300)
            INDEX IX10 CLUSTERED ([RecordID]),
            INDEX IX11 NONCLUSTERED ([BookingID]),
            INDEX IX12 NONCLUSTERED ([HotelsID]),
            INDEX IX13 NONCLUSTERED ([CalculationID])
            )
    DECLARE @tblCancelRules AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [Days] [smallint],
            [NoShows] [smallint],
            [DateFrom] [date],
            [DateTo] [date],
            [CancelRate] [numeric] (15, 2),
            INDEX IX10 CLUSTERED ([RecordID])
            )
    DECLARE @tblCancelRulesResult AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [Days] [smallint],
            [NoShows] [smallint],
            [DateFrom] [date],
            [DateTo] [date],
            [CancelRate] [numeric] (15, 2),
            INDEX IX10 CLUSTERED ([RecordID])
            )
  DECLARE @MainSoldDate [date] = GETDATE()
  DECLARE @MinCancelFromDate [date] = GETDATE()
    DECLARE @tblAppliedPromos AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ContractID] [int],
            [RoomID] [int],
            [PromoID] [int],
            [CategoryID] [int],
            [ApplicationID] [int],
      [RelationID] [int],
            [AmountTypeID] [int],
            [AffectingID] [int],
            [OptionID] [int],
            [Calculation] [smallint],
            [DateFrom] [date],
            [DateTo] [date],
            [SalesFrom] [date],
            [SalesTo] [date],
            [Type] [smallint],
            [Amount] [numeric] (15, 2),
            [Child] [numeric] (15, 2)
            )
    DECLARE @tblHVPreBookingPromos AS TABLE (
            [RecordID] [int] IDENTITY(1,1),
            [ContractID] [int],
            [RoomID] [int],
            [PromoID] [int],
            [CategoryID] [int],
            [ApplicationID] [int],
      [RelationID] [int],
            [AmountTypeID] [int],
            [AffectingID] [int],
            [OptionID] [int],
            [Calculation] [smallint],
            [DateFrom] [date],
            [DateTo] [date],
            [SalesFrom] [date],
            [SalesTo] [date],
            [Type] [smallint],
            [Amount] [numeric] (15, 2),
            [Child] [numeric] (15, 2)
            )
    IF @Request = 'ApplyBaseRates'
    BEGIN
      BEGIN
        SELECT
                 @OperatorId = ISNULL([OperatorId], 0),
                 @MarketID = ISNULL([MarketId], 0),
                 @HotelId = ISNULL([HotelId], 0),
                 @RoomId = ISNULL([RoomId], 0),
                 @BoardId = ISNULL([BoardId], 0),
                 @ContractId = ISNULL([ContractID], 0),
                 @ViewID = ISNULL([ViewID], 0),
                 @PriceID = ISNULL([PriceID], 0),
                 @HoneyMooner = ISNULL([HoneyMooner], 0),
                 @CompanyCard = ISNULL([CompanyCard], 0),
                 @Expedient = ISNULL([Expedient], 0),
                 @ArrivalDate = ISNULL([ArrivalDate], GETDATE()),
                 @DepartureDate = ISNULL([DepartureDate], GETDATE()),
                 @SoldDate = ISNULL([SoldDate], GETDATE()),
                 @RoomCode = ISNULL([RoomCode], ''),
                 @Nights = ISNULL([Night], 0),
                 @Rooms = ISNULL([Rooms], 0),
                 @Adult = ISNULL([Adult], 0),
                 @Child = ISNULL([Child], 0),
                 @Infant = ISNULL([Infant], 0)
                 FROM OPENJSON(@Parameters, N'$.Main') WITH ([OperatorId] [int], [MarketId] [int], [HotelId] [int], [RoomId] [int], [BoardId] [int], [ContractID] [int], [ViewID] [int], [PriceID] [int],
                                                    [HoneyMooner] [smallint], [CompanyCard] [smallint], [Expedient] [smallint], [ArrivalDate] [date], [DepartureDate] [date], [SoldDate] [date],
                                                    [RoomCode] [varchar] (12), [Night] [smallint], [Rooms] [smallint], [Adult] [smallint], [Child] [smallint], [Infant] [smallint])
        INSERT INTO @tblPaxes
          SELECT
             [ClientID],
                 [ClientOrder],
                 [ClientType],
                 [ClientType],
                 [ClientGender],
                 [Age]
               FROM OPENJSON(@Parameters, N'$.Paxes') WITH ([ClientID] [int], [ClientOrder] [smallint], [ClientType] [int], [ClientGender] [int], [Age] [smallint])
      END
      IF @Rooms = 0 SELECT @Rooms = 1
      SELECT @ClientNationalityID = 0
        SELECT @ClientMarketCode = ''
        SELECT @ClientNationalityID = ISNULL(JSON_VALUE(@Parameters, '$.ClientNationality'), 0)
        SELECT @ClientMarketCode = @Country
        IF @DateFrom > @ArrivalDate
        BEGIN
          INSERT INTO @tblContracts
            SELECT DISTINCT TOP 1
                    CC.[ContractID],
                    CC.[OperatorID],
                    CC.[HotelID],
                    CC.[SeasonID],
                    CC.[DateFrom],
                    CC.[DateTo],
                    CC.[SalesFrom],
                    CC.[SalesTo],
                    CC.[Signed],
                    CC.[MainID],
                    ISNULL(CB.[ContractID], CC.[ContractID]),
                    ISNULL(CS.[ContractID], CC.[ContractID]),
                    CC.[BoardID],
                    CC.[MarketID],
                    CC.[CurrencyID],
                    CC.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                          AND CB.[ContractID] <> CC.[ContractID]
                                                                          AND CB.[Status] = 1
                                                                          AND CB.[IsExporting] = 1
                                                                          AND CB.[IsActive] = 1
                                                                          AND CB.[UsageID] = 13806
                                                                          AND CB.[HotelID] = CC.[HotelID]
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                          AND CS.[ContractID] <> CC.[ContractID]
                                                                          AND CS.[Status] = 1
                                                                          AND CS.[IsExporting] = 1
                                                                          AND CS.[IsActive] = 1
                                                                          AND CS.[UsageID] = 13807
                                                                          AND CS.[HotelID] = CC.[HotelID]
            WHERE CC.[Status] = 1
            AND CC.[IsActive] = 1
            AND CC.[IsExporting] = 1
            AND CC.[HotelID] = @HotelID
            AND CC.[SeasonID] >= 1
            AND CC.[UsageID] = @UsageID
            AND CC.[SalesFrom] <= @SoldDate
            AND CC.[SalesTo] >= @SoldDate
        AND ( CC.[DateTo] BETWEEN @ArrivalDate AND DATEADD(DAY, -1, @DepartureDate))
            AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
            AND (
                      @ClientMarketCode = ''
                      OR EXISTS (
                                SELECT 1
                                FROM OPENJSON(CC.[MarketCodes])
                                WHERE [value] = @ClientMarketCode
                      )
                    )
            ORDER BY CC.[DateTo] DESC
    IF @DateTo < @DepartureDate
        BEGIN
          INSERT INTO @tblContracts
            SELECT DISTINCT TOP 1
                    CC.[ContractID],
                    CC.[OperatorID],
                    CC.[HotelID],
                    CC.[SeasonID],
                    CC.[DateFrom],
                    CC.[DateTo],
                    CC.[SalesFrom],
                    CC.[SalesTo],
                    CC.[Signed],
                    CC.[MainID],
                    ISNULL(CB.[ContractID], CC.[ContractID]),
                    ISNULL(CS.[ContractID], CC.[ContractID]),
                    CC.[BoardID],
                    CC.[MarketID],
                    CC.[CurrencyID],
                    CC.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                          AND CB.[ContractID] <> CC.[ContractID]
                                                                          AND CB.[Status] = 1
                                                                          AND CB.[IsExporting] = 1
                                                                          AND CB.[IsActive] = 1
                                                                          AND CB.[UsageID] = 13806
                                                                          AND CB.[HotelID] = CC.[HotelID]
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                          AND CS.[ContractID] <> CC.[ContractID]
                                                                          AND CS.[Status] = 1
                                                                          AND CS.[IsExporting] = 1
                                                                          AND CS.[IsActive] = 1
                                                                          AND CS.[UsageID] = 13807
                                                                          AND CS.[HotelID] = CC.[HotelID]
            WHERE CC.[Status] = 1
            AND CC.[IsExporting] = 1
            AND CC.[IsActive] = 1
            AND CC.[HotelID] = @HotelID
            AND CC.[SeasonID] >= 1
            AND CC.[UsageID] = @UsageID
            AND CC.[SalesFrom] <= @SoldDate
            AND CC.[SalesTo] >= @SoldDate
        AND ( CC.[DateFrom] BETWEEN @ArrivalDate AND DATEADD(DAY, -1, @DepartureDate))
            AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
            AND (
                      @ClientMarketCode = ''
                      OR EXISTS (
                                SELECT 1
                                FROM OPENJSON(CC.[MarketCodes])
                                WHERE [value] = @ClientMarketCode
                      )
                    )
            ORDER BY CC.[DateFrom]
        END
      END ELSE
      BEGIN
        INSERT INTO @tblContracts
          SELECT DISTINCT
                    CC.[ContractID],
                    CC.[OperatorID],
                    CC.[HotelID],
                    CC.[SeasonID],
                    CC.[DateFrom],
                    CC.[DateTo],
                    CC.[SalesFrom],
                    CC.[SalesTo],
                    CC.[Signed],
                    CC.[MainID],
                    CASE CC.[BuyingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[BuyingID] END,
                    CASE CC.[SellingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[SellingID] END,
                    CC.[BoardID],
                    CC.[MarketID],
                    CC.[CurrencyID],
                    CC.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          WHERE CC.[Status] = 1
          AND CC.[IsExporting] = 1
          AND CC.[IsActive] = 1
          AND CC.[HotelID] = @HotelID
          AND CC.[SeasonID] >= 1
          AND CC.[UsageID] >= 13806
          AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
          AND CC.[DateTo] >= @ArrivalDate
          AND CC.[SalesFrom] <= @SoldDate
          AND CC.[SalesTo] >= @SoldDate
          AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
          AND (
                      @ClientMarketCode = ''
                      OR EXISTS (
                                SELECT 1
                                FROM OPENJSON(CC.[MarketCodes])
                                WHERE [value] = @ClientMarketCode
                      )
                    )
          ORDER BY CC.[Signed] DESC, CC.[ContractID] DESC, CC.[DateFrom]
        INSERT INTO @tblContracts
          SELECT DISTINCT
                    CB.[ContractID],
                    CB.[OperatorID],
                    CB.[HotelID],
                    CB.[SeasonID],
                    CB.[DateFrom],
                    CB.[DateTo],
                    CB.[SalesFrom],
                    CC.[SalesTo],
                    CB.[Signed],
                    CB.[MainID],
                    ISNULL(CB.[BuyingID], 0),
                    ISNULL(CB.[SellingID], 0),
                    CB.[BoardID],
                    CB.[MarketID],
                    CB.[CurrencyID],
                    CB.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                          AND CB.[ContractID] <> CC.[ContractID]
                                                                          AND CB.[Status] = 1
                                                                          AND CB.[IsExporting] = 1
                                                                          AND CB.[IsActive] = 1
                                                                          AND CB.[UsageID] = 13806
                                                                          AND CB.[HotelID] = CC.[HotelID]
          WHERE CC.[Status] = 1
          AND CC.[IsExporting] = 1
          AND CC.[IsActive] = 1
          AND CC.[HotelID] = @HotelID
          AND CC.[SeasonID] >= 1
          AND CC.[UsageID] = 13806
          AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
          AND CC.[DateTo] >= @ArrivalDate
          AND CC.[SalesFrom] <= @SoldDate
          AND CC.[SalesTo] >= @SoldDate
          AND CC.[ContractID] <> CC.[MainID]
          AND ( CB.[ContractID] >= 1)
          AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
          AND (
                      @ClientMarketCode = ''
                      OR EXISTS (
                                SELECT 1
                                FROM OPENJSON(CC.[MarketCodes])
                                WHERE [value] = @ClientMarketCode
                      )
                    )
          ORDER BY CB.[Signed] DESC, CB.[ContractID] DESC, CB.[DateFrom]
        INSERT INTO @tblContracts
          SELECT DISTINCT
                    CS.[ContractID],
                    CS.[OperatorID],
                    CS.[HotelID],
                    CS.[SeasonID],
                    CS.[DateFrom],
                    CS.[DateTo],
                    CS.[SalesFrom],
                    CS.[SalesTo],
                    CS.[Signed],
                    CS.[MainID],
                    ISNULL(CS.[BuyingID], 0),
                    ISNULL(CS.[SellingID], 0),
                    CS.[BoardID],
                    CS.[MarketID],
                    CS.[CurrencyID],
                    CS.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                          AND CS.[ContractID] <> CC.[ContractID]
                                                                          AND CS.[Status] = 1
                                                                          AND CS.[IsExporting] = 1
                                                                          AND CS.[IsActive] = 1
                                                                          AND CS.[UsageID] = 13807
                                                                          AND CS.[HotelID] = CC.[HotelID]
          WHERE CC.[Status] = 1
          AND CC.[IsExporting] = 1
          AND CC.[IsActive] = 1
          AND CC.[HotelID] = @HotelID
          AND CC.[SeasonID] >= 1
          AND CC.[UsageID] = 13807
          AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
          AND CC.[DateTo] >= @ArrivalDate
          AND CC.[SalesFrom] <= @SoldDate
          AND CC.[SalesTo] >= @SoldDate
          AND CC.[ContractID] <> CC.[MainID]
          AND ( CS.[ContractID] >= 1)
          AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
          AND (
                      @ClientMarketCode = ''
                      OR EXISTS (
                                SELECT 1
                                FROM OPENJSON(CC.[MarketCodes])
                                WHERE [value] = @ClientMarketCode
                      )
                    )
          ORDER BY CS.[Signed] DESC, CS.[ContractID] DESC, CS.[DateFrom]
      END
      IF (SELECT COUNT([ContractID]) FROM @tblContracts) = 0
      BEGIN
        INSERT INTO @tblContracts
          SELECT DISTINCT
                    CC.[ContractID],
                    CC.[OperatorID],
                    CC.[HotelID],
                    CC.[SeasonID],
                    CC.[DateFrom],
                    CC.[DateTo],
                    CC.[SalesFrom],
                    CC.[SalesTo],
                    CC.[Signed],
                    CC.[MainID],
                    CASE CC.[BuyingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[BuyingID] END,
                    CASE CC.[SellingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[SellingID] END,
                    CC.[BoardID],
                    CC.[MarketID],
                    CC.[CurrencyID],
                    CC.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          WHERE CC.[Status] = 1
          AND CC.[IsExporting] = 1
          AND CC.[IsActive] = 1
          AND CC.[HotelID] = @HotelID
          AND CC.[SeasonID] >= 1
          AND CC.[UsageID] >= 13806
          AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
          AND CC.[DateTo] >= @ArrivalDate
          AND CC.[SalesFrom] <= @SoldDate
          AND CC.[SalesTo] >= @SoldDate
          AND CC.[ContractID] = CC.[MainID]
          AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
          AND (
                      @ClientMarketCode = ''
                      OR EXISTS (
                                SELECT 1
                                FROM OPENJSON(CC.[MarketCodes])
                                WHERE [value] = @ClientMarketCode
                      )
                    )
          ORDER BY CC.[Signed] DESC, CC.[ContractID] DESC, CC.[DateFrom]
        INSERT INTO @tblContracts
          SELECT DISTINCT
                    CC.[ContractID],
                    CC.[OperatorID],
                    CC.[HotelID],
                    CC.[SeasonID],
                    CC.[DateFrom],
                    CC.[DateTo],
                    CC.[SalesFrom],
                    CC.[SalesTo],
                    CC.[Signed],
                    CC.[MainID],
                    ISNULL(CB.[ContractID], CC.[ContractID]),
                    ISNULL(CS.[ContractID], CC.[ContractID]),
                    CC.[BoardID],
                    CC.[MarketID],
                    CC.[CurrencyID],
                    CC.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                          AND CB.[ContractID] <> CC.[ContractID]
                                                                          AND CB.[Status] = 1
                                                                          AND CB.[IsExporting] = 1
                                                                          AND CB.[IsActive] = 1
                                                                          AND CB.[UsageID] = 13806
                                                                          AND CB.[HotelID] = CC.[HotelID]
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                          AND CS.[ContractID] <> CC.[ContractID]
                                                                          AND CS.[Status] = 1
                                                                          AND CS.[IsExporting] = 1
                                                                          AND CS.[IsActive] = 1
                                                                          AND CS.[UsageID] = 13807
                                                                          AND CS.[HotelID] = CC.[HotelID]
          WHERE CC.[Status] = 1
          AND CC.[IsExporting] = 1
          AND CC.[IsActive] = 1
          AND CC.[HotelID] = @HotelID
          AND CC.[SeasonID] >= 1
          AND CC.[UsageID] >= 13806
          AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
          AND CC.[DateTo] >= @ArrivalDate
          AND CC.[SalesFrom] <= @SoldDate
          AND CC.[SalesTo] >= @SoldDate
          AND CC.[ContractID] <> CC.[MainID]
          AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
          AND (
                      @ClientMarketCode = ''
                      OR EXISTS (
                                SELECT 1
                                FROM OPENJSON(CC.[MarketCodes])
                                WHERE [value] = @ClientMarketCode
                      )
                    )
          ORDER BY CC.[Signed] DESC, CC.[ContractID] DESC, CC.[DateFrom]
      END
      IF (@OperatorID = 1098) AND (SELECT COUNT([ContractID]) FROM @tblContracts) = 0
      BEGIN
        IF @DateFrom > @ArrivalDate
        BEGIN
          INSERT INTO @tblContracts
            SELECT DISTINCT TOP 1
                    CC.[ContractID],
                    CC.[OperatorID],
                    CC.[HotelID],
                    CC.[SeasonID],
                    CC.[DateFrom],
                    CC.[DateTo],
                    CC.[SalesFrom],
                    CC.[SalesTo],
                    CC.[Signed],
                    CC.[MainID],
                    ISNULL(CB.[ContractID], CC.[ContractID]),
                    ISNULL(CS.[ContractID], CC.[ContractID]),
                    CC.[BoardID],
                    CC.[MarketID],
                    CC.[CurrencyID],
                    CC.[UsageID], 0, 0, 0, 0, 0, 0
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                            AND CH.[Status] = 1
                                                                            AND CH.[Exporting] = 1
                                                                            AND CH.[IsActive] = 1
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                          AND CB.[ContractID] <> CC.[ContractID]
                                                                          AND CB.[Status] = 1
                                                                          AND CB.[IsExporting] = 1
                                                                          AND CB.[IsActive] = 1
                                                                          AND CB.[UsageID] = 13806
                                                                          AND CB.[HotelID] = CC.[HotelID]
          LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                          AND CS.[ContractID] <> CC.[ContractID]
                                                                          AND CS.[Status] = 1
                                                                          AND CS.[IsExporting] = 1
                                                                          AND CS.[IsActive] = 1
                                                                          AND CS.[UsageID] = 13807
                                                                          AND CS.[HotelID] = CC.[HotelID]
            WHERE CC.[Status] = 1
            AND CC.[IsActive] = 1
            AND CC.[IsExporting] = 1
            AND CC.[HotelID] = @HotelID
            AND CC.[SeasonID] >= 1
            AND CC.[UsageID] = @UsageID
            AND CC.[SalesFrom] <= @SoldDate
            AND CC.[SalesTo] >= @SoldDate
        AND ( CC.[DateTo] BETWEEN @ArrivalDate AND DATEADD(DAY, -1, @DepartureDate))
            AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
            ORDER BY CC.[DateTo] DESC
            IF @DateTo < @DepartureDate
                BEGIN
                  INSERT INTO @tblContracts
                    SELECT DISTINCT TOP 1
                            CC.[ContractID],
                            CC.[OperatorID],
                            CC.[HotelID],
                            CC.[SeasonID],
                            CC.[DateFrom],
                            CC.[DateTo],
                            CC.[SalesFrom],
                            CC.[SalesTo],
                            CC.[Signed],
                            CC.[MainID],
                            ISNULL(CB.[ContractID], CC.[ContractID]),
                            ISNULL(CS.[ContractID], CC.[ContractID]),
                            CC.[BoardID],
                            CC.[MarketID],
                            CC.[CurrencyID],
                            CC.[UsageID], 0, 0, 0, 0, 0, 0
                            FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                                    AND CH.[Status] = 1
                                                                                    AND CH.[Exporting] = 1
                                                                                    AND CH.[IsActive] = 1
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                                  AND CB.[ContractID] <> CC.[ContractID]
                                                                                  AND CB.[Status] = 1
                                                                                  AND CB.[IsExporting] = 1
                                                                                  AND CB.[IsActive] = 1
                                                                                  AND CB.[UsageID] = 13806
                                                                                  AND CB.[HotelID] = CC.[HotelID]
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                                  AND CS.[ContractID] <> CC.[ContractID]
                                                                                  AND CS.[Status] = 1
                                                                                  AND CS.[IsExporting] = 1
                                                                                  AND CS.[IsActive] = 1
                                                                                  AND CS.[UsageID] = 13807
                                                                                  AND CS.[HotelID] = CC.[HotelID]
                    WHERE CC.[Status] = 1
                    AND CC.[IsExporting] = 1
                    AND CC.[IsActive] = 1
                    AND CC.[HotelID] = @HotelID
                    AND CC.[SeasonID] >= 1
                    AND CC.[UsageID] = @UsageID
                    AND CC.[SalesFrom] <= @SoldDate
                    AND CC.[SalesTo] >= @SoldDate
                AND ( CC.[DateFrom] BETWEEN @ArrivalDate AND DATEADD(DAY, -1, @DepartureDate))
                    AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
                    ORDER BY CC.[DateFrom]
                END
              END ELSE
              BEGIN
                INSERT INTO @tblContracts
                  SELECT DISTINCT
                            CC.[ContractID],
                            CC.[OperatorID],
                            CC.[HotelID],
                            CC.[SeasonID],
                            CC.[DateFrom],
                            CC.[DateTo],
                            CC.[SalesFrom],
                            CC.[SalesTo],
                            CC.[Signed],
                            CC.[MainID],
                            CASE CC.[BuyingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[BuyingID] END,
                            CASE CC.[SellingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[SellingID] END,
                            CC.[BoardID],
                            CC.[MarketID],
                            CC.[CurrencyID],
                            CC.[UsageID], 0, 0, 0, 0, 0, 0
                            FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                                    AND CH.[Status] = 1
                                                                                    AND CH.[Exporting] = 1
                                                                                    AND CH.[IsActive] = 1
                  WHERE CC.[Status] = 1
                  AND CC.[IsExporting] = 1
                  AND CC.[IsActive] = 1
                  AND CC.[HotelID] = @HotelID
                  AND CC.[SeasonID] >= 1
                  AND CC.[UsageID] >= 13806
                  AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
                  AND CC.[DateTo] >= @ArrivalDate
                  AND CC.[SalesFrom] <= @SoldDate
                  AND CC.[SalesTo] >= @SoldDate
                  AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
                  ORDER BY CC.[Signed] DESC, CC.[ContractID] DESC, CC.[DateFrom]
                INSERT INTO @tblContracts
                  SELECT DISTINCT
                            CB.[ContractID],
                            CB.[OperatorID],
                            CB.[HotelID],
                            CB.[SeasonID],
                            CB.[DateFrom],
                            CB.[DateTo],
                            CB.[SalesFrom],
                            CC.[SalesTo],
                            CB.[Signed],
                            CB.[MainID],
                            ISNULL(CB.[BuyingID], 0),
                            ISNULL(CB.[SellingID], 0),
                            CB.[BoardID],
                            CB.[MarketID],
                            CB.[CurrencyID],
                            CB.[UsageID], 0, 0, 0, 0, 0, 0
                            FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                                    AND CH.[Status] = 1
                                                                                    AND CH.[Exporting] = 1
                                                                                    AND CH.[IsActive] = 1
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                                  AND CB.[ContractID] <> CC.[ContractID]
                                                                                  AND CB.[Status] = 1
                                                                                  AND CB.[IsExporting] = 1
                                                                                  AND CB.[IsActive] = 1
                                                                                  AND CB.[UsageID] = 13806
                                                                                  AND CB.[HotelID] = CC.[HotelID]
                  WHERE CC.[Status] = 1
                  AND CC.[IsExporting] = 1
                  AND CC.[IsActive] = 1
                  AND CC.[HotelID] = @HotelID
                  AND CC.[SeasonID] >= 1
                  AND CC.[UsageID] = 13806
                  AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
                  AND CC.[DateTo] >= @ArrivalDate
                  AND CC.[SalesFrom] <= @SoldDate
                  AND CC.[SalesTo] >= @SoldDate
                  AND CC.[ContractID] <> CC.[MainID]
                  AND ( CB.[ContractID] >= 1)
                  AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
                  ORDER BY CB.[Signed] DESC, CB.[ContractID] DESC, CB.[DateFrom]
                INSERT INTO @tblContracts
                  SELECT DISTINCT
                            CS.[ContractID],
                            CS.[OperatorID],
                            CS.[HotelID],
                            CS.[SeasonID],
                            CS.[DateFrom],
                            CS.[DateTo],
                            CS.[SalesFrom],
                            CS.[SalesTo],
                            CS.[Signed],
                            CS.[MainID],
                            ISNULL(CS.[BuyingID], 0),
                            ISNULL(CS.[SellingID], 0),
                            CS.[BoardID],
                            CS.[MarketID],
                            CS.[CurrencyID],
                            CS.[UsageID], 0, 0, 0, 0, 0, 0
                            FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                                    AND CH.[Status] = 1
                                                                                    AND CH.[Exporting] = 1
                                                                                    AND CH.[IsActive] = 1
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                                  AND CS.[ContractID] <> CC.[ContractID]
                                                                                  AND CS.[Status] = 1
                                                                                  AND CS.[IsExporting] = 1
                                                                                  AND CS.[IsActive] = 1
                                                                                  AND CS.[UsageID] = 13807
                                                                                  AND CS.[HotelID] = CC.[HotelID]
                  WHERE CC.[Status] = 1
                  AND CC.[IsExporting] = 1
                  AND CC.[IsActive] = 1
                  AND CC.[HotelID] = @HotelID
                  AND CC.[SeasonID] >= 1
                  AND CC.[UsageID] = 13807
                  AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
                  AND CC.[DateTo] >= @ArrivalDate
                  AND CC.[SalesFrom] <= @SoldDate
                  AND CC.[SalesTo] >= @SoldDate
                  AND CC.[ContractID] <> CC.[MainID]
                  AND ( CS.[ContractID] >= 1)
                  AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
                  ORDER BY CS.[Signed] DESC, CS.[ContractID] DESC, CS.[DateFrom]
              END
              IF (SELECT COUNT([ContractID]) FROM @tblContracts) = 0
              BEGIN
                INSERT INTO @tblContracts
                  SELECT DISTINCT
                            CC.[ContractID],
                            CC.[OperatorID],
                            CC.[HotelID],
                            CC.[SeasonID],
                            CC.[DateFrom],
                            CC.[DateTo],
                            CC.[SalesFrom],
                            CC.[SalesTo],
                            CC.[Signed],
                            CC.[MainID],
                            CASE CC.[BuyingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[BuyingID] END,
                            CASE CC.[SellingID] WHEN 0 THEN CC.[ContractID] ELSE CC.[SellingID] END,
                            CC.[BoardID],
                            CC.[MarketID],
                            CC.[CurrencyID],
                            CC.[UsageID], 0, 0, 0, 0, 0, 0
                            FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                                    AND CH.[Status] = 1
                                                                                    AND CH.[Exporting] = 1
                                                                                    AND CH.[IsActive] = 1
                  WHERE CC.[Status] = 1
                  AND CC.[IsExporting] = 1
                  AND CC.[IsActive] = 1
                  AND CC.[HotelID] = @HotelID
                  AND CC.[SeasonID] >= 1
                  AND CC.[UsageID] >= 13806
                  AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
                  AND CC.[DateTo] >= @ArrivalDate
                  AND CC.[SalesFrom] <= @SoldDate
                  AND CC.[SalesTo] >= @SoldDate
                  AND CC.[ContractID] = CC.[MainID]
                  AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
                  ORDER BY CC.[Signed] DESC, CC.[ContractID] DESC, CC.[DateFrom]
                INSERT INTO @tblContracts
                  SELECT DISTINCT
                            CC.[ContractID],
                            CC.[OperatorID],
                            CC.[HotelID],
                            CC.[SeasonID],
                            CC.[DateFrom],
                            CC.[DateTo],
                            CC.[SalesFrom],
                            CC.[SalesTo],
                            CC.[Signed],
                            CC.[MainID],
                            ISNULL(CB.[ContractID], CC.[ContractID]),
                            ISNULL(CS.[ContractID], CC.[ContractID]),
                            CC.[BoardID],
                            CC.[MarketID],
                            CC.[CurrencyID],
                            CC.[UsageID], 0, 0, 0, 0, 0, 0
                            FROM [HAPPYCONTRACTS].[tscontract].[Contracts] AS CC
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] CH ON CH.[ContractID] = CC.[MainID]
                                                                                    AND CH.[Status] = 1
                                                                                    AND CH.[Exporting] = 1
                                                                                    AND CH.[IsActive] = 1
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CB ON CB.[ContractID] = CC.[BuyingID]
                                                                                  AND CB.[ContractID] <> CC.[ContractID]
                                                                                  AND CB.[Status] = 1
                                                                                  AND CB.[IsExporting] = 1
                                                                                  AND CB.[IsActive] = 1
                                                                                  AND CB.[UsageID] = 13806
                                                                                  AND CB.[HotelID] = CC.[HotelID]
                  LEFT OUTER JOIN [HAPPYCONTRACTS].[tscontract].[Contracts] AS CS ON CS.[ContractID] = CC.[SellingID]
                                                                                  AND CS.[ContractID] <> CC.[ContractID]
                                                                                  AND CS.[Status] = 1
                                                                                  AND CS.[IsExporting] = 1
                                                                                  AND CS.[IsActive] = 1
                                                                                  AND CS.[UsageID] = 13807
                                                                                  AND CS.[HotelID] = CC.[HotelID]
                  WHERE CC.[Status] = 1
                  AND CC.[IsExporting] = 1
                  AND CC.[IsActive] = 1
                  AND CC.[HotelID] = @HotelID
                  AND CC.[SeasonID] >= 1
                  AND CC.[UsageID] >= 13806
                  AND CC.[DateFrom] <= DATEADD(DAY, -1, @DepartureDate)
                  AND CC.[DateTo] >= @ArrivalDate
                  AND CC.[SalesFrom] <= @SoldDate
                  AND CC.[SalesTo] >= @SoldDate
                  AND CC.[ContractID] <> CC.[MainID]
                  AND ((CC.[OperatorID] = @OperatorID ) OR (CC.[OperatorID] <> @OperatorID AND CH.[OperatorID] = @OperatorID))
                  ORDER BY CC.[Signed] DESC, CC.[ContractID] DESC, CC.[DateFrom]
              END
              IF (SELECT COUNT([ContractID]) FROM @tblContracts) > 1
              BEGIN
                DECLARE @tblFiltered TABLE ([ContractID] INT);
                IF (@ClientMarketCode <> 'XK') AND (@ClientMarketCode <> 'MK') AND (@ClientMarketCode <> 'BA') AND (@ClientMarketCode <> 'AL')
                BEGIN
                  DELETE FROM @tblFiltered
                  INSERT INTO @tblFiltered ([ContractID])
                  SELECT DISTINCT
                      CT.[ContractID]
                  FROM [HAPPYCONTRACTS].[tscontract].[Contracts] CT
                  LEFT JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] AS CS
                         ON CS.[ContractID] = CT.[ContractID]
                  WHERE CT.[IsActive] = 1
                    AND CT.[Status] = 1
                    AND CT.[ContractID] IN (SELECT [ContractID] FROM @tblContracts)
                    AND CS.[IsActive] = 1
                    AND CS.[Status] = 1
                    AND CS.[Exporting] = 1
                    AND NOT EXISTS ( SELECT 1 FROM [HAPPYCONTRACTS].[tscontract].[ContractShares] WHERE [ContractID] = CS.[ContractID] AND [OperatorID] IN (1131, 1132, 1133, 1134));
                  END ELSE
                  BEGIN
                    DELETE FROM @tblFiltered
                    INSERT INTO @tblFiltered ([ContractID])
                    SELECT DISTINCT
                        CT.[ContractID]
                    FROM [HAPPYCONTRACTS].[tscontract].[Contracts] CT
                    LEFT JOIN [HAPPYCONTRACTS].[tscontract].[ContractShares] AS CS
                           ON CS.[ContractID] = CT.[ContractID]
                    WHERE CT.[IsActive] = 1
                      AND CT.[Status] = 1
                      AND CT.[ContractID] IN (SELECT [ContractID] FROM @tblContracts)
                      AND CS.[IsActive] = 1
                      AND CS.[Status] = 1
                      AND CS.[Exporting] = 1
                      AND NOT EXISTS ( SELECT 1 FROM [HAPPYCONTRACTS].[tscontract].[ContractShares] WHERE [ContractID] = CS.[ContractID] AND [OperatorID] NOT IN (1131, 1132, 1133, 1134));
                  END
                  IF EXISTS (SELECT 1 FROM @tblFiltered)
                  BEGIN
                      DELETE FROM @tblContracts
                      WHERE [ContractID] NOT IN (SELECT [ContractID] FROM @tblFiltered);
                  END
              END
      END
      ;WITH Duplicates AS (
          SELECT *,
                 ROW_NUMBER() OVER (PARTITION BY
                                      [ContractID], [OperatorID], [HotelID], [DateFrom], [DateTo],
                                      [SalesFrom], [SalesTo], [MainID], [BuyingID], [SellingID],
                                      [BoardID], [MarketID], [CurrencyID], [UsageID], [PaxOrder],
                                      [Adult], [Child], [SPaxOrder], [SAdult], [SChild]
                                    ORDER BY (SELECT NULL)) AS rn
          FROM @tblContracts
      )
      DELETE FROM Duplicates
      WHERE rn IN (
          SELECT MAX(rn)
          FROM Duplicates
          GROUP BY
              [ContractID], [OperatorID], [HotelID], [DateFrom], [DateTo],
              [SalesFrom], [SalesTo], [MainID], [BuyingID], [SellingID],
              [BoardID], [MarketID], [CurrencyID], [UsageID], [PaxOrder],
              [Adult], [Child], [SPaxOrder], [SAdult], [SChild]
          HAVING COUNT(*) > 1
      )
      SELECT TOP 1 @NoShows = [Details]
                  FROM [HAPPYCONTRACTS].[tscontract].[Contracts]
      WHERE (( [ContractID] IN (SELECT DISTINCT [BuyingID] FROM @tblContracts)) OR
                ( [ContractID] IN (SELECT DISTINCT [SellingID] FROM @tblContracts)))
      DELETE FROM @tblCancelRules
      IF ISJSON(@NoShows) <> 1
      BEGIN
        SELECT @NoShows = '{"Day1":0,"NoShow1":3,"Day2":3,"NoShow2":1,"Day3":0,"NoShow3":0,"Day4":0,"NoShow4":0,"Day5":0,"NoShow5":0}'
      END
      SELECT
               @NSDay1 = ISNULL([Day1], 0),
               @NSPay1 = ISNULL([NoShow1], 3),
               @NSDay2 = ISNULL([Day2], 3),
               @NSPay2 = ISNULL([NoShow2], 1),
               @NSDay3 = ISNULL([Day3], 0),
               @NSPay3 = ISNULL([NoShow3], 0),
               @NSDay4 = ISNULL([Day4], 0),
               @NSPay4 = ISNULL([NoShow4], 0),
               @NSDay5 = ISNULL([Day5], 0),
               @NSPay5 = ISNULL([NoShow5], 0)
               FROM OPENJSON(@NoShows, N'$') WITH ([Day1] [smallint], [NoShow1] [smallint], [Day2] [smallint], [NoShow2] [smallint], [Day3] [smallint], [NoShow3] [smallint],
                                                   [Day4] [smallint], [NoShow4] [smallint], [Day5] [smallint], [NoShow5] [smallint])
      IF @NSPay1 = 0 SELECT @NSPay1 = 3
      IF @NSDay2 = 0 SELECT @NSDay2 = 3
      IF @NSPay2 = 0 SELECT @NSPay2 = 1
      IF @NSDay1 >= 0 AND @NSPay1 > 0
    BEGIN
      SELECT @NSFrom = DATEADD(DAY, @NSDay1 * -1, @ArrivalDate)
      SELECT @NSTo = DATEADD(DAY, @NSDay1 * -1, @ArrivalDate)
        INSERT INTO @tblCancelRules
          SELECT @NSDay1, @NSPay1, @NSFrom, @NSTo, 0
        IF @NSDay2 >= 0 AND @NSPay2 > 0
      BEGIN
      SELECT @NSDay2 = @NSDay2 - 1
        SELECT @NSFrom = DATEADD(DAY, @NSDay2 * -1, @ArrivalDate)
        SELECT @NSTo = DATEADD(DAY, (@NSDay1 + 1) * -1, @ArrivalDate)
          INSERT INTO @tblCancelRules
            SELECT @NSDay2, @NSPay2, @NSFrom, @NSTo, 0
        END
        IF @NSDay3 >= 0 AND @NSPay3 > 0
      BEGIN
      SELECT @NSDay3 = @NSDay3 - 1
        SELECT @NSFrom = DATEADD(DAY, @NSDay3 * -1, @ArrivalDate)
        SELECT @NSTo = DATEADD(DAY, (@NSDay2 + 1) * -1, @ArrivalDate)
          INSERT INTO @tblCancelRules
            SELECT @NSDay3, @NSPay3, @NSFrom, @NSTo, 0
        END
      END
      DELETE C
      FROM @tblContracts C
      WHERE C.[ContractID] = C.[MainID]
        AND EXISTS (
            SELECT 1
            FROM @tblContracts R
            WHERE R.[MainID] = C.[MainID]
              AND R.[ContractID] <> R.[MainID]
        )
UPDATE T
SET T.BuyingID =
    CASE
        WHEN NOT EXISTS (SELECT 1 FROM @tblContracts X WHERE X.ContractID = T.BuyingID)
        THEN (
            SELECT TOP 1 C.ContractID
            FROM @tblContracts C
            WHERE C.UsageID = 13806
        )
        ELSE T.BuyingID
    END,
    T.SellingID =
    CASE
        WHEN NOT EXISTS (SELECT 1 FROM @tblContracts X WHERE X.ContractID = T.SellingID)
        THEN (
            SELECT TOP 1 C.ContractID
            FROM @tblContracts C
            WHERE C.UsageID IN (13807, 13806)
            ORDER BY CASE WHEN C.UsageID = 13807 THEN 0 ELSE 1 END
        )
        ELSE T.SellingID
    END
FROM @tblContracts T
WHERE T.UsageID IN (13806, 13807);
      INSERT INTO @tblRooms
        SELECT DISTINCT
                  [ContractID],
                  [PromoID],
                  [PricingID],
                  [ChildrenID],
          [ChildAge],
                  [ChildMax],
                  [InfantMax],
                  [InfantSts],
                  [ContractCode]
                  FROM [HAPPYCONTRACTS].[tscontract].[Rooms] AS CR
        WHERE CR.[Status] = 1
        AND CR.[IsActive] = 1
        AND CR.[RoomID] = @RoomID
        AND (( CR.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13806)) OR
                ( CR.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13807)))
      DELETE C
      FROM @tblContracts C
      WHERE NOT EXISTS (
            SELECT 1
            FROM @tblRooms R
            WHERE R.[ContractID] = C.[ContractID]
        )
      INSERT INTO @tblPeriods
        SELECT DISTINCT
                  CP.[ContractID],
                  CP.[PromoID],
                  CP.[PeriodID],
                  CP.[DateFrom],
                  CP.[DateTo],
                  CP.[ChangeID],
                  CP.[MainID]
                  FROM [HAPPYCONTRACTS].[tscontract].[Periods] AS CP
        WHERE CP.[Status] = 1
        AND CP.[IsActive] = 1
        AND ( CP.[PromoID] = 0 )
        AND ( CP.[PromoID] = 0 )
        AND (( CP.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13806)) OR
                ( CP.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13807)))
      INSERT INTO @tblRoomPaxes
        SELECT DISTINCT
                  RP.[ContractID],
                  RP.[PromoID],
                  RP.[Adult],
                  RP.[Child],
                  RP.[PaxOrder],
                  RP.[Child1From],
                  RP.[Child1To],
                  RP.[Child2From],
                  RP.[Child2To],
                  RP.[Child3From],
                  RP.[Child3To],
                  RP.[Child4From],
                  RP.[Child4To],
                  RP.[Child5From],
                  RP.[Child5To]
                  FROM [HAPPYCONTRACTS].[tscontract].[RoomPaxes] AS RP
        WHERE RP.[Status] = 1
        AND RP.[IsActive] = 1
        AND RP.[Level] = 1
        AND ( RP.[PromoID] = 0 )
        AND RP.[Type] = 101
        AND RP.[RoomID] = @RoomID
        AND (( RP.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13806)) OR
                ( RP.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13807)))
      INSERT INTO @tblRoomRates
        SELECT DISTINCT
                  RR.[ContractID],
                  RR.[RoomID],
                  RR.[PeriodID],
                  RR.[PromoID],
                  RR.[PaxOrder],
                  RR.[Adult],
                  RR.[Child],
                  RR.[BaseRate],
                  RR.[UnitRate],
                  RR.[RoomRate],
                  RR.[AdultRate],
                  RR.[ChildRate],
                  RR.[TotalRate],
                  RR.[AdultMultiply],
                  RR.[ChildMultiply]
                  FROM [HAPPYCONTRACTS].[tscontract].[RoomRates] AS RR
        WHERE RR.[Status] = 1
        AND RR.[IsActive] = 1
        AND RR.[Level] = 1
        AND ( RR.[PromoID] = 0 )
        AND RR.[Type] = 101
        AND RR.[RoomID] = @RoomID
        AND (( RR.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13806)) OR
                ( RR.[ContractID] IN (SELECT DISTINCT [ContractID] FROM @tblContracts WHERE [UsageID] = 13807)))
      SELECT @ContractMin = 0
      SELECT @ContractMax = -1
      SELECT @ContractMin = MIN([RecordID]) FROM @tblContracts
      SELECT @ContractMax = MAX([RecordID]) FROM @tblContracts
      IF @ContractMin <= 0
      BEGIN
        INSERT INTO @tblWarnings
            SELECT
              @BookingID
             ,@HotelsID
             ,@CalculationID
             ,0 AS [ContractID]
             ,0 AS [PromoID]
             ,101 AS [Type]
             ,14284 AS [WarningID]
             ,'Contract Not Fund'
      END
      IF @ContractMin >= 1
      BEGIN
      DECLARE @Test varchar(20) = 'Sorun olduğundan kapatıldı'
      END ELSE
      BEGIN
        SELECT @ContractMax = -1
      END
      WHILE @ContractMin <= @ContractMax
      BEGIN
        SELECT
            @ContractID = [ContractID],
            @DateFrom = [DateFrom],
            @DateTo = [DateTo],
            @SalesFrom = [SalesFrom],
            @SalesTo = [SalesTo],
            @BuyingID = [BuyingID],
            @SellingID = ISNULL([SellingID], [BuyingID]),
            @ContBoardID = [BoardID],
            @ContMarketID = [MarketID],
            @CurrencyID = [CurrencyID],
            @UsageID = [UsageID]
        FROM @tblContracts
        WHERE RecordID = @ContractMin
      SELECT @ChdMaxAge =
                      CASE WHEN MAX([Child5To]) > MAX([Child4To]) THEN ISNULL(MAX([Child5To]), 0)
                            WHEN MAX([Child4To]) > MAX([Child3To]) THEN ISNULL(MAX([Child4To]), 0)
                            WHEN MAX([Child3To]) > MAX([Child2To]) THEN ISNULL(MAX([Child3To]), 0)
                            WHEN MAX([Child2To]) > MAX([Child1To]) THEN ISNULL(MAX([Child2To]), 0)
                            WHEN MAX([Child1To]) > MAX([Child2To]) THEN ISNULL(MAX([Child1To]), 0) ELSE ISNULL(MAX([Child1To]), 0) END
      FROM @tblRoomPaxes
      WHERE [ContractID] = @ContractID
        AND [PromoID] = 0
        AND [Child] >= 1
      IF NOT EXISTS
      (
        SELECT
              1
              FROM @tblRoomPaxes
        WHERE [ContractID] = @ContractID
          AND [PromoID] = 0
          AND [Child] >= 1
      )
      BEGIN
        SELECT @ChdMaxAge = IIF([ChildAge] = 0, 16, [ChildAge])
               FROM @tblRooms
        WHERE [ContractID] = @BuyingID
        AND [PromoID] = 0
      END
      IF @ChdMaxAge > 0
      BEGIN
          UPDATE @tblPaxes
          SET [ClientType] = 13080
          WHERE [Age] < @ChdMaxAge
          UPDATE @tblPaxes
          SET [ClientType] = 13078
          WHERE [Age] > @ChdMaxAge
            AND (([ClientGender] IN (13075, 13078) OR [oldClientType] IN (13075, 13078)) OR [ClientType] = 13080)
          UPDATE @tblPaxes
          SET [ClientType] = 13079
          WHERE [Age] > @ChdMaxAge
            AND ([ClientGender] IN (13076, 13079) OR [oldClientType] IN (13076, 13079))
      END
      UPDATE @tblPaxes
      SET [ClientType] = 13081
      WHERE [ClientType] = 13080
      AND [Age] < (SELECT ISNULL([InfantAge], 0) FROM [HAPPYCONTRACTS].[tscontract].[Contracts] WHERE [ContractID] = @ContractID)
      SELECT @Adult = COUNT([RecordID]) FROM @tblPaxes WHERE [ClientType] IN (13078, 13079)
      SELECT @Child = COUNT([RecordID]) FROM @tblPaxes WHERE [ClientType] = 13080
      SELECT @Infant = COUNT([RecordID]) FROM @tblPaxes WHERE [ClientType] = 13081
        SELECT @RoomAdult = (@Adult / @Rooms)
        SELECT @RoomChild = (@Child / @Rooms) + (@Infant / @Rooms)
        SELECT @ContractAdult = @RoomAdult
        SELECT @ContractChild = @RoomChild
        SELECT @ChdAge1 = 0
        SELECT @ChdAge2 = 0
        SELECT @ChdAge3 = 0
        SELECT @ChdAge4 = 0
        SELECT @ChdAge5 = 0
        SELECT @RoomCodex = [ContractCode]
                    FROM @tblRooms
        WHERE [ContractID] = @ContractID
        AND [PromoID] = 0
        IF @RoomChild > 0
        BEGIN
          SELECT @ChildrenID = [ChildrenID],
          @RoomChdMaxAge = [ChildAge],
                    @ChildMax = [ChildMax],
                    @InfantMax = [InfantMax],
                    @InfantSts = [InfantSts]
                    FROM @tblRooms
          WHERE [ContractID] = @BuyingID
          AND [PromoID] = 0
      IF (@ChildMax = 0)
          BEGIN
          IF (SELECT MAX(Age) FROM @tblPaxes WHERE [ClientType] IN (13080, 13081)) > @RoomChdMaxAge AND @RoomChdMaxAge > 0
          BEGIN
              SELECT @ContractAdult = @ContractAdult + 1
              SELECT @ContractChild = @ContractChild - 1
         END
            IF ( @InfantSts = 1 ) AND ( @Infant > 0 ) AND (@InfantMax >= @Infant)
            BEGIN
              SELECT @RoomChild = @RoomChild - @Infant
              SELECT @ContractChild = @RoomChild
            END
          END ELSE
          BEGIN
            IF ( @InfantSts = 1 ) AND ( @Infant > 0 ) AND (@InfantMax >= @Infant)
            BEGIN
              SELECT @RoomChild = @RoomChild - @Infant
              SELECT @ContractChild = @RoomChild
            END
            DELETE FROM @tblChildren
            DELETE FROM @tblChildExt
            INSERT INTO @tblChildExt
            SELECT TOP (@RoomChild)
                       [ClientID],
                       [ClientOrder],
                       [Age]
                       FROM @tblPaxes
            WHERE ( [ClientType] IN (13080, 13081) )
          ORDER BY [Age] DESC, [ClientOrder]
            IF @ChildrenID = 21922
          BEGIN
              INSERT INTO @tblChildren
            SELECT TOP (@RoomChild)
                       [ClientID],
                       [ClientOrder],
                       [Age]
                       FROM @tblChildExt
            ORDER BY [Age] DESC, [ClientOrder]
            END ELSE IF @ChildrenID = 21923
          BEGIN
              INSERT INTO @tblChildren
            SELECT TOP (@RoomChild)
                       [ClientID],
                       [ClientOrder],
                       [Age]
                       FROM @tblChildExt
            ORDER BY [Age], [ClientOrder]
            END ELSE IF @ChildrenID = 21924
            BEGIN
              INSERT INTO @tblChildren
              SELECT TOP (@RoomChild)
                       [ClientID],
                       [ClientOrder],
                       [Age]
                       FROM @tblChildExt
            ORDER BY [ClientOrder]
            END
      SELECT @ChdMaxAge =
                    CASE WHEN MAX([Child5To]) > MAX([Child4To]) THEN ISNULL(MAX([Child5To]), 0)
                          WHEN MAX([Child4To]) > MAX([Child3To]) THEN ISNULL(MAX([Child4To]), 0)
                          WHEN MAX([Child3To]) > MAX([Child2To]) THEN ISNULL(MAX([Child3To]), 0)
                          WHEN MAX([Child2To]) > MAX([Child1To]) THEN ISNULL(MAX([Child2To]), 0)
                          WHEN MAX([Child1To]) > MAX([Child2To]) THEN ISNULL(MAX([Child1To]), 0) ELSE ISNULL(MAX([Child1To]), 0) END
                    FROM @tblRoomPaxes
            WHERE [ContractID] = @BuyingID
            AND [PromoID] = 0
            AND [Child] >= 1
            SELECT @ChdMin = MIN([RecordID]) FROM @tblChildren
            SELECT @ChdMax = MAX([RecordID]) FROM @tblChildren
            SELECT @ChdIndex = 1
            WHILE @ChdMin <= @ChdMax
            BEGIN
            SELECT @ChdAge = [Age]
                 FROM @tblChildren
              WHERE [RecordID] = @ChdMin
              IF @ChdMaxAge > @ChdAge
              BEGIN
                IF @ChdIndex = 1 SELECT @ChdAge1 = @ChdAge ELSE
                IF @ChdIndex = 2 SELECT @ChdAge2 = @ChdAge ELSE
                IF @ChdIndex = 3 SELECT @ChdAge3 = @ChdAge ELSE
                IF @ChdIndex = 4 SELECT @ChdAge4 = @ChdAge ELSE
                IF @ChdIndex = 5 SELECT @ChdAge5 = @ChdAge
              END ELSE
              BEGIN
                SELECT @ContractAdult = @ContractAdult + 1
                SELECT @ContractChild = @ContractChild - 1
              END
              SELECT @ChdIndex = @ChdIndex + 1
              SELECT @ChdMin = @ChdMin + 1
            END
          END
        END
        SELECT @PaxOrder = 0
    IF @ContractChild >= 1
    BEGIN
      DECLARE @Ages TABLE (Age INT)
      DELETE FROM @Ages
      INSERT INTO @Ages (Age)
      VALUES (@ChdAge1), (@ChdAge2), (@ChdAge3), (@ChdAge4), (@ChdAge5)
      IF (SELECT [ChildrenID] FROM [HAPPYCONTRACTS].[tscontract].[Rooms] WHERE [ContractID] = @ContractID AND [RoomID] = @RoomID AND [IsActive] = 1 AND [Status] = 1 AND [PromoID] = 0) = 21922
      BEGIN
        ;WITH SortedAges AS (
          SELECT Age, ROW_NUMBER() OVER (ORDER BY Age DESC) AS rn
          FROM @Ages
          WHERE Age > 0
        )
        SELECT
          @ChdAge1 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 1), 0),
          @ChdAge2 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 2), 0),
          @ChdAge3 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 3), 0),
          @ChdAge4 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 4), 0),
          @ChdAge5 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 5), 0)
      END ELSE
      IF (SELECT [ChildrenID] FROM [HAPPYCONTRACTS].[tscontract].[Rooms] WHERE [ContractID] = @ContractID AND [RoomID] = @RoomID AND [IsActive] = 1 AND [Status] = 1 AND [PromoID] = 0) = 21923
      BEGIN
        ;WITH SortedAges AS (
          SELECT Age, ROW_NUMBER() OVER (ORDER BY Age ASC) AS rn
          FROM @Ages
          WHERE Age > 0
        )
        SELECT
          @ChdAge1 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 1), 0),
          @ChdAge2 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 2), 0),
          @ChdAge3 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 3), 0),
          @ChdAge4 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 4), 0),
          @ChdAge5 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 5), 0)
      END ELSE
      IF (SELECT [ChildrenID] FROM [HAPPYCONTRACTS].[tscontract].[Rooms] WHERE [ContractID] = @ContractID AND [RoomID] = @RoomID AND [IsActive] = 1 AND [Status] = 1 AND [PromoID] = 0) = 21924
      BEGIN
        ;WITH SortedAges AS (
          SELECT Age, ROW_NUMBER() OVER (ORDER BY Age ASC) AS rn
          FROM @Ages
          WHERE Age > 0
        )
        SELECT
          @ChdAge1 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 1), 0),
          @ChdAge2 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 2), 0),
          @ChdAge3 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 3), 0),
          @ChdAge4 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 4), 0),
          @ChdAge5 = ISNULL((SELECT Age FROM SortedAges WHERE rn = 5), 0)
      END
    END
    SELECT
      @PaxOrder = ISNULL([PaxOrder], 0)
      FROM @tblRoomPaxes
    WHERE [ContractID] = @BuyingID
    AND [PromoID] = 0
    AND [Adult] = @ContractAdult
    AND [Child] = @ContractChild
    AND (
      (@ContractChild = 0)
      OR
      (@ContractChild = 1 AND @ChdAge1 BETWEEN [Child1From] AND [Child1To])
      OR
      (@ContractChild = 2 AND
        (@ChdAge1 BETWEEN [Child1From] AND [Child1To])
        AND
        (@ChdAge2 BETWEEN [Child2From] AND [Child2To])
      )
      OR
      (@ContractChild = 3 AND
        (@ChdAge1 BETWEEN [Child1From] AND [Child1To])
        AND
        (@ChdAge2 BETWEEN [Child2From] AND [Child2To])
        AND
        (@ChdAge3 BETWEEN [Child3From] AND [Child3To])
      )
      OR
      (@ContractChild = 4 AND
        (@ChdAge1 BETWEEN [Child1From] AND [Child1To])
        AND
        (@ChdAge2 BETWEEN [Child2From] AND [Child2To])
        AND
        (@ChdAge3 BETWEEN [Child3From] AND [Child3To])
        AND
        (@ChdAge4 BETWEEN [Child4From] AND [Child4To])
      )
      OR
      (@ContractChild = 5 AND
        (@ChdAge1 BETWEEN [Child1From] AND [Child1To])
        AND
        (@ChdAge2 BETWEEN [Child2From] AND [Child2To])
        AND
        (@ChdAge3 BETWEEN [Child3From] AND [Child3To])
        AND
        (@ChdAge4 BETWEEN [Child4From] AND [Child4To])
        AND
        (@ChdAge5 BETWEEN [Child5From] AND [Child5To])
      )
    )
        IF @PaxOrder = 0
        BEGIN
          IF @ChdMaxAge < (SELECT MAX([Age]) FROM @tblPaxes WHERE [oldClientType] = 13080 AND [ClientType] IN (13078, 13079))
          BEGIN
            SELECT @ErrorID = 1009990
            SELECT @ErrorMessage =
                'Booking cannot be saved! Reservation child age is bigger than room ' + @RoomCodex +
                ' max child age. Room max child age: ' + CAST(@ChdMaxAge AS NVARCHAR) +
                '. Reservation adult count is bigger than room ' + @RoomCodex +
                ' max adult count. Room max adult count: ' + CAST((SELECT MAX([Adult]) FROM @tblRoomPaxes) AS NVARCHAR) + '.'
          END ELSE
          BEGIN
            SELECT @ErrorID = 22677
            SELECT @ErrorMessage = 'Accomodation info not found for paxes.'
          END
          INSERT INTO @tblWarnings
            SELECT
              @BookingID
             ,@HotelsID
             ,@CalculationID
             ,@BuyingID AS [ContractID]
             ,0 AS [PromoID]
             ,101 AS [Type]
             ,@ErrorID
             ,@ErrorMessage
        END
        UPDATE @tblContracts SET
              [PaxOrder] = @PaxOrder,
              [Adult] = @ContractAdult,
              [Child] = @ContractChild
        WHERE [BuyingID] = @BuyingID
        IF (@BuyingID <> @SellingID) AND (@SellingID > 1)
        BEGIN
          SELECT @RoomAdult = (@Adult / @Rooms)
          SELECT @RoomChild = (@Child / @Rooms) + (@Infant / @Rooms)
          SELECT @ContractAdult = @RoomAdult
          SELECT @ContractChild = @RoomChild
          IF @ContractChild > 0
          BEGIN
            SELECT @ChdAge1 = 0
            SELECT @ChdAge2 = 0
            SELECT @ChdAge3 = 0
            SELECT @ChdAge4 = 0
            SELECT @ChdAge5 = 0
            SELECT @ChildrenID = [ChildrenID],
            @RoomChdMaxAge = [ChildAge],
                      @ChildMax = [ChildMax],
                      @InfantMax = [InfantMax],
                      @InfantSts = [InfantSts]
                      FROM @tblRooms
            WHERE [ContractID] = @SellingID
            AND [PromoID] = 0
        IF (@ChildMax = 0) AND ((SELECT MAX(Age) FROM @tblPaxes WHERE [ClientType] IN (13080, 13081)) > @RoomChdMaxAge AND @RoomChdMaxAge > 0)
            BEGIN
              SELECT @ContractAdult = @ContractAdult + 1
              SELECT @ContractChild = @ContractChild - 1
            END ELSE
            BEGIN
              IF ( @InfantSts = 1 ) AND ( @Infant > 0 ) AND (@InfantMax >= @Infant)
              BEGIN
                SELECT @RoomChild = @RoomChild - @Infant
                SELECT @ContractChild = @RoomChild
              END
              DELETE FROM @tblChildren
              DELETE FROM @tblChildExt
              INSERT INTO @tblChildExt
                SELECT TOP (@RoomChild)
                       [ClientID],
                       [ClientOrder],
                       [Age]
                       FROM @tblPaxes
                WHERE ( [ClientType] IN (13080, 13081) )
                ORDER BY [Age] DESC, [ClientOrder]
              IF @ChildrenID = 21922
            BEGIN
                INSERT INTO @tblChildren
              SELECT TOP (@RoomChild)
                         [ClientID],
                         [ClientOrder],
                         [Age]
                         FROM @tblChildExt
              ORDER BY [Age] DESC, [ClientOrder]
              END ELSE IF @ChildrenID = 21923
            BEGIN
                INSERT INTO @tblChildren
              SELECT TOP (@RoomChild)
                         [ClientID],
                         [ClientOrder],
                         [Age]
                         FROM @tblChildExt
                ORDER BY [Age], [ClientOrder]
              END ELSE IF @ChildrenID = 21924
              BEGIN
                INSERT INTO @tblChildren
              SELECT TOP (@RoomChild)
                         [ClientID],
                         [ClientOrder],
                         [Age]
                         FROM @tblChildExt
                ORDER BY [ClientOrder]
              END
        SELECT @ChdMaxAge =
                    CASE WHEN MAX([Child5To]) > MAX([Child4To]) THEN ISNULL(MAX([Child5To]), 0)
                          WHEN MAX([Child4To]) > MAX([Child3To]) THEN ISNULL(MAX([Child4To]), 0)
                          WHEN MAX([Child3To]) > MAX([Child2To]) THEN ISNULL(MAX([Child3To]), 0)
                          WHEN MAX([Child2To]) > MAX([Child1To]) THEN ISNULL(MAX([Child2To]), 0)
                          WHEN MAX([Child1To]) > MAX([Child2To]) THEN ISNULL(MAX([Child1To]), 0) ELSE ISNULL(MAX([Child1To]), 0) END
                    FROM @tblRoomPaxes
              WHERE [ContractID] = @SellingID
              AND [PromoID] = 0
              AND [Child] >= 1
              SELECT @ChdMin = MIN([RecordID]) FROM @tblChildren
              SELECT @ChdMax = MAX([RecordID]) FROM @tblChildren
              SELECT @ChdIndex = 1
              WHILE @ChdMin <= @ChdMax
              BEGIN
        SELECT @ChdAge = [Age]
                   FROM @tblChildren
                WHERE [RecordID] = @ChdMin
                IF @ChdMaxAge > @ChdAge
                BEGIN
                  IF @ChdIndex = 1 SELECT @ChdAge1 = @ChdAge ELSE
                  IF @ChdIndex = 2 SELECT @ChdAge2 = @ChdAge ELSE
                  IF @ChdIndex = 3 SELECT @ChdAge3 = @ChdAge ELSE
                  IF @ChdIndex = 4 SELECT @ChdAge4 = @ChdAge ELSE
                  IF @ChdIndex = 5 SELECT @ChdAge5 = @ChdAge
                END ELSE
                BEGIN
                  SELECT @ContractAdult = @ContractAdult + 1
                  SELECT @ContractChild = @ContractChild - 1
                END
                SELECT @ChdIndex = @ChdIndex + 1
                SELECT @ChdMin = @ChdMin + 1
              END
            END
          END
          SELECT @PaxOrder = 0
          SELECT
                    @PaxOrder = [PaxOrder]
                    FROM @tblRoomPaxes
          WHERE [ContractID] = @SellingID
          AND [PromoID] = 0
          AND [Adult] = @ContractAdult
          AND [Child] = @ContractChild
          AND [Child1From] <= @ChdAge1
          AND [Child1To] >= @ChdAge1
          AND [Child2From] <= @ChdAge2
          AND [Child2To] >= @ChdAge2
          AND [Child3From] <= @ChdAge3
          AND [Child3To] >= @ChdAge3
          AND [Child4From] <= @ChdAge4
          AND [Child4To] >= @ChdAge4
          AND [Child5From] <= @ChdAge5
          AND [Child5To] >= @ChdAge5
          IF @PaxOrder = 0
          BEGIN
            INSERT INTO @tblWarnings
              SELECT
                @BookingID
               ,@HotelsID
               ,@CalculationID
               ,@SellingID AS [ContractID]
               ,0 AS [PromoID]
               ,201 AS [Type]
               ,22677
               ,''
          END
          UPDATE @tblContracts SET
                [SPaxOrder] = @PaxOrder,
                [SAdult] = @ContractAdult,
                [SChild] = @ContractChild
          WHERE [SellingID] = @SellingID
        END
        SELECT @ContractMin = @ContractMin + 1
      END
      SELECT @Days = 1
      SELECT @StayDate = @ArrivalDate
      WHILE @StayDate < @DepartureDate
      BEGIN
      SELECT @BuyingID = 0
      SELECT @SellingID = 0
    SELECT @CurrencyID = 0
    SELECT @PaxOrder = 0
    SELECT @RoomAdult = 0
    SELECT @RoomChild = 0
    SELECT @SPaxOrder = 0
    SELECT @SAdult = 0
    SELECT @SChild = 0
        SELECT @VaTax = [VAT],
               @AcTax = [ACT]
               FROM @tblTaxRates
        WHERE [DateFrom] <= @StayDate
        AND [DateTo] >= @StayDate
        SELECT DISTINCT
            @BuyingID = ISNULL([BuyingID] , 0),
            @SellingID = ISNULL([SellingID] , [BuyingID]),
            @CurrencyID = ISNULL([CurrencyID], 0),
            @PaxOrder = ISNULL([PaxOrder] , 0),
            @RoomAdult = ISNULL([Adult] , 0),
            @RoomChild = ISNULL([Child] , 0),
            @SPaxOrder = ISNULL([SPaxOrder] , 0),
            @SAdult = ISNULL([SAdult] , 0),
            @SChild = ISNULL([SChild] , 0)
            FROM @tblContracts
        WHERE [DateFrom] <= @StayDate
          AND [DateTo] >= @StayDate
    IF @BuyingID > 0
      BEGIN
      SELECT TOP 1
          @ArvPeriodID = ISNULL([MainID], -1),
          @ArvChangeID = ISNULL([ChangeID], -1)
                FROM @tblPeriods
      WHERE [DateFrom] <= @StayDate
          AND [DateTo] >= @StayDate
          AND [ContractID] = @BuyingID
          AND [PromoID] = 0
          ORDER BY [DateFrom]
      SELECT TOP 1
          @DepPeriodID = ISNULL([MainID], -1),
          @DepChangeID = ISNULL([ChangeID], -1)
          FROM @tblPeriods
      WHERE [DateFrom] <= @StayDate
      AND [DateTo] >= @StayDate
      AND [ContractID] = @BuyingID
      AND [PromoID] = 0
      ORDER BY [DateFrom]
          IF @ArvChangeID = 14312
          BEGIN
            SELECT @PeriodID = @ArvPeriodID
          END ELSE IF @ArvChangeID = 14314
          BEGIN
            SELECT @PeriodID = @DepPeriodID
          END ELSE IF @ArvChangeID = 14313
          BEGIN
            SELECT TOP 1
                      @PeriodID = ISNULL([MainID], -1),
                      @ChangeID = ISNULL([ChangeID], -1)
                      FROM @tblPeriods
            WHERE [DateFrom] <= @StayDate
            AND [DateTo] >= @StayDate
            AND [ContractID] = @BuyingID
            AND [PromoID] = 0
            ORDER BY [DateFrom]
          END
        SELECT @UnitRate = [UnitRate],
                    @AdultRate = [AdultRate],
                    @ChildRate = [ChildRate],
                    @RoomRate = [TotalRate]
                    FROM @tblRoomRates
          WHERE [ContractID] = @BuyingID
          AND [RoomID] = @RoomID
          AND [PeriodID] = @PeriodID
          AND [PromoID] = 0
          AND [PaxOrder] = @PaxOrder
          SELECT @TotalRate = @RoomRate * @Rooms
          INSERT INTO @tblDates
            SELECT DISTINCT
                      @StayDate,
            @Days,
                      101,
                      @BuyingID,
                      @CurrencyID,
                      @PeriodID,
                      @RoomID,
                      @BoardID,
                      @PaxOrder,
                      @RoomAdult,
                      @RoomChild,
                      @UnitRate,
                      @AdultRate,
                      @ChildRate,
                      @RoomRate,
                      @TotalRate,
                      @VaTax, @AcTax
          IF @SellingID <> @BuyingID AND @SellingID > 0
          BEGIN
      SELECT TOP 1
            @SArvPeriodID = ISNULL([MainID], -1),
            @SArvChangeID = ISNULL([ChangeID], -1)
            FROM @tblPeriods
      WHERE [DateFrom] <= @StayDate
      AND [DateTo] >= @StayDate
      AND [ContractID] = @SellingID
      AND [PromoID] = 0
      ORDER BY [DateFrom]
      SELECT TOP 1
            @SDepPeriodID = ISNULL([MainID], -1),
            @SDepChangeID = ISNULL([ChangeID], -1)
            FROM @tblPeriods
      WHERE [DateFrom] <= @StayDate
      AND [DateTo] >= @StayDate
      AND [ContractID] = @SellingID
      AND [PromoID] = 0
      ORDER BY [DateFrom]
            IF @SArvChangeID = 14312
            BEGIN
              SELECT @PeriodID = @SArvPeriodID
            END ELSE IF @SArvChangeID = 14314
            BEGIN
              SELECT @PeriodID = @SDepPeriodID
            END ELSE IF @ArvChangeID = 14313
            BEGIN
              SELECT @PeriodID = ISNULL([MainID], -1),
                        @ChangeID = ISNULL([ChangeID], -1)
                        FROM @tblPeriods
              WHERE [DateFrom] <= @StayDate
              AND [DateTo] >= @StayDate
              AND [ContractID] = @SellingID
              AND [PromoID] = 0
            END
            SELECT @UnitRate = [UnitRate],
                      @AdultRate = [AdultRate],
                      @ChildRate = [ChildRate],
                      @RoomRate = [TotalRate]
                      FROM @tblRoomRates
            WHERE [ContractID] = @SellingID
            AND [RoomID] = @RoomID
            AND [PeriodID] = @PeriodID
            AND [PromoID] = 0
            AND [PaxOrder] = @SPaxOrder
            SELECT @TotalRate = @RoomRate * @Rooms
            INSERT INTO @tblDates
              SELECT DISTINCT
                        @StayDate,
                    @Days,
                        201,
                        @SellingID,
                        @CurrencyID,
                        @PeriodID,
                        @RoomID,
                        @BoardID,
                        @SPaxOrder,
                        @SAdult,
                        @SChild,
                        @UnitRate,
                        @AdultRate,
                        @ChildRate,
                        @RoomRate,
                        @TotalRate,
                        @VaTax, @AcTax
          END ELSE
          BEGIN
            INSERT INTO @tblDates
              SELECT
                        @StayDate,
                    @Days,
                        201,
                        @BuyingID,
                        @CurrencyID,
                        @PeriodID,
                        @RoomID,
                        @BoardID,
                        @PaxOrder,
                        @RoomAdult,
                        @RoomChild,
                        @UnitRate,
                        @AdultRate,
                        @ChildRate,
                        @RoomRate,
                        @TotalRate,
                        @VaTax, @AcTax
          END
    END
        SELECT @StayDate = DATEADD(DAY, 1, @StayDate)
        SELECT @Days = @Days + 1
      END
      SET @Parameters = '{"Main":{}}'
      SET @Parameters = JSON_MODIFY(@Parameters, '$.Main',
                  ( SELECT
                    @OperatorId AS [OperatorId],
                    @MarketId AS [MarketId],
                    @HotelId AS [HotelId],
                    @RoomId AS [RoomId],
                    @BoardId AS [BoardId],
                    @ContractId AS [ContractID],
                    @ViewID AS [ViewID],
                    @PriceID AS [PriceID],
                    @HoneyMooner AS [HoneyMooner],
                    @CompanyCard AS [CompanyCard],
          @Expedient AS [Expedient],
                    @ArrivalDate AS [ArrivalDate],
                    @DepartureDate AS [DepartureDate],
                    @SoldDate AS [SoldDate],
                    @RoomCode AS [RoomCode],
                    @Nights AS [Night],
                    @Rooms AS [Rooms],
                    @Adult AS [Adult],
                    @Child AS [Child],
                    @Infant AS [Infant]
                    FOR JSON PATH))
      SET @Parameters = JSON_MODIFY(@Parameters, '$.Paxes',
                  ( SELECT
                            [ClientID],
                            [ClientOrder],
                            [ClientType],
                            [ClientGender],
                            [Age]
                            FROM @tblPaxes
                    ORDER BY [ClientOrder]
                    FOR JSON PATH))
      SET @Parameters = JSON_MODIFY(@Parameters, '$.Dates',
                  ( SELECT
                            [Date], [Days], [Type], [ContractID], [CurrencyID], [PeriodID], [RoomID], [BoardID], [PaxOrder], [Adult], [Child],
                            [UnitRate], [AdultRate], [ChildRate], [RoomRate], [TotalRate], [VATax], [ACTax]
                            FROM @tblDates
                    ORDER BY [Type], [Date]
                    FOR JSON PATH))
      SET @Parameters = JSON_MODIFY(@Parameters, '$.Contracts',
                  ( SELECT
                            [ContractID], [OperatorID], [HotelID], [DateFrom], [DateTo], [SalesFrom], [SalesTo], [Signed],
                            [MainID], [BuyingID], ISNULL([SellingID], [BuyingID]) AS [SellingID], [BoardID], [MarketID], [CurrencyID], [UsageID]
                            FROM @tblContracts WHERE [PaxOrder] > 0
                FOR JSON PATH))
      SET @Parameters = JSON_MODIFY(@Parameters, '$.Warnings',
                  ( SELECT
                            [BookingID], [HotelsID], [CalculationID], [ContractID], [PromoID], [Type], [WarningID], [WarningDesc]
                            FROM @tblWarnings
                FOR JSON PATH))
    DELETE FROM @tblDates WHERE PaxOrder = 0
      SELECT @DatesMin = MIN([RecordID]) FROM @tblDates
      SELECT @DatesMax = MAX([RecordID]) FROM @tblDates
      SELECT @BuyingAmount = 0
      SELECT @SellingAmount = 0
      IF @DatesMin > 0
      BEGIN
        WHILE @DatesMin <= @DatesMax
        BEGIN
          SELECT
                 @BuyingAmount = @BuyingAmount + CASE WHEN ([Type] = 101) THEN [TotalRate] ELSE 0 END,
                 @SellingAmount = @SellingAmount + CASE WHEN ([Type] = 201) THEN [TotalRate] ELSE 0 END
                 FROM @tblDates
          WHERE [RecordID] = @DatesMin
          SELECT @DatesMin = @DatesMin + 1
        END
      END
      IF EXISTS (
    SELECT 1 FROM @tblDates
    WHERE [ContractID] = @ContractID
    AND [RoomID] = @RoomID
    AND [RoomRate] <= 0
    )
    BEGIN
      SELECT @BuyingAmount = 0
    SELECT @SellingAmount = 0
      UPDATE @tblDates
      SET [TotalRate] = 0,
        [UnitRate] = 0,
        [AdultRate] = 0,
        [ChildRate] = 0
    WHERE [ContractID] = @ContractID
      AND [RoomID] = @RoomID
      END
    IF NOT EXISTS (
    SELECT [Date] FROM @tblDates
    WHERE [Date] = @ArrivalDate
      )
      OR NOT EXISTS (
    SELECT [Date] FROM @tblDates
    WHERE [Date] = DATEADD(DAY, -1, @DepartureDate)
      )
    BEGIN
      SELECT @BuyingAmount = 0
    SELECT @SellingAmount = 0
    UPDATE @tblDates
      SET [TotalRate] = 0,
        [UnitRate] = 0,
        [AdultRate] = 0,
        [ChildRate] = 0,
        [RoomRate] = 0
    END
           
    SET @ParameterOut = N'';
    EXECUTE [HAPPYBOOKS].[calculation].[Promos] 0, 0, 0, 2, @Parameters, @ParameterOut OUT, 0, 'K112',
            'ApplyStandardPromos', 0;

    SELECT @BuyingAmount = 0, @SellingAmount = 0;
    SELECT @BuyingAmount = ISNULL(D.[BuyingAmount], 0), @SellingAmount = ISNULL(D.[SellingAmount], 0)
    FROM   OPENJSON(IIF(ISJSON(@ParameterOut) = 1, @ParameterOut, N'{}'), '$.Data')
           WITH ([BuyingAmount] numeric(15, 2), [SellingAmount] numeric(15, 2)) AS D;

    IF @PaxOrder = 0 OR EXISTS (SELECT 1 FROM @tblDates WHERE [RoomRate] <= 0)
        SELECT @BuyingAmount = 0, @SellingAmount = 0;

    SELECT @OutContracts = COUNT(*) FROM @tblContracts;
    SET @OutPax = @PaxOrder;
    END
END
GO

DECLARE @Count      int = 500;
DECLARE @PairCount  int = 1000;
DECLARE @MaxActions int = 100;
DECLARE @MaxMinutes int = 15;
DECLARE @Start      datetime2 = SYSDATETIME();

DROP TABLE IF EXISTS #Seeds, #Cases, #Ages, #StayOffers, #Compared, #Result;

CREATE TABLE #StayOffers
(
    [OfferID] int NOT NULL PRIMARY KEY, [ContractID] int NOT NULL, [RevisionID] int NOT NULL,
    [BuyingContractID] int NULL, [BuyingRevisionID] int NULL, [RoomID] int NOT NULL, [BoardID] int NOT NULL,
    [CurrencyID] int NOT NULL, [ContractPaxID] int NULL, [BuyingPaxID] int NULL,
    [Adult] smallint NOT NULL DEFAULT ((0)), [Child] smallint NOT NULL DEFAULT ((0)),
    [Infant] smallint NOT NULL DEFAULT ((0)), [SellingTotal] numeric(15, 3) NULL, [BuyingTotal] numeric(15, 3) NULL,
    [FreeRooms] int NOT NULL DEFAULT ((0)), [State] tinyint NOT NULL DEFAULT ((0)),
    [NextContractID] int NULL, [NextRevisionID] int NULL, [NextDate] date NULL, [NextBoardID] int NULL,
    [NextPaxID] int NULL, [NextBuyingContractID] int NULL, [NextBuyingRevisionID] int NULL, [NextBuyingPaxID] int NULL
);

CREATE TABLE #Compared
(
    [CaseID] int NOT NULL PRIMARY KEY, [Offers] int NOT NULL, [State] tinyint NULL, [NewSelling] numeric(15, 2) NULL,
    [NewBuying] numeric(15, 2) NULL, [OldSelling] numeric(15, 2) NULL, [OldBuying] numeric(15, 2) NULL,
    [OldContracts] int NULL, [OldPax] int NULL
);

/* Rastgele sayılar önce tabloya yazılır: ifade her kullanıldığında yeniden üretilmesin. */
SELECT IDENTITY(int, 1, 1) AS [CaseID], X.[RevisionID], X.[ContractID], CONVERT(int, NULL) AS [NextRevisionID],
       X.[R1], X.[R2], X.[R3], X.[R4], X.[R5]
INTO   #Seeds
FROM  (SELECT TOP (@Count) R.[RevisionID], R.[ContractID],
              ABS(CHECKSUM(NEWID()) % 100000) AS [R1], ABS(CHECKSUM(NEWID()) % 100000) AS [R2],
              ABS(CHECKSUM(NEWID()) % 100000) AS [R3], ABS(CHECKSUM(NEWID()) % 100000) AS [R4],
              ABS(CHECKSUM(NEWID()) % 100000) AS [R5]
       FROM   [contract].[ContractRevisions] AS R
              INNER JOIN [contract].[Contracts] AS C
                      ON  C.[ContractID] = R.[ContractID]
                      AND C.[Active] = 1
                      AND C.[IsExporting] = 1
       WHERE  R.[Active] = 1
       AND    R.[Status] = 1
       AND    @MaxActions >= (SELECT COUNT(*) FROM [contract].[ContractActions] AS A
                              WHERE A.[ContractID] = R.[ContractID] AND A.[Active] = 1)
       ORDER BY NEWID()) AS X;

/* Uç uca gelen kontrat çiftleri: her çiftten eşit sayıda konaklama */
WITH Pairs AS
(
    SELECT R.[RevisionID], R.[ContractID], T.[RevisionID] AS [NextRevisionID]
    FROM   [contract].[ContractRevisions] AS R
           INNER JOIN [contract].[Contracts] AS C
                   ON  C.[ContractID] = R.[ContractID]
                   AND C.[Active] = 1
                   AND C.[IsExporting] = 1
           INNER JOIN [contract].[Contracts] AS N
                   ON  N.[HotelID] = C.[HotelID]
                   AND N.[ContractID] <> C.[ContractID]
                   AND N.[CurrencyID] = C.[CurrencyID]
                   AND N.[Active] = 1
                   AND N.[IsExporting] = 1
           INNER JOIN [contract].[ContractRevisions] AS T
                   ON  T.[ContractID] = N.[ContractID]
                   AND T.[Active] = 1
                   AND T.[Status] = 1
                   AND T.[DateFrom] = DATEADD(DAY, 1, R.[DateTo])
                   AND T.[SalesFrom] <= R.[SalesTo]
                   AND T.[SalesTo] >= R.[SalesFrom]
    WHERE  R.[Active] = 1
    AND    R.[Status] = 1
    AND    @MaxActions >= (SELECT COUNT(*) FROM [contract].[ContractActions] AS A
                           WHERE  A.[ContractID] IN (R.[ContractID], T.[ContractID]) AND A.[Active] = 1)
    -- Satış kontratı bağlanmış alış kontratı ayrıca satılmaz.
    AND    NOT EXISTS (SELECT 1 FROM [contract].[Contracts] AS B
                       WHERE  B.[Active] = 1
                       AND   (C.[UsageID] = 13806 AND B.[BuyingContractID] = C.[ContractID]
                              OR N.[UsageID] = 13806 AND B.[BuyingContractID] = N.[ContractID]))
)
INSERT INTO #Seeds ([RevisionID], [ContractID], [NextRevisionID], [R1], [R2], [R3], [R4], [R5])
SELECT TOP (@PairCount) P.[RevisionID], P.[ContractID], P.[NextRevisionID],
       ABS(CHECKSUM(NEWID()) % 100000), ABS(CHECKSUM(NEWID()) % 100000), ABS(CHECKSUM(NEWID()) % 100000),
       ABS(CHECKSUM(NEWID()) % 100000), ABS(CHECKSUM(NEWID()) % 100000)
FROM   Pairs AS P
       CROSS JOIN (SELECT TOP (100) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [No] FROM sys.all_columns) AS Z
ORDER BY Z.[No], NEWID();

SELECT S.[CaseID], C.[HotelID], C.[ContractID], CONVERT(int, NULL) AS [NextContractID], S.[RevisionID], O.[OperatorID], K.[RoomID], C.[BoardID],
       IIF(S.[R1] % 2 = 0, M.[CountryID], NULL) AS [CountryID],
       DATEADD(DAY, S.[R2] % (DATEDIFF(DAY, R.[SalesFrom], R.[SalesTo]) + 1), R.[SalesFrom]) AS [SoldDate],
       D.[ArrivalDate], IIF(N.[Nights] > DATEDIFF(DAY, D.[ArrivalDate], R.[DateTo]) + 1,
                            DATEDIFF(DAY, D.[ArrivalDate], R.[DateTo]) + 1, N.[Nights]) AS [Nights],
       1 + S.[R4] % 3 AS [Adult], S.[R4] % 4 AS [Children], CONVERT(varchar(100), '') AS [AdultAges],
       CONVERT(varchar(100), '') AS [ChildAges], IIF(S.[R5] % 5 = 0, 1, 0) AS [IsHoneymoon]
INTO   #Cases
FROM   #Seeds AS S
       INNER JOIN [contract].[ContractRevisions] AS R
               ON R.[RevisionID] = S.[RevisionID]
       INNER JOIN [contract].[Contracts] AS C
               ON C.[ContractID] = S.[ContractID]
       CROSS APPLY (SELECT TOP (1) Y.[RoomID] FROM [contract].[ContractRooms] AS Y
                    WHERE  Y.[RevisionID] = S.[RevisionID] AND Y.[Active] = 1
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R1], '-', Y.[RoomID]))) AS K
       CROSS APPLY (SELECT TOP (1) Y.[OperatorID]
                    FROM  (SELECT H.[OperatorID] FROM [contract].[ContractShares] AS H
                           WHERE  H.[ContractID] = S.[ContractID] AND H.[Active] = 1 AND H.[IsExporting] = 1
                           UNION
                           SELECT C.[OperatorID]) AS Y
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R2], '-', Y.[OperatorID]))) AS O
       OUTER APPLY (SELECT TOP (1) Y.[CountryID] FROM [contract].[ContractMarkets] AS Y
                    WHERE  Y.[ContractID] = S.[ContractID] AND Y.[Active] = 1
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R3], '-', Y.[CountryID]))) AS M
       CROSS APPLY (SELECT DATEADD(DAY, S.[R3] % (DATEDIFF(DAY, R.[DateFrom], R.[DateTo]) + 1), R.[DateFrom])
                               AS [ArrivalDate]) AS D
       CROSS APPLY (SELECT 1 + S.[R5] % 16 AS [Nights]) AS N
WHERE  S.[NextRevisionID] IS NULL;

INSERT INTO #Cases ([CaseID], [HotelID], [ContractID], [NextContractID], [RevisionID], [OperatorID], [RoomID],
                    [BoardID], [CountryID], [SoldDate], [ArrivalDate], [Nights], [Adult], [Children], [AdultAges],
                    [ChildAges], [IsHoneymoon])
SELECT S.[CaseID], C.[HotelID], C.[ContractID], N.[ContractID], S.[RevisionID], O.[OperatorID], K.[RoomID],
       C.[BoardID], M.[CountryID],
       DATEADD(DAY, S.[R2] % (DATEDIFF(DAY, D.[SalesFrom], D.[SalesTo]) + 1), D.[SalesFrom]),
       DATEADD(DAY, -D.[Before], R.[DateTo]), D.[Before] + 1 + D.[After], 1 + S.[R4] % 3, S.[R4] % 4, '', '',
       IIF(S.[R5] % 5 = 0, 1, 0)
FROM   #Seeds AS S
       INNER JOIN [contract].[ContractRevisions] AS R
               ON R.[RevisionID] = S.[RevisionID]
       INNER JOIN [contract].[ContractRevisions] AS T
               ON T.[RevisionID] = S.[NextRevisionID]
       INNER JOIN [contract].[Contracts] AS C
               ON C.[ContractID] = R.[ContractID]
       INNER JOIN [contract].[Contracts] AS N
               ON N.[ContractID] = T.[ContractID]
       CROSS APPLY (SELECT IIF(R.[SalesFrom] > T.[SalesFrom], R.[SalesFrom], T.[SalesFrom]) AS [SalesFrom],
                           IIF(R.[SalesTo] < T.[SalesTo], R.[SalesTo], T.[SalesTo]) AS [SalesTo],
                           IIF(S.[R3] % 7 > DATEDIFF(DAY, R.[DateFrom], R.[DateTo]),
                               DATEDIFF(DAY, R.[DateFrom], R.[DateTo]), S.[R3] % 7) AS [Before],
                           IIF(1 + S.[R5] % 8 > DATEDIFF(DAY, T.[DateFrom], T.[DateTo]) + 1,
                               DATEDIFF(DAY, T.[DateFrom], T.[DateTo]) + 1, 1 + S.[R5] % 8) AS [After]) AS D
       CROSS APPLY (SELECT TOP (1) Y.[RoomID]
                    FROM   [contract].[ContractRooms] AS Y
                           INNER JOIN [contract].[ContractRooms] AS Z
                                   ON  Z.[RevisionID] = T.[RevisionID]
                                   AND Z.[RoomID] = Y.[RoomID]
                                   AND Z.[Active] = 1
                    WHERE  Y.[RevisionID] = R.[RevisionID]
                    AND    Y.[Active] = 1
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R1], '-', Y.[RoomID]))) AS K
       CROSS APPLY (SELECT TOP (1) Y.[OperatorID]
                    FROM  (SELECT H.[OperatorID] FROM [contract].[ContractShares] AS H
                           WHERE  H.[ContractID] = C.[ContractID] AND H.[Active] = 1 AND H.[IsExporting] = 1
                           UNION
                           SELECT C.[OperatorID]) AS Y
                    WHERE  Y.[OperatorID] = N.[OperatorID]
                    OR     EXISTS (SELECT 1 FROM [contract].[ContractShares] AS H
                                   WHERE  H.[ContractID] = N.[ContractID] AND H.[OperatorID] = Y.[OperatorID]
                                   AND    H.[Active] = 1 AND H.[IsExporting] = 1)
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R2], '-', Y.[OperatorID]))) AS O
       CROSS APPLY (SELECT TOP (1) Y.[CountryID]
                    FROM   [contract].[ContractMarkets] AS Y
                           INNER JOIN [contract].[ContractMarkets] AS Z
                                   ON  Z.[ContractID] = N.[ContractID]
                                   AND Z.[CountryID] = Y.[CountryID]
                                   AND Z.[Active] = 1
                    WHERE  Y.[ContractID] = C.[ContractID]
                    AND    Y.[Active] = 1
                    ORDER BY HASHBYTES('MD5', CONCAT(S.[R3], '-', Y.[CountryID]))) AS M;

SELECT C.[CaseID], V.[No], V.[IsChild],
       IIF(V.[IsChild] = 1, ABS(CHECKSUM(NEWID()) % 17), 25 + ABS(CHECKSUM(NEWID()) % 55)) AS [Age]
INTO   #Ages
FROM   #Cases AS C
       INNER JOIN (VALUES (1, 0), (2, 0), (3, 0), (1, 1), (2, 1), (3, 1)) AS V ([No], [IsChild])
               ON V.[No] <= IIF(V.[IsChild] = 1, C.[Children], C.[Adult]);

UPDATE C
SET    [AdultAges] = (SELECT STRING_AGG(CONVERT(varchar(3), A.[Age]), ',') FROM #Ages AS A
                      WHERE A.[CaseID] = C.[CaseID] AND A.[IsChild] = 0),
       [ChildAges] = ISNULL((SELECT STRING_AGG(CONVERT(varchar(3), A.[Age]), ',') FROM #Ages AS A
                             WHERE A.[CaseID] = C.[CaseID] AND A.[IsChild] = 1), '')
FROM   #Cases AS C;

/* ---------- Hesap: iki yordam da tek konaklama alır, döngü zorunludur ---------- */
DECLARE @CaseID    int = 0;
DECLARE @NewMs     int = 0;
DECLARE @OldMs     int = 0;
DECLARE @T         datetime2;
DECLARE @Operator  int, @Hotel int, @Room int, @Board int, @Country int, @Nights smallint, @Adult smallint;
DECLARE @Honeymoon tinyint, @Sold date, @Arrival date, @AdultAges varchar(100), @ChildAges varchar(100);
DECLARE @Input     nvarchar(max), @CountryCode varchar(6);
DECLARE @OldBuying numeric(15, 2), @OldSelling numeric(15, 2), @OldContracts int, @OldPax int;

WHILE @CaseID IS NOT NULL AND DATEDIFF(MINUTE, @Start, SYSDATETIME()) < @MaxMinutes
BEGIN
    SET @CaseID = (SELECT MIN(C.[CaseID]) FROM #Cases AS C WHERE C.[CaseID] > @CaseID);

    IF @CaseID IS NOT NULL
    BEGIN
        SELECT @Operator = C.[OperatorID], @Hotel = C.[HotelID], @Room = C.[RoomID], @Board = C.[BoardID],
               @Country = C.[CountryID], @Nights = C.[Nights], @Adult = C.[Adult], @Honeymoon = C.[IsHoneymoon],
               @Sold = C.[SoldDate], @Arrival = C.[ArrivalDate], @AdultAges = C.[AdultAges],
               @ChildAges = C.[ChildAges],
               @CountryCode = ISNULL((SELECT G.[GeographicCode] FROM [system].[Geographics] AS G
                                      WHERE G.[GeographicID] = C.[CountryID]), '')
        FROM   #Cases AS C
        WHERE  C.[CaseID] = @CaseID;

        SET @T = SYSDATETIME();
        TRUNCATE TABLE #StayOffers;
        EXECUTE [contract].[FillStayOffers] @OperatorID = @Operator, @HotelID = @Hotel, @RoomID = @Room,
                @CountryID = @Country, @SoldDate = @Sold, @ArrivalDate = @Arrival, @Nights = @Nights, @Adult = @Adult,
                @AdultAges = @AdultAges, @ChildAges = @ChildAges, @IsHoneymoon = @Honeymoon;
        SET @NewMs += DATEDIFF(MILLISECOND, @T, SYSDATETIME());

        SELECT @Input =
              (SELECT (SELECT @Operator AS [OperatorId], 0 AS [MarketId], @Hotel AS [HotelId], @Room AS [RoomId],
                              @Board AS [BoardId], 0 AS [ContractID], 0 AS [ViewID], 0 AS [PriceID],
                              @Honeymoon AS [HoneyMooner], 0 AS [CompanyCard], 0 AS [Expedient],
                              @Arrival AS [ArrivalDate], DATEADD(DAY, @Nights, @Arrival) AS [DepartureDate],
                              @Sold AS [SoldDate], '' AS [RoomCode], @Nights AS [Night], 1 AS [Rooms],
                              @Adult AS [Adult], 0 AS [Child], 0 AS [Infant]
                       FOR JSON PATH) AS [Main],
                      (SELECT 0 AS [ClientID], ROW_NUMBER() OVER (ORDER BY V.[ClientType], Z.[ordinal])
                                  AS [ClientOrder],
                              V.[ClientType], 13075 AS [ClientGender], CONVERT(int, Z.[value]) AS [Age]
                       FROM  (VALUES (13078, @AdultAges), (13080, @ChildAges)) AS V ([ClientType], [Ages])
                              CROSS APPLY STRING_SPLIT(V.[Ages], ',', 1) AS Z
                       WHERE  Z.[value] <> ''
                       FOR JSON PATH) AS [Paxes]
               FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

        SELECT @OldBuying = NULL, @OldSelling = NULL, @OldContracts = NULL, @OldPax = NULL, @T = SYSDATETIME();
        EXECUTE #OldRates @Input, @CountryCode, @OldBuying OUTPUT, @OldSelling OUTPUT, @OldContracts OUTPUT,
                @OldPax OUTPUT;
        SET @OldMs += DATEDIFF(MILLISECOND, @T, SYSDATETIME());

        INSERT INTO #Compared ([CaseID], [Offers], [State], [NewSelling], [NewBuying], [OldSelling], [OldBuying],
                               [OldContracts], [OldPax])
        SELECT @CaseID, COUNT(*), MAX(O.[State]), ISNULL(MAX(IIF(O.[State] IN (1, 2), 0, O.[SellingTotal])), 0),
               ISNULL(MAX(IIF(O.[State] IN (1, 2), 0, O.[BuyingTotal])), 0),
               ISNULL(@OldSelling, 0), ISNULL(@OldBuying, 0), @OldContracts, @OldPax
        FROM   #StayOffers AS O;
    END;
END;

/* ---------- Sonuç ---------- */
SELECT R.*, IIF(C.[NextContractID] IS NULL, 0, 1) AS [IsPair],
       IIF(EXISTS (SELECT 1 FROM [HAPPYCONTRACTS].[tscontract].[Promos] AS P
                        WHERE  P.[ContractID] IN (C.[ContractID], C.[NextContractID])
                        AND    P.[IsActive] = 1 AND P.[Status] = 1
                        AND    (P.[DateFrom] > P.[DateTo] OR P.[SalesFrom] > P.[SalesTo]))
                  OR C.[ChildAges] <> ''
                     AND EXISTS (SELECT 1 FROM [HAPPYCONTRACTS].[tscontract].[Rooms] AS O
                                 WHERE  O.[ContractID] IN (C.[ContractID], C.[NextContractID])
                                 AND    O.[RoomID] = C.[RoomID]
                                 AND    O.[PromoID] = 0 AND O.[IsActive] = 1 AND O.[Status] = 1
                                 AND    (O.[ChildAge] <> 0 OR O.[ChildMax] = 0 AND EXISTS
                                        (SELECT 1 FROM [HAPPYCONTRACTS].[tscontract].[RoomPaxes] AS X
                                         WHERE  X.[ContractID] = O.[ContractID] AND X.[RoomID] = O.[RoomID]
                                         AND    X.[PromoID] = 0 AND X.[Child] >= 1))), 1, 0) AS [Known],
       IIF(R.[NewSelling] = R.[OldSelling] AND R.[NewBuying] = R.[OldBuying], 1, 0) AS [IsEqual]
INTO   #Result
FROM   #Compared AS R
       INNER JOIN #Cases AS C
               ON C.[CaseID] = R.[CaseID];

SELECT R.[IsPair], COUNT(*) AS [Compared], SUM(R.[IsEqual]) AS [Equal],
       SUM(IIF(R.[IsEqual] = 0 AND R.[Known] = 0 AND R.[Offers] <= 1, 1, 0)) AS [Different],
       SUM(IIF(R.[IsEqual] = 0 AND R.[Known] = 1 AND R.[Offers] <= 1, 1, 0)) AS [DifferentKnown],
       SUM(IIF(R.[NewSelling] > 0 AND R.[OldSelling] > 0, 1, 0)) AS [PricedInBoth],
       SUM(IIF(R.[State] = 1 AND R.[OldSelling] = 0, 1, 0)) AS [NoCombination],
       SUM(IIF(R.[IsEqual] = 0 AND R.[Offers] > 1, 1, 0)) AS [DifferentMany], @NewMs AS [NewMs], @OldMs AS [OldMs]
FROM   #Result AS R
GROUP BY R.[IsPair];

SELECT R.[IsPair], R.[State], COUNT(*) AS [Cases]
FROM   #Result AS R
GROUP BY R.[IsPair], R.[State]
ORDER BY R.[IsPair], R.[State];

SELECT TOP (50) R.*, C.[HotelID], C.[ContractID], C.[NextContractID], C.[RevisionID],
       C.[OperatorID], C.[RoomID], C.[CountryID],
       C.[SoldDate], C.[ArrivalDate], C.[Nights], C.[Adult], C.[ChildAges]
FROM   #Result AS R
       INNER JOIN #Cases AS C
               ON C.[CaseID] = R.[CaseID]
WHERE  R.[IsEqual] = 0
ORDER BY IIF(R.[Offers] > 1, 1, 0), R.[Known], R.[CaseID];

DROP TABLE #Result;
DROP PROCEDURE #OldRates;
GO
