unit fContractRoom;

interface

uses
  System.JSON,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uFieldPanel;

type
  /// Kontrat odasının kayıt penceresi (form 10241; Sql\096 CrudContractRooms): kapasite, baz oda ve formül, yetişkin
  /// çarpanları ve çocuk yaş bantları. Kayıt yalnızca açık olan revizyonun odasını değiştirir. Çarpanlar ve bantlar
  /// odanın Details alanındadır; elle değişmediyse gönderilmez. Kişi kombinasyonlarını sunucu yeniden kurar.
  TfrmContractRoom = class(TForm)
    lblAdults: TLabel;
    grdAdults: TStringGrid;
    lblChildren: TLabel;
    grdChildren: TStringGrid;
    lblHint: TLabel;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure grdChildrenSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
  strict private
    FBusy: Boolean;
    /// Odanın Details alanı: pencerede olmayan anahtarları kayıtta korunur.
    FDetails: string;
    FDetailsDirty: Boolean;
    FEntryOpen: Boolean;
    FFields: TFieldPanel;
    FRoomID: Integer;
    FRowVersion: string;
    procedure AddFields(const ARooms: TArray<TFieldChoice>);
    procedure CapacityChanged(Sender: TObject);
    function CellError(AGrid: TStringGrid; ACol: Integer; ARow: Integer; const AText: string): string;
    function CheckCapacity: string;
    procedure FillGrids;
    function NumberOf(const AName: string): Integer;
    function ReadAdults(AAdults: TJSONArray): string;
    function ReadChild(AChild: Integer; AAges: TJSONArray): string;
    procedure SaveFinished(const AError: string);
    procedure Setup(ARoom: TJSONObject; const ARooms: TArray<TFieldChoice>; AEntryOpen: Boolean);
    procedure SizeForm;
    procedure SizeGridRows;
    procedure StartSave(const ADataJson: string);
    function TryBuildData(out ADataJson: string; out AMessage: string): Boolean;
    function TryBuildDetails(out ADetails: string; out AMessage: string): Boolean;
    procedure UpdateState;
    class function NumberText(const AValue: string): string; static;
    class function TryNumber(const AText: string; out AValue: Double): Boolean; static;
  public
    /// ARoom: oda listesinin satırı; ARooms: baz ve satış odası olabilecek odalar (aynı revizyonun diğer odaları,
    /// numaraları RoomID). Kaydedildiyse True döner.
    class function Execute(ARoom: TJSONObject; const ARooms: TArray<TFieldChoice>; AEntryOpen: Boolean): Boolean;
      static;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.Generics.Collections,
  System.Math,
  System.SysUtils,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNumberText,
  uNavPane;

const
  C_CAP_YES           = 10002;   // Yes (Evet)
  C_CAP_NO            = 10003;   // No (Hayır)
  C_CAP_NONE          = 15158;   // None (Yok)
  C_CAP_LOADING       = 23713;   // Loading...
  C_CAP_ORDER         = 11869;   // Order No (Sıra No)
  C_CAP_ROOM_CODE     = 12085;   // Room Code (Oda Kodu)
  C_CAP_BASE_ROOM     = 10607;   // Base Room (Baz Oda)
  C_CAP_FORMULA       = 22235;   // Formula (Formül)
  C_CAP_ALLOTMENT     = 13934;   // Allotment (Kontenjan)
  C_CAP_SINGLE_USE    = 12086;   // Single Use (Single Kullanım)
  C_CAP_STANDARD_BED  = 12140;   // Standard Bed (Standart Yatak)
  C_CAP_MIN_ADULT     = 11129;   // Min Adult (Min Yetişkin)
  C_CAP_MAX_ADULT     = 11130;   // Max Adult (Max Yetişkin)
  C_CAP_MIN_CHILD     = 11132;   // Min Child (Min Çocuk)
  C_CAP_MAX_CHILD     = 11133;   // Max Child (Max Çocuk)
  C_CAP_MIN_INFANT    = 11192;   // Min Infant (Min Bebek)
  C_CAP_MAX_INFANT    = 11193;   // Max Infant (Max Bebek)
  C_CAP_BEDROOMS      = 11135;   // Bedroom(s) (Yatak Odası)
  C_CAP_EXTRA_INFANT  = 22420;   // Extra Infant (İlave Bebek)
  C_CAP_INFANT_AGE    = 10679;   // Age of Infant (Bebek Yaşı)
  C_CAP_ADULT         = 12275;   // Adult (Yetişkin)
  C_CAP_ADULT_MULTI   = 22334;   // Adult Multiply (Yetişkin Çarpan)
  C_CAP_CHILD         = 10675;   // Child (Çocuk)
  C_CAP_AGE_FROM      = 23139;   // Age From (Yaşından)
  C_CAP_AGE           = 13314;   // Age (Yaş)
  C_CAP_DISCOUNT      = 15980;   // Discount % (İndirim %)
  // Eski oda ekranının iletileri
  C_MSG_AGE_ORDER     = 22463;
  C_MSG_AGE_MISSING   = 22464;
  C_MSG_MIN_MAX       = 22470;
  C_MSG_STANDARD_BED  = 22477;
  C_MSG_MAX_PAX       = 22483;
  C_MSG_DISCOUNT      = 22517;
  C_MSG_AGE_LIMIT     = 22574;
  C_FIELD_ROW_VERSION = 'RowVersion';
  C_FIELD_DETAILS     = 'Details';
  C_FIELD_AGES        = 'childAges';
  C_FIELD_ADULTS      = 'Adults';
  C_FIELD_ADULT       = 'Adult';
  C_FIELD_MULTI       = 'Multi';
  C_FIELD_ORD         = 'Ord';
  C_FIELD_AGE         = 'Age';
  C_FIELD_DISC        = 'Disc';
  C_FIELD_ADULT_MAX   = 'AdultMax';
  C_FIELD_CHILD_MAX   = 'ChildMax';
  C_NO_ID             = 0;
  C_BASE_PPI          = 96;
  C_MARGIN            = 12;
  C_GAP               = 8;
  C_TITLE_HEIGHT      = 22;
  C_HINT_HEIGHT       = 56;
  C_SCROLL_HEIGHT     = 20;
  C_ROW_HEIGHT        = 26;
  C_WIDTH_ROW_TITLE   = 120;
  C_WIDTH_CELL        = 66;
  C_WIDTH_NUMBER      = 100;
  C_WIDTH_ROOM        = 222;
  C_MAX_CODE          = 20;
  // Çocuk tablosu: Age From, sonra beş kez yaş ve indirim
  C_COL_FROM          = 1;
  C_COL_FIRST_AGE     = 2;
  C_BAND_COUNT        = 5;
  C_COLS_PER_BAND     = 2;
  C_MAX_CHILDREN      = 5;
  C_MAX_ADULTS        = 50;
  C_ORD_CHILD         = 10;       // Ord = çocuk * 10 + bant; bant 0 başlangıç yaşı
  C_MAX_AGE           = 18;
  C_FULL_YEAR         = 0.99;     // 11 yazılan bant 11.99 yaşında biter
  C_MAX_DISCOUNT      = 100;
  C_NUMBER_FORMAT     = '0.###';

class function TfrmContractRoom.Execute(ARoom: TJSONObject; const ARooms: TArray<TFieldChoice>;
  AEntryOpen: Boolean): Boolean;
var
  LForm: TfrmContractRoom;
begin
  LForm := TfrmContractRoom.Create(Application);
  try
    LForm.Setup(ARoom, ARooms, AEntryOpen);
    Result := LForm.ShowModal = mrOk;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractRoom.Setup(ARoom: TJSONObject; const ARooms: TArray<TFieldChoice>; AEntryOpen: Boolean);
begin
  FEntryOpen  := AEntryOpen;
  FRoomID     := TJsonHelper.Int(ARoom, 'ContractRoomID');
  FRowVersion := TJsonHelper.Str(ARoom, C_FIELD_ROW_VERSION);
  FDetails    := TJsonHelper.Str(ARoom, C_FIELD_DETAILS);
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  Color   := C_NAV_COLOR_CONTENT;
  Caption := TJsonHelper.Str(ARoom, 'ContractCode') + ' | ' + TJsonHelper.Str(ARoom, 'RoomName');
  lblAdults.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblChildren.Font.Color := C_NAV_COLOR_SUBTLE;
  lblHint.Font.Color     := C_NAV_COLOR_SUBTLE;
  lblInfo.Font.Color     := C_NAV_COLOR_SUBTLE;
  lblHint.Caption := TLocalizer.Text('Contracts.RoomAgesHint', 'An age is the last age of its band: 11 means 11.99. ' +
    'The discount is taken from the price of one adult. A child without ages uses the ages of the previous child; ' +
    'an adult without a multiplier gets the standard one.');
  // Alanların dizilişi pencerenin genişliğine bağlıdır.
  HandleNeeded;
  FFields          := TFieldPanel.CreateIn(Self, Self, alTop, CapacityChanged);
  FFields.TabOrder := 0;
  AddFields(ARooms);
  FFields.Arrange;
  FFields.LoadRow(ARoom);
  FillGrids;
  SizeGridRows;
  SizeForm;
  if not FEntryOpen then
    lblInfo.Caption := TLocalizer.Text('Contracts.EntryClosed',
      'Contracts are still entered in the old system. The record cannot be saved yet.');
  UpdateState;
end;

procedure TfrmContractRoom.AddFields(const ARooms: TArray<TFieldChoice>);
var
  LRooms: TArray<TFieldChoice>;
begin
  LRooms := [TFieldChoice.Create(C_NO_ID, TLocalizer.Caption(C_CAP_NONE, 'None'))];
  LRooms := LRooms + ARooms;
  FFields.Add('Order', TLocalizer.Caption(C_CAP_ORDER, 'Order No'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('ContractCode', TLocalizer.Caption(C_CAP_ROOM_CODE, 'Room Code'), fkText, 120, C_MAX_CODE);
  FFields.Add('BaseRoomID', TLocalizer.Caption(C_CAP_BASE_ROOM, 'Base Room'), fkChoice, C_WIDTH_ROOM);
  FFields.Add('BaseFormula', TLocalizer.Caption(C_CAP_FORMULA, 'Formula'), fkText, 120, C_MAX_CODE);
  FFields.Add('SellingRoomID', TLocalizer.Text('Contracts.SellingRoom', 'Selling Room'), fkChoice, C_WIDTH_ROOM);
  FFields.Add('Allotment', TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('Guaranteed', TLocalizer.Text('Contracts.Guaranteed', 'Guaranteed'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('SingleUse', TLocalizer.Caption(C_CAP_SINGLE_USE, 'Single Use'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('StandardBeds', TLocalizer.Caption(C_CAP_STANDARD_BED, 'Standard Bed'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('BedRooms', TLocalizer.Caption(C_CAP_BEDROOMS, 'Bedroom(s)'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('InfantAge', TLocalizer.Caption(C_CAP_INFANT_AGE, 'Age of Infant'), fkDecimal, C_WIDTH_NUMBER);
  FFields.Add('ExtraInfant', TLocalizer.Caption(C_CAP_EXTRA_INFANT, 'Extra Infant'), fkChoice, C_WIDTH_NUMBER);
  FFields.Add('AdultMin', TLocalizer.Caption(C_CAP_MIN_ADULT, 'Min Adult'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add(C_FIELD_ADULT_MAX, TLocalizer.Caption(C_CAP_MAX_ADULT, 'Max Adult'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('ChildMin', TLocalizer.Caption(C_CAP_MIN_CHILD, 'Min Child'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add(C_FIELD_CHILD_MAX, TLocalizer.Caption(C_CAP_MAX_CHILD, 'Max Child'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('InfantMin', TLocalizer.Caption(C_CAP_MIN_INFANT, 'Min Infant'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('InfantMax', TLocalizer.Caption(C_CAP_MAX_INFANT, 'Max Infant'), fkInteger, C_WIDTH_NUMBER);
  FFields.Add('MaxPax', TLocalizer.Text('Contracts.MaxPax', 'Max Pax'), fkInteger, C_WIDTH_NUMBER);
  FFields.SetChoices('BaseRoomID', LRooms);
  FFields.SetChoices('SellingRoomID', LRooms);
  FFields.SetChoices('ExtraInfant', [TFieldChoice.Create(1, TLocalizer.Caption(C_CAP_YES, 'Yes')),
    TFieldChoice.Create(0, TLocalizer.Caption(C_CAP_NO, 'No'))]);
end;

// Sunucunun 2.600 ya da 100.0 yazdığı sayı 2.6 ve 100 görünür.
class function TfrmContractRoom.NumberText(const AValue: string): string;
var
  LValue: Double;
begin
  Result := '';
  if TryStrToFloat(AValue, LValue, TFormatSettings.Invariant) then
    Result := TNumberText.EntryText(FormatFloat(C_NUMBER_FORMAT, LValue, TFormatSettings.Invariant));
end;

class function TfrmContractRoom.TryNumber(const AText: string; out AValue: Double): Boolean;
begin
  Result := TNumberText.TryParse(AText, AValue) and (AValue >= 0);
end;

// Kutudaki sayı; boş ya da hatalıysa -1.
function TfrmContractRoom.NumberOf(const AName: string): Integer;
begin
  Result := StrToIntDef(FFields.Value(AName), -1);
end;

// Başlıklar ve odanın kayıtlı değerleri; görünen satır ve kolonları SizeGridRows ayarlar.
procedure TfrmContractRoom.FillGrids;
var
  LBand: Integer;
  LCol: Integer;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LOrd: Integer;
  LRoot: TJSONValue;
  LRow: Integer;
begin
  lblAdults.Caption           := TLocalizer.Caption(C_CAP_ADULT_MULTI, 'Adult Multiply');
  lblChildren.Caption         := TLocalizer.Text('Contracts.ChildAges', 'Child Ages');
  grdAdults.ColCount          := C_MAX_ADULTS + 1;
  grdAdults.Cells[0, 0]       := TLocalizer.Caption(C_CAP_ADULT, 'Adult');
  grdAdults.Cells[0, 1]       := lblAdults.Caption;
  for LCol := 1 to C_MAX_ADULTS do
    grdAdults.Cells[LCol, 0] := IntToStr(LCol);
  grdChildren.ColCount             := C_COL_FIRST_AGE + C_BAND_COUNT * C_COLS_PER_BAND;
  grdChildren.RowCount             := C_MAX_CHILDREN + 1;
  grdChildren.Cells[C_COL_FROM, 0] := TLocalizer.Caption(C_CAP_AGE_FROM, 'Age From');
  for LBand := 1 to C_BAND_COUNT do
  begin
    LCol := C_COL_FIRST_AGE + (LBand - 1) * C_COLS_PER_BAND;
    grdChildren.Cells[LCol, 0]     := Format('%s %d', [TLocalizer.Caption(C_CAP_AGE, 'Age'), LBand]);
    grdChildren.Cells[LCol + 1, 0] := TLocalizer.Caption(C_CAP_DISCOUNT, 'Discount %');
  end;
  for LRow := 1 to C_MAX_CHILDREN do
    grdChildren.Cells[0, LRow] := Format('%s %d', [TLocalizer.Caption(C_CAP_CHILD, 'Child'), LRow]);

  LRoot := TJSONObject.ParseJSONValue(FDetails);
  try
    if LRoot is TJSONObject then
    begin
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ADULTS);
      if LItems is TJSONArray then
      begin
        for LItem in TJSONArray(LItems) do
        begin
          LCol := C_NO_ID;
          if LItem is TJSONObject then
            LCol := TJsonHelper.Int(TJSONObject(LItem), C_FIELD_ADULT);
          if InRange(LCol, 1, C_MAX_ADULTS) then
            grdAdults.Cells[LCol, 1] := NumberText(TJsonHelper.Str(TJSONObject(LItem), C_FIELD_MULTI));
        end;
      end;
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_AGES);
      if LItems is TJSONArray then
      begin
        for LItem in TJSONArray(LItems) do
        begin
          LOrd := C_NO_ID;
          if LItem is TJSONObject then
            LOrd := TJsonHelper.Int(TJSONObject(LItem), C_FIELD_ORD);
          LRow  := LOrd div C_ORD_CHILD;
          LBand := LOrd mod C_ORD_CHILD;
          if InRange(LRow, 1, C_MAX_CHILDREN) and (LBand = 0) then
            grdChildren.Cells[C_COL_FROM, LRow] := NumberText(TJsonHelper.Str(TJSONObject(LItem), C_FIELD_AGE))
          else if InRange(LRow, 1, C_MAX_CHILDREN) and (LBand <= C_BAND_COUNT) then
          begin
            LCol := C_COL_FIRST_AGE + (LBand - 1) * C_COLS_PER_BAND;
            grdChildren.Cells[LCol, LRow]     := NumberText(TJsonHelper.Str(TJSONObject(LItem), C_FIELD_AGE));
            grdChildren.Cells[LCol + 1, LRow] := NumberText(TJsonHelper.Str(TJSONObject(LItem), C_FIELD_DISC));
          end;
        end;
      end;
    end;
  finally
    LRoot.Free;
  end;
  // İlk çocuğun başlangıcı seçilemez: odak ilk yaşındadır.
  grdChildren.Col := C_COL_FIRST_AGE;
  FDetailsDirty   := False;
end;

// Tablolar kapasite kadar açılır. Kutu boşken (yazarken) değişmez; kapanan satırın değerleri kayda yazılmaz.
procedure TfrmContractRoom.SizeGridRows;
var
  LAdults: Integer;
  LChildren: Integer;
  LCol: Integer;
begin
  LAdults   := NumberOf(C_FIELD_ADULT_MAX);
  LChildren := NumberOf(C_FIELD_CHILD_MAX);
  if LAdults >= 1 then
    grdAdults.ColCount := Min(LAdults, C_MAX_ADULTS) + 1;
  if LChildren >= 0 then
  begin
    grdChildren.RowCount := EnsureRange(LChildren, 1, C_MAX_CHILDREN) + 1;
    grdChildren.Visible  := LChildren > 0;
    lblChildren.Visible  := grdChildren.Visible;
  end;
  grdAdults.ColWidths[0]   := MulDiv(C_WIDTH_ROW_TITLE, CurrentPPI, C_BASE_PPI);
  grdChildren.ColWidths[0] := MulDiv(C_WIDTH_ROW_TITLE, CurrentPPI, C_BASE_PPI);
  for LCol := 1 to grdAdults.ColCount - 1 do
    grdAdults.ColWidths[LCol] := MulDiv(C_WIDTH_CELL, CurrentPPI, C_BASE_PPI);
  for LCol := 1 to grdChildren.ColCount - 1 do
    grdChildren.ColWidths[LCol] := MulDiv(C_WIDTH_CELL, CurrentPPI, C_BASE_PPI);
end;

procedure TfrmContractRoom.CapacityChanged(Sender: TObject);
begin
  if SameText(FFields.LastField, C_FIELD_ADULT_MAX) or SameText(FFields.LastField, C_FIELD_CHILD_MAX) then
  begin
    FDetailsDirty := True;
    SizeGridRows;
  end;
end;

// Alanlar üstte, tablolar altında; pencere yüksekliği alanların yüksekliğine göredir.
procedure TfrmContractRoom.SizeForm;
var
  LLeft: Integer;
  LTop: Integer;
  LWidth: Integer;

  function Px(AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
  end;

begin
  LLeft  := Px(C_MARGIN);
  LTop   := FFields.Height;
  LWidth := ClientWidth - 2 * LLeft;
  grdAdults.DefaultRowHeight   := Px(C_ROW_HEIGHT);
  grdChildren.DefaultRowHeight := Px(C_ROW_HEIGHT);
  lblAdults.SetBounds(LLeft, LTop, LWidth, lblAdults.Height);
  Inc(LTop, Px(C_TITLE_HEIGHT));
  grdAdults.SetBounds(LLeft, LTop, LWidth, Px(2 * (C_ROW_HEIGHT + 1) + C_SCROLL_HEIGHT));
  Inc(LTop, grdAdults.Height + Px(C_GAP));
  lblChildren.SetBounds(LLeft, LTop, LWidth, lblChildren.Height);
  Inc(LTop, Px(C_TITLE_HEIGHT));
  grdChildren.SetBounds(LLeft, LTop, LWidth, Px((C_MAX_CHILDREN + 1) * (C_ROW_HEIGHT + 1) + C_GAP));
  Inc(LTop, grdChildren.Height + Px(C_GAP));
  lblHint.SetBounds(LLeft, LTop, LWidth, Px(C_HINT_HEIGHT));
  ClientHeight := LTop + lblHint.Height + pnlFooter.Height;
end;

procedure TfrmContractRoom.UpdateState;
begin
  btnSave.Enabled   := FEntryOpen and not FBusy;
  btnCancel.Enabled := not FBusy;
end;

procedure TfrmContractRoom.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

// İlk çocuğun bantları her zaman 0 yaşından başlar.
procedure TfrmContractRoom.grdChildrenSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  CanSelect := (ACol <> C_COL_FROM) or (ARow > 1);
end;

procedure TfrmContractRoom.grdSetEditText(Sender: TObject; ACol, ARow: LongInt; const Value: string);
begin
  FDetailsDirty := True;
end;

// Hatalı hücreye gider ve iletiyi geri verir.
function TfrmContractRoom.CellError(AGrid: TStringGrid; ACol: Integer; ARow: Integer; const AText: string): string;
begin
  Result := AText;
  if AGrid.CanFocus then
    AGrid.SetFocus;
  AGrid.Row := ARow;
  AGrid.Col := ACol;
end;

function TfrmContractRoom.CheckCapacity: string;

  // Boş bırakılan kutu kayıtlı değeri değiştirmez, burada da karşılaştırılmaz.
  function IsOver(const ALow: string; const AHigh: string): Boolean;
  begin
    Result := (FFields.Value(ALow) <> '') and (FFields.Value(AHigh) <> '') and (NumberOf(ALow) > NumberOf(AHigh));
  end;

begin
  Result := '';
  if IsOver('AdultMin', C_FIELD_ADULT_MAX) or IsOver('ChildMin', C_FIELD_CHILD_MAX) or
    IsOver('InfantMin', 'InfantMax') then
    Result := TLocalizer.Message(C_MSG_MIN_MAX, 'The value entered must be greater than the minimum value...')
  else if IsOver('StandardBeds', C_FIELD_ADULT_MAX) then
    Result := TLocalizer.Message(C_MSG_STANDARD_BED, 'Std value cannot be greater than the max adult quantity!')
  else if IsOver(C_FIELD_ADULT_MAX, 'MaxPax') then
    Result := TLocalizer.Message(C_MSG_MAX_PAX, 'Max adult value cannot be greater than the max bed quantity!')
  else if NumberOf(C_FIELD_CHILD_MAX) > C_MAX_CHILDREN then
    Result := Format(TLocalizer.Text('Contracts.MaxChildren', 'A room can have at most %d children.'),
      [C_MAX_CHILDREN]);
end;

// Yetişkin çarpanları; boş hücre yazılmaz, sunucu standart çarpanı koyar. Dönen metin hatadır.
function TfrmContractRoom.ReadAdults(AAdults: TJSONArray): string;
var
  LCol: Integer;
  LItem: TJSONObject;
  LMulti: Double;
begin
  Result := '';
  for LCol := 1 to grdAdults.ColCount - 1 do
  begin
    if (Result = '') and (Trim(grdAdults.Cells[LCol, 1]) <> '') then
    begin
      if not TryNumber(grdAdults.Cells[LCol, 1], LMulti) or IsZero(LMulti) then
        Result := CellError(grdAdults, LCol, 1, TNumberText.ErrorText(grdAdults.Cells[LCol, 1],
          Format(TLocalizer.Text('Fields.Invalid', 'Check the value of "%s".'), [lblAdults.Caption])))
      else
      begin
        LItem := TJSONObject.Create;
        AAdults.AddElement(LItem);
        LItem.AddPair(C_FIELD_ADULT, TJSONNumber.Create(LCol));
        LItem.AddPair(C_FIELD_MULTI, TJSONNumber.Create(LMulti));
      end;
    end;
  end;
end;

// Bir çocuğun başlangıç yaşı ve bantları. Dönen metin hatadır.
function TfrmContractRoom.ReadChild(AChild: Integer; AAges: TJSONArray): string;
var
  LAge: Double;
  LAgeText: string;
  LBand: Integer;
  LCol: Integer;
  LDiscount: Double;
  LDiscountText: string;
  LEmpty: Boolean;
  LPrevious: Double;

  procedure AddBand(ABand: Integer; AAge: Double; ADiscount: Double);
  var
    LItem: TJSONObject;
  begin
    LItem := TJSONObject.Create;
    AAges.AddElement(LItem);
    LItem.AddPair(C_FIELD_ORD, TJSONNumber.Create(AChild * C_ORD_CHILD + ABand));
    LItem.AddPair(C_FIELD_AGE, TJSONNumber.Create(AAge));
    LItem.AddPair(C_FIELD_DISC, TJSONNumber.Create(ADiscount));
  end;

begin
  Result    := '';
  LEmpty    := False;
  LPrevious := 0;
  LAgeText  := Trim(grdChildren.Cells[C_COL_FROM, AChild]);
  if (LAgeText <> '') and (not TryNumber(LAgeText, LPrevious) or (LPrevious >= C_MAX_AGE)) then
    Result := CellError(grdChildren, C_COL_FROM, AChild, TLocalizer.Message(C_MSG_AGE_LIMIT,
      'The entered age must be less than 18 years old, it cannot be continued!'))
  else
    AddBand(0, LPrevious, 0);
  for LBand := 1 to C_BAND_COUNT do
  begin
    LCol          := C_COL_FIRST_AGE + (LBand - 1) * C_COLS_PER_BAND;
    LAgeText      := Trim(grdChildren.Cells[LCol, AChild]);
    LDiscountText := Trim(grdChildren.Cells[LCol + 1, AChild]);
    if Result = '' then
    begin
      if (LAgeText = '') and (LDiscountText = '') then
        LEmpty := True
      else if LEmpty then
        Result := CellError(grdChildren, LCol, AChild, TLocalizer.Message(C_MSG_AGE_MISSING,
          'Previous child age not entered, cannot be continued...'))
      else if not TryNumber(LAgeText, LAge) or (LAge >= C_MAX_AGE) then
        Result := CellError(grdChildren, LCol, AChild, TLocalizer.Message(C_MSG_AGE_LIMIT,
          'The entered age must be less than 18 years old, it cannot be continued!'))
      else
      begin
        if IsZero(Frac(LAge)) then
          LAge := LAge + C_FULL_YEAR;
        if LAge <= LPrevious then
          Result := CellError(grdChildren, LCol, AChild, TLocalizer.Message(C_MSG_AGE_ORDER,
            'The age of the child you are entering must be older than the previous age..'))
        else if not TryNumber(LDiscountText, LDiscount) or IsZero(LDiscount) or (LDiscount > C_MAX_DISCOUNT) then
          Result := CellError(grdChildren, LCol + 1, AChild, TLocalizer.Message(C_MSG_DISCOUNT,
            'Discount rate must be greater than zero.'))
        else
          AddBand(LBand, LAge, LDiscount);
        LPrevious := LAge;
      end;
    end;
  end;
end;

// Pencerede olmayan anahtarlar (ör. Options) olduğu gibi kalır.
function TfrmContractRoom.TryBuildDetails(out ADetails: string; out AMessage: string): Boolean;
var
  LAdults: TJSONArray;
  LAges: TJSONArray;
  LChild: Integer;
  LRoot: TJSONObject;
  LValue: TJSONValue;
begin
  ADetails := '';
  LValue   := TJSONObject.ParseJSONValue(FDetails);
  if LValue is TJSONObject then
    LRoot := TJSONObject(LValue)
  else
  begin
    LValue.Free;
    LRoot := TJSONObject.Create;
  end;
  try
    LRoot.RemovePair(C_FIELD_AGES).Free;
    LRoot.RemovePair(C_FIELD_ADULTS).Free;
    LAges := TJSONArray.Create;
    LRoot.AddPair(C_FIELD_AGES, LAges);
    LAdults := TJSONArray.Create;
    LRoot.AddPair(C_FIELD_ADULTS, LAdults);
    AMessage := ReadAdults(LAdults);
    if grdChildren.Visible then
    begin
      for LChild := 1 to grdChildren.RowCount - 1 do
      begin
        if AMessage = '' then
          AMessage := ReadChild(LChild, LAges);
      end;
    end;
    Result := AMessage = '';
    if Result then
      ADetails := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
end;

function TfrmContractRoom.TryBuildData(out ADataJson: string; out AMessage: string): Boolean;
var
  LDetails: string;
  LJson: TJSONObject;
  LVersion: Int64;
begin
  ADataJson := '';
  LDetails  := '';
  if FFields.TryValidate(AMessage) then
    AMessage := CheckCapacity;
  if (AMessage = '') and FDetailsDirty then
    TryBuildDetails(LDetails, AMessage);
  Result := AMessage = '';
  if not Result then
    Exit;
  LJson := TJSONObject.Create;
  try
    FFields.WriteTo(LJson);
    if LDetails <> '' then
      LJson.AddPair(C_FIELD_DETAILS, LDetails);
    if TryStrToInt64(FRowVersion, LVersion) then
      LJson.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(LVersion));
    ADataJson := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TfrmContractRoom.btnSaveClick(Sender: TObject);
var
  LDataJson: string;
  LMessage: string;
begin
  if FBusy or not FEntryOpen then
    Exit;
  if TryBuildData(LDataJson, LMessage) then
    StartSave(LDataJson)
  else
    lblInfo.Caption := LMessage;
end;

procedure TfrmContractRoom.StartSave(const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LRoomID: Integer;
  LSelf: TfrmContractRoom;
begin
  LClient   := TAppContext.Client;
  LDataJson := ADataJson;
  LRoomID   := FRoomID;
  LSelf     := Self;
  FBusy     := True;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        LClient.EntitySave('contractrooms', LRoomID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.SaveFinished(LError);
        end);
    end);
end;

procedure TfrmContractRoom.SaveFinished(const AError: string);
begin
  FBusy           := False;
  lblInfo.Caption := AError;
  lblInfo.Hint    := AError;
  UpdateState;
  if AError = '' then
    ModalResult := mrOk;
end;

end.
