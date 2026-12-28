unit uSaleEngine;

interface

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections;

const
  C_SaleSellable = 0;
  C_SaleNoCombination = 1;
  C_SaleNoPrice = 2;
  C_SaleRoomClosed = 3;
  C_SaleNoAllotment = 4;
  C_SaleStopped = 5;
  C_SaleMinStay = 6;
  C_SaleReleased = 7;
  C_SaleFull = 8;
  C_SaleNoBoard = 9;

  /// Serbest satış kontratında dönen kalan oda (Sql\112)
  C_SaleFreeRooms = 999;

  /// Kontratın konaklamadaki yeri: bütün konaklama, yalnızca başı, yalnızca sonu
  C_PartWhole = 0;
  C_PartBegin = 1;
  C_PartEnd = 2;

  C_MaxNights = 365;
  /// Çocuk kombinasyonu olmayan odada çocuk sayılan üst sınır (binde bir yıl)
  C_DefaultMaxAge = 17000;

type
  /// Kontratın bir odasının bir operatöre (0: bütün kontrat) ait günleri. Gün değeri tek Cardinal'dir; başka
  /// thread okurken yerinde değiştirilebilir (hizalı 32 bit yazma bölünmez).
  TSaleDays = record
    RoomID: Integer;
    OperatorID: Integer;
    FirstDay: Integer;
    Values: TArray<Cardinal>;
  end;

  TSalePax = record
    ContractPaxID: Integer;
    Adult: Integer;
    Child: Integer;
    AgeFrom: array [0 .. 4] of Integer;
    AgeTo: array [0 .. 4] of Integer;
  end;

  TSalePeriod = record
    PeriodID: Integer;
    DateFrom: Integer;
    DateTo: Integer;
  end;

  /// Kuruş. Total 0: fiyat yoktur.
  TSaleRate = record
    Adult: Integer;
    Child: Integer;
    Total: Integer;
  end;

  TSaleRoom = record
    RoomID: Integer;
    ContractRoomID: Integer;
    ExtraInfant: Boolean;
    InfantMax: Integer;
    /// Bu yaştan küçük misafir çocuktur (binde bir yıl).
    MaxAge: Integer;
    ChildrenAsAdult: Boolean;
    /// PaxOrder büyükten küçüğe
    Paxes: TArray<TSalePax>;
    /// [kombinasyon sırası * dönem sayısı + dönem sırası]
    Rates: TArray<TSaleRate>;
  end;

  TSaleRevision = record
    RevisionID: Integer;
    DateFrom: Integer;
    DateTo: Integer;
    SalesFrom: Integer;
    SalesTo: Integer;
    /// DateFrom sırasıyla
    Periods: TArray<TSalePeriod>;
    Rooms: TArray<TSaleRoom>;
  end;

  /// Boş değer (-1) aksiyonunkidir.
  TSaleActionOperator = record
    OperatorID: Integer;
    IsBuying: Boolean;
    IsSelling: Boolean;
    HasAmount: Boolean;
    Amount: Int64;
    Calculation: Integer;
    DateFrom: Integer;
    DateTo: Integer;
    SalesFrom: Integer;
    SalesTo: Integer;
  end;

  TSaleStayPay = record
    Stay: Integer;
    Pay: Integer;
  end;

  TSaleAction = record
    ActionID: Integer;
    CategoryID: Integer;
    IsPercent: Boolean;
    IsAmount: Boolean;
    ApplicationID: Integer;
    AffectingID: Integer;
    RelationID: Integer;
    OptionID: Integer;
    BoardID: Integer;
    Calculation: Integer;
    DateFrom: Integer;
    DateTo: Integer;
    SalesFrom: Integer;
    SalesTo: Integer;
    Signed: Integer;
    Amount: Int64;
    ChildAmount: Int64;
    ChildAgeFrom: Integer;
    ChildAgeTo: Integer;
    DayAgeMin: Integer;
    DayAgeMax: Integer;
    Operators: TArray<TSaleActionOperator>;
    Rooms: TArray<Integer>;
    Others: TArray<Integer>;
    StayPays: TArray<TSaleStayPay>;
  end;

  /// Kontratın bellekteki hali. Yayınlandıktan sonra (TSaleSnapshot) yalnızca Days içindeki gün değerleri değişir;
  /// başka her değişiklik yeni nesnedir.
  TSaleContract = class
  public
    ContractID: Integer;
    HotelID: Integer;
    OperatorID: Integer;
    UsageID: Integer;
    BuyingContractID: Integer;
    BoardID: Integer;
    CurrencyID: Integer;
    ChildrenID: Integer;
    InfantAge: Integer;
    /// Kontenjan sayısı aranmaz; stop sale, release ve minimum konaklama aranır.
    IsFreeSale: Boolean;
    /// Küçükten büyüğe
    ShareOperators: TArray<Integer>;
    Countries: TArray<Integer>;
    /// PairKey(RoomID, OperatorID), küçükten büyüğe
    OpenRooms: TArray<Int64>;
    /// RevisionNo büyükten küçüğe
    Revisions: TArray<TSaleRevision>;
    Actions: TArray<TSaleAction>;
    /// PairKey(RoomID, OperatorID) sırasıyla
    Days: TArray<TSaleDays>;
    /// Aynı dizileri paylaşan yeni nesne; Days dizisi ayrıdır, içindeki gün değerleri ortaktır.
    function Clone: TSaleContract;
    function FindDays(ARoomID, AOperatorID: Integer): Integer;
    /// APart: C_PartWhole, C_PartBegin, C_PartEnd
    function FindRevision(ASoldDay, AArrivalDay, ALastNight, APart: Integer): Integer;
    function IsSoldBy(AOperatorID: Integer): Boolean;
  end;

  ISaleContract = interface
    ['{6D0A1C0E-5B0B-4C35-9B52-0C6E2B1E7A11}']
    function Data: TSaleContract;
  end;

  TSaleContractHolder = class(TInterfacedObject, ISaleContract)
  strict private
    FData: TSaleContract;
  public
    constructor Create(AData: TSaleContract);
    destructor Destroy; override;
    function Data: TSaleContract;
  end;

  TSaleHotel = record
    HotelID: Integer;
    /// ContractID sırasıyla
    Contracts: TArray<ISaleContract>;
  end;

  ISaleSnapshot = interface
    ['{0C6B5C7D-7C7C-4E57-8C6E-6E5B0A9B9D52}']
    function HotelIndex(AHotelID: Integer): Integer;
    function Hotels: TArray<TSaleHotel>;
  end;

  /// Aramaların okuduğu değişmez görüntü. Değişiklikte yeni görüntü kurulur; değişmeyen kontratlar paylaşılır.
  TSaleSnapshot = class(TInterfacedObject, ISaleSnapshot)
  strict private
    FHotels: TArray<TSaleHotel>;
  public
    constructor Create(const AContracts: TArray<ISaleContract>);
    function HotelIndex(AHotelID: Integer): Integer;
    function Hotels: TArray<TSaleHotel>;
  end;

  TSaleQuery = record
    OperatorID: Integer;
    /// 0: hepsi / kontratınki / verilmedi
    RoomID: Integer;
    BoardID: Integer;
    CountryID: Integer;
    Today: Integer;
    SoldDay: Integer;
    ArrivalDay: Integer;
    Nights: Integer;
    Rooms: Integer;
    Adult: Integer;
    AdultAges: TArray<Integer>;
    ChildAges: TArray<Integer>;
    IsHoneymoon: Boolean;
    IsCompanyCard: Boolean;
    IsExpedient: Boolean;
    /// False: satılamayanlar hesaplanmadan atlanır
    AllStates: Boolean;
  end;

  /// Tutarlar binde birdir.
  TSaleOffer = record
    HotelID: Integer;
    ContractID: Integer;
    RevisionID: Integer;
    BuyingContractID: Integer;
    BuyingRevisionID: Integer;
    RoomID: Integer;
    BoardID: Integer;
    CurrencyID: Integer;
    ContractPaxID: Integer;
    BuyingPaxID: Integer;
    Adult: Integer;
    Child: Integer;
    Infant: Integer;
    HasSelling: Boolean;
    HasBuying: Boolean;
    SellingTotal: Int64;
    BuyingTotal: Int64;
    FreeRooms: Integer;
    State: Integer;
    /// Konaklama iki kontrata yayılıyorsa NextDay gecesinden sonrasının kontratı; yoksa 0
    NextContractID: Integer;
    NextRevisionID: Integer;
    NextDay: Integer;
    NextBoardID: Integer;
    NextPaxID: Integer;
    NextBuyingContractID: Integer;
    NextBuyingRevisionID: Integer;
    NextBuyingPaxID: Integer;
  end;

  /// Satış sorgusunun bellekteki hesabı: [contract].[FillStayOffers] (Sql\112) ve [CalcStayPrices] (Sql\104) ile
  /// aynı sonucu verir; kural değişirse birlikte değişir. Ağ, veritabanı ve kilit yoktur; aynı görüntüyü birçok
  /// thread birlikte okur.
  TSaleEngine = class
  strict private type
    PSaleAction = ^TSaleAction;

    TNightRate = record
      Adult: Int64;
      Child: Int64;
      Final: Int64;
    end;

    TNightRates = array [0 .. C_MaxNights - 1] of TNightRate;

    /// Bir kontratın odasındaki misafirler
    TSide = record
      Contract: TSaleContract;
      Revision: Integer;
      Room: Integer;
      Adult: Integer;
      Child: Integer;
      Infant: Integer;
      Pax: Integer;
      /// Bebek olmayan çocukların yaşları, büyükten küçüğe
      ChildAges: TArray<Integer>;
    end;

    /// Konaklamanın kontratları. İkinci kontrat Split numaralı geceden başlar; tek kontratta Split = gece sayısıdır.
    TStay = record
      Sides: array [0 .. 1] of TSide;
      Count: Integer;
      Split: Integer;
    end;

    TItemState = (Waiting, Applied, Rejected, Opened);

    /// Konaklamaya uyan aksiyon. Amount işaretlidir; kişi başıysa kişi sayısıyla çarpılmıştır.
    TItem = record
      Side: Integer;
      Action: Integer;
      Calculation: Integer;
      DateFrom: Integer;
      DateTo: Integer;
      Amount: Int64;
      ChildAmount: Int64;
      Seniors: Integer;
      FreeNights: Integer;
      IsLate: Boolean;
      State: TItemState;
      IsMain: Boolean;
      StepNo: Integer;
    end;

    TCandidate = record
      Contract: TSaleContract;
      Revision: Integer;
      Part: Integer;
      function DateFrom: Integer;
      function DateTo: Integer;
      function Rooms: TArray<TSaleRoom>;
    end;

    /// Konaklamanın günlerinden toplananlar
    TDayCheck = record
      Missing: Integer;
      IsStopped: Boolean;
      MinStay: Integer;
      Release: Integer;
      FreeRooms: Integer;
    end;
  strict private
    class function ActionOf(const AStay: TStay; const AItem: TItem): PSaleAction; static; inline;
    class procedure AddOffer(const AHotel: TSaleHotel; const AQuery: TSaleQuery;
      const ACandidates: TArray<TCandidate>; AFirst, ANext, ARoom: Integer; AOffers: TList<TSaleOffer>); static;
    class procedure ApplyStep(const AQuery: TSaleQuery; const AStay: TStay; const AItems: TArray<TItem>;
      AMain: Integer; var ARates: TNightRates); static;
    class procedure AssignSteps(const AStay: TStay; var AItems: TArray<TItem>); static;
    class function CollectItems(const AQuery: TSaleQuery; const AStay: TStay; ASideNo, ABoardID: Integer;
      AIsBuying: Boolean): TArray<TItem>; static;
    class function CountGuests(const AQuery: TSaleQuery; AContract: TSaleContract; ARevision,
      ARoom: Integer): TSide; static;
    class function DayState(const AQuery: TSaleQuery; const ACheck: TDayCheck): Integer; static;
    class function FindBuying(const ACandidates: TArray<TCandidate>; const ASelling: TCandidate; ARoomID: Integer;
      out ABuying: TCandidate; out ARoom: Integer): Boolean; static;
    class function FindCandidates(const AHotel: TSaleHotel; const AQuery: TSaleQuery): TArray<TCandidate>; static;
    class function HasBoard(const AStay: TStay; const AQuery: TSaleQuery; const AItems: TArray<TItem>;
      ABoardID: Integer): Boolean; static;
    class function HasConflict(const AStay: TStay; const AItems: TArray<TItem>; AItem: Integer): Boolean; static;
    class function IsApplied(const AQuery: TSaleQuery; const AItem: TItem; const AAction: TSaleAction;
      ANight: Integer): Boolean; static;
    class function IsLinked(const ACandidates: TArray<TCandidate>; AContractID, APart: Integer): Boolean; static;
    class function IsMatching(const AQuery: TSaleQuery; const AAction: TSaleAction; ABoardID, ASeniors,
      AFreeNights: Integer): Boolean; static;
    class function IsPair(const AQuery: TSaleQuery; const AFirst, ANext: TCandidate): Boolean; static;
    class function MatchPax(const ASide: TSide; const ARoom: TSaleRoom; AChildrenID: Integer;
      const AAges: TArray<Integer>): Integer; static;
    class function Price(const AQuery: TSaleQuery; const AStay: TStay; ABoardID: Integer; AIsBuying: Boolean;
      out ATotal: Int64; out AItems: TArray<TItem>): Boolean; static;
    class procedure ReadDays(const AQuery: TSaleQuery; AContract: TSaleContract; ARoomID, AFirstNight,
      ALastNight: Integer; var ACheck: TDayCheck); static;
    class function ReadRates(const AQuery: TSaleQuery; const ASide: TSide; AFirstNight, ALastNight: Integer;
      var ARates: TNightRates): Boolean; static;
    class procedure SortItems(AContract: TSaleContract; var AItems: TArray<TItem>); static;
  public
    class procedure SearchHotel(const AHotel: TSaleHotel; const AQuery: TSaleQuery;
      AOffers: TList<TSaleOffer>); static;
  end;

/// Gün değeri: 0 satır yok; yoksa kalan oda + 32768 (16 bit), release (8), minimum konaklama (7), stop (1).
function PackDay(AFreeRooms, AReleaseDays, AMinStay: Integer; AIsStopped: Boolean): Cardinal;
function PairKey(AFirst, ASecond: Integer): Int64;

implementation

const
  C_UsageBuying = 13806;
  C_UsageSelling = 13807;
  C_ChildrenAscending = 21923;
  C_CategoryLongStay = 14106;
  C_CategoryEarlyBooking = 14107;
  C_CategoryRolling = 14108;
  C_CategoryBoard = 14109;
  C_CategorySenior = 14113;
  C_CategoryHoneymoon = 14114;
  C_CategoryCompanyCard = 14115;
  C_CategorySpo = 14116;
  C_CategoryObligatory = 14117;
  C_CategoryAlways = 14122;
  C_CategoryExpedient = 14123;
  C_ApplicationArrival = 14128;
  C_ApplicationStay = 14129;
  C_ApplicationNight = 14130;
  C_OptionLastNights = 14064;
  C_OptionFirstNights = 14066;
  C_RelationStayPay = 13978;
  C_BoardUltraAI = 100502;
  C_BoardAIUltra = 100506;
  /// Yüzde: binde bir tutar / 100
  C_PercentBase = 100000;

function PairKey(AFirst, ASecond: Integer): Int64;
begin
  Result := Int64(AFirst) shl 32 + Cardinal(ASecond);
end;

function PackDay(AFreeRooms, AReleaseDays, AMinStay: Integer; AIsStopped: Boolean): Cardinal;
begin
  // En düşük kalan oda -32767'dir: 0 değeri "satır yok" demektir.
  Result := Cardinal(EnsureRange(AFreeRooms, -32767, 32767) + 32768) or (Cardinal(AReleaseDays and $FF) shl 16)
    or (Cardinal(Min(AMinStay, 127)) shl 24);
  if AIsStopped then
    Result := Result or $80000000;
end;

/// numeric(15, 3)'e yuvarlama: yarım sıfırdan uzağa
function RoundDiv(AValue, ADivisor: Int64): Int64;
begin
  if AValue >= 0 then
    Result := (AValue + ADivisor div 2) div ADivisor
  else
    Result := -((-AValue + ADivisor div 2) div ADivisor);
end;

/// Senior payı eski sistemde (ve Sql\104'te) float hesaplanır; yarım kuruşlarda aynı yöne yuvarlansın diye işlem
/// sırası ve birimi SQL'deki ile aynıdır.
function AddSeniorShare(ARate, AAmount: Int64; ASeniors, AAdult: Integer): Int64;
var
  LError: Double;
  LHigh: Double;
  LProduct: Double;
  LRate: Double;
  LShare: Double;
  LTotal: Double;
begin
  LShare := ASeniors / AAdult;
  LRate := ARate / 1000;
  LShare := AAmount / 1000 * LShare;
  LShare := LRate * LShare / 100;
  LTotal := LRate + LShare;
  // SQL Server float'ın ikilik değerini tam olarak yuvarlar. LTotal * 1000'in yuvarlama hatası ayrıca bulunur
  // (Dekker) ki tam yarımın altındaki değer yukarı yuvarlanmasın.
  LHigh := LTotal * 134217729;
  LHigh := LHigh - (LHigh - LTotal);
  LProduct := LTotal * 1000;
  LError := (LHigh * 1000 - LProduct) + (LTotal - LHigh) * 1000;
  Result := Floor(LProduct);
  if (LProduct - Result - 0.5) + LError >= 0 then
    Inc(Result);
end;

function ContainsInteger(const AValues: TArray<Integer>; AValue: Integer): Boolean;
var
  LLow: Integer;
  LHigh: Integer;
  LMiddle: Integer;
begin
  LLow := 0;
  LHigh := High(AValues);
  while LLow <= LHigh do
  begin
    LMiddle := (LLow + LHigh) div 2;
    if AValues[LMiddle] < AValue then
      LLow := LMiddle + 1
    else
      LHigh := LMiddle - 1;
  end;
  Result := (LLow <= High(AValues)) and (AValues[LLow] = AValue);
end;

function ContainsKey(const AValues: TArray<Int64>; AValue: Int64): Boolean;
var
  LLow: Integer;
  LHigh: Integer;
  LMiddle: Integer;
begin
  LLow := 0;
  LHigh := High(AValues);
  while LLow <= LHigh do
  begin
    LMiddle := (LLow + LHigh) div 2;
    if AValues[LMiddle] < AValue then
      LLow := LMiddle + 1
    else
      LHigh := LMiddle - 1;
  end;
  Result := (LLow <= High(AValues)) and (AValues[LLow] = AValue);
end;

/// Ultra AI ile AI Ultra aynı pansiyondur.
function SameBoard(ABoardID: Integer): Integer;
begin
  Result := ABoardID;
  if Result = C_BoardAIUltra then
    Result := C_BoardUltraAI;
end;

function FindRoom(const ARooms: TArray<TSaleRoom>; ARoomID: Integer): Integer;
begin
  Result := High(ARooms);
  while (Result >= 0) and (ARooms[Result].RoomID <> ARoomID) do
    Dec(Result);
end;

/// Küçükten büyüğe sıralı iki dizinin ortak değeri var mı?
function HasCommon(const AFirst, ASecond: TArray<Integer>): Boolean;
var
  LFirst: Integer;
  LSecond: Integer;
begin
  Result := False;
  LFirst := 0;
  LSecond := 0;
  while not Result and (LFirst <= High(AFirst)) and (LSecond <= High(ASecond)) do
    if AFirst[LFirst] < ASecond[LSecond] then
      Inc(LFirst)
    else if AFirst[LFirst] > ASecond[LSecond] then
      Inc(LSecond)
    else
      Result := True;
end;

{ TSaleContract }

function TSaleContract.Clone: TSaleContract;
begin
  Result := TSaleContract.Create;
  Result.ContractID := ContractID;
  Result.HotelID := HotelID;
  Result.OperatorID := OperatorID;
  Result.UsageID := UsageID;
  Result.BuyingContractID := BuyingContractID;
  Result.BoardID := BoardID;
  Result.CurrencyID := CurrencyID;
  Result.ChildrenID := ChildrenID;
  Result.InfantAge := InfantAge;
  Result.IsFreeSale := IsFreeSale;
  Result.ShareOperators := ShareOperators;
  Result.Countries := Countries;
  Result.OpenRooms := OpenRooms;
  Result.Revisions := Revisions;
  Result.Actions := Actions;
  Result.Days := Copy(Days);
end;

function TSaleContract.FindDays(ARoomID, AOperatorID: Integer): Integer;
var
  LHigh: Integer;
  LKey: Int64;
  LLow: Integer;
  LMiddle: Integer;
begin
  LKey := PairKey(ARoomID, AOperatorID);
  LLow := 0;
  LHigh := High(Days);
  while LLow <= LHigh do
  begin
    LMiddle := (LLow + LHigh) div 2;
    if PairKey(Days[LMiddle].RoomID, Days[LMiddle].OperatorID) < LKey then
      LLow := LMiddle + 1
    else
      LHigh := LMiddle - 1;
  end;
  Result := -1;
  if (LLow <= High(Days)) and (PairKey(Days[LLow].RoomID, Days[LLow].OperatorID) = LKey) then
    Result := LLow;
end;

function TSaleContract.FindRevision(ASoldDay, AArrivalDay, ALastNight, APart: Integer): Integer;
var
  LHasArrival: Boolean;
  LHasLastNight: Boolean;
  LIndex: Integer;
begin
  Result := -1;
  LIndex := 0;
  while (Result < 0) and (LIndex <= High(Revisions)) do
  begin
    if (Revisions[LIndex].SalesFrom <= ASoldDay) and (Revisions[LIndex].SalesTo >= ASoldDay)
      and (Revisions[LIndex].DateFrom <= ALastNight) and (Revisions[LIndex].DateTo >= AArrivalDay) then
    begin
      LHasArrival := Revisions[LIndex].DateFrom <= AArrivalDay;
      LHasLastNight := Revisions[LIndex].DateTo >= ALastNight;
      if (LHasArrival = (APart <> C_PartEnd)) and (LHasLastNight = (APart <> C_PartBegin)) then
        Result := LIndex;
    end;
    Inc(LIndex);
  end;
end;

function TSaleContract.IsSoldBy(AOperatorID: Integer): Boolean;
begin
  Result := (OperatorID = AOperatorID) or ContainsInteger(ShareOperators, AOperatorID);
end;

{ TSaleContractHolder }

constructor TSaleContractHolder.Create(AData: TSaleContract);
begin
  inherited Create;
  FData := AData;
end;

destructor TSaleContractHolder.Destroy;
begin
  FData.Free;
  inherited Destroy;
end;

function TSaleContractHolder.Data: TSaleContract;
begin
  Result := FData;
end;

{ TSaleSnapshot }

constructor TSaleSnapshot.Create(const AContracts: TArray<ISaleContract>);
var
  LContract: ISaleContract;
  LCount: Integer;
  LHotel: Integer;
  LIndexes: TDictionary<Integer, Integer>;
  LKeys: TArray<Integer>;
begin
  inherited Create;
  LIndexes := TDictionary<Integer, Integer>.Create;
  try
    for LContract in AContracts do
      if LIndexes.TryGetValue(LContract.Data.HotelID, LCount) then
        LIndexes[LContract.Data.HotelID] := LCount + 1
      else
        LIndexes.Add(LContract.Data.HotelID, 1);
    LKeys := LIndexes.Keys.ToArray;
    TArray.Sort<Integer>(LKeys);
    SetLength(FHotels, Length(LKeys));
    for LHotel := 0 to High(LKeys) do
    begin
      FHotels[LHotel].HotelID := LKeys[LHotel];
      SetLength(FHotels[LHotel].Contracts, LIndexes[LKeys[LHotel]]);
      LIndexes[LKeys[LHotel]] := 0;
    end;
    // AContracts ContractID sırasındadır; otel içinde de sıra korunur.
    for LContract in AContracts do
    begin
      LHotel := HotelIndex(LContract.Data.HotelID);
      LCount := LIndexes[LContract.Data.HotelID];
      FHotels[LHotel].Contracts[LCount] := LContract;
      LIndexes[LContract.Data.HotelID] := LCount + 1;
    end;
  finally
    LIndexes.Free;
  end;
end;

function TSaleSnapshot.HotelIndex(AHotelID: Integer): Integer;
var
  LHigh: Integer;
  LLow: Integer;
  LMiddle: Integer;
begin
  LLow := 0;
  LHigh := High(FHotels);
  while LLow <= LHigh do
  begin
    LMiddle := (LLow + LHigh) div 2;
    if FHotels[LMiddle].HotelID < AHotelID then
      LLow := LMiddle + 1
    else
      LHigh := LMiddle - 1;
  end;
  Result := -1;
  if (LLow <= High(FHotels)) and (FHotels[LLow].HotelID = AHotelID) then
    Result := LLow;
end;

function TSaleSnapshot.Hotels: TArray<TSaleHotel>;
begin
  Result := FHotels;
end;

{ TSaleEngine.TCandidate }

function TSaleEngine.TCandidate.DateFrom: Integer;
begin
  Result := Contract.Revisions[Revision].DateFrom;
end;

function TSaleEngine.TCandidate.DateTo: Integer;
begin
  Result := Contract.Revisions[Revision].DateTo;
end;

function TSaleEngine.TCandidate.Rooms: TArray<TSaleRoom>;
begin
  Result := Contract.Revisions[Revision].Rooms;
end;

{ TSaleEngine }

class function TSaleEngine.ActionOf(const AStay: TStay; const AItem: TItem): PSaleAction;
begin
  Result := @AStay.Sides[AItem.Side].Contract.Actions[AItem.Action];
end;

/// Fiyatı olmayan bir gece varsa konaklama satılamaz.
class function TSaleEngine.ReadRates(const AQuery: TSaleQuery; const ASide: TSide; AFirstNight,
  ALastNight: Integer; var ARates: TNightRates): Boolean;
var
  LDay: Integer;
  LFound: Integer;
  LNight: Integer;
  LPeriod: Integer;
  LPeriods: TArray<TSalePeriod>;
  LRate: TSaleRate;
  LRates: TArray<TSaleRate>;
begin
  LPeriods := ASide.Contract.Revisions[ASide.Revision].Periods;
  LRates := ASide.Contract.Revisions[ASide.Revision].Rooms[ASide.Room].Rates;
  Result := True;
  LNight := AFirstNight;
  while Result and (LNight <= ALastNight) do
  begin
    LDay := AQuery.ArrivalDay + LNight;
    // Çakışan dönemlerden ilk başlayan geçerlidir.
    LFound := -1;
    LPeriod := 0;
    while (LFound < 0) and (LPeriod <= High(LPeriods)) do
    begin
      if (LPeriods[LPeriod].DateFrom <= LDay) and (LPeriods[LPeriod].DateTo >= LDay) then
        LFound := LPeriod;
      Inc(LPeriod);
    end;
    Result := LFound >= 0;
    if Result then
    begin
      LRate := LRates[ASide.Pax * Length(LPeriods) + LFound];
      Result := LRate.Total > 0;
      ARates[LNight].Adult := Int64(LRate.Adult) * 10;
      ARates[LNight].Child := Int64(LRate.Child) * 10;
      ARates[LNight].Final := Int64(LRate.Total) * 10;
    end;
    Inc(LNight);
  end;
end;

class function TSaleEngine.IsMatching(const AQuery: TSaleQuery; const AAction: TSaleAction; ABoardID, ASeniors,
  AFreeNights: Integer): Boolean;
begin
  case AAction.CategoryID of
    C_CategoryEarlyBooking, C_CategoryRolling:
      Result := AAction.DayAgeMax <= AQuery.Nights;
    C_CategorySpo:
      Result := (AAction.DayAgeMax <= AQuery.Nights)
        and ((AAction.BoardID = 0) or (SameBoard(AAction.BoardID) = SameBoard(ABoardID)));
    C_CategoryBoard:
      Result := (AAction.BoardID <> 0) and (SameBoard(AAction.BoardID) = SameBoard(ABoardID));
    C_CategoryLongStay:
      case AAction.RelationID of
        13979, 13980, 13981:
          Result := AAction.DayAgeMax <= AQuery.Nights;
        13982:
          Result := (AQuery.Nights >= AAction.DayAgeMin) and (AQuery.Nights <= AAction.DayAgeMax);
        C_RelationStayPay:
          Result := AFreeNights > 0;
      else
        Result := False;
      end;
    C_CategorySenior:
      Result := (AAction.DayAgeMax > 0) and (ASeniors > 0);
    C_CategoryHoneymoon:
      Result := AQuery.IsHoneymoon;
    C_CategoryCompanyCard:
      Result := AQuery.IsCompanyCard;
    C_CategoryExpedient:
      Result := AQuery.IsExpedient;
    C_CategoryObligatory, C_CategoryAlways:
      Result := True;
  else
    Result := False;
  end;
end;

/// Bir kontratın konaklamaya uyan aksiyonları, hesap sırasıyla. Giriş günü ve gece sayısı bütün konaklamanınkidir.
class function TSaleEngine.CollectItems(const AQuery: TSaleQuery; const AStay: TStay; ASideNo, ABoardID: Integer;
  AIsBuying: Boolean): TArray<TItem>;
var
  LAction: Integer;
  LAge: Integer;
  LContract: TSaleContract;
  LCount: Integer;
  LData: ^TSaleAction;
  LDeparture: Integer;
  LIndex: Integer;
  LIsPerPerson: Boolean;
  LItem: TItem;
  LOlder: Integer;
  LOperator: ^TSaleActionOperator;
  LRoomID: Integer;
  LSalesFrom: Integer;
  LSalesTo: Integer;
  LSide: ^TSide;
  LYounger: Integer;
begin
  // Eski sistemdeki gibi: kişi sayıları iki kontratın aksiyonlarında da ilk kontratınkidir.
  LSide := @AStay.Sides[0];
  LContract := AStay.Sides[ASideNo].Contract;
  LRoomID := LSide.Contract.Revisions[LSide.Revision].Rooms[LSide.Room].RoomID;
  LDeparture := AQuery.ArrivalDay + AQuery.Nights;
  LCount := 0;
  Result := nil;
  for LAction := 0 to High(LContract.Actions) do
  begin
    LData := @LContract.Actions[LAction];
    // Çoğu aksiyon tarihiyle elenir; kopya ve arama ondan sonradır.
    if (LData.SalesFrom <= AQuery.SoldDay) and (LData.SalesTo >= AQuery.SoldDay)
      and (LData.DateTo >= AQuery.ArrivalDay) and (LData.DateFrom < LDeparture) and (LData.Signed <= AQuery.Today)
      and ContainsInteger(LData.Rooms, LRoomID) then
    begin
      LOperator := nil;
      for LIndex := 0 to High(LData.Operators) do
        if LData.Operators[LIndex].OperatorID = AQuery.OperatorID then
          LOperator := @LData.Operators[LIndex];
      if (LOperator <> nil) and ((AIsBuying and LOperator.IsBuying) or (not AIsBuying and LOperator.IsSelling)) then
      begin
        LItem := Default(TItem);
        LItem.Side := ASideNo;
        LItem.Action := LAction;
        LItem.Calculation := LData.Calculation;
        LItem.DateFrom := LData.DateFrom;
        LItem.DateTo := LData.DateTo;
        LItem.Amount := LData.Amount;
        LSalesFrom := LData.SalesFrom;
        LSalesTo := LData.SalesTo;
        if not AIsBuying then
        begin
          if LOperator.HasAmount then
            LItem.Amount := LOperator.Amount;
          if LOperator.Calculation >= 0 then
            LItem.Calculation := LOperator.Calculation;
          if LOperator.DateFrom >= 0 then
            LItem.DateFrom := LOperator.DateFrom;
          if LOperator.DateTo >= 0 then
            LItem.DateTo := LOperator.DateTo;
          if LOperator.SalesFrom >= 0 then
            LSalesFrom := LOperator.SalesFrom;
          if LOperator.SalesTo >= 0 then
            LSalesTo := LOperator.SalesTo;
        end;
        LItem.IsLate := (LData.ApplicationID = C_ApplicationArrival) and (AQuery.ArrivalDay < LItem.DateFrom);

        if (LSalesFrom <= AQuery.SoldDay) and (LSalesTo >= AQuery.SoldDay) and (LItem.DateTo >= AQuery.ArrivalDay)
          and (LItem.DateFrom < LDeparture)
          // Kontratın kendi operatörüne satışta eski sistem giriş gününü burada elemez, aksiyonun gecelerini boşaltır.
          and (not LItem.IsLate or (not AIsBuying and (LContract.OperatorID = AQuery.OperatorID))) then
        begin
          LOlder := 0;
          LYounger := 0;
          // Yaş kuralı yalnızca zorunlu ücret ile pansiyona bağlı pansiyon farkı ve SPO'dadır.
          if (LData.CategoryID = C_CategoryObligatory) or ((LData.BoardID <> 0)
            and ((LData.CategoryID = C_CategoryBoard) or (LData.CategoryID = C_CategorySpo))) then
            for LAge in LSide.ChildAges do
            begin
              if LAge * 1000 > LData.ChildAgeTo then
                Inc(LOlder);
              if LAge * 1000 < LData.ChildAgeFrom then
                Inc(LYounger);
            end;
          for LAge in LSide.ChildAges do
            if LAge >= LData.DayAgeMax then
              Inc(LItem.Seniors);
          for LAge in AQuery.AdultAges do
            if LAge >= LData.DayAgeMax then
              Inc(LItem.Seniors);
          // "7 kal 6 öde": konaklamaya yeten ilk satır
          LIndex := 0;
          while (LItem.FreeNights = 0) and (LIndex <= High(LData.StayPays)) do
          begin
            if (LData.StayPays[LIndex].Stay >= AQuery.Nights) and (LData.StayPays[LIndex].Pay < AQuery.Nights) then
              LItem.FreeNights := LData.StayPays[LIndex].Stay - LData.StayPays[LIndex].Pay;
            Inc(LIndex);
          end;

          if IsMatching(AQuery, LData^, ABoardID, LItem.Seniors, LItem.FreeNights) then
          begin
            LItem.ChildAmount := LData.ChildAmount;
            LIsPerPerson := LData.IsAmount and ((LData.AffectingID = 13962) or (LData.AffectingID = 13963)
              or (LData.AffectingID = 13973) or (LData.AffectingID = 13974));
            if LIsPerPerson then
            begin
              LItem.Amount := LItem.Amount * (LSide.Adult + LOlder);
              LItem.ChildAmount := LItem.ChildAmount * (LSide.Child - LOlder - LYounger);
            end;
            case LData.AffectingID of
              13962, 13964, 13971, 13973, 13975:
                begin
                  LItem.Amount := -LItem.Amount;
                  LItem.ChildAmount := -LItem.ChildAmount;
                end;
            end;
            if LCount = Length(Result) then
              SetLength(Result, LCount + 8);
            Result[LCount] := LItem;
            Inc(LCount);
          end;
        end;
      end;
    end;
  end;
  SetLength(Result, LCount);
  SortItems(LContract, Result);
end;

/// Hesap sırası, sonra yeni imza (imzasız en sonda), sonra büyük ActionID
class procedure TSaleEngine.SortItems(AContract: TSaleContract; var AItems: TArray<TItem>);
var
  LFirst: ^TSaleAction;
  LIndex: Integer;
  LIsMoving: Boolean;
  LItem: TItem;
  LPosition: Integer;
  LSecond: ^TSaleAction;
begin
  for LIndex := 1 to High(AItems) do
  begin
    LItem := AItems[LIndex];
    LSecond := @AContract.Actions[LItem.Action];
    LPosition := LIndex;
    LIsMoving := True;
    while LIsMoving and (LPosition > 0) do
    begin
      LFirst := @AContract.Actions[AItems[LPosition - 1].Action];
      LIsMoving := (AItems[LPosition - 1].Calculation > LItem.Calculation)
        or ((AItems[LPosition - 1].Calculation = LItem.Calculation) and ((LFirst.Signed < LSecond.Signed)
        or ((LFirst.Signed = LSecond.Signed) and (LFirst.ActionID < LSecond.ActionID))));
      if LIsMoving then
      begin
        AItems[LPosition] := AItems[LPosition - 1];
        Dec(LPosition);
      end;
    end;
    AItems[LPosition] := LItem;
  end;
end;

/// Uygulanmış bir aksiyonla birlikte kullanılamaz mı?
class function TSaleEngine.HasConflict(const AStay: TStay; const AItems: TArray<TItem>; AItem: Integer): Boolean;
var
  LIndex: Integer;
  LOthers: TArray<Integer>;
begin
  Result := False;
  LOthers := ActionOf(AStay, AItems[AItem]).Others;
  if LOthers <> nil then
  begin
    LIndex := 0;
    while not Result and (LIndex <= High(AItems)) do
    begin
      Result := (AItems[LIndex].State = TItemState.Applied) and not (AItems[LIndex].IsMain and AItems[LIndex].IsLate)
        and ContainsInteger(LOthers, ActionOf(AStay, AItems[LIndex]).ActionID);
      Inc(LIndex);
    end;
  end;
end;

/// Açık adıma sıradaki uyumlu yüzde eklenir; eklenecek kalmadıysa adım kapanır ve sıradaki uyumlu aksiyon yeni adımı
/// başlatır. Tutar türündeki aksiyon tek başına bir adımdır. Bir adımda tek kontratın aksiyonları bulunur.
class procedure TSaleEngine.AssignSteps(const AStay: TStay; var AItems: TArray<TItem>);
var
  LIndex: Integer;
  LIsRunning: Boolean;
  LOpen: Integer;
  LPicked: Integer;
  LStep: Integer;

  function IsJoinable(AItem: Integer): Boolean;
  begin
    Result := (AItems[AItem].State = TItemState.Waiting) and (AItems[AItem].Side = AItems[LOpen].Side)
      and (AItems[AItem].Calculation = AItems[LOpen].Calculation) and ActionOf(AStay, AItems[AItem]).IsPercent
      and (ActionOf(AStay, AItems[AItem]).CategoryID <> C_CategorySenior);
  end;

begin
  LOpen := -1;
  LStep := 0;
  LIsRunning := AItems <> nil;
  while LIsRunning do
  begin
    LIsRunning := False;
    if LOpen >= 0 then
    begin
      LPicked := -1;
      LIndex := 0;
      while (LPicked < 0) and (LIndex <= High(AItems)) do
      begin
        if IsJoinable(LIndex) and not HasConflict(AStay, AItems, LIndex) then
          LPicked := LIndex;
        Inc(LIndex);
      end;
      LIsRunning := True;
      if LPicked >= 0 then
      begin
        AItems[LPicked].State := TItemState.Applied;
        AItems[LPicked].StepNo := AItems[LOpen].StepNo;
      end
      else
      begin
        for LIndex := 0 to High(AItems) do
          if IsJoinable(LIndex) then
            AItems[LIndex].State := TItemState.Rejected;
        AItems[LOpen].State := TItemState.Applied;
        LOpen := -1;
      end;
    end;

    if LOpen < 0 then
    begin
      LPicked := -1;
      LIndex := 0;
      while (LPicked < 0) and (LIndex <= High(AItems)) do
      begin
        if AItems[LIndex].State = TItemState.Waiting then
          if HasConflict(AStay, AItems, LIndex) then
            AItems[LIndex].State := TItemState.Rejected
          else
            LPicked := LIndex;
        Inc(LIndex);
      end;
      if LPicked >= 0 then
      begin
        LIsRunning := True;
        Inc(LStep);
        AItems[LPicked].IsMain := True;
        AItems[LPicked].StepNo := LStep;
        if ActionOf(AStay, AItems[LPicked]).IsPercent then
        begin
          AItems[LPicked].State := TItemState.Opened;
          LOpen := LPicked;
        end
        else
          AItems[LPicked].State := TItemState.Applied;
      end;
    end;
  end;
end;

class function TSaleEngine.IsApplied(const AQuery: TSaleQuery; const AItem: TItem; const AAction: TSaleAction;
  ANight: Integer): Boolean;
begin
  Result := (AItem.State = TItemState.Applied) and not AItem.IsLate;
  if Result then
    // Konaklamada bir kez: son geceye yazılır.
    if not AAction.IsPercent and (AAction.AffectingID >= 13971) and (AAction.AffectingID <= 13974) then
      Result := ANight = AQuery.Nights - 1
    else if (AAction.ApplicationID = C_ApplicationStay) or (AAction.ApplicationID = C_ApplicationNight) then
      Result := (AQuery.ArrivalDay + ANight >= AItem.DateFrom) and (AQuery.ArrivalDay + ANight <= AItem.DateTo);
end;

class procedure TSaleEngine.ApplyStep(const AQuery: TSaleQuery; const AStay: TStay; const AItems: TArray<TItem>;
  AMain: Integer; var ARates: TNightRates);
var
  LAmount: Int64;
  LChildAmount: Int64;
  LIndex: Integer;
  LIsFree: Boolean;
  LIsMainApplied: Boolean;
  LMain: PSaleAction;
  LNight: Integer;
  LRate: ^TNightRate;
  LSide: ^TSide;
begin
  LSide := @AStay.Sides[0];
  LMain := ActionOf(AStay, AItems[AMain]);
  for LNight := 0 to AQuery.Nights - 1 do
  begin
    LRate := @ARates[LNight];
    LAmount := 0;
    LChildAmount := 0;
    LIsMainApplied := IsApplied(AQuery, AItems[AMain], LMain^, LNight);
    for LIndex := 0 to High(AItems) do
      if (AItems[LIndex].StepNo = AItems[AMain].StepNo)
        and IsApplied(AQuery, AItems[LIndex], ActionOf(AStay, AItems[LIndex])^, LNight)
        // Adımı başlatanla birlikte kullanılamayan aksiyon onun gecelerinde uygulanmaz.
        and not (LIsMainApplied and (LIndex <> AMain)
        and ContainsInteger(LMain.Others, ActionOf(AStay, AItems[LIndex]).ActionID)) then
      begin
        Inc(LAmount, AItems[LIndex].Amount);
        Inc(LChildAmount, AItems[LIndex].ChildAmount);
      end;
    if LSide.Child = 0 then
      LChildAmount := 0;

    LIsFree := False;
    if AItems[AMain].FreeNights > 0 then
      case LMain.OptionID of
        C_OptionLastNights:
          LIsFree := AQuery.Nights - LNight <= AItems[AMain].FreeNights;
        C_OptionFirstNights:
          LIsFree := LNight < AItems[AMain].FreeNights;
      end;

    if LMain.IsPercent and (LMain.CategoryID = C_CategorySenior) then
    begin
      if LSide.Adult > 0 then
        LRate.Adult := AddSeniorShare(LRate.Adult, LAmount, AItems[AMain].Seniors, LSide.Adult);
      LRate.Final := LRate.Adult + LRate.Child;
    end
    else if LIsFree then
    begin
      LRate.Adult := 0;
      LRate.Child := 0;
      LRate.Final := 0;
    end
    else if LMain.IsPercent then
    begin
      LRate.Adult := RoundDiv(LRate.Adult * (C_PercentBase + LAmount), C_PercentBase);
      LRate.Child := RoundDiv(LRate.Child * (C_PercentBase + LAmount), C_PercentBase);
      LRate.Final := RoundDiv(LRate.Final * (C_PercentBase + LAmount), C_PercentBase);
    end
    else
    begin
      Inc(LRate.Adult, LAmount);
      Inc(LRate.Child, LChildAmount);
      Inc(LRate.Final, LAmount + LChildAmount);
    end;
  end;
end;

class function TSaleEngine.Price(const AQuery: TSaleQuery; const AStay: TStay; ABoardID: Integer; AIsBuying: Boolean;
  out ATotal: Int64; out AItems: TArray<TItem>): Boolean;
var
  LFirst: Integer;
  LIndex: Integer;
  LNight: Integer;
  LRates: TNightRates;
  LStep: Integer;

  /// Eski sistem: konaklamanın bir kontratı satış kontratıysa satışta yalnızca onun aksiyonları uygulanır.
  function HasActions(ASide: Integer): Boolean;
  begin
    Result := AIsBuying or (AStay.Count = 1) or (AStay.Sides[ASide].Contract.UsageID = C_UsageSelling)
      or (AStay.Sides[1 - ASide].Contract.UsageID <> C_UsageSelling);
  end;

begin
  ATotal := 0;
  AItems := nil;
  Result := (AStay.Sides[0].Pax >= 0) and ((AStay.Count = 1) or (AStay.Sides[1].Pax >= 0))
    and ReadRates(AQuery, AStay.Sides[0], 0, AStay.Split - 1, LRates)
    and ((AStay.Count = 1) or ReadRates(AQuery, AStay.Sides[1], AStay.Split, AQuery.Nights - 1, LRates));
  if Result then
  begin
    // İki kontratın aksiyonları tek listededir: önce ContractID'si küçük olanınkiler.
    LFirst := 0;
    if (AStay.Count = 2) and (AStay.Sides[1].Contract.ContractID < AStay.Sides[0].Contract.ContractID) then
      LFirst := 1;
    if HasActions(LFirst) then
      AItems := CollectItems(AQuery, AStay, LFirst, ABoardID, AIsBuying);
    if (AStay.Count = 2) and HasActions(1 - LFirst) then
      AItems := AItems + CollectItems(AQuery, AStay, 1 - LFirst, ABoardID, AIsBuying);
    if AItems <> nil then
    begin
      AssignSteps(AStay, AItems);
      LStep := 1;
      LIndex := 0;
      while LIndex <= High(AItems) do
        if AItems[LIndex].IsMain and (AItems[LIndex].StepNo = LStep) then
        begin
          ApplyStep(AQuery, AStay, AItems, LIndex, LRates);
          Inc(LStep);
          LIndex := 0;
        end
        else
          Inc(LIndex);
    end;
    for LNight := 0 to AQuery.Nights - 1 do
      Inc(ATotal, LRates[LNight].Final);
  end;
end;

/// Pansiyon (ilk) kontratınkinden farklıysa onu veren bir aksiyon uygulanmış olmalıdır.
class function TSaleEngine.HasBoard(const AStay: TStay; const AQuery: TSaleQuery; const AItems: TArray<TItem>;
  ABoardID: Integer): Boolean;
var
  LIndex: Integer;
  LIsBlocked: Boolean;
  LMain: Integer;
  LNight: Integer;
begin
  Result := SameBoard(ABoardID) = SameBoard(AStay.Sides[0].Contract.BoardID);
  LIndex := 0;
  while not Result and (LIndex <= High(AItems)) do
  begin
    if SameBoard(ActionOf(AStay, AItems[LIndex]).BoardID) = SameBoard(ABoardID) then
    begin
      LMain := High(AItems);
      while (LMain >= 0) and not (AItems[LMain].IsMain and (AItems[LMain].StepNo = AItems[LIndex].StepNo)) do
        Dec(LMain);
      LNight := 0;
      while not Result and (LNight < AQuery.Nights) do
      begin
        LIsBlocked := (LMain >= 0) and (LMain <> LIndex)
          and ContainsInteger(ActionOf(AStay, AItems[LMain]).Others, ActionOf(AStay, AItems[LIndex]).ActionID)
          and IsApplied(AQuery, AItems[LMain], ActionOf(AStay, AItems[LMain])^, LNight);
        Result := not LIsBlocked and IsApplied(AQuery, AItems[LIndex], ActionOf(AStay, AItems[LIndex])^, LNight);
        Inc(LNight);
      end;
    end;
    Inc(LIndex);
  end;
end;

/// AAges: odanın yaş sınırından küçük misafirler (bebek dahil), büyükten küçüğe. Kombinasyonun sırası ya da -1
class function TSaleEngine.MatchPax(const ASide: TSide; const ARoom: TSaleRoom; AChildrenID: Integer;
  const AAges: TArray<Integer>): Integer;
var
  LAdult: Integer;
  LAge: Integer;
  LChild: Integer;
  LIndex: Integer;
  LIsMatch: Boolean;
  LPax: ^TSalePax;
  LPosition: Integer;
begin
  LAdult := ASide.Adult;
  LChild := ASide.Child;
  if not (ARoom.ExtraInfant and (ARoom.InfantMax >= ASide.Infant)) then
    Inc(LChild, ASide.Infant);
  if ARoom.ChildrenAsAdult then
  begin
    Inc(LAdult, LChild);
    LChild := 0;
  end;
  Result := -1;
  LIndex := 0;
  while (Result < 0) and (LIndex <= High(ARoom.Paxes)) do
  begin
    LPax := @ARoom.Paxes[LIndex];
    LIsMatch := (LPax.Adult = LAdult) and (LPax.Child = LChild);
    LPosition := 0;
    while LIsMatch and (LPosition < Min(LChild, 5)) do
    begin
      if AChildrenID = C_ChildrenAscending then
        LAge := AAges[LChild - 1 - LPosition] * 1000
      else
        LAge := AAges[LPosition] * 1000;
      LIsMatch := (LAge >= LPax.AgeFrom[LPosition]) and (LAge <= LPax.AgeTo[LPosition]);
      Inc(LPosition);
    end;
    if LIsMatch then
      Result := LIndex;
    Inc(LIndex);
  end;
end;

/// Misafirler odanın ve kontratın yaş sınırlarına göre sayılır. AQuery.ChildAges büyükten küçüğe sıralıdır.
class function TSaleEngine.CountGuests(const AQuery: TSaleQuery; AContract: TSaleContract; ARevision,
  ARoom: Integer): TSide;
var
  LAge: Integer;
  LAges: TArray<Integer>;
  LCount: Integer;
  LRoom: ^TSaleRoom;

  procedure Add(AAge: Integer);
  var
    LPosition: Integer;
  begin
    if AAge * 1000 >= LRoom.MaxAge then
      Inc(Result.Adult)
    else
    begin
      if AAge * 1000 < AContract.InfantAge then
        Inc(Result.Infant)
      else
        Inc(Result.Child);
      LPosition := LCount;
      while (LPosition > 0) and (LAges[LPosition - 1] < AAge) do
      begin
        LAges[LPosition] := LAges[LPosition - 1];
        Dec(LPosition);
      end;
      LAges[LPosition] := AAge;
      Inc(LCount);
    end;
  end;

begin
  Result := Default(TSide);
  Result.Contract := AContract;
  Result.Revision := ARevision;
  Result.Room := ARoom;
  LRoom := @AContract.Revisions[ARevision].Rooms[ARoom];
  // Yaşı verilmeyen yetişkinler
  Result.Adult := Max(AQuery.Adult - Length(AQuery.AdultAges), 0);
  LCount := 0;
  SetLength(LAges, Length(AQuery.AdultAges) + Length(AQuery.ChildAges));
  for LAge in AQuery.AdultAges do
    Add(LAge);
  for LAge in AQuery.ChildAges do
    Add(LAge);
  SetLength(LAges, LCount);
  Result.Pax := MatchPax(Result, LRoom^, AContract.ChildrenID, LAges);
  Result.ChildAges := Copy(LAges, 0, Result.Child);
end;

/// Operatörün satırı, operatör kontratın sahibiyse genel satır da izin vermelidir (Sql\112). Çıkış günü aranmaz;
/// minimum konaklama ve release giriş gününden okunur.
class procedure TSaleEngine.ReadDays(const AQuery: TSaleQuery; AContract: TSaleContract; ARoomID, AFirstNight,
  ALastNight: Integer; var ACheck: TDayCheck);
var
  LDays: ^TSaleDays;
  LFreeRooms: Integer;
  LIndex: Integer;
  LNight: Integer;
  LPosition: Integer;
  LShare: Integer;
  LValue: Cardinal;
begin
  // 0: genel satır, 1: operatörün satırı
  for LShare := Ord(AContract.OperatorID <> AQuery.OperatorID) to 1 do
  begin
    LIndex := AContract.FindDays(ARoomID, LShare * AQuery.OperatorID);
    if LIndex < 0 then
      Inc(ACheck.Missing, ALastNight - AFirstNight + 1)
    else
    begin
      LDays := @AContract.Days[LIndex];
      for LNight := AFirstNight to ALastNight do
      begin
        LPosition := AQuery.ArrivalDay + LNight - LDays.FirstDay;
        LValue := 0;
        if (LPosition >= 0) and (LPosition <= High(LDays.Values)) then
          LValue := LDays.Values[LPosition];
        if LValue = 0 then
          Inc(ACheck.Missing)
        else
        begin
          LFreeRooms := C_SaleFreeRooms;
          if not AContract.IsFreeSale then
            LFreeRooms := Integer(LValue and $FFFF) - 32768;
          ACheck.FreeRooms := Min(ACheck.FreeRooms, LFreeRooms);
          ACheck.IsStopped := ACheck.IsStopped or (LValue and $80000000 <> 0);
          if LNight = 0 then
          begin
            ACheck.Release := Max(ACheck.Release, Integer((LValue shr 16) and $FF));
            ACheck.MinStay := Max(ACheck.MinStay, Integer((LValue shr 24) and $7F));
          end;
        end;
      end;
    end;
  end;
end;

class function TSaleEngine.DayState(const AQuery: TSaleQuery; const ACheck: TDayCheck): Integer;
begin
  if ACheck.Missing > 0 then
    Result := C_SaleNoAllotment
  else if ACheck.IsStopped then
    Result := C_SaleStopped
  else if ACheck.MinStay > AQuery.Nights then
    Result := C_SaleMinStay
  else if ACheck.Release > AQuery.ArrivalDay - AQuery.SoldDay then
    Result := C_SaleReleased
  else if ACheck.FreeRooms < AQuery.Rooms then
    Result := C_SaleFull
  else
    Result := C_SaleSellable;
end;

/// Alış ya da alışa bağlanmamış kontratın alışı kendisidir; diğerlerinde bağlı olan, o satılamıyorsa en yeni alış
/// kontratı. Alış kontratı satışın kendi gecelerini kapsamalıdır.
class function TSaleEngine.FindBuying(const ACandidates: TArray<TCandidate>; const ASelling: TCandidate;
  ARoomID: Integer; out ABuying: TCandidate; out ARoom: Integer): Boolean;
var
  LCandidate: TCandidate;
  LIsCovering: Boolean;
  LIsLinked: Boolean;
  LIsOwn: Boolean;
  LRoom: Integer;
begin
  Result := False;
  ARoom := -1;
  ABuying := ASelling;
  LIsLinked := False;
  LIsOwn := (ASelling.Contract.UsageID = C_UsageBuying) or (ASelling.Contract.BuyingContractID = 0);
  // Adaylar ContractID sırasındadır: sonuncu en yenisidir.
  for LCandidate in ACandidates do
  begin
    case ASelling.Part of
      C_PartBegin:
        LIsCovering := (LCandidate.Part <> C_PartEnd) and (LCandidate.DateTo >= ASelling.DateTo);
      C_PartEnd:
        LIsCovering := (LCandidate.Part <> C_PartBegin) and (LCandidate.DateFrom <= ASelling.DateFrom);
    else
      LIsCovering := LCandidate.Part = C_PartWhole;
    end;
    if LIsCovering and not LIsLinked and ((LIsOwn and (LCandidate.Contract = ASelling.Contract))
      or (not LIsOwn and (LCandidate.Contract.UsageID = C_UsageBuying))) then
    begin
      LRoom := FindRoom(LCandidate.Rooms, ARoomID);
      if LRoom >= 0 then
      begin
        Result := True;
        ABuying := LCandidate;
        ARoom := LRoom;
        LIsLinked := LCandidate.Contract.ContractID = ASelling.Contract.BuyingContractID;
      end;
    end;
  end;
end;

/// Operatörün satabildiği kontratlar, ContractID sırasıyla. Bütün konaklamayı kapsayan kontratın parçası aranmaz.
class function TSaleEngine.FindCandidates(const AHotel: TSaleHotel; const AQuery: TSaleQuery): TArray<TCandidate>;
var
  LCandidate: TCandidate;
  LCount: Integer;
  LIndex: Integer;
  LLastNight: Integer;
  LPart: Integer;
begin
  LCount := 0;
  Result := nil;
  LLastNight := AQuery.ArrivalDay + AQuery.Nights - 1;
  for LIndex := 0 to High(AHotel.Contracts) do
  begin
    LCandidate.Contract := AHotel.Contracts[LIndex].Data;
    if LCandidate.Contract.IsSoldBy(AQuery.OperatorID)
      and ((AQuery.CountryID = 0) or ContainsInteger(LCandidate.Contract.Countries, AQuery.CountryID)) then
    begin
      LPart := C_PartWhole;
      while LPart <= C_PartEnd do
      begin
        LCandidate.Part := LPart;
        LCandidate.Revision := LCandidate.Contract.FindRevision(AQuery.SoldDay, AQuery.ArrivalDay, LLastNight, LPart);
        Inc(LPart);
        if LCandidate.Revision >= 0 then
        begin
          // Otellerin çoğunda uygun kontrat yoktur ya da birkaç tanedir.
          if LCount = Length(Result) then
            SetLength(Result, LCount + 4);
          Result[LCount] := LCandidate;
          Inc(LCount);
          if LCandidate.Part = C_PartWhole then
            LPart := C_PartEnd + 1;
        end;
      end;
    end;
  end;
  SetLength(Result, LCount);
end;

/// Kontrat, aynı parçayı (APart) ya da bütün konaklamayı kapsayan bir adayın alış kontratı mı?
class function TSaleEngine.IsLinked(const ACandidates: TArray<TCandidate>; AContractID,
  APart: Integer): Boolean;
var
  LIndex: Integer;
begin
  Result := False;
  for LIndex := 0 to High(ACandidates) do
    Result := Result or ((ACandidates[LIndex].Contract.BuyingContractID = AContractID)
      and ((ACandidates[LIndex].Part = APart) or (ACandidates[LIndex].Part = C_PartWhole)));
end;

/// Uç uca gelen iki kontrat birlikte satılabilir mi?
class function TSaleEngine.IsPair(const AQuery: TSaleQuery; const AFirst, ANext: TCandidate): Boolean;
begin
  Result := (AFirst.Part = C_PartBegin) and (ANext.Part = C_PartEnd) and (AFirst.Contract <> ANext.Contract)
    and (ANext.DateFrom = AFirst.DateTo + 1)
    and (ANext.Contract.CurrencyID = AFirst.Contract.CurrencyID)
    and ((AQuery.CountryID <> 0) or HasCommon(AFirst.Contract.Countries, ANext.Contract.Countries));
end;

/// ANext -1: konaklama tek kontrattadır. ARoom ilk kontratın odasıdır.
class procedure TSaleEngine.AddOffer(const AHotel: TSaleHotel; const AQuery: TSaleQuery;
  const ACandidates: TArray<TCandidate>; AFirst, ANext, ARoom: Integer; AOffers: TList<TSaleOffer>);
var
  LBuying: TStay;
  LBuyings: array [0 .. 1] of TCandidate;
  LCheck: TDayCheck;
  LContract: TSaleContract;
  LDayState: Integer;
  LHasBuying: Boolean;
  LHasPax: Boolean;
  LIndex: Integer;
  LItems: TArray<TItem>;
  LOffer: TSaleOffer;
  LOther: TArray<TItem>;
  LRoomID: Integer;
  LRooms: array [0 .. 1] of Integer;
  LSelling: TStay;
  LSellings: array [0 .. 1] of TCandidate;

  function PaxID(const ASide: TSide): Integer;
  begin
    Result := 0;
    if ASide.Pax >= 0 then
      Result := ASide.Contract.Revisions[ASide.Revision].Rooms[ASide.Room].Paxes[ASide.Pax].ContractPaxID;
  end;

begin
  LSellings[0] := ACandidates[AFirst];
  LRooms[0] := ARoom;
  LRoomID := LSellings[0].Rooms[ARoom].RoomID;
  LSelling.Count := 1;
  LSelling.Split := AQuery.Nights;
  LRooms[1] := 0;
  if ANext >= 0 then
  begin
    LSellings[1] := ACandidates[ANext];
    LRooms[1] := FindRoom(LSellings[1].Rooms, LRoomID);
    LSelling.Count := 2;
    LSelling.Split := LSellings[1].DateFrom - AQuery.ArrivalDay;
  end;

  if LRooms[1] >= 0 then
  begin
    // En ucuz denetim önce: satılamayacak odanın fiyatı hesaplanmaz.
    LCheck := Default(TDayCheck);
    LCheck.FreeRooms := MaxInt;
    ReadDays(AQuery, LSellings[0].Contract, LRoomID, 0, LSelling.Split - 1, LCheck);
    if LSelling.Count = 2 then
      ReadDays(AQuery, LSellings[1].Contract, LRoomID, LSelling.Split, AQuery.Nights - 1, LCheck);
    if LCheck.FreeRooms = MaxInt then
      LCheck.FreeRooms := 0;
    LDayState := DayState(AQuery, LCheck);
    for LIndex := 0 to LSelling.Count - 1 do
    begin
      LContract := LSellings[LIndex].Contract;
      if (LContract.OperatorID <> AQuery.OperatorID)
        and not ContainsKey(LContract.OpenRooms, PairKey(LRoomID, AQuery.OperatorID)) then
        LDayState := C_SaleRoomClosed;
    end;

    if AQuery.AllStates or (LDayState = C_SaleSellable) then
    begin
      LHasPax := True;
      for LIndex := 0 to LSelling.Count - 1 do
      begin
        LSelling.Sides[LIndex] := CountGuests(AQuery, LSellings[LIndex].Contract, LSellings[LIndex].Revision,
          LRooms[LIndex]);
        LHasPax := LHasPax and (LSelling.Sides[LIndex].Pax >= 0);
      end;
      LContract := LSellings[0].Contract;
      LOffer := Default(TSaleOffer);
      LOffer.HotelID := AHotel.HotelID;
      LOffer.ContractID := LContract.ContractID;
      LOffer.RevisionID := LContract.Revisions[LSellings[0].Revision].RevisionID;
      LOffer.RoomID := LRoomID;
      LOffer.BoardID := AQuery.BoardID;
      if LOffer.BoardID = 0 then
        LOffer.BoardID := LContract.BoardID;
      LOffer.CurrencyID := LContract.CurrencyID;
      LOffer.ContractPaxID := PaxID(LSelling.Sides[0]);
      LOffer.Adult := LSelling.Sides[0].Adult;
      LOffer.Child := LSelling.Sides[0].Child;
      LOffer.Infant := LSelling.Sides[0].Infant;
      LOffer.FreeRooms := LCheck.FreeRooms;
      if LSelling.Count = 2 then
      begin
        LOffer.NextContractID := LSellings[1].Contract.ContractID;
        LOffer.NextRevisionID := LSellings[1].Contract.Revisions[LSellings[1].Revision].RevisionID;
        LOffer.NextDay := LSellings[1].DateFrom;
        LOffer.NextBoardID := LSellings[1].Contract.BoardID;
        LOffer.NextPaxID := PaxID(LSelling.Sides[1]);
      end;
      LItems := nil;
      LOffer.HasSelling := Price(AQuery, LSelling, LOffer.BoardID, False, LOffer.SellingTotal, LItems);

      if AQuery.AllStates or LOffer.HasSelling then
      begin
        LBuying := LSelling;
        LHasBuying := True;
        for LIndex := 0 to LSelling.Count - 1 do
          if FindBuying(ACandidates, LSellings[LIndex], LRoomID, LBuyings[LIndex], LRooms[LIndex]) then
          begin
            if LBuyings[LIndex].Contract <> LSellings[LIndex].Contract then
              LBuying.Sides[LIndex] := CountGuests(AQuery, LBuyings[LIndex].Contract, LBuyings[LIndex].Revision,
                LRooms[LIndex]);
            if LIndex = 0 then
            begin
              LOffer.BuyingContractID := LBuyings[0].Contract.ContractID;
              LOffer.BuyingRevisionID := LBuyings[0].Contract.Revisions[LBuyings[0].Revision].RevisionID;
              LOffer.BuyingPaxID := PaxID(LBuying.Sides[0]);
            end
            else
            begin
              LOffer.NextBuyingContractID := LBuyings[1].Contract.ContractID;
              LOffer.NextBuyingRevisionID := LBuyings[1].Contract.Revisions[LBuyings[1].Revision].RevisionID;
              LOffer.NextBuyingPaxID := PaxID(LBuying.Sides[1]);
            end;
          end
          else
            LHasBuying := False;
        if LHasBuying then
          LOffer.HasBuying := Price(AQuery, LBuying, LOffer.BoardID, True, LOffer.BuyingTotal, LOther);
      end;

      if not LHasPax then
        LOffer.State := C_SaleNoCombination
      else if not (LOffer.HasSelling and LOffer.HasBuying) then
        LOffer.State := C_SaleNoPrice
      else if not HasBoard(LSelling, AQuery, LItems, LOffer.BoardID) then
        LOffer.State := C_SaleNoBoard
      else
        LOffer.State := LDayState;
      if AQuery.AllStates or (LOffer.State = C_SaleSellable) then
        AOffers.Add(LOffer);
    end;
  end;
end;

class procedure TSaleEngine.SearchHotel(const AHotel: TSaleHotel; const AQuery: TSaleQuery;
  AOffers: TList<TSaleOffer>);
var
  LCandidates: TArray<TCandidate>;
  LFirst: Integer;
  LNext: Integer;

  procedure AddRooms(ANext: Integer);
  var
    LRoom: Integer;
    LRooms: TArray<TSaleRoom>;
  begin
    LRooms := LCandidates[LFirst].Rooms;
    for LRoom := 0 to High(LRooms) do
      if (AQuery.RoomID = 0) or (LRooms[LRoom].RoomID = AQuery.RoomID) then
        AddOffer(AHotel, AQuery, LCandidates, LFirst, ANext, LRoom, AOffers);
  end;

  /// Satış kontratı bağlanmış alış kontratı ayrıca satılmaz.
  function IsSold(ACandidate: Integer): Boolean;
  begin
    Result := (LCandidates[ACandidate].Contract.UsageID = C_UsageSelling)
      or not IsLinked(LCandidates, LCandidates[ACandidate].Contract.ContractID,
      LCandidates[ACandidate].Part);
  end;

begin
  LCandidates := FindCandidates(AHotel, AQuery);
  for LFirst := 0 to High(LCandidates) do
    if (LCandidates[LFirst].Part = C_PartWhole) and IsSold(LFirst) then
      AddRooms(-1);
  for LFirst := 0 to High(LCandidates) do
    for LNext := 0 to High(LCandidates) do
      if IsPair(AQuery, LCandidates[LFirst], LCandidates[LNext]) and IsSold(LFirst)
        and IsSold(LNext) then
        AddRooms(LNext);
end;

end.
