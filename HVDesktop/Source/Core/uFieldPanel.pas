unit uFieldPanel;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls;

const
  C_MSG_REALIGN = WM_APP + 1;   // TFieldPanel'in kendine gönderdiği ileti

type
  TFieldKind = (fkText, fkInteger, fkDecimal, fkTime, fkDate, fkChoice);

  /// Seçim listesinin öğesi: kaydın numarası ve görünen adı.
  TFieldChoice = record
    ID: Integer;
    Name: string;
    constructor Create(AID: Integer; const AName: string);
  end;

  TPanelField = class
  public
    Caption: string;
    Control: TWinControl;
    IDs: TArray<Integer>;
    Kind: TFieldKind;
    /// Ondalıklı alana sunucudan yüklenen metin.
    Loaded: string;
    Name: string;
    Title: TLabel;
    Width: Integer;
  end;

  /// Tanımdan kurulan kayıt alanları: her alan başlığı ve altındaki kutuyla yan yana dizilir, panel daralınca alt
  /// satıra geçer ve yüksekliğini kendisi ayarlar. Boş bırakılabilen sayı, saat ve tarih alanları içindir: boş kutu
  /// sunucuya null gider. Ondalıklı sayı uNumberText'teki gibi okunur; saat SS:DD, tarih bilgisayarın kısa biçimidir.
  /// Yüksekliği değişince yanındaki kontrolleri yeniden yerleştirtir.
  ///   FPanel := TFieldPanel.CreateIn(Self, tabItems, alBottom, ItemChanged);
  ///   FPanel.Add('Area', 'Area', fkDecimal, 80);  ...  FPanel.Arrange;
  ///   FPanel.LoadRow(LItem);  ...  if FPanel.TryValidate(LMessage) then FPanel.WriteTo(LBody);
  TFieldPanel = class(TPanel)
  strict private
    FArranging: Boolean;
    FDirty: Boolean;
    FFields: TObjectList<TPanelField>;
    FLastField: string;
    FLoading: Boolean;
    FOnFieldChange: TNotifyEvent;
    procedure ControlChange(Sender: TObject);
    procedure RealignParent(var AMessage: TMessage); message C_MSG_REALIGN;
    function FieldOf(const AName: string): TPanelField;
    procedure SelectID(AField: TPanelField; AID: Integer);
    procedure SetEditable(AValue: Boolean);
    function ScalePx(AValue: Integer): Integer;
    class function ParseDate(const AText: string; out AValue: string): Boolean; static;
    class function ParseDecimal(const AText: string; out AValue: Double): Boolean; static;
    class function ParseInteger(const AText: string; out AValue: Integer): Boolean; static;
    class function ParseTime(const AText: string; out AValue: string): Boolean; static;
    class function IsValid(AKind: TFieldKind; const AText: string): Boolean; static;
  protected
    procedure Resize; override;
  public
    /// Panelin sahibi AOwner'dır (form). AOnChange: kullanıcı bir alanı değiştirince (hangisi: LastField).
    constructor CreateIn(AOwner: TComponent; AParent: TWinControl; AAlign: TAlign; AOnChange: TNotifyEvent);
    destructor Destroy; override;
    /// AWidth 96 DPI genişliktir. ACaption kullanıcının dilindeki başlıktır.
    procedure Add(const AName: string; const ACaption: string; AKind: TFieldKind; AWidth: Integer;
      AMaxLength: Integer = 0);
    procedure Arrange;
    /// Kaydın alanlarını kutulara yazar; ARow nil ise bütün alanlar boşalır. Dirty False olur.
    procedure LoadRow(ARow: TJSONObject);
    procedure MarkDirty;
    /// Seçim listesini doldurur; seçili kayıt korunur.
    procedure SetChoices(const AName: string; const AChoices: TArray<TFieldChoice>);
    function ChoiceID(const AName: string): Integer;
    procedure SetChoiceID(const AName: string; AID: Integer);
    /// Kutudaki metin; tarih (yyyy-mm-dd) ve ondalıklı sayı (nokta) sunucu biçimindedir, çözülemezse yazıldığı gibi.
    /// Değiştirilmemiş ondalıklı sayı, yüklendiği metinle döner.
    function Value(const AName: string): string;
    /// Tarihi sunucu biçiminden (yyyy-mm-dd) yazar.
    procedure SetDate(const AName: string; const AIsoDate: string);
    /// Biçimi hatalı ilk alana gider ve hatayı söyler.
    function TryValidate(out AMessage: string): Boolean;
    /// Bütün alanları gövdeye yazar; boş sayı, saat ve tarih null, seçilmemiş liste 0 gider.
    procedure WriteTo(ABody: TJSONObject);
    property Dirty: Boolean read FDirty;
    property Editable: Boolean write SetEditable;
    property LastField: string read FLastField;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Math,
  uJsonHelper,
  uLocalizer,
  uNumberText,
  uNavPane;

const
  C_BASE_PPI       = 96;
  C_MARGIN         = 12;
  C_GAP            = 8;
  C_TITLE_HEIGHT   = 18;
  C_CONTROL_HEIGHT = 25;
  C_DROP_DOWN      = 24;
  C_NO_ID          = 0;
  C_NO_INDEX       = -1;
  C_ISO_DATE       = 'yyyy-mm-dd';
  C_TIME_SEPARATOR = ':';
  C_TIME_HINT      = 'HH:MM';
  C_MAX_HOUR       = 23;
  C_MAX_MINUTE     = 59;
  C_LAST_TOP       = 10000;   // alTop paneller Top sırasıyla dizilir: sonradan eklenen en alta gelir

constructor TFieldChoice.Create(AID: Integer; const AName: string);
begin
  ID   := AID;
  Name := AName;
end;

{ TFieldPanel }

constructor TFieldPanel.CreateIn(AOwner: TComponent; AParent: TWinControl; AAlign: TAlign; AOnChange: TNotifyEvent);
begin
  inherited Create(AOwner);
  FFields        := TObjectList<TPanelField>.Create(True);
  FOnFieldChange := AOnChange;
  BevelOuter     := bvNone;
  ShowCaption    := False;
  Parent         := AParent;
  if AAlign = alTop then
    Top := C_LAST_TOP
  else
    Top := 0;
  Align := AAlign;
  TNavPane.ColorPanel(Self, C_NAV_COLOR_CONTENT);
end;

destructor TFieldPanel.Destroy;
begin
  FOnFieldChange := nil;
  FreeAndNil(FFields);
  inherited;
end;

function TFieldPanel.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

procedure TFieldPanel.Add(const AName: string; const ACaption: string; AKind: TFieldKind; AWidth: Integer;
  AMaxLength: Integer);
var
  LCombo: TComboBox;
  LEdit: TEdit;
  LField: TPanelField;
begin
  LField := TPanelField.Create;
  FFields.Add(LField);
  LField.Name    := AName;
  LField.Caption := ACaption;
  LField.Kind    := AKind;
  LField.Width   := AWidth;
  LField.Title   := TLabel.Create(Self);
  LField.Title.Parent        := Self;
  LField.Title.AutoSize      := False;
  LField.Title.ShowAccelChar := False;
  LField.Title.Caption       := ACaption;
  LField.Title.Font.Color    := C_NAV_COLOR_SUBTLE;
  if AKind = fkChoice then
  begin
    LCombo := TComboBox.Create(Self);
    LCombo.Parent        := Self;
    LCombo.Style         := csDropDownList;
    LCombo.DropDownCount := C_DROP_DOWN;
    LCombo.OnChange      := ControlChange;
    LField.Control       := LCombo;
  end
  else
  begin
    LEdit := TEdit.Create(Self);
    LEdit.Parent      := Self;
    LEdit.MaxLength   := AMaxLength;
    LEdit.NumbersOnly := AKind = fkInteger;
    if AKind = fkTime then
      LEdit.TextHint := C_TIME_HINT
    else if AKind = fkDate then
      LEdit.TextHint := FormatSettings.ShortDateFormat;
    LEdit.OnChange := ControlChange;
    LField.Control := LEdit;
  end;
  LField.Title.FocusControl := LField.Control;
end;

procedure TFieldPanel.Resize;
begin
  inherited;
  Arrange;
end;

// Alanlar soldan sağa dizilir; sığmayan alan alt satıra geçer. Yükseklik değişince Resize yeniden çağrılır.
procedure TFieldPanel.Arrange;
var
  LField: TPanelField;
  LHeight: Integer;
  LLeft: Integer;
  LRight: Integer;
  LRowHeight: Integer;
  LTop: Integer;
  LWidth: Integer;
begin
  if FArranging or (FFields = nil) or (FFields.Count = 0) or (csDestroying in ComponentState) then
    Exit;
  FArranging := True;
  try
    LRight     := ClientWidth - ScalePx(C_MARGIN);
    LRowHeight := ScalePx(C_TITLE_HEIGHT + C_CONTROL_HEIGHT + C_GAP);
    LLeft      := ScalePx(C_MARGIN);
    LTop       := ScalePx(C_GAP);
    for LField in FFields do
    begin
      LWidth := ScalePx(LField.Width);
      if (LLeft + LWidth > LRight) and (LLeft > ScalePx(C_MARGIN)) then
      begin
        LLeft := ScalePx(C_MARGIN);
        Inc(LTop, LRowHeight);
      end;
      LField.Title.SetBounds(LLeft, LTop, LWidth, ScalePx(C_TITLE_HEIGHT));
      LField.Control.SetBounds(LLeft, LTop + ScalePx(C_TITLE_HEIGHT), LWidth, ScalePx(C_CONTROL_HEIGHT));
      Inc(LLeft, LWidth + ScalePx(C_GAP));
    end;
    LHeight := Height;
    Height  := LTop + LRowHeight;
    if (Height <> LHeight) and HandleAllocated then
      PostMessage(Handle, C_MSG_REALIGN, 0, 0);
  finally
    FArranging := False;
  end;
end;

// Panel çoğunlukla formun hizalaması sürerken boylanır. VCL o sırada yeni yüksekliği yanındaki kontrollere uygulamaz
// (hizalama kilitlidir ve bekleyen istek silinir): tablo eski yerinde, panelin altında kalır. Bu yüzden hizalama
// bitince bir kez daha istenir.
procedure TFieldPanel.RealignParent(var AMessage: TMessage);
begin
  if (Parent <> nil) and not (csDestroying in ComponentState) then
    Parent.Realign;
end;

procedure TFieldPanel.ControlChange(Sender: TObject);
var
  LField: TPanelField;
begin
  if FLoading or (FFields = nil) then
    Exit;
  FDirty     := True;
  FLastField := '';
  for LField in FFields do
  begin
    if LField.Control = Sender then
      FLastField := LField.Name;
  end;
  if Assigned(FOnFieldChange) then
    FOnFieldChange(Self);
end;

procedure TFieldPanel.MarkDirty;
begin
  FDirty := True;
end;

function TFieldPanel.FieldOf(const AName: string): TPanelField;
var
  LField: TPanelField;
begin
  Result := nil;
  for LField in FFields do
  begin
    if SameText(LField.Name, AName) then
      Result := LField;
  end;
  if Result = nil then
    raise EArgumentException.CreateFmt('Unknown field: %s', [AName]);
end;

procedure TFieldPanel.SetEditable(AValue: Boolean);
var
  LField: TPanelField;
begin
  for LField in FFields do
    LField.Control.Enabled := AValue;
end;

// Listede olmayan (ör. pasif) kayıt numarasıyla görünür, kaydedince kaybolmaz. Boş öğesi olmayan listede 0 seçimsizdir.
procedure TFieldPanel.SelectID(AField: TPanelField; AID: Integer);
var
  LCombo: TComboBox;
  LIndex: Integer;
  LItem: Integer;
begin
  LCombo := TComboBox(AField.Control);
  LIndex := C_NO_INDEX;
  for LItem := 0 to High(AField.IDs) do
  begin
    if AField.IDs[LItem] = AID then
      LIndex := LItem;
  end;
  if (LIndex = C_NO_INDEX) and (AID <> C_NO_ID) then
  begin
    AField.IDs := AField.IDs + [AID];
    LIndex     := LCombo.Items.Add(Format('#%d', [AID]));
  end;
  LCombo.ItemIndex := LIndex;
end;

procedure TFieldPanel.SetChoices(const AName: string; const AChoices: TArray<TFieldChoice>);
var
  LChoice: TFieldChoice;
  LCombo: TComboBox;
  LField: TPanelField;
  LSelected: Integer;
begin
  LField    := FieldOf(AName);
  LSelected := ChoiceID(AName);
  LCombo    := TComboBox(LField.Control);
  LCombo.Items.BeginUpdate;
  try
    LCombo.Items.Clear;
    LField.IDs := nil;
    for LChoice in AChoices do
    begin
      LField.IDs := LField.IDs + [LChoice.ID];
      LCombo.Items.Add(LChoice.Name);
    end;
    SelectID(LField, LSelected);
  finally
    LCombo.Items.EndUpdate;
  end;
end;

function TFieldPanel.ChoiceID(const AName: string): Integer;
var
  LField: TPanelField;
  LIndex: Integer;
begin
  Result := C_NO_ID;
  LField := FieldOf(AName);
  LIndex := TComboBox(LField.Control).ItemIndex;
  if (LIndex >= 0) and (LIndex <= High(LField.IDs)) then
    Result := LField.IDs[LIndex];
end;

procedure TFieldPanel.SetChoiceID(const AName: string; AID: Integer);
begin
  SelectID(FieldOf(AName), AID);
end;

procedure TFieldPanel.SetDate(const AName: string; const AIsoDate: string);
var
  LDate: TDateTime;
  LText: string;
begin
  LText := '';
  // yyyy-mm-dd
  if TryEncodeDate(StrToIntDef(Copy(AIsoDate, 1, 4), 0), StrToIntDef(Copy(AIsoDate, 6, 2), 0),
    StrToIntDef(Copy(AIsoDate, 9, 2), 0), LDate) then
    LText := FormatDateTime(FormatSettings.ShortDateFormat, LDate);
  FLoading := True;
  try
    TEdit(FieldOf(AName).Control).Text := LText;
  finally
    FLoading := False;
  end;
end;

procedure TFieldPanel.LoadRow(ARow: TJSONObject);
var
  LField: TPanelField;
  LText: string;
begin
  FLoading := True;
  try
    for LField in FFields do
    begin
      LText := '';
      if ARow <> nil then
        LText := TJsonHelper.Str(ARow, LField.Name);
      if LField.Kind = fkChoice then
        SelectID(LField, StrToIntDef(LText, C_NO_ID))
      else if LField.Kind = fkDecimal then
      begin
        LField.Loaded              := LText;
        TEdit(LField.Control).Text := TNumberText.EntryText(LText);
      end
      else if LField.Kind <> fkDate then
        TEdit(LField.Control).Text := LText;
    end;
  finally
    FLoading := False;
  end;
  for LField in FFields do
  begin
    if LField.Kind = fkDate then
    begin
      LText := '';
      if ARow <> nil then
        LText := TJsonHelper.Str(ARow, LField.Name);
      SetDate(LField.Name, LText);
    end;
  end;
  FDirty := False;
end;

class function TFieldPanel.ParseInteger(const AText: string; out AValue: Integer): Boolean;
begin
  Result := TryStrToInt(AText, AValue) and (AValue >= 0);
end;

class function TFieldPanel.ParseDecimal(const AText: string; out AValue: Double): Boolean;
begin
  Result := TNumberText.TryParse(AText, AValue) and (AValue >= 0);
end;

// 9:30 da kabul edilir; sunucuya 09:30 gider.
class function TFieldPanel.ParseTime(const AText: string; out AValue: string): Boolean;
var
  LHour: Integer;
  LMinute: Integer;
  LPos: Integer;
begin
  AValue := '';
  LPos   := Pos(C_TIME_SEPARATOR, AText);
  Result := (LPos > 1) and TryStrToInt(Copy(AText, 1, LPos - 1), LHour) and
    TryStrToInt(Copy(AText, LPos + 1, MaxInt), LMinute) and InRange(LHour, 0, C_MAX_HOUR) and
    InRange(LMinute, 0, C_MAX_MINUTE);
  if Result then
    AValue := Format('%.2d:%.2d', [LHour, LMinute]);
end;

class function TFieldPanel.ParseDate(const AText: string; out AValue: string): Boolean;
var
  LDate: TDateTime;
begin
  AValue := '';
  Result := TryStrToDate(AText, LDate);
  if Result then
    AValue := FormatDateTime(C_ISO_DATE, LDate);
end;

class function TFieldPanel.IsValid(AKind: TFieldKind; const AText: string): Boolean;
var
  LDecimal: Double;
  LInteger: Integer;
  LText: string;
begin
  case AKind of
    fkInteger: Result := ParseInteger(AText, LInteger);
    fkDecimal: Result := ParseDecimal(AText, LDecimal);
    fkTime:    Result := ParseTime(AText, LText);
    fkDate:    Result := ParseDate(AText, LText);
  else
    Result := True;
  end;
end;

function TFieldPanel.Value(const AName: string): string;
var
  LDecimal: Double;
  LField: TPanelField;
  LText: string;
begin
  LField := FieldOf(AName);
  if LField.Kind = fkChoice then
    Result := IntToStr(ChoiceID(AName))
  else
  begin
    Result := Trim(TEdit(LField.Control).Text);
    if (LField.Kind = fkDate) and ParseDate(Result, LText) then
      Result := LText
    else if (LField.Kind = fkDecimal) and (Result = TNumberText.EntryText(LField.Loaded)) then
      Result := LField.Loaded
    else if (LField.Kind = fkDecimal) and ParseDecimal(Result, LDecimal) then
      Result := FloatToStr(LDecimal, TFormatSettings.Invariant);
  end;
end;

function TFieldPanel.TryValidate(out AMessage: string): Boolean;
var
  LField: TPanelField;
  LText: string;
begin
  AMessage := '';
  for LField in FFields do
  begin
    if (AMessage = '') and (LField.Kind <> fkChoice) then
    begin
      LText := Trim(TEdit(LField.Control).Text);
      if (LText <> '') and not IsValid(LField.Kind, LText) then
      begin
        AMessage := Format(TLocalizer.Text('Fields.Invalid', 'Check the value of "%s".'), [LField.Caption]);
        if LField.Kind = fkDecimal then
          AMessage := TNumberText.ErrorText(LText, AMessage);
        if LField.Control.CanFocus then
          LField.Control.SetFocus;
      end;
    end;
  end;
  Result := AMessage = '';
end;

procedure TFieldPanel.WriteTo(ABody: TJSONObject);
var
  LDecimal: Double;
  LField: TPanelField;
  LInteger: Integer;
  LText: string;
  LValue: string;
begin
  for LField in FFields do
  begin
    if LField.Kind = fkChoice then
      ABody.AddPair(LField.Name, TJSONNumber.Create(ChoiceID(LField.Name)))
    else
    begin
      LText := Trim(TEdit(LField.Control).Text);
      if LField.Kind = fkText then
        ABody.AddPair(LField.Name, LText)
      else if (LField.Kind = fkInteger) and ParseInteger(LText, LInteger) then
        ABody.AddPair(LField.Name, TJSONNumber.Create(LInteger))
      else if (LField.Kind = fkDecimal) and ParseDecimal(LText, LDecimal) then
        ABody.AddPair(LField.Name, TJSONNumber.Create(LDecimal))
      else if ((LField.Kind = fkTime) and ParseTime(LText, LValue)) or
        ((LField.Kind = fkDate) and ParseDate(LText, LValue)) then
        ABody.AddPair(LField.Name, LValue)
      else
        ABody.AddPair(LField.Name, TJSONNull.Create);
    end;
  end;
end;

end.
